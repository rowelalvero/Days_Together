-- Each partner writes only their own daily answer (web audit 2026-12-25, S-02
-- and S-03; invariant S25).
--
-- daily_questions kept the one "couple access" policy, so either partner could
-- rewrite or delete the other's answer. Separately, the app reads the answers,
-- adds its own and writes the whole object back, so two partners answering at
-- the same moment could erase one answer.
--
-- This merges instead of refusing: whatever object a client writes, only the
-- caller's own entry is taken from it and the partner's stays as stored. That
-- closes both problems and needs no app update, because an app writing a stale
-- copy still succeeds. The question, date and couple of an existing row are
-- fixed, so an answer can't be moved under a different question. Clients can
-- no longer delete a row; the app never does.
--
-- Tested by supabase/tests/025_daily_answer_ownership.sql.

create or replace function public.keep_partner_daily_answer()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_uid text := auth.uid()::text;
  v_stored jsonb := '{}'::jsonb;
  v_sent jsonb := case when jsonb_typeof(NEW.answers) = 'object' then NEW.answers else '{}'::jsonb end;
begin
  -- The service role and migrations act without a user.
  if v_uid is null then
    return NEW;
  end if;

  if TG_OP = 'UPDATE' then
    NEW.date := OLD.date;
    NEW.couple_id := OLD.couple_id;
    NEW.question := OLD.question;
    if jsonb_typeof(OLD.answers) = 'object' then
      v_stored := OLD.answers - v_uid;
    end if;
  end if;

  NEW.answers := v_stored || case
    when v_sent ? v_uid then jsonb_build_object(v_uid, v_sent -> v_uid)
    else '{}'::jsonb
  end;
  return NEW;
end;
$$;

revoke all on function public.keep_partner_daily_answer() from public, anon, authenticated;

drop trigger if exists keep_partner_daily_answer_trg on public.daily_questions;
create trigger keep_partner_daily_answer_trg
  before insert or update on public.daily_questions
  for each row execute function public.keep_partner_daily_answer();

drop policy if exists "Couple access to daily_questions" on public.daily_questions;
create policy "daily_questions: couple reads" on public.daily_questions
  for select to authenticated
  using (public.is_member_of_couple(couple_id));
create policy "daily_questions: couple starts a day" on public.daily_questions
  for insert to authenticated
  with check (public.is_member_of_couple(couple_id));
create policy "daily_questions: couple answers" on public.daily_questions
  for update to authenticated
  using (public.is_member_of_couple(couple_id))
  with check (public.is_member_of_couple(couple_id));
