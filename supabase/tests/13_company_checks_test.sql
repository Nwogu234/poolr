-- Companies House results for vetting.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(4);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000a1', 'ada@test.local'),
  ('00000000-0000-0000-0000-000000000900', 'vendor@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a1', 'inspector', 'Ada');
insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id) select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff on conflict do nothing;  -- staff sign-in done (migration 0017)
insert into public.vendors (id, business_name, country_code, company_number, status, created_by)
  values ('00000000-0000-0000-0000-00000000a000', 'Brightly Ltd', 'GB', '11111111', 'vetting', '00000000-0000-0000-0000-000000000900');
create function pg_temp.as_(p_id text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
grant execute on all functions in schema pg_temp to authenticated;

set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
select is(public.vetting_company_check('00000000-0000-0000-0000-00000000a000') ->> 'checked', 'false', 'not looked up yet');
reset role;
select private.save_company('GB', '11111111', true,
  '{"name": "BRIGHTLY LIMITED", "status": "active", "officers": [{"name": "OKAFOR, Aisha", "role": "director"}]}');
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
select is(public.vetting_company_check('00000000-0000-0000-0000-00000000a000') ->> 'name_matches', 'true', '"Ltd" and "Limited" match');
select is(public.vetting_company_check('00000000-0000-0000-0000-00000000a000') ->> 'active', 'true', 'active at Companies House');
select pg_temp.as_('00000000-0000-0000-0000-000000000900');
select throws_ok($$ select public.vetting_company_check('00000000-0000-0000-0000-00000000a000') $$, 'P0001', 'NOT_ALLOWED',
  'vendors cannot read the vetting check');

select * from finish();
rollback;
