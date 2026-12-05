-- A rate limit for the send-push-notification edge function (audit F-10).
--
-- consume_write_quota() counts against auth.uid(), but the function talks to
-- the database with the service role, where auth.uid() is null -- and
-- consume_write_quota() lets a null caller through. This variant takes the
-- user explicitly (the function has already verified the caller's token),
-- and so only the service role may call it: anyone else could spend another
-- user's quota.
--
-- Same counting as consume_write_quota: a fixed window per (user, bucket) in
-- write_rate_limits, one atomic statement, and over the limit it raises
-- RL429 with the seconds until the window resets as the HINT.

create or replace function public.consume_write_quota_for(
  p_user_id uuid,
  p_bucket text,
  p_limit integer,
  p_window interval
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_started timestamptz;
begin
  if p_user_id is null then
    raise exception 'consume_write_quota_for: no user';
  end if;

  insert into public.write_rate_limits as r (user_id, bucket, window_start, writes)
  values (p_user_id, p_bucket, now(), 1)
  on conflict (user_id, bucket) do update
  set window_start = case when r.window_start + p_window <= now()
                          then now() else r.window_start end,
      writes = case when r.window_start + p_window <= now()
                    then 1 else r.writes + 1 end
  where r.window_start + p_window <= now() or r.writes < p_limit
  returning r.window_start into v_started;

  if v_started is null then
    select window_start into v_started
    from public.write_rate_limits
    where user_id = p_user_id and bucket = p_bucket;

    raise exception 'Too many writes'
      using errcode = 'RL429',
            hint = greatest(
              1,
              ceil(extract(epoch from (v_started + p_window - now())))::integer
            )::text;
  end if;
end;
$$;

revoke all on function public.consume_write_quota_for(uuid, text, integer, interval)
  from public, anon, authenticated;
grant execute on function public.consume_write_quota_for(uuid, text, integer, interval)
  to service_role;
