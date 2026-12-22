-- Mostafa's Math Hub — Student Portal Schema (Homework, Exams, Submissions & Grading)
-- Run ONCE in Supabase SQL Editor after schema.sql.

-- 1. Link students to Supabase Auth users
alter table public.students
  add column if not exists user_id uuid unique references auth.users (id) on delete set null;

create index if not exists idx_students_user_id on public.students (user_id);

-- Helper: get student_id(s) owned by current logged-in student
create or replace function public.my_student_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select id
  from public.students
  where user_id = (select auth.uid())
  limit 1;
$$;

revoke execute on function public.my_student_id() from public, anon;
grant execute on function public.my_student_id() to authenticated;

-- Allow a logged-in student to read their OWN student profile
create policy "students_read_own_profile"
  on public.students
  for select
  to authenticated
  using (user_id = (select auth.uid()));

-- 2. Assignments (Homework & Exams)
create table if not exists public.assignments (
  id uuid primary key default gen_random_uuid(),
  type text not null check (type in ('homework', 'exam')),
  title text not null check (char_length(trim(title)) between 1 and 160),
  description text not null default '' check (char_length(description) <= 2000),
  student_id uuid references public.students (id) on delete cascade,
  grade text not null default '' check (char_length(grade) <= 60),
  due_date date,
  max_score numeric(5, 2) not null default 100 check (max_score > 0 and max_score <= 1000),
  file_path text,
  file_name text,
  created_at timestamptz not null default now()
);

create index if not exists idx_assignments_student on public.assignments (student_id, created_at desc);
create index if not exists idx_assignments_grade on public.assignments (grade, created_at desc);

alter table public.assignments enable row level security;

create policy "admins_all_assignments"
  on public.assignments
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Students see assignments targeted directly to them OR to their exact grade (student_id is null)
create policy "students_read_assigned"
  on public.assignments
  for select
  to authenticated
  using (
    student_id = public.my_student_id()
    or (
      student_id is null
      and exists (
        select 1 from public.students s
        where s.id = public.my_student_id()
          and lower(trim(s.grade)) = lower(trim(assignments.grade))
      )
    )
  );

-- 3. Submissions (Student uploads + Teacher grading)
create table if not exists public.submissions (
  id uuid primary key default gen_random_uuid(),
  assignment_id uuid not null references public.assignments (id) on delete cascade,
  student_id uuid not null references public.students (id) on delete cascade,
  file_path text not null,
  file_name text not null,
  notes text not null default '' check (char_length(notes) <= 1000),
  status text not null default 'submitted' check (status in ('submitted', 'graded')),
  score numeric(5, 2) check (score is null or (score >= 0 and score <= 1000)),
  feedback text not null default '' check (char_length(feedback) <= 2000),
  submitted_at timestamptz not null default now(),
  graded_at timestamptz,
  unique (assignment_id, student_id)
);

create index if not exists idx_submissions_assignment on public.submissions (assignment_id, submitted_at desc);
create index if not exists idx_submissions_student on public.submissions (student_id, submitted_at desc);

alter table public.submissions enable row level security;

create policy "admins_all_submissions"
  on public.submissions
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create policy "students_read_own_submissions"
  on public.submissions
  for select
  to authenticated
  using (student_id = public.my_student_id());

create policy "students_insert_own_submissions"
  on public.submissions
  for insert
  to authenticated
  with check (
    student_id = public.my_student_id()
    and status = 'submitted'
    and score is null
  );

create policy "students_update_own_ungraded_submissions"
  on public.submissions
  for update
  to authenticated
  using (student_id = public.my_student_id() and status = 'submitted')
  with check (student_id = public.my_student_id() and status = 'submitted' and score is null);

-- 4. Private Storage Bucket for assignments & submissions
insert into storage.buckets (id, name, public)
values ('portal-files', 'portal-files', false)
on conflict (id) do nothing;

-- Admins have full access inside portal-files
create policy "admins_all_portal_files"
  on storage.objects
  for all
  to authenticated
  using (bucket_id = 'portal-files' and public.is_admin())
  with check (bucket_id = 'portal-files' and public.is_admin());

-- Authenticated students can download assignment files under assignments/*
create policy "students_read_assignment_files"
  on storage.objects
  for select
  to authenticated
  using (bucket_id = 'portal-files' and (storage.foldername(name))[1] = 'assignments');

-- Students can upload & read ONLY their own submission folder: submissions/<student_id>/*
create policy "students_upload_own_submission_files"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'portal-files'
    and (storage.foldername(name))[1] = 'submissions'
    and (storage.foldername(name))[2] = public.my_student_id()::text
  );

create policy "students_read_own_submission_files"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'portal-files'
    and (storage.foldername(name))[1] = 'submissions'
    and (storage.foldername(name))[2] = public.my_student_id()::text
  );
