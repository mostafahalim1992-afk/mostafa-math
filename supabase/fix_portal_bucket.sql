-- Mostafa's Math Hub — Create & Secure `portal-files` Storage Bucket
-- Run ONCE in Supabase SQL Editor to fix "Bucket not found" errors.

insert into storage.buckets (id, name, public)
values ('portal-files', 'portal-files', false)
on conflict (id) do update set public = false;

drop policy if exists "admins_all_portal_files" on storage.objects;
create policy "admins_all_portal_files"
  on storage.objects
  for all
  to authenticated
  using (bucket_id = 'portal-files' and public.is_admin())
  with check (bucket_id = 'portal-files' and public.is_admin());

drop policy if exists "students_read_assignment_files" on storage.objects;
create policy "students_read_assignment_files"
  on storage.objects
  for select
  to authenticated
  using (bucket_id = 'portal-files' and (storage.foldername(name))[1] = 'assignments');

drop policy if exists "students_upload_own_submission_files" on storage.objects;
create policy "students_upload_own_submission_files"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'portal-files'
    and (storage.foldername(name))[1] = 'submissions'
    and (storage.foldername(name))[2] = public.my_student_id()::text
  );

drop policy if exists "students_read_own_submission_files" on storage.objects;
create policy "students_read_own_submission_files"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'portal-files'
    and (storage.foldername(name))[1] = 'submissions'
    and (storage.foldername(name))[2] = public.my_student_id()::text
  );
