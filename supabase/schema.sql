-- Mostafa's Math Hub — Phase 1 Supabase Schema
-- Covers: Booking Leads + Student/Parent Progress Tracking + Admin Auth
-- Security: Strict RLS enabled on every table. Public visitors can ONLY INSERT into leads.

-- Helper function: check whether current authenticated user is an admin
create table if not exists public.admin_profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default 'Mostafa',
  created_at timestamptz not null default now()
);

alter table public.admin_profiles enable row level security;

create policy "admins_read_own_profile"
  on public.admin_profiles
  for select
  to authenticated
  using ((select auth.uid()) = user_id);

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.admin_profiles
    where user_id = (select auth.uid())
  );
$$;

revoke execute on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;

-- Helper trigger: automatically bump updated_at on row modifications
create or replace function public.set_updated_at()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- 1. Booking & Free Trial Leads (public form submits here)
create table if not exists public.leads (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) between 1 and 120),
  level text not null check (char_length(trim(level)) between 1 and 80),
  lesson_type text not null check (lesson_type in ('online', 'home')),
  preferred_times text not null default '' check (char_length(preferred_times) <= 300),
  notes text not null default '' check (char_length(notes) <= 1000),
  phone text check (phone is null or char_length(phone) <= 30),
  status text not null default 'new' check (status in ('new', 'contacted', 'trial_booked', 'enrolled', 'closed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_leads_status_created on public.leads (status, created_at desc);

drop trigger if exists trg_leads_updated_at on public.leads;
create trigger trg_leads_updated_at
  before update on public.leads
  for each row execute function public.set_updated_at();

alter table public.leads enable row level security;

-- Public visitors (anon & authenticated) can ONLY submit a new booking request
create policy "public_insert_leads"
  on public.leads
  for insert
  to anon, authenticated
  with check (status = 'new');

-- Only admins can view, update, or delete leads
create policy "admins_select_leads"
  on public.leads
  for select
  to authenticated
  using (public.is_admin());

create policy "admins_update_leads"
  on public.leads
  for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create policy "admins_delete_leads"
  on public.leads
  for delete
  to authenticated
  using (public.is_admin());

-- 2. Enrolled Students
create table if not exists public.students (
  id uuid primary key default gen_random_uuid(),
  lead_id uuid references public.leads (id) on delete set null,
  full_name text not null check (char_length(trim(full_name)) between 1 and 120),
  grade text not null check (char_length(trim(grade)) between 1 and 60),
  curriculum text not null default 'IGCSE' check (char_length(curriculum) <= 60),
  parent_name text not null default '' check (char_length(parent_name) <= 120),
  parent_phone text not null default '' check (char_length(parent_phone) <= 30),
  mode text not null default 'online' check (mode in ('online', 'home')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_students_active on public.students (active, full_name);
create index if not exists idx_students_lead_id on public.students (lead_id);

drop trigger if exists trg_students_updated_at on public.students;
create trigger trg_students_updated_at
  before update on public.students
  for each row execute function public.set_updated_at();

alter table public.students enable row level security;

create policy "admins_all_students"
  on public.students
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- 3. Lesson Sessions & Progress Log
create table if not exists public.sessions (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students (id) on delete cascade,
  session_date date not null default current_date,
  topic text not null check (char_length(trim(topic)) between 1 and 160),
  attended boolean not null default true,
  homework_status text not null default 'assigned'
    check (homework_status in ('assigned', 'done', 'partial', 'missing', 'none')),
  score numeric(5, 2) check (score is null or (score >= 0 and score <= 100)),
  notes text not null default '' check (char_length(notes) <= 1000),
  created_at timestamptz not null default now()
);

create index if not exists idx_sessions_student_date on public.sessions (student_id, session_date desc);

alter table public.sessions enable row level security;

create policy "admins_all_sessions"
  on public.sessions
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());
