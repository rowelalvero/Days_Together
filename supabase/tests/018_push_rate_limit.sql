-- F-10: the push function's per-user rate limit. consume_write_quota_for()
-- counts against an explicit user, so only the service role (the edge
-- function, after verifying the caller's token) may call it.
begin;
\ir _helpers.psql

select plan(9);

select tests.create_user('a@test.local') as a \gset
select tests.create_user('b@test.local') as b \gset

-- Nobody but the service role can spend a quota.
select ok(
  not has_function_privilege('authenticated', 'public.consume_write_quota_for(uuid, text, integer, interval)', 'execute'),
  'signed-in users cannot call it (they could spend their partner''s quota)'
);
select ok(
  not has_function_privilege('anon', 'public.consume_write_quota_for(uuid, text, integer, interval)', 'execute'),
  'anonymous callers cannot call it'
);
select ok(
  has_function_privilege('service_role', 'public.consume_write_quota_for(uuid, text, integer, interval)', 'execute'),
  'the service role can'
);

set local role service_role;

-- Up to the limit passes; one more is refused with RL429 and a retry hint.
select lives_ok(
  $$select public.consume_write_quota_for('$$ || :'a' || $$', 'push', 3, '1 minute');
    select public.consume_write_quota_for('$$ || :'a' || $$', 'push', 3, '1 minute');
    select public.consume_write_quota_for('$$ || :'a' || $$', 'push', 3, '1 minute')$$,
  'three sends in a minute are allowed at a limit of 3'
);
select throws_ok(
  $$select public.consume_write_quota_for('$$ || :'a' || $$', 'push', 3, '1 minute')$$,
  'RL429',
  'Too many writes',
  'the fourth is refused'
);

-- Per user: the partner's quota is untouched.
select lives_ok(
  $$select public.consume_write_quota_for('$$ || :'b' || $$', 'push', 3, '1 minute')$$,
  'another user still has their own quota'
);

-- Per bucket: the push limit doesn't spend other write quotas.
select lives_ok(
  $$select public.consume_write_quota_for('$$ || :'a' || $$', 'other', 3, '1 minute')$$,
  'a different bucket is counted separately'
);

-- A window that has passed starts over.
reset role;
update public.write_rate_limits
   set window_start = now() - interval '2 minutes'
 where user_id = :'a' and bucket = 'push';
set local role service_role;
select lives_ok(
  $$select public.consume_write_quota_for('$$ || :'a' || $$', 'push', 3, '1 minute')$$,
  'after the window, sending works again'
);

select throws_ok(
  $$select public.consume_write_quota_for(null, 'push', 3, '1 minute')$$,
  'P0001',
  'consume_write_quota_for: no user',
  'a missing user is an error, not a free pass'
);

select * from finish();
rollback;
