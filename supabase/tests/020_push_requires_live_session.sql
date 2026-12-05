-- F-11: pushes only reach someone still signed in. With no live session,
-- prune_push_tokens_if_signed_out() deletes the user's device tokens (the
-- push function then sends nothing). Only the service role may call it.
begin;
\ir _helpers.psql

select plan(9);

select tests.create_user('a@test.local') as a \gset
select tests.create_user('b@test.local') as b \gset

insert into public.user_fcm_tokens (user_id, token, device_type)
values (:'a', 'token-a-phone', 'android'), (:'a', 'token-a-tablet', 'android'),
       (:'b', 'token-b', 'ios');

-- A has a live session; B's was revoked (no row), C's timed out.
insert into auth.sessions (id, user_id, created_at, updated_at)
values (gen_random_uuid(), :'a', now(), now());

select ok(
  not has_function_privilege('authenticated', 'public.prune_push_tokens_if_signed_out(uuid)', 'execute'),
  'signed-in users cannot call it (they could delete their partner''s tokens)'
);
select ok(
  has_function_privilege('service_role', 'public.prune_push_tokens_if_signed_out(uuid)', 'execute'),
  'the service role can'
);

set local role service_role;

select is(public.prune_push_tokens_if_signed_out(:'a'), true, 'signed in: deliver');
reset role;
select is(
  (select count(*)::int from public.user_fcm_tokens where user_id = :'a'), 2,
  'a signed-in user keeps every device'
);

set local role service_role;
select is(public.prune_push_tokens_if_signed_out(:'b'), false, 'signed out everywhere: don''t');
reset role;
select is(
  (select count(*)::int from public.user_fcm_tokens where user_id = :'b'), 0,
  'and their tokens are gone'
);
select is(
  (select count(*)::int from public.user_fcm_tokens where user_id = :'a'), 2,
  'nobody else''s are touched'
);

-- A session past its time limit (not_after) is not live.
delete from auth.sessions where user_id = :'a';
insert into auth.sessions (id, user_id, created_at, updated_at, not_after)
values (gen_random_uuid(), :'a', now() - interval '2 days', now() - interval '2 days', now() - interval '1 day');
set local role service_role;
select is(public.prune_push_tokens_if_signed_out(:'a'), false, 'an expired session counts as signed out');
reset role;
select is(
  (select count(*)::int from public.user_fcm_tokens where user_id = :'a'), 0,
  'so its tokens go too'
);

select * from finish();
rollback;
