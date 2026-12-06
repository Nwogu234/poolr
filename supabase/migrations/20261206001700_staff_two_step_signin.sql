-- Staff sign in with password AND email code (CLEMENCE's choice), enforced on
-- the server (Gilfoyle). Supabase gives a full session after either step on
-- its own, so the password step is recorded here and the staff session only
-- counts when it is an email-code session that follows a recorded password.
--
-- Portal flow, no new screens:
--   1. signInWithPassword          -> session with amr method 'password'
--   2. rpc staff_password_ok()     -> records password_at
--   3. signInWithOtp + verifyOtp   -> session with amr method 'otp'
--   4. rpc staff_session_start()   -> links this code to the password step
-- A later "Confirm it's you" code (re-auth) keeps the session staff for the
-- rest of the 12 hours from the password step.

insert into public.rules (key, value, description) values
  ('staff.password_to_code_minutes', '15', 'Staff must enter the email code within this many minutes of the password')
on conflict on constraint rules_unique do nothing;

create table private.staff_signins (
  user_id uuid primary key references auth.users (id) on delete cascade,
  password_at timestamptz not null,
  code_at timestamptz        -- the email code that completed the sign-in after password_at
);

-- Newest amr entry (method + time) of the caller's JWT.
create or replace function private.jwt_last_amr() returns table (method text, at timestamptz)
language sql stable set search_path = '' as $$
  select e ->> 'method', to_timestamp((e ->> 'timestamp')::bigint)
    from jsonb_array_elements(coalesce(auth.jwt() -> 'amr', '[]'::jsonb)) e
   order by (e ->> 'timestamp')::bigint desc limit 1
$$;

create or replace function public.staff_password_ok() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v_ok boolean;
begin
  select exists (select 1 from jsonb_array_elements(coalesce(auth.jwt() -> 'amr', '[]'::jsonb)) e
                  where e ->> 'method' = 'password'
                    and to_timestamp((e ->> 'timestamp')::bigint) > now() - interval '10 minutes')
    into v_ok;
  if not v_ok or not exists (select 1 from public.staff where user_id = v_uid and active) then
    perform private.err('NOT_ALLOWED');
  end if;
  insert into private.staff_signins (user_id, password_at) values (v_uid, now())
  on conflict (user_id) do update set password_at = now(), code_at = null;
  return jsonb_build_object('ok', true,
    'code_within_minutes', private.rule_int('staff.password_to_code_minutes'));
end $$;

create or replace function public.staff_session_start() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v_method text; v_at timestamptz; v_updated int;
begin
  select method, at into v_method, v_at from private.jwt_last_amr();
  if v_method is distinct from 'otp' then perform private.err('NOT_ALLOWED'); end if;
  update private.staff_signins set code_at = v_at
   where user_id = v_uid and password_at <= v_at
     and v_at <= password_at + make_interval(mins => private.rule_int('staff.password_to_code_minutes')::int)
     and exists (select 1 from public.staff where user_id = v_uid and active);
  get diagnostics v_updated = row_count;
  if v_updated = 0 then perform private.err('NOT_ALLOWED', 'Please start again with your password.'); end if;
  return jsonb_build_object('ok', true);
end $$;

-- Staff session: an active staff row; the newest sign-in step is an email code
-- within staff.session_hours; and a password step came first: either just
-- before this code, or earlier in the same 12 hours with its own code linked.
create or replace function private.is_staff(min_role public.staff_role default 'inspector') returns boolean
language sql stable security definer set search_path = '' as $$
  with last as (select method, at from private.jwt_last_amr()),
  hours as (select coalesce(private.rule_int('staff.session_hours'), 12)::int as h,
                   coalesce(private.rule_int('staff.password_to_code_minutes'), 15)::int as m)
  select exists (
    select 1 from public.staff s
      join private.staff_signins si on si.user_id = s.user_id
      cross join last cross join hours
     where s.user_id = auth.uid() and s.active
       and (min_role = 'inspector' or s.role = min_role or s.role = 'admin')
       and last.method = 'otp'
       and last.at > now() - make_interval(hours => hours.h)
       and si.password_at <= last.at
       and (last.at <= si.password_at + make_interval(mins => hours.m)                -- the sign-in code
            or (si.code_at is not null and si.code_at <= si.password_at + make_interval(mins => hours.m)
                and si.password_at > now() - make_interval(hours => hours.h)))       -- a later re-auth code
  );
$$;

revoke all on function private.jwt_last_amr() from public, anon;
grant execute on function private.jwt_last_amr() to authenticated, service_role;
revoke all on function public.staff_password_ok() from public, anon;
grant execute on function public.staff_password_ok() to authenticated;
revoke all on function public.staff_session_start() from public, anon;
grant execute on function public.staff_session_start() to authenticated;
