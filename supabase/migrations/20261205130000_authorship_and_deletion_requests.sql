-- Who may change and delete what inside a couple (audit F-01, invariant S19).
--
-- Until now one "Couple access" policy per table let either partner insert
-- rows in the other's name, rewrite what the other wrote, and delete it. The
-- rules from here on:
--
--   * Chat messages and note-its (love_notes), moods, and memory notes
--     (timeline_items.comments) belong to their author: written in the
--     author's own name only, changed and deleted by the author only. A
--     partner cannot delete them at all.
--   * Memories, bucket list items, calendar events, time capsules and custom
--     topic cards get a created_by. Only the author can change what they say;
--     shared actions (ticking off, reordering, pinning, opening a capsule)
--     stay open to both. The author deletes them directly; the partner can
--     only ask, through a deletion request the author approves or declines.
--   * Rows from before this migration have no recorded author
--     (created_by null) and stay deletable and editable by either partner,
--     as before. So do the rows of a partner whose account was deleted.

-- ---------------------------------------------------------------------------
-- Chat messages, note-its, moods: the author's alone
-- ---------------------------------------------------------------------------

drop policy if exists "Couple access to love_notes" on public.love_notes;
create policy "love_notes: couple reads" on public.love_notes
  for select to authenticated
  using (public.is_member_of_couple(couple_id));
create policy "love_notes: sender writes own" on public.love_notes
  for insert to authenticated
  with check (public.is_member_of_couple(couple_id) and sender_id = auth.uid());
create policy "love_notes: sender changes own" on public.love_notes
  for update to authenticated
  using (public.is_member_of_couple(couple_id) and sender_id = auth.uid())
  with check (public.is_member_of_couple(couple_id) and sender_id = auth.uid());
create policy "love_notes: sender deletes own" on public.love_notes
  for delete to authenticated
  using (public.is_member_of_couple(couple_id) and sender_id = auth.uid());

drop policy if exists "Couple access to moods" on public.moods;
create policy "moods: couple reads" on public.moods
  for select to authenticated
  using (public.is_member_of_couple(couple_id));
create policy "moods: user writes own" on public.moods
  for insert to authenticated
  with check (public.is_member_of_couple(couple_id) and user_id = auth.uid());
create policy "moods: user changes own" on public.moods
  for update to authenticated
  using (public.is_member_of_couple(couple_id) and user_id = auth.uid())
  with check (public.is_member_of_couple(couple_id) and user_id = auth.uid());
