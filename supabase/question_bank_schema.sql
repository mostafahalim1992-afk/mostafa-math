-- Mostafa's Math Hub — Question Bank (gated by active subscription)
-- Run ONCE in Supabase SQL Editor after subscriptions.sql.

create table if not exists public.questions (
  id uuid primary key default gen_random_uuid(),
  grade text not null check (char_length(trim(grade)) between 1 and 60),
  topic text not null check (char_length(trim(topic)) between 1 and 120),
  difficulty text not null default 'medium' check (difficulty in ('easy', 'medium', 'hard')),
  question_text text not null check (char_length(trim(question_text)) between 1 and 3000),
  answer_text text not null check (char_length(trim(answer_text)) between 1 and 3000),
  hint text not null default '' check (char_length(hint) <= 500),
  source_ref text not null default '' check (char_length(source_ref) <= 160),
  created_at timestamptz not null default now()
);

create index if not exists idx_questions_grade_topic on public.questions (grade, topic, difficulty);

alter table public.questions enable row level security;

drop policy if exists "admins_all_questions" on public.questions;
create policy "admins_all_questions"
  on public.questions
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Only students with an ACTIVE subscription (or admins) can read questions!
drop policy if exists "subscribed_students_read_questions" on public.questions;
create policy "subscribed_students_read_questions"
  on public.questions
  for select
  to authenticated
  using (public.is_admin() or public.has_active_subscription());

-- Seed 3 sample IGCSE questions so the bank works immediately
insert into public.questions (grade, topic, difficulty, question_text, answer_text, hint, source_ref) values
  ('IGCSE', 'Quadratics', 'easy', 'Solve: x² − 5x + 6 = 0', 'x = 2 or x = 3 (factorise as (x − 2)(x − 3) = 0).', 'Find two numbers that multiply to +6 and add to −5.', 'Sample'),
  ('IGCSE', 'Percentages', 'medium', 'A jacket costs 200 EGP. Its price drops by 20%, then rises by 20%. Find the final price.', '192 EGP (200 − 40 = 160, then 20% of 160 = 32, so 160 + 32 = 192).', 'The second 20% is applied to the NEW price, not 200.', 'Sample'),
  ('AS Level', 'Calculus', 'medium', 'Given y = 3x² − 4x + 7, find the gradient of the curve when x = 2.', 'dy/dx = 6x − 4. At x = 2, gradient = 6(2) − 4 = 8.', 'Differentiate first, then substitute x = 2.', 'Sample');
