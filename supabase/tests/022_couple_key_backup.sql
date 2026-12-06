-- S22 / audit F-05: the couple photo key's backup under the recovery code.
--
-- Guards against: a client reading or writing couple_key_backups directly;
-- an outsider storing or fetching a couple's backup; a backup made for an
-- old recovery code being accepted or served; and a backup outliving its
-- code (regeneration, unlink).
begin;
\ir _helpers.psql

select plan(16);

select tests.create_user('a@test.local') as a \gset
select tests.create_user('b@test.local') as b \gset
select tests.create_user('x@test.local') as x \gset
select tests.create_workspace(:'a') as ws \gset
select (:'ws'::json->>'couple_id') as ab \gset
select split_part(:'ws'::json->>'recovery_code', '-', 1) as lookup \gset
select tests.authenticate_as(:'b');
select public.join_relationship_with_code(:'ws'::json->>'pairing_code');

-- Clients have no direct access: only the two RPCs.
select tests.as_postgres();
select ok(
  not has_table_privilege('authenticated', 'public.couple_key_backups', 'select')
  and not has_table_privilege('authenticated', 'public.couple_key_backups', 'insert')
  and not has_table_privilege('anon', 'public.couple_key_backups', 'select'),
  'clients cannot touch couple_key_backups directly'
);
select ok(
  not has_function_privilege('anon', 'public.get_couple_key_backup()', 'execute')
  and not has_function_privilege('anon', 'public.store_couple_key_backup(text, text)', 'execute'),
  'signed-out callers cannot use the RPCs'
);
select ok(
  not has_function_privilege('authenticated', 'public.drop_stale_couple_key_backup()', 'execute'),
  'the trigger function is not callable'
);

-- A member stores a backup for the current code; the other member reads it.
select tests.authenticate_as(:'a');
select is(public.get_couple_key_backup(), null, 'no backup yet');
select is(public.store_couple_key_backup(:'lookup', 'sealed-v1'), true, 'a member stores a backup for the current code');
select tests.authenticate_as(:'b');
select is(public.get_couple_key_backup(), 'sealed-v1', 'either member can fetch it');

-- Outsiders get nothing and can't overwrite it.
select tests.authenticate_as(:'x');
select is(public.get_couple_key_backup(), null, 'an outsider fetches nothing');
select is(public.store_couple_key_backup(:'lookup', 'evil'), false, 'an outsider cannot store one, even with the lookup half');
select tests.authenticate_as(:'a');
select is(public.get_couple_key_backup(), 'sealed-v1', 'so the backup is unchanged');

-- Only for the current code, and within the size limit.
select is(public.store_couple_key_backup('ZZZZZZ', 'stale'), false, 'a backup for another code is refused');
select throws_ok(
  format('select public.store_couple_key_backup(%L, repeat(''x'', 2049))', :'lookup'),
  'Invalid backup',
  'an oversized backup is refused'
);

-- Regenerating the code drops the backup made under the old one.
select public.regenerate_recovery_code() as fresh \gset
select is(public.get_couple_key_backup(), null, 'a new recovery code drops the old backup');
select is(public.store_couple_key_backup(:'lookup', 'stale'), false, 'and the old code can no longer store one');
select split_part(:'fresh'::json->>'recovery_code', '-', 1) as lookup2 \gset
select is(public.store_couple_key_backup(:'lookup2', 'sealed-v2'), true, 'the new code can');

-- Unlinking clears the recovery code, and the backup with it.
select tests.authenticate_as(:'b');
select public.disconnect_relationship_workspace();
select tests.as_postgres();
select is(
  (select count(*)::int from public.couple_key_backups where couple_id = :'ab'), 0,
  'unlinking deletes the backup'
);
select is(
  (select recovery_lookup_key from public.couples where id = :'ab'), null,
  'because unlinking cleared the recovery code'
);

select * from finish();
rollback;
