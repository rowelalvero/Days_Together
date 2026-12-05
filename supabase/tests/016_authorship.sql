-- S19: Inside a couple, what you wrote is yours (audit F-01).
--
--   * Chat messages, note-its and moods: written only in your own name,
--     changed and deleted only by you.
--   * Memory notes: stamped with their author; only the author edits or
--     deletes one; pinning is shared.
--   * Memories, bucket list items, calendar events, capsules, custom cards:
--     only the author changes their content or deletes them; shared actions
--     stay open; the partner asks through a deletion request instead.
--   * Rows with no recorded author (older rows, or a deleted account's)
--     stay open to both partners.
-- Positive controls (the author can) keep each refusal from passing vacuously.
begin;
\ir _helpers.psql

select plan(51);

create or replace function pg_temp.affected(p_sql text)
returns int
language plpgsql
as $$
declare
  v_count int;
begin
  execute 'with x as (' || p_sql || ' returning 1) select count(*)::int from x' into v_count;
  return v_count;
end;
$$;

select tests.create_user('a@test.local') as a \gset
select tests.create_user('b@test.local') as b \gset
select tests.create_user('c@test.local') as c \gset
select tests.create_user('d@test.local') as d \gset
select tests.pair(:'a', :'b') as ab \gset
select tests.pair(:'c', :'d') as cd \gset

-- ---------------------------------------------------------------------------
-- Chat messages and moods
-- ---------------------------------------------------------------------------

select tests.authenticate_as(:'a');
insert into public.love_notes (id, couple_id, type, content, sender_id)
values ('00000000-0000-0000-0000-0000000000a1', :'ab', 'chat', 'from A', :'a');
insert into public.moods (id, couple_id, user_id, date, mood_score)
values ('mood-a', :'ab', :'a', '2026-12-05', 4);

select throws_ok(
  format($$insert into public.love_notes (couple_id, type, content, sender_id) values (%L, 'chat', 'forged', %L)$$, :'ab', :'b'),
  '42501', null, 'A cannot send a message as B');
select throws_ok(
  format($$insert into public.moods (id, couple_id, user_id, date, mood_score) values ('mood-forged', %L, %L, '2026-12-05', 1)$$, :'ab', :'b'),
  '42501', null, 'A cannot log a mood as B');

select tests.authenticate_as(:'b');
select is(pg_temp.affected($$update public.love_notes set content = 'edited by B' where id = '00000000-0000-0000-0000-0000000000a1'$$), 0,
  'B cannot edit A''s message');
select is(pg_temp.affected($$delete from public.love_notes where id = '00000000-0000-0000-0000-0000000000a1'$$), 0,
  'B cannot delete A''s message');
select is(pg_temp.affected($$update public.moods set mood_score = 1 where id = 'mood-a'$$), 0,
  'B cannot change A''s mood');
select is(pg_temp.affected($$delete from public.moods where id = 'mood-a'$$), 0,
  'B cannot delete A''s mood');
select is((select count(*)::int from public.love_notes where id = '00000000-0000-0000-0000-0000000000a1'), 1,
  'B still sees A''s message');

select tests.authenticate_as(:'a');
select is(pg_temp.affected($$update public.love_notes set content = 'edited by A' where id = '00000000-0000-0000-0000-0000000000a1'$$), 1,
  'A can edit their own message');
select is(pg_temp.affected($$delete from public.love_notes where id = '00000000-0000-0000-0000-0000000000a1'$$), 1,
  'A can delete their own message');
select is(pg_temp.affected($$delete from public.moods where id = 'mood-a'$$), 1,
  'A can delete their own mood');

-- ---------------------------------------------------------------------------
-- Memory notes
-- ---------------------------------------------------------------------------

insert into public.timeline_items (id, couple_id, title, date)
values ('00000000-0000-0000-0000-0000000071a1', :'ab', 'A''s memory', now());
select is((select created_by from public.timeline_items where id = '00000000-0000-0000-0000-0000000071a1'), :'a'::uuid,
  'a memory records its author');

select ok(public.add_timeline_comment('00000000-0000-0000-0000-0000000071a1',
  jsonb_build_object('id', 'note-a', 'content', 'A''s note', 'authorId', :'b')),
  'A adds a note');
select is(
  (select c ->> 'authorId' from public.timeline_items, jsonb_array_elements(comments) c
    where id = '00000000-0000-0000-0000-0000000071a1' and c ->> 'id' = 'note-a'),
  :'a', 'a note is stamped with its real author, whatever it claims');

select tests.as_postgres();
update public.timeline_items
   set comments = comments || '[{"id":"note-legacy","content":"from before authorIds","authorName":"A"}]'::jsonb
 where id = '00000000-0000-0000-0000-0000000071a1';

select tests.authenticate_as(:'b');
select ok(public.add_timeline_comment('00000000-0000-0000-0000-0000000071a1', '{"id":"note-b","content":"B''s note"}'),
  'B adds a note to A''s memory');
select throws_ok(
  $$select public.delete_timeline_comment('00000000-0000-0000-0000-0000000071a1', 'note-a')$$,
  '42501', null, 'B cannot delete A''s note');
select throws_ok(
  $$update public.timeline_items
       set comments = (select jsonb_agg(case when c ->> 'id' = 'note-a' then c || '{"content":"rewritten"}' else c end)
                         from jsonb_array_elements(comments) c)
     where id = '00000000-0000-0000-0000-0000000071a1'$$,
  '42501', null, 'B cannot rewrite A''s note');
select ok(public.toggle_timeline_comment_pin('00000000-0000-0000-0000-0000000071a1', 'note-a'),
  'B can pin A''s note');
-- An app from before authorIds writes the array back without them.
select lives_ok(
  $$update public.timeline_items
       set comments = (select jsonb_agg(c - 'authorId') from jsonb_array_elements(comments) c)
     where id = '00000000-0000-0000-0000-0000000071a1'$$,
  'writing notes back without authorIds is not a change');
select is(
  (select c ->> 'authorId' from public.timeline_items, jsonb_array_elements(comments) c
    where id = '00000000-0000-0000-0000-0000000071a1' and c ->> 'id' = 'note-a'),
  :'a', 'and the stored author is kept');
select ok(public.delete_timeline_comment('00000000-0000-0000-0000-0000000071a1', 'note-legacy'),
  'a note with no recorded author can be deleted by either partner');
select ok(public.delete_timeline_comment('00000000-0000-0000-0000-0000000071a1', 'note-b'),
  'B deletes their own note');
select is(
  (select array_agg(c ->> 'id' order by c ->> 'id') from public.timeline_items, jsonb_array_elements(comments) c
    where id = '00000000-0000-0000-0000-0000000071a1'),
  array['note-a'], 'only A''s note is left');

-- ---------------------------------------------------------------------------
-- Memories, bucket list, calendar: content and deletion
-- ---------------------------------------------------------------------------

select throws_ok(
  format($$insert into public.timeline_items (couple_id, title, date, created_by) values (%L, 'forged', now(), %L)$$, :'ab', :'a'),
  '42501', null, 'B cannot create a memory as A');
select throws_ok(
  $$update public.timeline_items set title = 'B''s title' where id = '00000000-0000-0000-0000-0000000071a1'$$,
  '42501', null, 'B cannot change A''s memory');
select throws_ok(
  format($$update public.timeline_items set created_by = %L where id = '00000000-0000-0000-0000-0000000071a1'$$, :'b'),
  '42501', null, 'B cannot take over A''s memory');
select is(pg_temp.affected($$update public.timeline_items set is_pinned = true, position = 3 where id = '00000000-0000-0000-0000-0000000071a1'$$), 1,
  'B can pin and reorder A''s memory');
select is(pg_temp.affected($$delete from public.timeline_items where id = '00000000-0000-0000-0000-0000000071a1'$$), 0,
  'B cannot delete A''s memory');

select tests.authenticate_as(:'a');
insert into public.bucket_list (id, couple_id, title) values ('00000000-0000-0000-0000-0000000b0c01', :'ab', 'See the aurora');
insert into public.bucket_list (id, couple_id, title) values ('00000000-0000-0000-0000-0000000b0c02', :'ab', 'Learn to dive');
insert into public.calendar_events (id, couple_id, title, date, type)
values ('00000000-0000-0000-0000-0000000ca1e1', :'ab', 'Dinner', now(), 0);

select tests.authenticate_as(:'b');
select is(pg_temp.affected($$update public.bucket_list set is_completed = true where id = '00000000-0000-0000-0000-0000000b0c01'$$), 1,
  'B can tick off A''s bucket list item');
select throws_ok(
  $$update public.bucket_list set title = 'renamed' where id = '00000000-0000-0000-0000-0000000b0c01'$$,
  '42501', null, 'B cannot rename A''s bucket list item');
select throws_ok(
  $$update public.calendar_events set title = 'renamed' where id = '00000000-0000-0000-0000-0000000ca1e1'$$,
  '42501', null, 'B cannot change A''s calendar event');

select tests.authenticate_as(:'a');
select is(pg_temp.affected($$delete from public.bucket_list where id = '00000000-0000-0000-0000-0000000b0c02'$$), 1,
  'A deletes their own bucket list item directly');

select tests.as_postgres();
insert into public.timeline_items (id, couple_id, title, date, created_by)
values ('00000000-0000-0000-0000-0000000071a0', :'ab', 'From before authorship', now(), null);
select tests.authenticate_as(:'b');
select is(pg_temp.affected($$update public.timeline_items set title = 'retitled' where id = '00000000-0000-0000-0000-0000000071a0'$$), 1,
  'a memory with no recorded author stays editable by either partner');
select is(pg_temp.affected($$delete from public.timeline_items where id = '00000000-0000-0000-0000-0000000071a0'$$), 1,
  'and deletable by either partner');

-- ---------------------------------------------------------------------------
-- Deletion requests
-- ---------------------------------------------------------------------------

select is(
  public.request_deletion('timeline_items', '00000000-0000-0000-0000-0000000071a1') ->> 'success', 'true',
  'B asks A to delete A''s memory');
select is(
  public.request_deletion('timeline_items', '00000000-0000-0000-0000-0000000071a1') ->> 'already_pending', 'true',
  'asking twice keeps one pending request');
select is(
  public.resolve_deletion_request(
    (select id from public.deletion_requests where target_id = '00000000-0000-0000-0000-0000000071a1'), true) ->> 'error_code',
  'not_found', 'the requester cannot approve their own request');
select throws_ok(
  format($$insert into public.deletion_requests (couple_id, target_table, target_id, item_label, requested_by, author_id)
           values (%L, 'bucket_list', '00000000-0000-0000-0000-0000000b0c01', 'x', %L, %L)$$, :'ab', :'b', :'a'),
  '42501', null, 'requests are only made through request_deletion');

select tests.authenticate_as(:'c');
select is((select count(*)::int from public.deletion_requests), 0,
  'another couple sees none of the requests');
select is(
  public.request_deletion('timeline_items', '00000000-0000-0000-0000-0000000071a1') ->> 'error_code', 'not_found',
  'another couple cannot ask to delete the memory');

select tests.authenticate_as(:'a');
select is(
  (select item_label from public.deletion_requests where target_id = '00000000-0000-0000-0000-0000000071a1'),
  'A''s memory', 'A sees the request, labelled with the memory''s title');
select is(
  public.request_deletion('timeline_items', '00000000-0000-0000-0000-0000000071a1') ->> 'error_code', 'delete_directly',
  'the author is told to delete their own item directly');
select is(
  public.resolve_deletion_request(
    (select id from public.deletion_requests where target_id = '00000000-0000-0000-0000-0000000071a1'), false) ->> 'deleted',
  'false', 'A declines');
select is((select count(*)::int from public.timeline_items where id = '00000000-0000-0000-0000-0000000071a1'), 1,
  'a declined request deletes nothing');

select tests.authenticate_as(:'b');
select is(public.request_deletion('timeline_items', '00000000-0000-0000-0000-0000000071a1') ->> 'already_pending', 'false',
  'after a decline B can ask again');
select tests.authenticate_as(:'a');
select is(
  public.resolve_deletion_request(
    (select id from public.deletion_requests where target_id = '00000000-0000-0000-0000-0000000071a1' and status = 'pending'), true) ->> 'deleted',
  'true', 'A approves');
select is((select count(*)::int from public.timeline_items where id = '00000000-0000-0000-0000-0000000071a1'), 0,
  'approving deletes the memory');
select is((select count(*)::int from public.deletion_requests where target_id = '00000000-0000-0000-0000-0000000071a1'), 0,
  'and every request about it');

-- A capsule's label never contains its sealed message.
insert into public.time_capsules (id, couple_id, message, open_date)
values ('00000000-0000-0000-0000-00000000ca01', :'ab', 'a sealed secret', now() + interval '30 days');
select tests.authenticate_as(:'b');
select public.request_deletion('time_capsules', '00000000-0000-0000-0000-00000000ca01');
select ok(
  (select item_label like 'Time capsule for %' and item_label not like '%secret%'
     from public.deletion_requests where target_id = '00000000-0000-0000-0000-00000000ca01'),
  'a capsule request is labelled by date, not by its message');
select is(pg_temp.affected($$delete from public.deletion_requests where target_id = '00000000-0000-0000-0000-00000000ca01'$$), 1,
  'the requester can withdraw their request');

-- ---------------------------------------------------------------------------
-- An author who deletes their account leaves their items to the partner
-- ---------------------------------------------------------------------------

select tests.authenticate_as(:'a');
select is(public.delete_current_user() ->> 'success', 'true', 'A deletes their account');
select tests.as_postgres();
select is((select created_by from public.bucket_list where id = '00000000-0000-0000-0000-0000000b0c01'), null::uuid,
  'A''s items no longer have an author');

select * from finish();
rollback;
