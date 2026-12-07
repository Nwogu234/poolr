-- Staff need password AND email code, tied to the session (Gilfoyle, PR 52).
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(16);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'ada@test.local'),
  ('00000000-0000-0000-0000-000000000101', 'member@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a1', 'admin', 'Ada');

-- p_session: the Supabase session id in the JWT.
create function pg_temp.as_(p_method text, p_session text, p_id text default '00000000-0000-0000-0000-0000000000a1')
  returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated', 'session_id', p_session,
    'amr', json_build_array(json_build_object('method', p_method, 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
create temp table tok (k text primary key, v text);
grant all on tok to authenticated;
grant execute on all functions in schema pg_temp to authenticated;
set local role authenticated;

-- Password alone, non-staff
select pg_temp.as_('password', 's-pw');
select ok(not private.is_staff(), 'a password-only session is not staff');
select pg_temp.as_('password', 's-pw', '00000000-0000-0000-0000-000000000101');
select throws_ok($$ select public.staff_password_ok() $$, 'P0001', 'NOT_ALLOWED', 'non-staff cannot start the password step');

-- The real person: password, then code, then link.
select pg_temp.as_('password', 's-pw');
insert into tok select 'a', public.staff_password_ok() ->> 'token';
reset role;
update private.staff_signins set password_at = now() - interval '1 minute';  -- the code comes a minute later
set local role authenticated;
select ok(length((select v from tok where k = 'a')) = 64, 'the password step returns a one-time token');
select pg_temp.as_('otp', 's-attacker');
select ok(not private.is_staff(), 'a code-only session inside the 15 minutes is refused');
select throws_ok($$ select public.staff_session_start('not-the-token') $$, 'P0001', 'NOT_ALLOWED', 'a wrong token is refused');
select pg_temp.as_('otp', 's-real');
select is(public.staff_session_start((select v from tok where k = 'a')) ->> 'ok', 'true', 'the code session links with the token');
select ok(private.is_staff('admin'), 'password, token, then code is a staff session');
select pg_temp.as_('otp', 's-attacker');
select ok(not private.is_staff(), 'another code session later that day is still refused');
select pg_temp.as_('password', 's-real');
select throws_ok($$ select public.staff_session_start((select v from tok where k = 'a')) $$, 'P0001', 'NOT_ALLOWED',
  'a token only links an email-code session');

-- A second password step (e.g. someone with only the password) doesn't end the first session.
select pg_temp.as_('password', 's-pw2');
insert into tok select 'b', public.staff_password_ok() ->> 'token';
reset role;
update private.staff_signins set password_at = now() - interval '1 minute' where linked_at is null;
set local role authenticated;
select pg_temp.as_('otp', 's-real');
select ok(private.is_staff('admin'), 'a second password step does not end the first session');

-- "Confirm it's you" makes a new session: re-link with the token stays staff; without it, not.
select pg_temp.as_('otp', 's-reauth');
select ok(not private.is_staff(), 'a re-auth session is not staff until linked');
select is(public.staff_session_start((select v from tok where k = 'a')) ->> 'ok', 'true', 're-auth links with the same token');
select ok(private.is_staff('admin'), 'and stays staff');

-- First link must come within 15 minutes of the password.
reset role;
update private.staff_signins set password_at = now() - interval '1 hour' where linked_at is null;
set local role authenticated;
select pg_temp.as_('otp', 's-late');
select throws_ok($$ select public.staff_session_start((select v from tok where k = 'b')) $$, 'P0001', 'NOT_ALLOWED',
  'a code more than 15 minutes after the password cannot finish sign-in');

-- Forgot password: a staff password change ends staff sessions and pauses sign-in.
reset role;
update auth.users set email_confirmed_at = now() where id = '00000000-0000-0000-0000-0000000000a1';  -- staff addresses are proven
update auth.users set encrypted_password = 'new-hash' where id = '00000000-0000-0000-0000-0000000000a1';
set local role authenticated;
select pg_temp.as_('otp', 's-reauth');
select ok(not private.is_staff(), 'a password change ends staff sessions');
select pg_temp.as_('password', 's-pw3');
select throws_ok($$ select public.staff_password_ok() $$, 'P0001', 'NOT_ALLOWED', 'staff sign-in waits 24 hours after a password change');

select * from finish();
rollback;
