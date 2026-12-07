-- Businesses, teams, vendor vetting and deals.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(31);

-- Test users: owner (o), teammate (t), stranger (s), vendor owner (v), admin (a).
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'owner@test.local'),
  ('00000000-0000-0000-0000-00000000000b', 'mate@test.local'),
  ('00000000-0000-0000-0000-00000000000c', 'stranger@test.local'),
  ('00000000-0000-0000-0000-00000000000d', 'vendor@test.local'),
  ('00000000-0000-0000-0000-00000000000e', 'admin@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-00000000000e', 'admin', 'Admin');
insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id) select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff on conflict do nothing;  -- staff sign-in done (migration 0017)

create function pg_temp.login(p_id text, p_email text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_id, 'email', p_email, 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)),
    'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;

select is((select count(*) from public.profiles), 5::bigint, 'a profile is created for each new user');

set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-00000000000a', 'owner@test.local');
select lives_ok($$ select public.create_business('Acme Ltd', 'GB', '01234567') $$, 'owner creates a business');
select is((select role::text from public.business_members), 'owner', 'creator becomes owner');
select throws_ok($$ select public.create_business('Nowhere', 'US') $$, 'P0001', 'INVALID_INPUT', 'cannot create a business in a country not live yet');
select throws_ok($$ insert into public.businesses (name, country_code, created_by) values ('x', 'GB', auth.uid()) $$,
  '42501', null, 'apps cannot insert into tables directly');
select lives_ok($$ select public.invite_teammate((select id from public.businesses), 'MATE@test.local', 'can_join', 5000) $$, 'owner invites a teammate');

select pg_temp.login('00000000-0000-0000-0000-00000000000c', 'stranger@test.local');
select is((select count(*) from public.businesses), 0::bigint, 'a stranger cannot see the business');
select is((select count(*) from public.team_invites), 0::bigint, 'a stranger cannot see invites');
select throws_ok($$ select public.accept_invite((select id from public.team_invites limit 1)) $$, 'P0001', 'NOT_FOUND', 'a stranger cannot accept someone else''s invite');

reset role;
create temp table ids as select (select id from public.team_invites) invite_id, (select id from public.businesses) business_id;
grant select on ids to authenticated;
set local role authenticated;

select pg_temp.login('00000000-0000-0000-0000-00000000000b', 'mate@test.local');
select throws_ok($$ select public.accept_invite((select invite_id from ids)) $$, 'P0001', 'NOT_FOUND',
  'an unconfirmed email cannot accept an invite');
reset role;
update auth.users set email_confirmed_at = now() where id = '00000000-0000-0000-0000-00000000000b';
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-00000000000b', 'mate@test.local');
select lives_ok($$ select public.accept_invite((select invite_id from ids)) $$, 'the invited teammate accepts');
select is((select count(*) from public.businesses), 1::bigint, 'the teammate now sees the business');
select throws_ok($$ select public.invite_teammate((select business_id from ids), 'x@test.local', 'can_join') $$, 'P0001', 'NOT_ALLOWED', 'only the owner invites');

-- Vendor applies, admin approves, deal goes live.
select pg_temp.login('00000000-0000-0000-0000-00000000000d', 'vendor@test.local');
select lives_ok($$ select public.vendor_apply('Brightly Software Ltd', 'GB', '87654321', 'https://brightly.test') $$, 'vendor applies');
reset role;
insert into ids (invite_id) select null where false;
alter table ids add column vendor_id uuid;
update ids set vendor_id = (select id from public.vendors);
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-00000000000d', 'vendor@test.local');
select is((select fee_bps from public.vendor_terms), 1000, 'new vendor starts on the standard 10% fee');
select throws_ok($$ select public.save_product((select vendor_id from ids),
    '{"name":"Brightly CRM","normal_price_minor":3000}', '[{"seats":3,"price_minor":2400},{"seats":4,"price_minor":2500}]') $$,
  'P0001', 'TIERS_INVALID', 'tier prices must go down as the pool grows');
