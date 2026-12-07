-- Landing-page waitlist: sign-ups only through join_waitlist(), capped, no list reads.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(9);

select is_empty($$ select privilege_type from information_schema.role_table_grants
  where table_schema = 'public' and table_name = 'waitlist' and grantee in ('anon', 'authenticated') $$,
  'the public key has no grant on the waitlist table');

set local role anon;
select is(public.join_waitlist('{"name": "Ada", "email": "Ada@Example.com", "business_name": "Brightly", "sector": "Retail"}') ->> 'ok',
  'true', 'a visitor can join');
select is(public.join_waitlist('{"name": "Ada again", "email": "ada@example.com", "business_name": "Brightly", "sector": "Retail"}') ->> 'ok',
  'true', 'a repeat email gets the same answer');
select throws_ok($$ select public.join_waitlist('{"name": "x", "email": "not-an-email", "business_name": "b", "sector": "s"}') $$,
  'P0001', 'INVALID_INPUT', 'a bad email is refused');
select throws_ok($$ select public.join_waitlist('{"email": "b@example.com", "business_name": "b", "sector": "s"}') $$,
  'P0001', 'INVALID_INPUT', 'a missing name is refused');
select throws_ok($$ select count(*) from public.waitlist $$, '42501', null, 'visitors cannot read the list');
select is(public.waitlist_count(), 1::bigint, 'the counter shows one sign-up');
reset role;

select is((select name from public.waitlist where lower(email) = 'ada@example.com'), 'Ada', 'the first sign-up is kept');

update public.rules set value = '1' where key = 'waitlist.max_per_hour';
set local role anon;
select throws_ok($$ select public.join_waitlist('{"name": "Bo", "email": "bo@example.com", "business_name": "b", "sector": "s"}') $$,
  'P0001', 'RATE_LIMITED', 'sign-ups stop at the hourly cap');
reset role;

select * from finish();
rollback;