create policy "moods: user deletes own" on public.moods
  for delete to authenticated
  using (public.is_member_of_couple(couple_id) and user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- Memory notes: a JSON array on the memory, so guarded by a trigger. New
-- notes are stamped with their author (any claimed authorId is replaced);
-- only the author may edit or remove a note. Pinning stays shared. Notes
-- without an authorId (written before this migration) stay open to both.
-- ---------------------------------------------------------------------------

create or replace function public.guard_timeline_comments()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_old jsonb := case when jsonb_typeof(OLD.comments) = 'array' then OLD.comments else '[]'::jsonb end;
  v_new jsonb := case when jsonb_typeof(NEW.comments) = 'array' then NEW.comments else '[]'::jsonb end;
  v_out jsonb := '[]'::jsonb;
  v_note jsonb;
  v_was jsonb;
begin
  -- The service role and migrations act without a user.
  if v_uid is null then
    return NEW;
  end if;

  -- A note removed or rewritten must be the caller's own. Apps that predate
  -- authorId drop the key when they write the array back, so its absence is
  -- not a change -- the stored author is restored below.
  for v_was in select value from jsonb_array_elements(v_old) loop
    select value into v_note
      from jsonb_array_elements(v_new)
     where value ->> 'id' = v_was ->> 'id'
     limit 1;
    if (v_note is null
        or (v_note - 'isPinned' - 'authorId') is distinct from (v_was - 'isPinned' - 'authorId'))
       and coalesce(v_was ->> 'authorId', v_uid::text) <> v_uid::text then
      raise exception 'Only the author can change or delete this note' using errcode = '42501';
    end if;
  end loop;

  for v_note in select value from jsonb_array_elements(v_new) loop
    select value into v_was
      from jsonb_array_elements(v_old)
     where value ->> 'id' = v_note ->> 'id'
     limit 1;
    if v_was is null then
      v_note := v_note || jsonb_build_object('authorId', v_uid);
    elsif v_was ? 'authorId' then
      v_note := v_note || jsonb_build_object('authorId', v_was -> 'authorId');
    else
      v_note := v_note - 'authorId';
    end if;
    v_out := v_out || jsonb_build_array(v_note);
  end loop;

  NEW.comments := v_out;
  return NEW;
end;
$$;

drop trigger if exists guard_timeline_comments_trg on public.timeline_items;
create trigger guard_timeline_comments_trg
  before update of comments on public.timeline_items
  for each row execute function public.guard_timeline_comments();

-- ---------------------------------------------------------------------------
-- created_by on the shared content tables
-- ---------------------------------------------------------------------------

do $$
declare
  t text;
begin
  foreach t in array array['timeline_items', 'bucket_list', 'calendar_events', 'time_capsules', 'topic_cards'] loop
    execute format(
      'alter table public.%I add column if not exists created_by uuid default auth.uid()
         references public.users (id) on delete set null', t);
    execute format('create index if not exists %I on public.%I (created_by)', t || '_created_by_idx', t);
  end loop;
end
$$;

-- Only the author may change an item's content columns (TG_ARGV); the other
-- columns are shared. created_by itself never changes -- except to null when
-- the author's account is deleted (ON DELETE SET NULL).
create or replace function public.enforce_author_only_edits()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_column text;
begin
  if v_uid is null then
    return NEW;
  end if;

  if NEW.created_by is distinct from OLD.created_by then
    if NEW.created_by is null
       and not exists (select 1 from public.users where id = OLD.created_by) then
      return NEW;
    end if;
    raise exception 'An item''s author cannot be changed' using errcode = '42501';
  end if;

  if OLD.created_by is null or OLD.created_by = v_uid then
    return NEW;
  end if;

  foreach v_column in array coalesce(TG_ARGV, '{}'::text[]) loop
    if (to_jsonb(NEW) -> v_column) is distinct from (to_jsonb(OLD) -> v_column) then
      raise exception 'Only the author can change this' using errcode = '42501';
    end if;
  end loop;
  return NEW;
end;
$$;

drop trigger if exists enforce_author_only_edits_trg on public.timeline_items;
create trigger enforce_author_only_edits_trg
  before update on public.timeline_items
  for each row execute function public.enforce_author_only_edits(
    'title', 'description', 'location', 'date', 'mood', 'image_path',
    'network_image_url', 'photo_urls', 'is_image_card');

drop trigger if exists enforce_author_only_edits_trg on public.bucket_list;
create trigger enforce_author_only_edits_trg
  before update on public.bucket_list
  for each row execute function public.enforce_author_only_edits('title');

drop trigger if exists enforce_author_only_edits_trg on public.calendar_events;
create trigger enforce_author_only_edits_trg
  before update on public.calendar_events
  for each row execute function public.enforce_author_only_edits(
    'title', 'description', 'date', 'hour', 'minute', 'type', 'is_recurring_yearly');

-- A capsule's message and date are already fixed by guard_time_capsule_on_update.
drop trigger if exists enforce_author_only_edits_trg on public.time_capsules;
create trigger enforce_author_only_edits_trg
  before update on public.time_capsules
  for each row execute function public.enforce_author_only_edits();

drop trigger if exists enforce_author_only_edits_trg on public.topic_cards;
create trigger enforce_author_only_edits_trg
  before update on public.topic_cards
  for each row execute function public.enforce_author_only_edits('question', 'category');

do $$
declare
  t text;
begin
  foreach t in array array['timeline_items', 'bucket_list', 'calendar_events', 'time_capsules', 'topic_cards'] loop
    execute format('drop policy if exists %I on public.%I', 'Couple access to ' || t, t);
    execute format(
      'create policy %I on public.%I for select to authenticated
         using (public.is_member_of_couple(couple_id))',
      t || ': couple reads', t);
    execute format(
      'create policy %I on public.%I for insert to authenticated
         with check (public.is_member_of_couple(couple_id) and created_by = auth.uid())',
      t || ': author creates', t);
    execute format(
      'create policy %I on public.%I for update to authenticated
         using (public.is_member_of_couple(couple_id))
         with check (public.is_member_of_couple(couple_id))',
      t || ': couple updates', t);
    execute format(
      'create policy %I on public.%I for delete to authenticated
         using (public.is_member_of_couple(couple_id)
                and (created_by is null or created_by = auth.uid()))',
      t || ': author deletes', t);
  end loop;
end
$$;

-- ---------------------------------------------------------------------------
-- Deletion requests: the partner asks, the author approves or declines
-- ---------------------------------------------------------------------------

create table if not exists public.deletion_requests (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id) on delete cascade,
  target_table text not null check (
    target_table in ('timeline_items', 'bucket_list', 'calendar_events', 'time_capsules', 'topic_cards')),
  target_id uuid not null,
  -- What the item was called when asked, for the requests list.
  item_label text not null,
  requested_by uuid not null references public.users (id) on delete cascade,
  author_id uuid not null references public.users (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'declined')),
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);

create unique index if not exists deletion_requests_one_pending
  on public.deletion_requests (target_table, target_id) where status = 'pending';
create index if not exists deletion_requests_couple_idx
  on public.deletion_requests (couple_id, created_at desc);

