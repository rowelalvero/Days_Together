-- Pushes only reach someone who is still signed in (audit F-11).
--
-- A device's token row is deleted on logout, while the session can still
-- authorise it. A sign-out that happens elsewhere -- sessions revoked,
-- "sign out everywhere", an admin sign-out -- leaves the row behind, and the
-- phone kept receiving the partner's notifications. (The app now also
-- invalidates its token at Firebase when it notices; this covers a phone
-- that never opens again.)
--
-- send-push-notification calls this for the recipient before sending: with
-- no live session left, their tokens are deleted and nothing is sent.

create or replace function public.prune_push_tokens_if_signed_out(p_user_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (
    select 1 from auth.sessions
     where user_id = p_user_id
       and (not_after is null or not_after > now())
  ) then
    return true;
  end if;
  delete from public.user_fcm_tokens where user_id = p_user_id;
  return false;
end;
$$;

revoke all on function public.prune_push_tokens_if_signed_out(uuid)
  from public, anon, authenticated;
grant execute on function public.prune_push_tokens_if_signed_out(uuid)
  to service_role;
