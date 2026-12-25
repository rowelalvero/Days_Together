-- S25: each partner writes only their own daily answer, and simultaneous
-- answers both survive (web audit S-02, S-03).
begin;
\ir _helpers.psql

select plan(12);

select tests.create_user('a@test.local') as a \gset
select tests.create_user('b@test.local') as b \gset
select tests.create_user('c@test.local') as c \gset
select tests.create_user('d@test.local') as d \gset
select tests.pair(:'a', :'b') as ab \gset
select tests.pair(:'c', :'d') as cd \gset

-- Writes the way the app does: the whole object, upserted.
create or replace function pg_temp.app_upsert(p_couple uuid, p_question text, p_answers jsonb)
returns void language sql as $$
  insert into public.daily_questions (date, couple_id, question, answers)
  values ('2026-12-25', p_couple, p_question, p_answers)
  on conflict (date, couple_id) do update
    set question = excluded.question, answers = excluded.answers;
$$;

select tests.authenticate_as(:'a');
select pg_temp.app_upsert(:'ab', 'Q1', jsonb_build_object(:'a', 'from A', :'b', 'forged'));
select is((select answers from public.daily_questions where couple_id = :'ab'), jsonb_build_object(:'a', 'from A'), 'A starts the day; an answer forged for B is dropped');

select tests.authenticate_as(:'b');
-- B read the row before A answered, so B's copy lacks A's answer.
select pg_temp.app_upsert(:'ab', 'Q2', jsonb_build_object(:'b', 'from B'));
select is((select answers from public.daily_questions where couple_id = :'ab'), jsonb_build_object(:'a', 'from A', :'b', 'from B'), 'a stale write keeps A''s answer');
select is((select question from public.daily_questions where couple_id = :'ab'), 'Q1', 'the question stays the one A answered');

update public.daily_questions set answers = jsonb_build_object(:'a', 'rewritten', :'b', 'from B') where couple_id = :'ab';
select is((select answers ->> :'a' from public.daily_questions where couple_id = :'ab'), 'from A', 'B cannot rewrite A''s answer');
update public.daily_questions set answers = null where couple_id = :'ab';
select is((select answers from public.daily_questions where couple_id = :'ab'), jsonb_build_object(:'a', 'from A'), 'B clearing the answers removes only B''s');
update public.daily_questions set date = '1999-01-01' where couple_id = :'ab';
select is((select date from public.daily_questions where couple_id = :'ab'), '2026-12-25', 'B cannot move the row to another day');
select is(tests.rows_affected(format($$ delete from public.daily_questions where couple_id = %L $$, :'ab')), 0, 'B cannot delete the row');

select is(public.answer_daily_question('2026-12-25', 'Q1', 'via rpc'), jsonb_build_object(:'a', 'from A', :'b', 'via rpc'), 'answer_daily_question still works');

select tests.authenticate_as(:'c');
select is((select count(*)::int from public.daily_questions), 0, 'an outsider sees nothing');
select throws_ok(format($$ insert into public.daily_questions (date, couple_id, question) values ('2026-12-26', %L, 'x') $$, :'ab'), '42501', null, 'an outsider cannot start a day for the couple');
select lives_ok(format($$ insert into public.daily_questions (date, couple_id, question) values ('2026-12-26', %L, 'x') $$, :'cd'), 'but can for their own');

select tests.as_postgres();
delete from public.couples where id = :'ab';
select is((select count(*)::int from public.daily_questions where couple_id = :'ab'), 0, 'deleting the couple still removes its answers');

select * from finish();
rollback;
