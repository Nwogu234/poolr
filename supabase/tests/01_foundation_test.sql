-- Foundation: rules seeded, private data closed, staff-only tables closed.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(7);

select is((select value::text from public.rules where key = 'fee.standard_bps' and country_code is null), '1000', 'standard fee seeded at 10%');
select is(private.rule_int('pool.max_seats'), 5::bigint, 'max seats rule reads as 5');
select ok(not has_schema_privilege('authenticated', 'private', 'create'), 'apps cannot create objects in private');
select ok(not has_table_privilege('authenticated', 'private.audit_log', 'select'), 'apps cannot read the audit log');
select ok(not has_table_privilege('authenticated', 'public.rules', 'update'), 'apps cannot change rules directly');

-- A signed-in non-staff user sees no staff rows and no rule change requests.
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000a1', 'a@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a1', 'admin', 'Admin');
insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id) select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff on conflict do nothing;  -- staff sign-in done (migration 0017)
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated","session_id":"test-session","amr":[{"method":"otp","timestamp":4102444800}]}';
select is((select count(*) from public.staff), 0::bigint, 'non-staff cannot list staff');
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated","session_id":"test-session","amr":[{"method":"otp","timestamp":4102444800}]}';
select is((select count(*) from public.staff), 1::bigint, 'staff can list staff');

select * from finish();
rollback;
