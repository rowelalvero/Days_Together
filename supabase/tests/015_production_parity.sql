-- S18: The database logic captured from production in
-- 20261205120000_capture_production_only_schema.sql. Until then it existed
-- only in production, so nothing here was tested.
--
--   * Time capsules stay sealed: the partner can't read the message, open it
--     early or move its date; opening it on time reveals the message.
--   * Write rate limits: chat 30/min, memory notes 20/min, per user, RL429;
--     a resend of an existing message doesn't count.
--   * timeline_items.version and update_timeline_item's conflict check.
--   * CHECK constraints: at most 3 photos per memory, non-blank titles.
--   * Photo cleanup: a photo removed from a memory is queued.
--   * The new RPCs run as the caller (RLS applies) and only for signed-in
--     users; the quota helper and the backing tables aren't reachable.
begin;
\ir _helpers.psql

select plan(37);

select tests.create_user('a@test.local') as a \gset
select tests.create_user('b@test.local') as b \gset
select tests.create_user('c@test.local') as c \gset
select tests.create_user('d@test.local') as d \gset
select tests.pair(:'a', :'b') as ab \gset
select tests.pair(:'c', :'d') as cd \gset

-- ---------------------------------------------------------------------------
-- Time capsules
-- ---------------------------------------------------------------------------

select tests.authenticate_as(:'a');
select lives_ok(
  format($$insert into public.time_capsules (id, couple_id, message, open_date)
           values ('00000000-0000-0000-0000-00000000ca01', %L, 'see you in a year', now() + interval '30 days')$$, :'ab'),
  'A can seal a time capsule');
select throws_ok(
  format($$insert into public.time_capsules (couple_id, message, open_date)
           values (%L, '   ', now() + interval '30 days')$$, :'ab'),
  '23514', null, 'a capsule needs a message');
select throws_ok(
  format($$insert into public.time_capsules (couple_id, message, open_date)
           values (%L, 'too late', now() - interval '2 days')$$, :'ab'),
  '23514', null, 'a capsule must open in the future');

select tests.authenticate_as(:'b');
select is(
  (select count(*)::int from public.time_capsules where couple_id = :'ab'), 1,
  'the partner sees the capsule exists');
select is(
  (select message from public.time_capsules where id = '00000000-0000-0000-0000-00000000ca01'), '',
  'the partner cannot read a sealed message through the API');
select throws_ok(
  'select * from public.time_capsule_messages',
  '42501', null, 'sealed messages are not readable by signed-in users');
select throws_ok(
  $$update public.time_capsules set is_opened = true where id = '00000000-0000-0000-0000-00000000ca01'$$,
  '23514', null, 'a capsule cannot be opened before its date');
update public.time_capsules set open_date = now() - interval '1 day'
 where id = '00000000-0000-0000-0000-00000000ca01';
select ok(
  (select open_date > now() from public.time_capsules where id = '00000000-0000-0000-0000-00000000ca01'),
  'a capsule''s open date cannot be moved');

select tests.as_postgres();
select is(
  (select message from public.time_capsule_messages where capsule_id = '00000000-0000-0000-0000-00000000ca01'),
  'see you in a year', 'the sealed message is kept server-side');

-- A capsule that is due (open_date within the 14-hour timezone allowance).
select tests.authenticate_as(:'a');
insert into public.time_capsules (id, couple_id, message, open_date)
values ('00000000-0000-0000-0000-00000000ca02', :'ab', 'happy anniversary', now());
select tests.authenticate_as(:'b');
select lives_ok(
  $$update public.time_capsules set is_opened = true where id = '00000000-0000-0000-0000-00000000ca02'$$,
  'a due capsule can be opened');
select is(
  (select message from public.time_capsules where id = '00000000-0000-0000-0000-00000000ca02'),
  'happy anniversary', 'opening it reveals the message');
update public.time_capsules set message = 'rewritten' where id = '00000000-0000-0000-0000-00000000ca02';
select is(
  (select message from public.time_capsules where id = '00000000-0000-0000-0000-00000000ca02'),
  'happy anniversary', 'an opened capsule''s message cannot be rewritten');
select tests.as_postgres();
select is(
  (select count(*)::int from public.time_capsule_messages where capsule_id = '00000000-0000-0000-0000-00000000ca02'), 0,
  'the sealed copy is removed once opened');

-- ---------------------------------------------------------------------------
-- Write rate limits
-- ---------------------------------------------------------------------------

select tests.authenticate_as(:'a');
select lives_ok(
  format($q$do $d$ begin
             for i in 1..30 loop
               insert into public.love_notes (couple_id, type, content, sender_id)
               values (%L, 'chat', 'msg ' || i, %L);
             end loop;
           end $d$$q$, :'ab', :'a'),
  'A can send 30 chat messages in a minute');
select throws_ok(
  format($$insert into public.love_notes (couple_id, type, content, sender_id)
           values (%L, 'chat', 'one too many', %L)$$, :'ab', :'a'),
  'RL429', null, 'the 31st chat message in a minute is refused');
select lives_ok(
  format($$insert into public.love_notes (id, couple_id, type, content, sender_id)
           select id, couple_id, type, content, sender_id from public.love_notes
            where couple_id = %L and content = 'msg 1'
           on conflict (id) do update set content = excluded.content$$, :'ab'),
  'resending an existing message does not count against the limit');
select throws_ok(
  'select * from public.write_rate_limits',
  '42501', null, 'rate limit counters are not readable by signed-in users');

