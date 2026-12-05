-- Chat and note-it times come from the server's clock (audit F-13).
--
-- love_notes.created_at was whatever the sending phone said. It orders the
-- chat and is its paging cursor, so a phone with a wrong clock (seen in
-- testing: an emulator hours ahead) put its messages out of order for both
-- partners, and could hide them from paging.
--
-- Now an insert always gets now(), whatever the client sends -- older app
-- builds still send their own time -- and an update can't change it. The
-- chat's outbox retries with an upsert of the same id, which arrives here
-- as an update, so a retried message keeps the time it first reached the
-- server.

create or replace function public.stamp_love_note_time()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.created_at := now();
  else
    new.created_at := old.created_at;
  end if;
  return new;
end;
$$;

revoke all on function public.stamp_love_note_time() from public, anon, authenticated;

drop trigger if exists stamp_love_note_time on public.love_notes;
create trigger stamp_love_note_time
  before insert or update on public.love_notes
  for each row execute function public.stamp_love_note_time();
