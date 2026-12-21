-- A failed export purge alerts each active admin once per 6 hours.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(4);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'ada@test.local'),
  ('00000000-0000-0000-0000-0000000000a2', 'bo@test.local');
insert into public.staff (user_id, role, display_name) values
  ('00000000-0000-0000-0000-0000000000a1', 'admin', 'Ada'),
  ('00000000-0000-0000-0000-0000000000a2', 'finance', 'Bo');

select private.export_purge_failed(3, 'storage refused');
select is((select count(*) from private.outbox where kind = 'staff.export_purge_failed'), 1::bigint,
  'one alert, to the active admin only');
select is((select payload ->> 'files' from private.outbox where kind = 'staff.export_purge_failed'), '3',
  'the alert says how many files are left');

select private.export_purge_failed(5, 'again');
select is((select count(*) from private.outbox where kind = 'staff.export_purge_failed'), 1::bigint,
  'a second failure within 6 hours sends nothing new');

select ok(not has_function_privilege('authenticated', 'private.export_purge_failed(int,text)', 'EXECUTE')
          and not has_function_privilege('anon', 'private.export_purge_failed(int,text)', 'EXECUTE'),
  'apps cannot raise the alert');

select * from finish();
rollback;
