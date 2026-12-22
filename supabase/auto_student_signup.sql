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
