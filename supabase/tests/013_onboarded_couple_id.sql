-- users.onboarded_couple_id (20261122000000_users_onboarded_couple_id.sql):
-- a user can record their own onboarding completion, cannot touch anyone
-- else's, and recording it leaves the protected couple_id link alone.
begin;
\ir _helpers.psql

select plan(5);

select tests.create_user('a@test.local') as a \gset
select tests.create_user('b@test.local') as b \gset
select tests.create_user('c@test.local') as c \gset
select tests.pair(:'a', :'b') as ab \gset

select has_column('public', 'users', 'onboarded_couple_id',
  'users.onboarded_couple_id exists');

select tests.authenticate_as(:'a');

select is(
  tests.rows_affected(format(
    $$ update public.users set onboarded_couple_id = %L where id = %L $$,
    :'ab', :'a')),
  1,
  'a user can record their own onboarding completion');

select is(
  tests.rows_affected(format(
    $$ update public.users set onboarded_couple_id = %L where id = %L $$,
    :'ab', :'c')),
  0,
  'a user cannot write another user''s onboarding flag');

select tests.as_postgres();

select is(
  (select onboarded_couple_id from public.users where id = :'a'),
  :'ab'::uuid,
  'the write landed on the caller''s own row');

select is(
  (select couple_id from public.users where id = :'a'),
  :'ab'::uuid,
  'recording completion leaves couple_id untouched');

select * from finish();
rollback;
