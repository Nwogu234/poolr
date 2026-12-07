-- Scheduled database jobs: recorded runs, failure alerts, health panel, card tidy-up.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(10);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'staff@test.local'),
  ('00000000-0000-0000-0000-000000000101', 'u1@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a1', 'admin', 'Ada');
do $$ begin  -- staff sign-in (migration 0017) once it is on main
  if to_regclass('private.staff_signins') is not null then
    execute $q$insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id)
      select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff$q$;
  end if;
end $$;

select is(private.run_job('forget_searches') ->> 'ok', 'true', 'a job runs');
select ok((select last_finished_at is not null and last_error is null from private.job_runs where job = 'forget_searches'),
  'the run is recorded');
select throws_ok($$ select private.run_job('drop_everything') $$, 'P0001', 'INVALID_INPUT', 'unknown jobs are refused');
select throws_ok($$ select private.call_function('some-other-function') $$, 'P0001', 'INVALID_INPUT', 'only our scheduled functions can be called');

-- A job that keeps failing alerts staff on the third failure, and the others carry on.
create or replace function private.forget_search_users() returns int language plpgsql as $$ begin raise exception 'boom'; end $$;
select private.run_job('forget_searches'); select private.run_job('forget_searches');
select is(private.run_job('forget_searches') ->> 'ok', 'false', 'a failing job is reported, not raised');
select is((select failures_in_a_row from private.job_runs where job = 'forget_searches'), 3, 'failures are counted');
select is((select count(*)::int from private.outbox where kind = 'staff.job_failing'), 1, 'staff are alerted after 3 failures');

-- Health panel
create function pg_temp.as_(p_id text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated', 'session_id', 'test-session',
    'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
grant execute on all functions in schema pg_temp to authenticated;
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-000000000101');
select throws_ok($$ select public.job_health() $$, 'P0001', 'NOT_ALLOWED', 'members cannot see job health');
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
select ok(public.job_health() @> '[{"job": "forget_searches", "ok": false}]', 'admins see failing jobs');
reset role;

-- Removed cards wait to be detached at Stripe
insert into public.businesses (id, name, country_code, created_by)
  values ('00000000-0000-0000-0000-000000000201', 'Biz', 'GB', '00000000-0000-0000-0000-000000000101');
insert into public.payment_methods (id, business_id, brand, last4, exp_month, exp_year, removed_at)
  values ('00000000-0000-0000-0000-000000000301', '00000000-0000-0000-0000-000000000201', 'visa', '4242', 12, 2030, now());
insert into private.payment_method_refs values ('00000000-0000-0000-0000-000000000301', 'pm_test', 'cus_test');
select is((select stripe_payment_method_id from private.cards_to_detach()), 'pm_test', 'a removed card is queued for detaching');

select * from finish();
rollback;
