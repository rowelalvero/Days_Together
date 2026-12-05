-- F-13: a chat message's or note-it's time is the server's, not the
-- sending phone's, and it never changes afterwards.
begin;
\ir _helpers.psql

select plan(6);

select tests.create_user('a@test.local') as a \gset
select tests.create_user('b@test.local') as b \gset
select tests.pair(:'a', :'b') as ab \gset

select tests.authenticate_as(:'a');

-- A phone whose clock is a day ahead, and one a year behind.
insert into public.love_notes (id, couple_id, type, content, sender_id, created_at)
values ('00000000-0000-0000-0000-0000000013a1', :'ab', 'chat', 'from the future', :'a', now() + interval '1 day'),
       ('00000000-0000-0000-0000-0000000013a2', :'ab', 'chat', 'from the past', :'a', now() - interval '1 year');

select is(
  (select created_at from public.love_notes where id = '00000000-0000-0000-0000-0000000013a1'),
  now(),
  'a time from a clock ahead is replaced with the server''s'
);
select is(
  (select created_at from public.love_notes where id = '00000000-0000-0000-0000-0000000013a2'),
  now(),
  'a time from a clock behind is replaced with the server''s'
);

-- Leaving it out still works (the column default).
insert into public.love_notes (id, couple_id, type, content, sender_id)
values ('00000000-0000-0000-0000-0000000013a3', :'ab', 'text', 'a note-it', :'a');
select is(
  (select created_at from public.love_notes where id = '00000000-0000-0000-0000-0000000013a3'),
  now(),
  'a note-it gets the server''s time too'
);

-- Later writes can't move it: neither an edit nor the outbox's retry, an
-- upsert of the same id.
select tests.as_postgres();
update public.love_notes set created_at = now() - interval '1 hour'
 where id = '00000000-0000-0000-0000-0000000013a1';
select tests.authenticate_as(:'a');
select is(
  (select created_at from public.love_notes where id = '00000000-0000-0000-0000-0000000013a1'),
  now(),
  'an update cannot change it, even with the service role''s rights'
);

insert into public.love_notes (id, couple_id, type, content, sender_id, created_at)
values ('00000000-0000-0000-0000-0000000013a2', :'ab', 'chat', 'from the past', :'a', now() + interval '5 days')
on conflict (id) do update set content = excluded.content, created_at = excluded.created_at;
select is(
  (select created_at from public.love_notes where id = '00000000-0000-0000-0000-0000000013a2'),
  now(),
  'a retried send (an upsert) keeps the first time'
);
select is(
  (select count(*)::int from public.love_notes where id = '00000000-0000-0000-0000-0000000013a2'),
  1,
  'and is still one message'
);

select * from finish();
rollback;