select tests.authenticate_as(:'b');
select lives_ok(
  format($$insert into public.love_notes (couple_id, type, content, sender_id)
           values (%L, 'chat', 'B is not limited by A', %L)$$, :'ab', :'b'),
  'the limit is per user: the partner can still send');

-- ---------------------------------------------------------------------------
-- Memories: notes limit, version, constraints, photo cleanup
-- ---------------------------------------------------------------------------

select tests.authenticate_as(:'a');
insert into public.timeline_items (id, couple_id, title, date, photo_urls)
values ('00000000-0000-0000-0000-0000000071a1', :'ab', 'Beach day', now(),
        array[format('couples/%s/timeline/one.jpg', :'ab'), format('couples/%s/timeline/two.jpg', :'ab')]);

select lives_ok(
  $q$do $d$ begin
      for i in 1..20 loop
        perform public.add_timeline_comment('00000000-0000-0000-0000-0000000071a1',
          jsonb_build_object('id', 'n' || i, 'content', 'note ' || i));
      end loop;
    end $d$$q$,
  'A can add 20 memory notes in a minute');
select throws_ok(
  $$select public.add_timeline_comment('00000000-0000-0000-0000-0000000071a1', '{"id":"n21","content":"one more"}')$$,
  'RL429', null, 'the 21st memory note in a minute is refused');
select ok(
  public.delete_timeline_comment('00000000-0000-0000-0000-0000000071a1', 'n1'),
  'deleting a note is not rate limited');
select ok(
  public.toggle_timeline_comment_pin('00000000-0000-0000-0000-0000000071a1', 'n2'),
  'pinning a note is not rate limited');
select is(
  (select jsonb_array_length(comments) from public.timeline_items where id = '00000000-0000-0000-0000-0000000071a1'), 19,
  'the notes are 20 added, one deleted');

select is(
  (select version from public.timeline_items where id = '00000000-0000-0000-0000-0000000071a1'), 1::bigint,
  'note changes do not bump the memory''s version');
update public.timeline_items set title = 'Beach day!' where id = '00000000-0000-0000-0000-0000000071a1';
select is(
  (select version from public.timeline_items where id = '00000000-0000-0000-0000-0000000071a1'), 2::bigint,
  'editing the content bumps the version');
select is(
  public.update_timeline_item('00000000-0000-0000-0000-0000000071a1', 1, 'stale', null, null, now(), null, null, null,
    array[format('couples/%s/timeline/one.jpg', :'ab')], false) ->> 'error_code',
  'conflict', 'an edit from a stale version is refused');
select is(
  public.update_timeline_item('00000000-0000-0000-0000-0000000071a1', 2, 'Beach day', null, null, now(), null, null, null,
    array[format('couples/%s/timeline/one.jpg', :'ab')], false) -> 'removed_refs',
  jsonb_build_array(format('couples/%s/timeline/two.jpg', :'ab')),
  'an edit from the current version applies and reports removed photos');

select tests.as_postgres();
select is(
  (select count(*)::int from public.storage_cleanup_queue
    where bucket_name = 'timeline' and storage_path = format('couples/%s/timeline/two.jpg', :'ab')), 1,
  'a photo removed from a memory is queued for cleanup');

select tests.authenticate_as(:'a');
select lives_ok(
  format($$insert into public.timeline_items (couple_id, title, date, photo_urls)
           values (%L, 'Three photos', now(), array['a.jpg', 'b.jpg', 'c.jpg'])$$, :'ab'),
  'a memory can hold 3 photos (TimelineItemData.maxPhotos)');
select throws_ok(
  format($$insert into public.timeline_items (couple_id, title, date, photo_urls)
           values (%L, 'Four photos', now(), array['a.jpg', 'b.jpg', 'c.jpg', 'd.jpg'])$$, :'ab'),
  '23514', null, 'a memory cannot hold 4 photos');
select throws_ok(
  format($$insert into public.timeline_items (couple_id, title, date) values (%L, '  ', now())$$, :'ab'),
  '23514', null, 'a memory needs a title');

-- ---------------------------------------------------------------------------
-- The RPCs run as the caller: RLS applies
-- ---------------------------------------------------------------------------

select tests.authenticate_as(:'c');
select ok(
  not public.add_timeline_comment('00000000-0000-0000-0000-0000000071a1', '{"id":"x","content":"intruder"}'),
  'another couple cannot add a note to the memory');
select is(
  public.update_timeline_item('00000000-0000-0000-0000-0000000071a1', 3, 'hijacked', null, null, now(), null, null, null,
    null, false) ->> 'error_code',
  'not_found', 'another couple cannot edit the memory');
select is(
  (public.answer_daily_question('2026-12-05', 'Q?', 'C''s answer') ? :'c'), true,
  'answer_daily_question writes into the caller''s own couple');
select tests.as_postgres();
select is(
  (select count(*)::int from public.daily_questions where couple_id = :'ab'), 0,
  'and not into anyone else''s');

-- ---------------------------------------------------------------------------
-- Privileges
-- ---------------------------------------------------------------------------

select ok(
  not has_function_privilege('anon', 'public.add_timeline_comment(uuid, jsonb)', 'EXECUTE'),
  'anon cannot call the memory note RPCs');
select ok(
  not has_function_privilege('authenticated', 'public.consume_write_quota(text, integer, interval)', 'EXECUTE'),
  'signed-in users cannot spend or reset quotas directly');

select * from finish();
rollback;
