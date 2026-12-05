-- Gift ideas are surprises: a gift reminder is visible only to the partner
-- who created it, never to the other partner.
--
-- Until now gift_reminders was couple-scoped like every other feature table
-- ("Couple access to gift_reminders": any member, any command) and recorded
-- no creator. Existing rows therefore have no owner to stay private to; by
-- product decision (2026-11-30) they are deleted rather than left shared.

delete from public.gift_reminders;

alter table public.gift_reminders
  add column created_by uuid not null default auth.uid()
    references auth.users (id) on delete cascade;

comment on column public.gift_reminders.created_by is
  'The partner who created the reminder; the only one who can see or change it.';

drop policy if exists "Couple access to gift_reminders" on public.gift_reminders;

-- Every policy keeps the couple-membership check as well, so a reminder
-- stays scoped to the couple it was written in (and is unreachable after an
-- unlink, like the rest of that couple's data).
create policy "Gift reminders: creator reads own"
  on public.gift_reminders for select to authenticated
  using (created_by = auth.uid() and public.is_member_of_couple(couple_id));

create policy "Gift reminders: creator inserts own"
  on public.gift_reminders for insert to authenticated
  with check (created_by = auth.uid() and public.is_member_of_couple(couple_id));

create policy "Gift reminders: creator updates own"
  on public.gift_reminders for update to authenticated
  using (created_by = auth.uid() and public.is_member_of_couple(couple_id))
  with check (created_by = auth.uid() and public.is_member_of_couple(couple_id));

create policy "Gift reminders: creator deletes own"
  on public.gift_reminders for delete to authenticated
  using (created_by = auth.uid() and public.is_member_of_couple(couple_id));

-- The app's query is "this couple's reminders" filtered by RLS to the caller.
drop index if exists public.idx_gift_reminders_couple_id;
create index if not exists idx_gift_reminders_couple_creator
  on public.gift_reminders (couple_id, created_by);
