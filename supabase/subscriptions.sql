-- Mostafa's Math Hub — Question Bank Subscriptions (manual payment)
-- Run ONCE in Supabase SQL Editor AFTER schema.sql and portal_schema.sql
-- (needs public.is_admin() from schema.sql and public.my_student_id()
--  from portal_schema.sql).
--
-- Plans (EGP, paid manually via InstaPay / Vodafone Cash, activated by admin):
--   weekly  = 30 EGP / 7 days
--   monthly = 50 EGP / 30 days
--   yearly  = 450 EGP / 365 days
-- Each activation/renewal inserts a NEW row, so payment history is kept.
-- A subscription is active while status = 'active' and ends_at > now().

create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students (id) on delete cascade,
  plan text not null check (plan in ('weekly', 'monthly', 'yearly')),
  price_egp numeric(8, 2) not null check (price_egp >= 0),
  starts_at timestamptz not null default now(),
  ends_at timestamptz not null,
  status text not null default 'active' check (status in ('active', 'cancelled')),
  payment_method text not null default 'instapay'
    check (payment_method in ('instapay', 'vodafone_cash', 'other')),
  note text not null default '' check (char_length(note) <= 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at)
);

create index if not exists idx_subscriptions_student_ends
  on public.subscriptions (student_id, ends_at desc);
create index if not exists idx_subscriptions_ends
  on public.subscriptions (ends_at desc);

drop trigger if exists trg_subscriptions_updated_at on public.subscriptions;
create trigger trg_subscriptions_updated_at
  before update on public.subscriptions
  for each row execute function public.set_updated_at();

alter table public.subscriptions enable row level security;

-- Admins manage every subscription (activate / extend / cancel)
create policy "admins_all_subscriptions"
  on public.subscriptions
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- A logged-in student can read ONLY their own subscriptions
create policy "students_read_own_subscriptions"
  on public.subscriptions
  for select
  to authenticated
  using (student_id = public.my_student_id());

-- Helper for the future question bank: does the current student
-- have an active (not cancelled, not expired) subscription right now?
create or replace function public.has_active_subscription()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.subscriptions
    where student_id = public.my_student_id()
      and status = 'active'
      and starts_at <= now()
      and ends_at > now()
  );
$$;

revoke execute on function public.has_active_subscription() from public, anon;
grant execute on function public.has_active_subscription() to authenticated;