alter table public.deletion_requests enable row level security;
alter table public.deletion_requests replica identity full;
revoke all on public.deletion_requests from anon, authenticated;
grant select, delete on public.deletion_requests to authenticated;

create policy "deletion_requests: couple reads" on public.deletion_requests
  for select to authenticated
  using (public.is_member_of_couple(couple_id));
-- The requester withdraws a pending request or dismisses a declined one.
create policy "deletion_requests: requester removes own" on public.deletion_requests
  for delete to authenticated
  using (public.is_member_of_couple(couple_id) and requested_by = auth.uid());

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'deletion_requests'
  ) then
    alter publication supabase_realtime add table public.deletion_requests;
  end if;
end
$$;

create or replace function public.request_deletion(p_table text, p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_couple uuid;
  v_author uuid;
  v_label text;
  v_request uuid;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if p_table not in ('timeline_items', 'bucket_list', 'calendar_events', 'time_capsules', 'topic_cards') then
    return jsonb_build_object('success', false, 'error_code', 'unsupported');
  end if;

  execute format(
    'select couple_id, created_by, %s from public.%I where id = $1',
    case p_table
      when 'topic_cards' then 'question'
      when 'time_capsules' then $l$'Time capsule for ' || to_char(open_date, 'FMMonth FMDD, YYYY')$l$
      else 'title'
    end,
    p_table)
  into v_couple, v_author, v_label
  using p_id;

  if v_couple is null or not public.is_member_of_couple(v_couple) then
    return jsonb_build_object('success', false, 'error_code', 'not_found');
  end if;
  -- Your own items, and items with no recorded author, you delete yourself.
  if v_author is null or v_author = v_uid then
    return jsonb_build_object('success', false, 'error_code', 'delete_directly');
  end if;

  perform public.consume_write_quota('deletion_request', 30, interval '1 hour');

  insert into public.deletion_requests (couple_id, target_table, target_id, item_label, requested_by, author_id)
  values (v_couple, p_table, p_id, left(coalesce(nullif(btrim(v_label), ''), 'Untitled'), 200), v_uid, v_author)
  on conflict (target_table, target_id) where status = 'pending' do nothing
  returning id into v_request;

  if v_request is null then
    select id into v_request from public.deletion_requests
     where target_table = p_table and target_id = p_id and status = 'pending';
    return jsonb_build_object('success', true, 'request_id', v_request, 'already_pending', true);
  end if;
  return jsonb_build_object('success', true, 'request_id', v_request, 'already_pending', false);
end;
$$;

create or replace function public.resolve_deletion_request(p_request_id uuid, p_approve boolean)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_request public.deletion_requests;
  v_deleted int;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  select * into v_request from public.deletion_requests
   where id = p_request_id and status = 'pending'
   for update;
  -- Only the item's author answers, and only while still in the couple.
  if v_request.id is null
     or v_request.author_id <> v_uid
     or not public.is_member_of_couple(v_request.couple_id) then
    return jsonb_build_object('success', false, 'error_code', 'not_found');
  end if;

  if not coalesce(p_approve, false) then
    update public.deletion_requests
       set status = 'declined', resolved_at = now()
     where id = p_request_id;
    return jsonb_build_object('success', true, 'deleted', false);
  end if;

  -- Deleting the item removes this request too (clear_deletion_requests).
  execute format('delete from public.%I where id = $1 and couple_id = $2', v_request.target_table)
    using v_request.target_id, v_request.couple_id;
  get diagnostics v_deleted = row_count;
  if v_deleted = 0 then
    delete from public.deletion_requests where id = p_request_id;
  end if;
  return jsonb_build_object('success', true, 'deleted', v_deleted > 0);
end;
$$;

-- Requests about an item go when the item does, however it was deleted.
create or replace function public.clear_deletion_requests()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  delete from public.deletion_requests
   where target_table = TG_TABLE_NAME and target_id = OLD.id;
  return null;
end;
$$;

do $$
declare
  t text;
begin
  foreach t in array array['timeline_items', 'bucket_list', 'calendar_events', 'time_capsules', 'topic_cards'] loop
    execute format('drop trigger if exists clear_deletion_requests_trg on public.%I', t);
    execute format(
      'create trigger clear_deletion_requests_trg after delete on public.%I
         for each row execute function public.clear_deletion_requests()', t);
  end loop;
end
$$;

revoke all on function public.request_deletion(text, uuid) from public, anon;
revoke all on function public.resolve_deletion_request(uuid, boolean) from public, anon;
grant execute on function public.request_deletion(text, uuid) to authenticated;
grant execute on function public.resolve_deletion_request(uuid, boolean) to authenticated;
revoke all on function public.clear_deletion_requests() from public, anon, authenticated;
revoke all on function public.guard_timeline_comments() from public, anon, authenticated;
revoke all on function public.enforce_author_only_edits() from public, anon, authenticated;

-- add_timeline_comment's note gets its author from guard_timeline_comments.
