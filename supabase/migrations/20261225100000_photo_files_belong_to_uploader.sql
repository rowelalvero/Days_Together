-- Only the person who uploaded a stored photo can replace or delete the file
-- (web audit 2026-12-25, S-01; invariant S24).
--
-- S19 lets a partner only *ask* to delete the other's memory, but the storage
-- policies checked nothing beyond the couple's folder. A direct Storage API
-- call could therefore destroy or overwrite the photos of a memory, note-it
-- or avatar the partner uploaded, with no request and no approval.
--
-- Reading and uploading are unchanged. Storage records the uploader in
-- owner_id. A file with no recorded uploader stays open to both partners, like
-- a row with no recorded author (S19).
--
-- The app keeps working without an update: it only replaces or removes its own
-- user's files. When a partner deletes a memory with no recorded author, or
-- approves a request, enqueue_timeline_photo_cleanup already queues the files
-- and storage-cleanup removes them as service_role, which bypasses RLS.
--
-- Tested by supabase/tests/024_photo_file_ownership.sql.

alter policy "Allow authenticated updates to love-notes, timeline, vault" on storage.objects
  using (
    bucket_id in ('love-notes', 'timeline')
    and (storage.foldername(name))[2] = (select couple_id::text from public.users where id = auth.uid())
    and (owner_id is null or owner_id = auth.uid()::text)
  );

alter policy "Allow authenticated deletes from love-notes, timeline, vault" on storage.objects
  using (
    bucket_id in ('love-notes', 'timeline')
    and (storage.foldername(name))[2] = (select couple_id::text from public.users where id = auth.uid())
    and (owner_id is null or owner_id = auth.uid()::text)
  );

alter policy "Allow authenticated updates to avatars" on storage.objects
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[2] = (select couple_id::text from public.users where id = auth.uid())
    and (owner_id is null or owner_id = auth.uid()::text)
  );

alter policy "Allow authenticated deletes from avatars" on storage.objects
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[2] = (select couple_id::text from public.users where id = auth.uid())
    and (owner_id is null or owner_id = auth.uid()::text)
  );
