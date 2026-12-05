-- S17: Gift reminders are private to the partner who created them.
--
-- Couple (A, B) and an outsider C in couple (C, D). A's reminder must be
-- invisible and untouchable for B (the partner) as well as for C; each
-- partner sees and manages only their own; nobody can create a reminder in
-- someone else's name. Positive controls (the creator sees and edits their
-- own rows) keep the negative checks from passing vacuously.
begin;
\ir _helpers.psql

select plan(17);

-- Rows touched by an UPDATE/DELETE, run as whoever is authenticated.
create or replace function pg_temp.affected(p_sql text)
returns int
language plpgsql
as $$
declare
  v_count int;
begin
  execute 'with x as (' || p_sql || ' returning 1) select count(*)::int from x' into v_count;
  return v_count;
end;
$$;

select tests.create_user('a@test.local') as a \gset
select tests.create_user('b@test.local') as b \gset
select tests.create_user('c@test.local') as c \gset
select tests.create_user('d@test.local') as d \gset
select tests.pair(:'a', :'b') as ab \gset
select tests.pair(:'c', :'d') as cd \gset

select has_column('public', 'gift_reminders', 'created_by',
  'gift_reminders records its creator');

-- A writes a reminder; created_by defaults to the caller.
select tests.authenticate_as(:'a');
select lives_ok(
  format($$insert into public.gift_reminders (couple_id, title, date)
           values (%L, 'A secret', now())$$, :'ab'),
  'A can add a gift reminder');
select is((select created_by from public.gift_reminders where title = 'A secret'),
  :'a'::uuid, 'created_by is set to the creator');
select is((select count(*)::int from public.gift_reminders where couple_id = :'ab'), 1,
  'A sees their own reminder');
select is(pg_temp.affected($q$update public.gift_reminders set title = 'A edited' where title = 'A secret'$q$), 1,
  'A can edit their own reminder');

-- B, the partner, cannot see or touch it.
select tests.authenticate_as(:'b');
select is((select count(*)::int from public.gift_reminders where couple_id = :'ab'), 0,
  'the partner sees none of A''s reminders');
select is(pg_temp.affected(format($q$update public.gift_reminders set title = 'peek' where couple_id = %L$q$, :'ab')), 0,
  'the partner cannot edit A''s reminder');
select is(pg_temp.affected(format($q$delete from public.gift_reminders where couple_id = %L$q$, :'ab')), 0,
  'the partner cannot delete A''s reminder');
select throws_ok(
  format($$insert into public.gift_reminders (couple_id, created_by, title, date)
           values (%L, %L, 'forged', now())$$, :'ab', :'a'),
  '42501', null, 'the partner cannot create a reminder in A''s name');

-- B's own reminder is equally private from A.
select lives_ok(
  format($$insert into public.gift_reminders (couple_id, title, date)
           values (%L, 'B secret', now())$$, :'ab'),
  'B can add their own reminder');
select is((select array_agg(title)::text from public.gift_reminders where couple_id = :'ab'),
  '{"B secret"}', 'B sees only their own reminder');
select tests.authenticate_as(:'a');
select is((select array_agg(title)::text from public.gift_reminders where couple_id = :'ab'),
  '{"A edited"}', 'A sees only their own reminder');

-- Outsiders and anon see nothing; nobody writes into a couple they're not in.
select tests.authenticate_as(:'c');
select is((select count(*)::int from public.gift_reminders where couple_id = :'ab'), 0,
  'an outsider sees nothing');
select throws_ok(
  format($$insert into public.gift_reminders (couple_id, title, date)
           values (%L, 'evil', now())$$, :'ab'),
  '42501', null, 'an outsider cannot add a reminder to another couple');
select tests.authenticate_as(:'a');
select throws_ok(
  format($$insert into public.gift_reminders (couple_id, title, date)
           values (%L, 'stray', now())$$, :'cd'),
  '42501', null, 'a member cannot add a reminder to a couple they are not in');
select tests.as_anon();
select is((select count(*)::int from public.gift_reminders), 0, 'anon sees nothing');

-- Ground truth: both rows exist, so the "sees nothing" checks are real.
select tests.as_postgres();
select is((select count(*)::int from public.gift_reminders where couple_id = :'ab'), 2,
  'both private reminders exist');

select * from finish();
rollback;
