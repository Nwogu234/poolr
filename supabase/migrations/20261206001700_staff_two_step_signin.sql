-- Staff sign in with password AND email code (the product owner's choice), enforced on
-- the server (Gilfoyle). Supabase gives a full session after either step on
-- its own, so the password step hands the portal a one-time token, and only
-- the email-code session that presents it becomes a staff session.
--
-- Portal flow, no new screens:
--   1. signInWithPassword
--   2. rpc staff_password_ok()            -> {token}; keep it in memory/sessionStorage only
--   3. signInWithOtp + verifyOtp          (email code, within 15 minutes)
--   4. rpc staff_session_start(token)     -> this session is now staff
-- After every later email code ("Confirm it's you" makes a new session) call
-- staff_session_start(token) again; it works until 12 hours after step 1.

insert into public.rules (key, value, description) values
  ('staff.password_to_code_minutes', '15', 'Staff must enter the email code within this many minutes of the password'),
  ('staff.password_steps_per_hour', '10', 'Password steps a staff member can start per hour'),
  ('staff.password_change_wait_hours', '24', 'After a staff password change, staff sign-in waits this long')
on conflict on constraint rules_unique do nothing;

create table private.staff_signins (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  token_hash bytea not null unique,
  password_at timestamptz not null default now(),
  linked_at timestamptz,          -- the email code that finished this sign-in
  session_id text                 -- the Supabase session that is staff (moves on re-auth)
);
create index staff_signins_user on private.staff_signins (user_id, session_id);

create table private.staff_password_changes (
  user_id uuid primary key references auth.users (id) on delete cascade,
  changed_at timestamptz not null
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
declare v_uid uuid := private.uid(); v_token text;
begin
  if not exists (select 1 from jsonb_array_elements(coalesce(auth.jwt() -> 'amr', '[]'::jsonb)) e
                  where e ->> 'method' = 'password'
                    and to_timestamp((e ->> 'timestamp')::bigint) > now() - interval '10 minutes')
     or not exists (select 1 from public.staff where user_id = v_uid and active) then
    perform private.err('NOT_ALLOWED');
  end if;
  if exists (select 1 from private.staff_password_changes where user_id = v_uid
              and changed_at > now() - make_interval(hours => private.rule_int('staff.password_change_wait_hours')::int)) then
    perform private.err('NOT_ALLOWED', 'Your password changed recently. Staff sign-in opens again 24 hours after the change.');
  end if;
  if not private.rate_limit('staff_password:' || v_uid, private.rule_int('staff.password_steps_per_hour')::int, interval '1 hour') then
    perform private.err('RATE_LIMITED');
  end if;
  delete from private.staff_signins where user_id = v_uid and password_at < now() - interval '12 hours';
  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  insert into private.staff_signins (user_id, token_hash) values (v_uid, extensions.digest(v_token, 'sha256'));
  return jsonb_build_object('ok', true, 'token', v_token,
    'code_within_minutes', private.rule_int('staff.password_to_code_minutes'));
end $$;

create or replace function public.staff_session_start(p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v_method text; v_at timestamptz; v_session text := auth.jwt() ->> 'session_id';
        r private.staff_signins;
begin
  select method, at into v_method, v_at from private.jwt_last_amr();
  select * into r from private.staff_signins
   where user_id = v_uid and token_hash = extensions.digest(coalesce(p_token, ''), 'sha256');
  if v_method is distinct from 'otp' or v_session is null or r.id is null
     or not exists (select 1 from public.staff where user_id = v_uid and active)
     or r.password_at < now() - make_interval(hours => coalesce(private.rule_int('staff.session_hours'), 12)::int)
     or v_at < r.password_at
     or (r.linked_at is null
         and v_at > r.password_at + make_interval(mins => private.rule_int('staff.password_to_code_minutes')::int)) then
    perform private.err('NOT_ALLOWED', 'Please start again with your password.');
  end if;
  update private.staff_signins set linked_at = coalesce(linked_at, v_at), session_id = v_session where id = r.id;
  return jsonb_build_object('ok', true);
end $$;

-- Staff session: an active staff row, and this very Supabase session was
-- linked to a password step in the last 12 hours by staff_session_start.
create or replace function private.is_staff(min_role public.staff_role default 'inspector') returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.staff s
      join private.staff_signins si on si.user_id = s.user_id
     where s.user_id = auth.uid() and s.active
       and (min_role = 'inspector' or s.role = min_role or s.role = 'admin')
       and si.linked_at is not null
       and si.session_id = auth.jwt() ->> 'session_id'
       and si.password_at > now() - make_interval(hours => coalesce(private.rule_int('staff.session_hours'), 12)::int)
  );
$$;

-- "Forgot password" would make the mailbox both steps, so a staff password
-- change ends their staff sessions, pauses staff sign-in for 24 hours and
-- alerts every admin.
create or replace function private.on_staff_password_change() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.staff where user_id = new.id and active) then
    insert into private.staff_password_changes (user_id, changed_at) values (new.id, now())
    on conflict (user_id) do update set changed_at = now();
    delete from private.staff_signins where user_id = new.id;
    insert into private.audit_log (actor, action, entity, entity_id) values (new.id, 'staff.password_changed', 'staff', new.id::text);
    insert into private.outbox (kind, payload)
    values ('staff.password_changed', jsonb_build_object('staff', (select display_name from public.staff where user_id = new.id)));
  end if;
  return null;
end $$;
create trigger staff_password_change after update of encrypted_password on auth.users
  for each row when (old.encrypted_password is distinct from new.encrypted_password)
  execute function private.on_staff_password_change();

revoke all on function private.jwt_last_amr() from public, anon;
grant execute on function private.jwt_last_amr() to authenticated, service_role;
revoke all on function private.on_staff_password_change() from public, anon, authenticated;
revoke all on function public.staff_password_ok() from public, anon;
grant execute on function public.staff_password_ok() to authenticated;
revoke all on function public.staff_session_start(text) from public, anon;
grant execute on function public.staff_session_start(text) to authenticated;