select throws_ok($$ select public.save_product((select vendor_id from ids),
    '{"name":"Brightly CRM","normal_price_minor":3000}', '[{"seats":4,"price_minor":2400}]') $$,
  'P0001', 'TIERS_INVALID', 'there must be a price for the starting size');
select lives_ok($$ select public.save_product((select vendor_id from ids),
    '{"name":"Brightly CRM","normal_price_minor":3000}',
    '[{"seats":3,"price_minor":2400},{"seats":4,"price_minor":2250},{"seats":5,"price_minor":2000}]', '{GB}') $$,
  'vendor saves a valid draft deal');
select lives_ok($$ select public.submit_application((select vendor_id from ids)) $$, 'vendor submits the application');
select lives_ok($$ select public.submit_product((select id from public.products)) $$, 'vendor submits the deal for review');
select is((public.price_calculator((select vendor_id from ids), 3000, '[{"seats":5,"price_minor":2000}]') -> 'rows' -> 0 ->> 'you_get_minor')::int,
  1467, 'calculator: £20 all-in less VAT £3.33 less £2 minimum fee leaves £14.67');

select pg_temp.login('00000000-0000-0000-0000-00000000000c', 'stranger@test.local');
select is((select count(*) from public.products), 0::bigint, 'a deal in review is not visible to members');
select throws_ok($$ select public.vetting_decide((select vendor_id from ids), true, 'ok') $$, 'P0001', 'NOT_ALLOWED', 'members cannot approve vendors');

select pg_temp.login('00000000-0000-0000-0000-00000000000e', 'admin@test.local');
select lives_ok($$ select public.vetting_decide((select vendor_id from ids), true, 'Welcome'),
                       public.review_product((select id from public.products), true) $$, 'admin approves vendor and deal');

set local role anon;
select set_config('request.jwt.claims', '', true);
select is((select count(*) from public.products where status = 'live'), 1::bigint, 'a live deal is visible on invite pages');

-- Security review fixes ------------------------------------------------------
select throws_ok($$ select created_by from public.vendors $$, '42501', null, 'signed-out visitors cannot read who created a vendor');

reset role;
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000f1', 'squatter@test.local'),
  ('00000000-0000-0000-0000-0000000000f2', 'real@test.local');
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-0000000000f1', 'squatter@test.local');
select public.vendor_apply('Real Co Ltd', 'GB', 'RC000001');
select pg_temp.login('00000000-0000-0000-0000-0000000000f2', 'real@test.local');
select lives_ok($$ select public.vendor_apply('Real Co Ltd', 'GB', 'RC000001') $$,
  'an unsubmitted application does not lock the real company out');
select lives_ok($$ select public.submit_application((select id from public.vendors where company_number = 'RC000001')) $$,
  'the real company submits');
select pg_temp.login('00000000-0000-0000-0000-0000000000f1', 'squatter@test.local');
select throws_ok($$ select public.submit_application((select id from public.vendors where company_number = 'RC000001')) $$,
  'P0001', 'INVALID_INPUT', 'a second application for the same company cannot enter vetting');

-- An admin on a vendor's team cannot decide about that vendor.
reset role;
insert into public.vendor_members (vendor_id, user_id, role)
  select id, '00000000-0000-0000-0000-00000000000e', 'support' from public.vendors
   where company_number = 'RC000001' and created_by = '00000000-0000-0000-0000-0000000000f2';
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-00000000000e', 'admin@test.local');
select throws_ok($$ select public.vetting_decide((select id from public.vendors where company_number = 'RC000001' and status = 'vetting'), true, 'mine') $$,
  'P0001', 'NOT_ALLOWED', 'staff cannot approve a vendor they work for');

-- A verified business cannot switch to another company number.
reset role;
update public.businesses set verified_at = now();
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-00000000000a', 'owner@test.local');
select throws_ok($$ select public.update_business((select business_id from ids), p_company_number => '99999999') $$,
  'P0001', 'WRONG_STATE', 'a verified business keeps its company number');

select * from finish();
rollback;
