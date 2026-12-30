-- Mostafa's Math Hub — Combined Updates (Portal + Auto Signup + Calendar)
-- Run ONCE in Supabase SQL Editor (after initial schema.sql).


-- ==================== portal_schema.sql ====================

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
drop policy if exists "students_read_own_profile" on public.students;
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

drop policy if exists "admins_all_assignments" on public.assignments;
create policy "admins_all_assignments"
  on public.assignments
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Students see assignments targeted directly to them OR to their exact grade (student_id is null)
drop policy if exists "students_read_assigned" on public.assignments;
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

drop policy if exists "admins_all_submissions" on public.submissions;
create policy "admins_all_submissions"
  on public.submissions
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "students_read_own_submissions" on public.submissions;
create policy "students_read_own_submissions"
  on public.submissions
  for select
  to authenticated
  using (student_id = public.my_student_id());

drop policy if exists "students_insert_own_submissions" on public.submissions;
create policy "students_insert_own_submissions"
  on public.submissions
  for insert
  to authenticated
  with check (
    student_id = public.my_student_id()
    and status = 'submitted'
    and score is null
  );

drop policy if exists "students_update_own_ungraded_submissions" on public.submissions;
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
drop policy if exists "admins_all_portal_files" on storage.objects;
create policy "admins_all_portal_files"
  on storage.objects
  for all
  to authenticated
  using (bucket_id = 'portal-files' and public.is_admin())
  with check (bucket_id = 'portal-files' and public.is_admin());

