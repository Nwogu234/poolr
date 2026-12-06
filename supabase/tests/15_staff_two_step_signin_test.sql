-- Staff need password AND email code, enforced on the server (Gilfoyle).
begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'ada@test.local'),
  ('00000000-0000-0000-0000-000000000101', 'member@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a1', 'admin', 'Ada');

create function pg_temp.as_(p_id text, p_method text, p_ago interval default '0') returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated',
    'amr', json_build_array(json_build_object('method', p_method, 'timestamp', extract(epoch from now() - p_ago)::bigint)))::text, true);
$$;
grant execute on all functions in schema pg_temp to authenticated;
set local role authenticated;

select pg_temp.as_('00000000-0000-0000-0000-0000000000a1', 'password');
select ok(not private.is_staff(), 'a password-only session is not a staff session');
select throws_ok($$ select public.risk_queue() $$, 'P0001', 'NOT_ALLOWED', 'password alone cannot open admin calls');

select pg_temp.as_('00000000-0000-0000-0000-0000000000a1', 'otp');
select ok(not private.is_staff(), 'an email-code-only session with no password step is refused');
select throws_ok($$ select public.staff_session_start() $$, 'P0001', 'NOT_ALLOWED', 'cannot link a code without a password step');

select pg_temp.as_('00000000-0000-0000-0000-000000000101', 'password');
select throws_ok($$ select public.staff_password_ok() $$, 'P0001', 'NOT_ALLOWED', 'non-staff cannot record a password step');

-- password, then staff_password_ok, then code
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1', 'password');
select is(public.staff_password_ok() ->> 'ok', 'true', 'staff record the password step');
reset role;
update private.staff_signins set password_at = now() - interval '2 minutes';
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1', 'otp', '1 minute');
select is(public.staff_session_start() ->> 'ok', 'true', 'the code is linked to the password step');
select ok(private.is_staff('admin'), 'password then code is a staff session');

-- A later "Confirm it's you" code keeps the session within the 12 hours.
reset role;
update private.staff_signins set password_at = now() - interval '3 hours', code_at = now() - interval '3 hours' + interval '1 minute';
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1', 'otp');
select ok(private.is_staff('admin'), 'a re-auth code later in the same 12 hours still counts');

-- A code more than 15 minutes after the password, never linked, does not.
reset role;
update private.staff_signins set password_at = now() - interval '3 hours', code_at = null;
set local role authenticated;
select ok(not private.is_staff('admin'), 'a code long after an unfinished password step is refused');

select * from finish();
rollback;
