-- Mostafa's Math Hub — Security & Integrity Fixes (Idempotent)
-- Run ONCE in Supabase → SQL Editor.
-- Covers:
--   1. P0 #5: Merge admin-created students with self-registered accounts by phone (no duplicates)
--   2. P1 #11: Restrict assignment file downloads to assigned student or matching grade
--   3. P1 #15: Server-side enforcement of trial limit (max 1) and active availability windows

-- =====================================================================
-- 1. P0 #5 — Match existing unlinked student row by normalized phone
-- =====================================================================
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
  v_phone_digits text;
  v_existing_id uuid;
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
  v_phone_digits := regexp_replace(v_phone, '\D', '', 'g');
  -- Normalize Egyptian local 01... -> 201...
  if v_phone_digits like '0%' and char_length(v_phone_digits) >= 10 then
    v_phone_digits := '20' || substring(v_phone_digits from 2);
  end if;

  -- Try to link to an existing unlinked student row with the same phone number
  if char_length(v_phone_digits) >= 8 then
    select s.id
      into v_existing_id
    from public.students s
    where s.user_id is null
      and regexp_replace(coalesce(s.parent_phone, ''), '\D', '', 'g') in (
        v_phone_digits,
        '0' || substring(v_phone_digits from 3)
      )
    order by s.created_at desc
    limit 1;
  end if;

  if v_existing_id is not null then
    update public.students
       set user_id = new.id,
           active = true
     where id = v_existing_id;
  else
    insert into public.students (user_id, full_name, grade, curriculum, parent_phone, mode, active)
    values (new.id, left(v_name, 120), left(v_grade, 60), 'IGCSE', left(v_phone, 30), v_mode, true);
  end if;

  return new;
end;
$$;

drop trigger if exists trg_on_auth_user_created on auth.users;
create trigger trg_on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_student_signup();

-- =====================================================================
-- 2. P1 #11 — Tighten assignment file downloads in Storage RLS
-- =====================================================================
drop policy if exists "students_read_assignment_files" on storage.objects;

create policy "students_read_assignment_files"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'portal-files'
    and (storage.foldername(name))[1] = 'assignments'
    and exists (
      select 1
      from public.assignments a
      where a.file_path = storage.objects.name
        and (
          a.student_id = public.my_student_id()
          or (
            a.student_id is null
            and exists (
              select 1
              from public.students s
              where s.id = public.my_student_id()
                and lower(trim(s.grade)) = lower(trim(a.grade))
            )
          )
        )
    )
  );

-- =====================================================================
-- 3. P1 #15 — Server-side trial limit & availability window validation
-- =====================================================================
create or replace function public.validate_student_booking()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_local_start timestamp;
  v_local_end timestamp;
  v_dow smallint;
  v_start_time time;
  v_end_time time;
  v_has_trial boolean;
  v_in_window boolean;
begin
  -- Admins can schedule freely (outside hours, extra trials, recurring lessons)
  if public.is_admin() then
    return new;
  end if;

  -- Enforce max 1 non-cancelled trial booking per student
  if new.booking_type = 'trial' then
    select exists (
      select 1
      from public.bookings b
      where b.student_id = new.student_id
        and b.booking_type = 'trial'
        and b.status <> 'cancelled'
    ) into v_has_trial;

    if v_has_trial then
      raise exception 'Trial lesson already booked for this student.'
        using errcode = '23514';
    end if;
  end if;

  -- Enforce booking falls inside an active Africa/Cairo availability window
  v_local_start := new.start_time at time zone 'Africa/Cairo';
  v_local_end := new.end_time at time zone 'Africa/Cairo';
  v_dow := extract(dow from v_local_start)::smallint;
  v_start_time := v_local_start::time;
  v_end_time := v_local_end::time;

  if v_local_start::date <> v_local_end::date then
    raise exception 'Booking must start and end on the same day.'
      using errcode = '23514';
  end if;

  select exists (
    select 1
    from public.availability a
    where a.is_active = true
      and a.day_of_week = v_dow
      and v_start_time >= a.start_hour
      and v_end_time <= a.end_hour
  ) into v_in_window;

  if not v_in_window then
    raise exception 'Selected time is outside available working hours.'
      using errcode = '23514';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_validate_student_booking on public.bookings;
create trigger trg_validate_student_booking
  before insert on public.bookings
  for each row execute function public.validate_student_booking();
