-- F-03: queued photos are removed on a schedule. pg_cron calls
-- invoke_storage_cleanup() hourly; it calls the storage-cleanup edge
-- function with a Vault token that only the database and that function's
-- check can see. (The HTTP call itself is exercised end to end against a
-- served function, not here.)
begin;
\ir _helpers.psql

select plan(14);

-- The schedule
select is(
  (select schedule || ' ' || command from cron.job where jobname = 'storage-cleanup'),
  '17 * * * * select public.invoke_storage_cleanup()',
  'storage-cleanup runs hourly through invoke_storage_cleanup()'
);

-- The token: random, in Vault, checked without revealing it
select ok(
  (select length(decrypted_secret) = 64 from vault.decrypted_secrets where name = 'storage_cleanup_token'),
  'a 32-byte cron token is in Vault'
);
select ok(
  public.storage_cleanup_token_valid(
    (select decrypted_secret from vault.decrypted_secrets where name = 'storage_cleanup_token')),
  'the real token is accepted'
);
select ok(
  not public.storage_cleanup_token_valid(repeat('0', 64)),
  'a guess is refused'
);
select ok(
  not public.storage_cleanup_token_valid(''),
  'an empty token is refused'
);
select ok(
  public.storage_cleanup_token_valid(null) is not true,
  'a missing token is refused'
);

-- Who may call what
select ok(
  not has_function_privilege('anon', 'public.storage_cleanup_token_valid(text)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.storage_cleanup_token_valid(text)', 'EXECUTE'),
  'clients cannot probe the token'
);
select ok(
  has_function_privilege('service_role', 'public.storage_cleanup_token_valid(text)', 'EXECUTE'),
  'the edge function (service role) can check it'
);
select ok(
  not has_function_privilege('anon', 'public.invoke_storage_cleanup()', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.invoke_storage_cleanup()', 'EXECUTE')
  and not has_function_privilege('service_role', 'public.invoke_storage_cleanup()', 'EXECUTE'),
  'only the cron job (as postgres) triggers a run'
);

select tests.create_user('a@test.local') as a \gset
select tests.authenticate_as(:'a');
select throws_ok(
  $$select public.invoke_storage_cleanup()$$,
  '42501',
  null,
  'a signed-in user cannot trigger a run'
);
select throws_ok(
  $$select public.storage_cleanup_token_valid('x')$$,
  '42501',
  null,
  'a signed-in user cannot check a token'
);
select tests.as_postgres();

-- Runs
delete from vault.secrets where name = 'storage_cleanup_url';
delete from public.storage_cleanup_queue;
select is(public.invoke_storage_cleanup(), null, 'an empty queue makes no call');

insert into public.storage_cleanup_queue (bucket_name, storage_path)
values ('avatars', 'couples/00000000-0000-0000-0000-000000000000/');
select is(public.invoke_storage_cleanup(), null, 'without a configured URL no call is made');

select vault.create_secret('http://127.0.0.1:9/storage-cleanup', 'storage_cleanup_url');
select isnt(public.invoke_storage_cleanup(), null, 'with a URL and a queued prefix, a call is queued');

select * from finish();
rollback;
