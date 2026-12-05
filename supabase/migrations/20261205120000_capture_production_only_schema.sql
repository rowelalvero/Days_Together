-- Brings the repo and production back to one schema.
--
-- The 2026-12-05 production readiness audit (docs/audits/, finding F-02)
-- found database objects in production that no migration creates, applied
-- outside source control. A database rebuilt from the repo silently lost
-- them, and CI and the pgTAP suite tested a schema production doesn't run.
-- This captures them, with the function bodies copied from production as
-- they are, and settles the three places where the two had diverged:
--
--   * write rate limits: consume_write_quota + write_rate_limits, enforced by
--     triggers on love_notes (chat 30/min, note-its 12/min) and on
--     timeline_items.comments (memory notes 20/min). RL429 errors.
--   * time capsule sealing: a capsule's message moves to the service-role-only
--     time_capsule_messages on insert, so a partner can't read it through the
--     API before its open date; opening it puts the message back.
--   * timeline_items.version, bumped on content edits, and the
--     update_timeline_item RPC that checks it (optimistic concurrency).
--   * enqueue_timeline_photo_cleanup: photos removed from a memory, or a
--     deleted memory's photos, are queued for storage-cleanup.
--   * RPCs for memory notes, ordering and daily answers that edit one value
--     instead of rewriting the row. SECURITY INVOKER: RLS still applies.
--   * CHECK constraints: non-blank titles; at most 3 photos per memory.
--
-- Divergences, and which side wins:
--   * timeline_items_photo_urls_max was `<= 2` in production, but the app
--     stores up to TimelineItemData.maxPhotos = 3 (since 273b5fa), so a
--     3-photo memory failed to save in production. The app wins: `<= 3`.
--   * user_deletion_cleanup_trg (20260630000003) was missing in production,
--     so deleting an account there didn't set partner_deleted_notice or
--     invalidate the couple's recovery code. The repo wins: recreated.
--   * "Allow authenticated uploads to avatars 1oj01fe_0" on storage.objects
--     was a dashboard-made SELECT policy identical to "Allow authenticated
--     read from avatars". Dropped; access doesn't change.
--   * "Enable select for couple members" on couples lacked the repo's
--     `auth.uid() IS NOT NULL` in production. Equivalent; recreated as the
--     repo has it.
--
-- Everything is idempotent, so this applies cleanly both to a fresh database
-- and to production, where most of it already exists.

-- ---------------------------------------------------------------------------
-- Rate limits
-- ---------------------------------------------------------------------------

create table if not exists public.write_rate_limits (
  user_id uuid not null references auth.users (id) on delete cascade,
  bucket text not null,
  window_start timestamptz not null default now(),
  writes integer not null default 0,
  primary key (user_id, bucket)
);
alter table public.write_rate_limits enable row level security;
revoke all on public.write_rate_limits from anon, authenticated;

CREATE OR REPLACE FUNCTION public.consume_write_quota(p_bucket text, p_limit integer, p_window interval)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_started timestamptz;
BEGIN
  IF v_uid IS NULL THEN
    RETURN;
  END IF;

  -- One atomic statement: it opens the first window, restarts an expired one,
  -- or counts into the current one. The WHERE makes the update a no-op once the
  -- limit is reached, which RETURNING reports as no row.
  INSERT INTO public.write_rate_limits AS r (user_id, bucket, window_start, writes)
  VALUES (v_uid, p_bucket, now(), 1)
  ON CONFLICT (user_id, bucket) DO UPDATE
  SET window_start = CASE WHEN r.window_start + p_window <= now()
                          THEN now() ELSE r.window_start END,
      writes = CASE WHEN r.window_start + p_window <= now()
                    THEN 1 ELSE r.writes + 1 END
  WHERE r.window_start + p_window <= now() OR r.writes < p_limit
  RETURNING r.window_start INTO v_started;

  IF v_started IS NULL THEN
    SELECT window_start INTO v_started
    FROM public.write_rate_limits
    WHERE user_id = v_uid AND bucket = p_bucket;

    RAISE EXCEPTION 'Too many writes'
      USING ERRCODE = 'RL429',
            HINT = greatest(
              1,
              ceil(extract(epoch FROM (v_started + p_window - now())))::integer
            )::text;
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.limit_love_note_writes()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  -- An upsert of a row that already exists is a resend, not a new write.
  IF EXISTS (SELECT 1 FROM public.love_notes WHERE id = NEW.id) THEN
    RETURN NEW;
  END IF;

  IF NEW.type = 'chat' THEN
    PERFORM public.consume_write_quota('chat', 30, interval '1 minute');
  ELSE
    PERFORM public.consume_write_quota('noteit', 12, interval '1 minute');
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.limit_memory_note_writes()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_old integer := CASE WHEN jsonb_typeof(OLD.comments) = 'array'
                        THEN jsonb_array_length(OLD.comments) ELSE 0 END;
  v_new integer := CASE WHEN jsonb_typeof(NEW.comments) = 'array'
                        THEN jsonb_array_length(NEW.comments) ELSE 0 END;