-- Authenticated students can download assignment files under assignments/*
drop policy if exists "students_read_assignment_files" on storage.objects;
create policy "students_read_assignment_files"
  on storage.objects
  for select
  to authenticated
  using (bucket_id = 'portal-files' and (storage.foldername(name))[1] = 'assignments');

-- Students can upload & read ONLY their own submission folder: submissions/<student_id>/*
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

-- ==================== auto_student_signup.sql ====================

-- Mostafa's Math Hub — Automatic Student Profile Creation on Sign Up
-- Run ONCE in Supabase SQL Editor after portal_schema.sql.

create or replace function public.handle_new_student_signup()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text;
  v_grade text;
  v_mode text;
  v_phone text;
begin
  -- Skip if this user is explicitly marked as admin or already has a student row
  if exists (select 1 from public.admin_profiles where user_id = new.id) then
    return new;
  end if;
  if exists (select 1 from public.students where user_id = new.id) then
    return new;
  end if;

  v_name := coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''), split_part(new.email, '@', 1));
  v_grade := coalesce(nullif(trim(new.raw_user_meta_data ->> 'grade'), ''), 'IGCSE');
  v_mode := case
    when (new.raw_user_meta_data ->> 'mode') in ('online', 'home') then (new.raw_user_meta_data ->> 'mode')
    else 'online'
  end;
  v_phone := coalesce(trim(new.raw_user_meta_data ->> 'parent_phone'), '');

  insert into public.students (user_id, full_name, grade, curriculum, parent_phone, mode, active)
  values (new.id, left(v_name, 120), left(v_grade, 60), 'IGCSE', left(v_phone, 30), v_mode, true);

  return new;
end;
$$;

drop trigger if exists trg_on_auth_user_created on auth.users;
create trigger trg_on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_student_signup();

-- ==================== calendar_schema.sql ====================

-- Mostafa's Math Hub — Calendar, Availability & Conflict-Free Bookings
-- Run ONCE in Supabase SQL Editor after portal_schema.sql.

-- Required for exclusion constraint preventing overlapping bookings
create extension if not exists btree_gist;

-- 1. Weekly availability rules (Africa/Cairo local time)
-- day_of_week: 0 = Sunday, 1 = Monday, ..., 6 = Saturday
create table if not exists public.availability (
  id uuid primary key default gen_random_uuid(),
  day_of_week smallint not null check (day_of_week between 0 and 6),
  start_hour time not null,
  end_hour time not null check (end_hour > start_hour),
  is_active boolean not null default true,
  unique (day_of_week, start_hour, end_hour)
);

alter table public.availability enable row level security;

drop policy if exists "public_read_availability" on public.availability;
create policy "public_read_availability"
  on public.availability
  for select
  to anon, authenticated
  using (is_active = true);

drop policy if exists "admins_all_availability" on public.availability;
create policy "admins_all_availability"
  on public.availability
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Seed Mostafa's schedule (Sun-Thu 16:30-23:00, Fri 14:00-23:00, Sat 09:00-23:00)
insert into public.availability (day_of_week, start_hour, end_hour) values
  (0, '16:30', '23:00'), -- Sunday
  (1, '16:30', '23:00'), -- Monday
  (2, '16:30', '23:00'), -- Tuesday
  (3, '16:30', '23:00'), -- Wednesday
  (4, '16:30', '23:00'), -- Thursday
  (5, '14:00', '23:00'), -- Friday (after prayer)
  (6, '09:00', '23:00')  -- Saturday (all day)
on conflict (day_of_week, start_hour, end_hour) do nothing;

-- 2. Bookings table
create table if not exists public.bookings (
  id uuid primary key default gen_random_uuid(),
  student_id uuid references public.students (id) on delete cascade,
  lead_id uuid references public.leads (id) on delete set null,
  booking_type text not null default 'full' check (booking_type in ('trial', 'full')),
  mode text not null default 'online' check (mode in ('online', 'home')),
  start_time timestamptz not null,
  end_time timestamptz not null check (end_time > start_time),
  buffer_minutes smallint not null default 15 check (buffer_minutes between 0 and 90),
  status text not null default 'pending' check (status in ('pending', 'confirmed', 'completed', 'cancelled')),
  meet_link text not null default '',
  calendar_event_id text not null default '',
  notes text not null default '' check (char_length(notes) <= 1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Prevent overlapping active bookings (pending or confirmed) at DB level!
alter table public.bookings
  drop constraint if exists bookings_no_overlap;

alter table public.bookings
  add constraint bookings_no_overlap
  exclude using gist (
    tstzrange(start_time, end_time) with &&
  )
  where (status in ('pending', 'confirmed'));

create index if not exists idx_bookings_start_time on public.bookings (start_time asc);
create index if not exists idx_bookings_student on public.bookings (student_id, start_time desc);

drop trigger if exists trg_bookings_updated_at on public.bookings;
create trigger trg_bookings_updated_at
  before update on public.bookings
  for each row execute function public.set_updated_at();

alter table public.bookings enable row level security;

drop policy if exists "admins_all_bookings" on public.bookings;
create policy "admins_all_bookings"
  on public.bookings
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "students_read_own_bookings" on public.bookings;
create policy "students_read_own_bookings"
  on public.bookings
  for select
  to authenticated
  using (student_id = public.my_student_id());

-- Students can create a booking for themselves (status MUST start as 'pending')
drop policy if exists "students_insert_own_bookings" on public.bookings;
create policy "students_insert_own_bookings"
  on public.bookings
  for insert
  to authenticated
  with check (
    student_id = public.my_student_id()
    and status = 'pending'
    and meet_link = ''
    and calendar_event_id = ''
  );

-- Students can cancel their own pending/confirmed booking
drop policy if exists "students_cancel_own_bookings" on public.bookings;
create policy "students_cancel_own_bookings"
  on public.bookings
  for update
  to authenticated
  using (student_id = public.my_student_id() and status in ('pending', 'confirmed'))
  with check (student_id = public.my_student_id() and status = 'cancelled');

-- 3. Privacy-safe RPC: return ONLY busy time ranges (no student names/phones leaked!)
create or replace function public.get_busy_slots(p_from timestamptz, p_to timestamptz)
returns table (start_time timestamptz, end_time timestamptz, buffer_minutes smallint)
language sql
stable
security definer
set search_path = ''
as $$
  select b.start_time, b.end_time, b.buffer_minutes
  from public.bookings b
  where b.status in ('pending', 'confirmed')
    and b.end_time > p_from
    and b.start_time < p_to
  order by b.start_time asc;
$$;

revoke execute on function public.get_busy_slots(timestamptz, timestamptz) from public;
grant execute on function public.get_busy_slots(timestamptz, timestamptz) to anon, authenticated;
