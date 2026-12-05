-- Run the storage-cleanup edge function every hour (audit F-03).
--
-- Deleting a couple or an account queues its photos in
-- storage_cleanup_queue (S16), but only the storage-cleanup edge function
-- removes them, and nothing called it: in production a deleted person's
-- photos stayed in Storage indefinitely.
--
-- From here pg_cron calls public.invoke_storage_cleanup() hourly, which
-- POSTs to the function through pg_net whenever the queue holds anything.
-- The call carries its own bearer token: a random value this migration puts
-- in Vault, which never leaves the database -- the function checks it with
-- storage_cleanup_token_valid() -- so the service-role key never has to be
-- copied anywhere.
--
-- Per environment, one setting this migration cannot know: the function's
-- URL, as the Vault secret 'storage_cleanup_url' (see
-- docs/security/manual-actions.md). Without it the job does nothing.

create extension if not exists pg_net with schema extensions;
create extension if not exists pg_cron with schema pg_catalog;

do $$
begin
  if not exists (select 1 from vault.secrets where name = 'storage_cleanup_token') then
    perform vault.create_secret(
      encode(extensions.gen_random_bytes(32), 'hex'),
      'storage_cleanup_token',
      'Bearer token pg_cron presents to the storage-cleanup edge function');
  end if;
end
$$;

-- Whether p_token is the cron token. Compared as digests, so the time taken
-- says nothing about how much of a guess was right.
create or replace function public.storage_cleanup_token_valid(p_token text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(length(p_token) >= 32, false)
     and exists (
       select 1 from vault.decrypted_secrets
        where name = 'storage_cleanup_token'
          and extensions.digest(decrypted_secret, 'sha256') = extensions.digest(p_token, 'sha256')
     );
$$;

-- Asks the edge function to drain the queue; returns the pg_net request id,
-- or null when there was nothing to do or no URL is configured. Warns in the
-- Postgres log (alertable) when an entry has waited more than a day.
create or replace function public.invoke_storage_cleanup()
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_oldest timestamptz;
  v_url text;
  v_token text;
begin
  select min(created_at) into v_oldest from public.storage_cleanup_queue;
  if v_oldest is null then
    return null;
  end if;
  if v_oldest < now() - interval '1 day' then
    raise warning 'storage_cleanup_queue: an entry has waited since %, over a day', v_oldest;
  end if;

  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'storage_cleanup_url';
  select decrypted_secret into v_token from vault.decrypted_secrets where name = 'storage_cleanup_token';
  if v_url is null or v_token is null then
    raise warning 'storage_cleanup: no storage_cleanup_url in Vault; queued photos are not being removed';
    return null;
  end if;

  return net.http_post(
    url := v_url,
    headers := jsonb_build_object('Authorization', 'Bearer ' || v_token, 'Content-Type', 'application/json'),
    body := '{}'::jsonb,
    timeout_milliseconds := 60000);
end;
$$;

revoke all on function public.storage_cleanup_token_valid(text) from public, anon, authenticated;
grant execute on function public.storage_cleanup_token_valid(text) to service_role;
revoke all on function public.invoke_storage_cleanup() from public, anon, authenticated, service_role;

-- Hourly, off the hour. cron.schedule replaces a job of the same name.
select cron.schedule('storage-cleanup', '17 * * * *', 'select public.invoke_storage_cleanup()');