BEGIN
  -- Only a note being ADDED counts: editing, pinning and deleting one leave the
  -- array the same size or smaller.
  IF v_new > v_old THEN
    PERFORM public.consume_write_quota('memory_note', 20, interval '1 minute');
  END IF;
  RETURN NEW;
END;
$function$;

drop trigger if exists limit_love_note_writes on public.love_notes;
create trigger limit_love_note_writes
  before insert on public.love_notes
  for each row execute function public.limit_love_note_writes();

drop trigger if exists limit_memory_note_writes on public.timeline_items;
create trigger limit_memory_note_writes
  before update of comments on public.timeline_items
  for each row execute function public.limit_memory_note_writes();

-- ---------------------------------------------------------------------------
-- Time capsule sealing
-- ---------------------------------------------------------------------------

create table if not exists public.time_capsule_messages (
  capsule_id uuid primary key
    references public.time_capsules (id) on delete cascade
    deferrable initially deferred,
  message text not null
);
alter table public.time_capsule_messages enable row level security;
revoke all on public.time_capsule_messages from anon, authenticated;

CREATE OR REPLACE FUNCTION public.seal_time_capsule_on_insert()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF btrim(coalesce(NEW.message, '')) = '' THEN
    RAISE EXCEPTION 'A time capsule needs a message' USING ERRCODE = '23514';
  END IF;
  IF NEW.open_date < now() - interval '14 hours' THEN
    RAISE EXCEPTION 'A time capsule must open in the future' USING ERRCODE = '23514';
  END IF;

  INSERT INTO public.time_capsule_messages (capsule_id, message)
  VALUES (NEW.id, NEW.message)
  ON CONFLICT (capsule_id) DO UPDATE SET message = EXCLUDED.message;

  NEW.message := '';
  NEW.is_opened := false;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.guard_time_capsule_on_update()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_message text;
BEGIN
  NEW.open_date := OLD.open_date;

  IF coalesce(OLD.is_opened, false) THEN
    NEW.message := OLD.message;
    NEW.is_opened := true;
    RETURN NEW;
  END IF;

  IF NOT coalesce(NEW.is_opened, false) THEN
    NEW.message := OLD.message;
    RETURN NEW;
  END IF;

  IF now() + interval '14 hours' < OLD.open_date THEN
    RAISE EXCEPTION 'This time capsule is still sealed' USING ERRCODE = '23514';
  END IF;

  SELECT message INTO v_message
  FROM public.time_capsule_messages
  WHERE capsule_id = OLD.id;

  NEW.message := coalesce(v_message, OLD.message);
  DELETE FROM public.time_capsule_messages WHERE capsule_id = OLD.id;
  RETURN NEW;
END;
$function$;

-- Seal any capsule written before sealing existed. This runs before the
-- update guard is (re)created, which would otherwise keep the old message.
drop trigger if exists guard_time_capsule_on_update_trg on public.time_capsules;
drop trigger if exists seal_time_capsule_on_insert_trg on public.time_capsules;

