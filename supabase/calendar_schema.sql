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

create policy "public_read_availability"
  on public.availability
  for select
  to anon, authenticated
  using (is_active = true);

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

create policy "admins_all_bookings"
  on public.bookings
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create policy "students_read_own_bookings"
  on public.bookings
  for select
  to authenticated
  using (student_id = public.my_student_id());

-- Students can create a booking for themselves (status MUST start as 'pending')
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
