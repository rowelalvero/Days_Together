-- S24: only the uploader can replace or delete a stored photo (web audit S-01).
-- Positive controls (the uploader can) keep each refusal from passing vacuously.
begin;
\ir _helpers.psql

select plan(14);

select tests.create_user('a@test.local') as a \gset
select tests.create_user('b@test.local') as b \gset
select tests.pair(:'a', :'b') as ab \gset

insert into storage.objects (bucket_id, name, owner, owner_id) values
  ('timeline',   'couples/' || :'ab' || '/timeline/a.jpg',   :'a', :'a'),
  ('love-notes', 'couples/' || :'ab' || '/love_notes/a.jpg', :'a', :'a'),
  ('avatars',    'couples/' || :'ab' || '/avatars/a.jpg',    :'a', :'a'),
  ('timeline',   'couples/' || :'ab' || '/timeline/old.jpg', null, null);

-- The real Storage API deletes with this set; a plain SQL delete is refused.
select set_config('storage.allow_delete_query', 'true', true);

select tests.authenticate_as(:'b');
select is((select count(*)::int from storage.objects where name like 'couples/' || :'ab' || '/%'), 4, 'B still reads every photo');
select is(tests.rows_affected($$ update storage.objects set metadata = '{"x":1}' where bucket_id = 'timeline' and name like '%/a.jpg' $$), 0, 'B cannot overwrite A''s memory photo');
select is(tests.rows_affected($$ update storage.objects set metadata = '{"x":1}' where bucket_id = 'love-notes' and name like '%/a.jpg' $$), 0, 'B cannot overwrite A''s note-it photo');
select is(tests.rows_affected($$ update storage.objects set metadata = '{"x":1}' where bucket_id = 'avatars' and name like '%/a.jpg' $$), 0, 'B cannot overwrite an avatar A uploaded');
select is(tests.rows_affected($$ delete from storage.objects where bucket_id = 'timeline' and name like '%/a.jpg' $$), 0, 'B cannot delete A''s memory photo');
select is(tests.rows_affected($$ delete from storage.objects where bucket_id = 'love-notes' and name like '%/a.jpg' $$), 0, 'B cannot delete A''s note-it photo');
select is(tests.rows_affected($$ delete from storage.objects where bucket_id = 'avatars' and name like '%/a.jpg' $$), 0, 'B cannot delete an avatar A uploaded');
select is(tests.rows_affected($$ delete from storage.objects where bucket_id = 'timeline' and name like '%/old.jpg' $$), 1, 'a file with no recorded uploader stays open to both');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name, owner, owner_id) values ('timeline', 'couples/%s/timeline/b.jpg', %L, %L) $$, :'ab', :'b', :'b'),
  'B can still upload');

select tests.authenticate_as(:'a');
select is(tests.rows_affected($$ update storage.objects set metadata = '{"x":1}' where name like '%/a.jpg' $$), 3, 'A can replace their own files');
select is(tests.rows_affected($$ delete from storage.objects where bucket_id = 'timeline' and name like '%/a.jpg' $$), 1, 'A can delete their own memory photo');
select is(tests.rows_affected($$ delete from storage.objects where bucket_id = 'love-notes' and name like '%/a.jpg' $$), 1, 'A can delete their own note-it photo');
select is(tests.rows_affected($$ delete from storage.objects where bucket_id = 'avatars' and name like '%/a.jpg' $$), 1, 'A can delete their own avatar');
select is(tests.rows_affected($$ delete from storage.objects where name like '%/b.jpg' $$), 0, 'and A cannot delete B''s');

select * from finish();
rollback;