insert into public.time_capsule_messages (capsule_id, message)
select id, message
from public.time_capsules
where not coalesce(is_opened, false)
  and btrim(coalesce(message, '')) <> ''
on conflict (capsule_id) do nothing;

update public.time_capsules
set message = ''
where not coalesce(is_opened, false)
  and btrim(coalesce(message, '')) <> '';

create trigger seal_time_capsule_on_insert_trg
  before insert on public.time_capsules
  for each row execute function public.seal_time_capsule_on_insert();

create trigger guard_time_capsule_on_update_trg
  before update on public.time_capsules
  for each row execute function public.guard_time_capsule_on_update();

-- ---------------------------------------------------------------------------
-- Memories: version, photo cleanup, single-value RPCs
-- ---------------------------------------------------------------------------

alter table public.timeline_items
  add column if not exists version bigint not null default 1;

CREATE OR REPLACE FUNCTION public.bump_timeline_item_version()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF (NEW.title, NEW.description, NEW.location, NEW.date, NEW.mood,
      NEW.network_image_url, NEW.photo_urls, NEW.is_image_card)
     IS DISTINCT FROM
     (OLD.title, OLD.description, OLD.location, OLD.date, OLD.mood,
      OLD.network_image_url, OLD.photo_urls, OLD.is_image_card)
  THEN
    NEW.version := OLD.version + 1;
  ELSE
    NEW.version := OLD.version;
  END IF;
  RETURN NEW;
END;
$function$;

drop trigger if exists bump_timeline_item_version_trg on public.timeline_items;
create trigger bump_timeline_item_version_trg
  before update on public.timeline_items
  for each row execute function public.bump_timeline_item_version();

CREATE OR REPLACE FUNCTION public.enqueue_timeline_photo_cleanup()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_folder text;
  v_old text[];
  v_new text[] := '{}';
BEGIN
  -- A cascade from deleting the couple: its whole folder is already queued.
  IF OLD.couple_id IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.couples WHERE id = OLD.couple_id)
  THEN
    RETURN NULL;
  END IF;

  v_folder := 'couples/' || OLD.couple_id || '/timeline/';
  v_old := array_remove(ARRAY[OLD.network_image_url], NULL)
           || coalesce(OLD.photo_urls, '{}');

  IF TG_OP = 'UPDATE' THEN
    v_new := array_remove(ARRAY[NEW.network_image_url], NULL)
             || coalesce(NEW.photo_urls, '{}');
  ELSE
    -- Where a memory's only photo lived before multi-photo uploads; it can
    -- exist even when the row doesn't name it.
    v_old := v_old || (v_folder || OLD.id || '.jpg');
  END IF;

  INSERT INTO public.storage_cleanup_queue (bucket_name, storage_path)
  SELECT 'timeline', ref
  FROM unnest(v_old) AS ref
  WHERE left(ref, length(v_folder)) = v_folder
    AND ref ~ '\.jpg$'
    AND length(ref) > length(v_folder) + length('.jpg')
    AND NOT ref = ANY (v_new)
  ON CONFLICT (bucket_name, storage_path) DO NOTHING;

  RETURN NULL;
END;
$function$;

drop trigger if exists enqueue_timeline_photo_cleanup_trg on public.timeline_items;
create trigger enqueue_timeline_photo_cleanup_trg
  after delete or update of network_image_url, photo_urls on public.timeline_items
  for each row execute function public.enqueue_timeline_photo_cleanup();

