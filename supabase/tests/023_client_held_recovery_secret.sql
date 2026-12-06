-- S23 / audit F-05 follow-up: the server never receives a recovery code's
-- secret, only a verifier of it (20261206170000).
--
-- Guards against: the server generating or receiving the secret on the
-- verifier path; a verifier-made code accepting anything but its verifier
-- (or, from an older app, its full code); server-generated codes breaking;
-- FULL_CODE_REQUIRED being counted as a failed guess; and clients calling
-- the internal recovery_verifier().
begin;
\ir _helpers.psql

select plan(18);

select tests.create_user('a@test.local') as a \gset
select tests.create_user('r@test.local') as r \gset
select tests.create_user('s@test.local') as s \gset
select tests.create_user('l@test.local') as l \gset

-- The app's secret and its verifier (the app computes the same hash).
select 'K7M2Q9XP4HTRW8ZN' as secret \gset
select public.recovery_verifier(:'secret') as verifier \gset
select is(
  :'verifier',
  encode(extensions.digest('days-together/recovery-verifier/v1|K7M2Q9XP4HTRW8ZN', 'sha256'), 'hex'),
  'the verifier is SHA-256 of the tagged secret'
);
select ok(
  not has_function_privilege('authenticated', 'public.recovery_verifier(text)', 'execute')
  and not has_function_privilege('anon', 'public.recovery_verifier(text)', 'execute'),
  'clients cannot call recovery_verifier()'
);

-- ---------------------------------------------------------------------------
-- Creating with a verifier: the server makes only the lookup half.
-- ---------------------------------------------------------------------------
select tests.authenticate_as(:'a');
select throws_ok(
  $$select public.create_relationship_workspace(null, 'not-a-verifier')$$,
  'Invalid recovery verifier',
  'a malformed verifier is refused'
);
select public.create_relationship_workspace(null, :'verifier') as ws \gset
select tests.as_postgres();
select (:'ws'::json->>'couple_id') as ab \gset
select (:'ws'::json->>'recovery_lookup_key') as lookup \gset

select ok(:'ws'::json->>'recovery_code' is null, 'no recovery code comes back: the app holds the secret');
select ok(:'lookup' ~ '^[A-Z0-9]{6}$', 'the lookup half does');
select is(
  (select recovery_code_scheme from public.couples where id = :'ab'), 2::smallint,
  'the code is marked as verifier-hashed'
);
select ok(
  (select recovery_code_hash = crypt(:'verifier', recovery_code_hash) from public.couples where id = :'ab')
  and (select recovery_code_hash <> crypt(:'secret', recovery_code_hash) from public.couples where id = :'ab'),
  'the stored hash is of the verifier, not of the secret'
);

-- Free A's slot, as if A had lost the account: recovery fills an empty slot.
update public.couples set partner_a_id = null where id = :'ab';
update public.users set couple_id = null where id = :'a';

-- ---------------------------------------------------------------------------
-- Recovering a verifier-made code.
-- ---------------------------------------------------------------------------
select tests.authenticate_as(:'r');
select is(
  public.recover_relationship_with_code(:'lookup', null, repeat('0', 64))->>'error_code',
  'INVALID_CODE',
  'a wrong verifier is refused'
);
select tests.as_postgres();
select is((select failed_recovery_attempts from public.couples where id = :'ab'), 1, 'and counted as a failed guess');

select tests.authenticate_as(:'r');
select is(
  public.recover_relationship_with_code(:'lookup' || '-AAAA-BBBB-CCCC-DDDD')->>'error_code',
  'INVALID_CODE',
  'a full code with the wrong secret is refused too'
);

select is(
  public.recover_relationship_with_code(:'lookup', null, :'verifier')->>'success',
  'true',
  'the lookup half and the right verifier recover'
);
select tests.as_postgres();
select is((select couple_id from public.users where id = :'r'), :'ab'::uuid, 'and the account joins the couple');

-- An older app sends the full code; the server checks its verifier.
update public.couples set partner_a_id = null where id = :'ab';
update public.users set couple_id = null where id = :'r';
select tests.authenticate_as(:'s');
select is(
  public.recover_relationship_with_code(lower(:'lookup') || '-k7m2-q9xp-4htr-w8zn')->>'success',
  'true',
  'an older app''s full code still recovers a verifier-made code'
);

-- ---------------------------------------------------------------------------
-- Server-generated codes (every code issued before this change).
-- ---------------------------------------------------------------------------
select tests.create_user('o@test.local') as o \gset
select tests.create_workspace(:'o') as legacy \gset
select (:'legacy'::json->>'couple_id') as oc \gset
select (:'legacy'::json->>'recovery_code') as lcode \gset
select split_part(:'lcode', '-', 1) as llookup \gset
select is((select recovery_code_scheme from public.couples where id = :'oc'), 1::smallint, 'without a verifier the server makes the code, as before');
update public.couples set partner_a_id = null where id = :'oc';
update public.users set couple_id = null where id = :'o';

select tests.authenticate_as(:'l');
select is(
  public.recover_relationship_with_code(:'llookup', null, :'verifier')->>'error_code',
  'FULL_CODE_REQUIRED',
  'a verifier for an old code asks for the full code'
);
select tests.as_postgres();
select is(
  (select coalesce(failed_recovery_attempts, 0) from public.couples where id = :'oc')
  + coalesce((select failed_attempts from public.user_recovery_attempts where user_id = :'l'), 0),
  0,
  'which is not counted as a failed guess'
);
select tests.authenticate_as(:'l');
select is(
  public.recover_relationship_with_code(:'lcode')->>'success',
  'true',
  'and the full old code recovers'
);

-- ---------------------------------------------------------------------------
-- Regenerating with a verifier.
-- ---------------------------------------------------------------------------
select public.regenerate_recovery_code(public_verifier.v) as fresh
  from (select encode(extensions.digest('days-together/recovery-verifier/v1|AAAABBBBCCCCDDDD', 'sha256'), 'hex') as v) public_verifier \gset
select tests.as_postgres();
select ok(
  :'fresh'::json->>'recovery_code' is null
  and (select recovery_code_scheme = 2
             and recovery_lookup_key = :'fresh'::json->>'recovery_lookup_key'
        from public.couples where id = :'oc'),
  'regenerating with a verifier makes a verifier-hashed code and returns only its lookup half'
);

select * from finish();
rollback;