CREATE OR REPLACE FUNCTION public.update_timeline_item(p_id uuid, p_expected_version bigint, p_title text, p_description text, p_location text, p_date timestamp with time zone, p_mood text, p_image_path text, p_network_image_url text, p_photo_urls text[], p_is_image_card boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
  v_row public.timeline_items;
  v_new_refs text[];
  v_removed text[];
  v_version bigint;
BEGIN
  SELECT * INTO v_row FROM public.timeline_items WHERE id = p_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'error_code', 'not_found');
  END IF;
  IF v_row.version <> p_expected_version THEN
    RETURN jsonb_build_object(
      'success', false,
      'error_code', 'conflict',
      'version', v_row.version
    );
  END IF;

  UPDATE public.timeline_items
  SET title = p_title,
      description = p_description,
      location = p_location,
      date = p_date,
      mood = p_mood,
      image_path = p_image_path,
      network_image_url = p_network_image_url,
      photo_urls = coalesce(p_photo_urls, '{}'),
      is_image_card = p_is_image_card
  WHERE id = p_id
  RETURNING version INTO v_version;

  v_new_refs := array_remove(ARRAY[p_network_image_url], NULL)
                || coalesce(p_photo_urls, '{}');
  SELECT coalesce(array_agg(ref), '{}') INTO v_removed
  FROM unnest(
    array_remove(ARRAY[v_row.network_image_url], NULL)
    || coalesce(v_row.photo_urls, '{}')
  ) AS ref
  WHERE NOT ref = ANY (v_new_refs);

  RETURN jsonb_build_object(
    'success', true,
    'version', v_version,
    'removed_refs', to_jsonb(v_removed)
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.add_timeline_comment(p_item_id uuid, p_comment jsonb)
 RETURNS boolean
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF jsonb_typeof(p_comment) IS DISTINCT FROM 'object'
     OR coalesce(btrim(p_comment ->> 'id'), '') = ''
     OR coalesce(btrim(p_comment ->> 'content'), '') = ''
  THEN
    RAISE EXCEPTION 'A note needs an id and some text' USING ERRCODE = '23514';
  END IF;

  UPDATE public.timeline_items
  SET comments = coalesce(comments, '[]'::jsonb) || jsonb_build_array(p_comment)
  WHERE id = p_item_id;
  RETURN FOUND;
END;
$function$;

CREATE OR REPLACE FUNCTION public.delete_timeline_comment(p_item_id uuid, p_comment_id text)
 RETURNS boolean
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  UPDATE public.timeline_items
  SET comments = (
    SELECT coalesce(jsonb_agg(c.note ORDER BY c.ord), '[]'::jsonb)
    FROM jsonb_array_elements(coalesce(comments, '[]'::jsonb))
         WITH ORDINALITY AS c(note, ord)
    WHERE c.note ->> 'id' IS DISTINCT FROM p_comment_id
  )
  WHERE id = p_item_id;
  RETURN FOUND;
END;
$function$;

CREATE OR REPLACE FUNCTION public.toggle_timeline_comment_pin(p_item_id uuid, p_comment_id text)
 RETURNS boolean
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  UPDATE public.timeline_items
  SET comments = (
    SELECT coalesce(
      jsonb_agg(
        CASE WHEN c.note ->> 'id' = p_comment_id
          THEN jsonb_set(
            c.note,
            '{isPinned}',
            to_jsonb(NOT coalesce((c.note ->> 'isPinned')::boolean, false))
          )
          ELSE c.note
        END
        ORDER BY c.ord
      ),
      '[]'::jsonb
    )
    FROM jsonb_array_elements(coalesce(comments, '[]'::jsonb))
         WITH ORDINALITY AS c(note, ord)
  )
  WHERE id = p_item_id;
  RETURN FOUND;
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_timeline_positions(p_ids uuid[])
 RETURNS void
 LANGUAGE sql
 SET search_path TO 'public'
AS $function$
  UPDATE public.timeline_items t
  SET position = u.ord - 1
  FROM unnest(p_ids) WITH ORDINALITY AS u(id, ord)
  WHERE t.id = u.id
    AND t.position IS DISTINCT FROM (u.ord - 1);
$function$;

CREATE OR REPLACE FUNCTION public.answer_daily_question(p_date text, p_question text, p_answer text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
  v_couple uuid;
  v_answers jsonb;
BEGIN
  IF btrim(coalesce(p_answer, '')) = '' THEN
    RAISE EXCEPTION 'answer_required' USING ERRCODE = '22023';
  END IF;

  -- Matches DailySyncQuestion.maxAnswerLength in the app.
  IF char_length(btrim(p_answer)) > 500 THEN
    RAISE EXCEPTION 'answer_too_long' USING ERRCODE = '22023';
  END IF;

  SELECT couple_id INTO v_couple FROM public.users WHERE id = auth.uid();
  IF v_couple IS NULL THEN
    RAISE EXCEPTION 'not_paired' USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.daily_questions (date, couple_id, question, answers)
  VALUES (
    p_date,
    v_couple,
    p_question,
    jsonb_build_object(auth.uid()::text, btrim(p_answer))
  )
  ON CONFLICT (date, couple_id) DO UPDATE
    SET answers = coalesce(public.daily_questions.answers, '{}'::jsonb)
                  || jsonb_build_object(auth.uid()::text, btrim(p_answer))
  RETURNING answers INTO v_answers;

  RETURN v_answers;
END;
$function$;

-- ---------------------------------------------------------------------------
-- Function privileges, as production has them: trigger functions and the
-- quota helper are not callable through the API; the RPCs are, for signed-in
-- users only.
-- ---------------------------------------------------------------------------

revoke all on function public.consume_write_quota(text, integer, interval) from public, anon, authenticated;
revoke all on function public.limit_love_note_writes() from public, anon, authenticated;
revoke all on function public.limit_memory_note_writes() from public, anon, authenticated;
revoke all on function public.seal_time_capsule_on_insert() from public, anon, authenticated;
revoke all on function public.guard_time_capsule_on_update() from public, anon, authenticated;
revoke all on function public.bump_timeline_item_version() from public, anon, authenticated;
revoke all on function public.enqueue_timeline_photo_cleanup() from public, anon, authenticated;

revoke all on function public.update_timeline_item(uuid, bigint, text, text, text, timestamptz, text, text, text, text[], boolean) from public, anon;
revoke all on function public.add_timeline_comment(uuid, jsonb) from public, anon;
revoke all on function public.delete_timeline_comment(uuid, text) from public, anon;
revoke all on function public.toggle_timeline_comment_pin(uuid, text) from public, anon;
revoke all on function public.set_timeline_positions(uuid[]) from public, anon;
revoke all on function public.answer_daily_question(text, text, text) from public, anon;
grant execute on function public.update_timeline_item(uuid, bigint, text, text, text, timestamptz, text, text, text, text[], boolean) to authenticated;
grant execute on function public.add_timeline_comment(uuid, jsonb) to authenticated;
grant execute on function public.delete_timeline_comment(uuid, text) to authenticated;
grant execute on function public.toggle_timeline_comment_pin(uuid, text) to authenticated;
grant execute on function public.set_timeline_positions(uuid[]) to authenticated;
grant execute on function public.answer_daily_question(text, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- CHECK constraints. NOT VALID: they apply to new and changed rows; rows
-- written before them are left alone.
-- ---------------------------------------------------------------------------

do $$
declare
  t text;
begin
  foreach t in array array['bucket_list', 'calendar_events', 'gift_reminders', 'timeline_items'] loop
    if not exists (
      select 1 from pg_constraint
      where conrelid = format('public.%I', t)::regclass
        and conname = t || '_title_present'
    ) then
      execute format(
        'alter table public.%I add constraint %I check (btrim(title) <> %L) not valid',
        t, t || '_title_present', ''
      );
    end if;
  end loop;
end
$$;

alter table public.timeline_items drop constraint if exists timeline_items_photo_urls_max;
alter table public.timeline_items
  add constraint timeline_items_photo_urls_max
  check (coalesce(cardinality(photo_urls), 0) <= 3) not valid;

-- ---------------------------------------------------------------------------
-- Where production had drifted from the repo
-- ---------------------------------------------------------------------------

drop trigger if exists user_deletion_cleanup_trg on public.users;
create trigger user_deletion_cleanup_trg
  before delete on public.users
  for each row execute function public.handle_user_deletion_cleanup();

drop policy if exists "Enable select for couple members" on public.couples;
create policy "Enable select for couple members" on public.couples
  for select to authenticated
  using (auth.uid() is not null and (auth.uid() = partner_a_id or auth.uid() = partner_b_id));

drop policy if exists "Allow authenticated uploads to avatars 1oj01fe_0" on storage.objects;
