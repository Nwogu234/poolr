-- Default card, team roles, data export payload and account deletion (C5).
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(22);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-000000000101', 'owner@test.local'),
  ('00000000-0000-0000-0000-000000000102', 'mate@test.local'),
  ('00000000-0000-0000-0000-000000000103', 'other@test.local');
insert into public.businesses (id, name, country_code, created_by) values
  ('00000000-0000-0000-0000-000000000201', 'Owner Biz', 'GB', '00000000-0000-0000-0000-000000000101'),
  ('00000000-0000-0000-0000-000000000203', 'Other Biz', 'GB', '00000000-0000-0000-0000-000000000103');
insert into public.business_members (business_id, user_id, role) values
  ('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000101', 'owner'),
  ('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000102', 'can_join'),
  ('00000000-0000-0000-0000-000000000203', '00000000-0000-0000-0000-000000000103', 'owner');
update public.profiles set full_name = 'Olu Owner', phone = '07700900000' where id = '00000000-0000-0000-0000-000000000101';
insert into public.payment_methods (id, business_id, brand, last4, exp_month, exp_year, is_default) values
  ('00000000-0000-0000-0000-000000000301', '00000000-0000-0000-0000-000000000201', 'visa', '4242', 12, 2030, true),
  ('00000000-0000-0000-0000-000000000302', '00000000-0000-0000-0000-000000000201', 'mastercard', '4444', 1, 2031, false),
  ('00000000-0000-0000-0000-000000000303', '00000000-0000-0000-0000-000000000203', 'visa', '1111', 1, 2031, true);

create function pg_temp.as_user(p_uid text, p_fresh boolean default true) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated', 'session_id', 'test-session',
    'amr', json_build_array(json_build_object('method', 'otp',
      'timestamp', extract(epoch from now() - case when p_fresh then interval '0' else interval '1 hour' end)::bigint)))::text, true);
$$;
grant execute on all functions in schema pg_temp to authenticated;
set local role authenticated;

-- Default card
select pg_temp.as_user('00000000-0000-0000-0000-000000000101', false);
select throws_like($$ select public.set_default_payment_method('00000000-0000-0000-0000-000000000302') $$,
  '%REAUTH_REQUIRED%', 'default card needs a fresh sign-in');
select pg_temp.as_user('00000000-0000-0000-0000-000000000101');
select is(public.set_default_payment_method('00000000-0000-0000-0000-000000000302') ->> 'ok', 'true', 'owner sets default card');
select results_eq($$ select id::text from public.payment_methods where business_id = '00000000-0000-0000-0000-000000000201' and is_default $$,
  $$ values ('00000000-0000-0000-0000-000000000302') $$, 'only the new card is default');
select throws_like($$ select public.set_default_payment_method('00000000-0000-0000-0000-000000000303') $$,
  '%NOT_FOUND%', 'cannot touch another business''s card');
select pg_temp.as_user('00000000-0000-0000-0000-000000000102');
select throws_like($$ select public.set_default_payment_method('00000000-0000-0000-0000-000000000301') $$,
  '%NOT_FOUND%', 'a teammate who is not owner cannot change the default card');

-- Team roles
select throws_like($$ select public.set_teammate_role('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000102', 'invoices_only') $$,
  '%NOT_ALLOWED%', 'only the owner changes roles');
select pg_temp.as_user('00000000-0000-0000-0000-000000000101', false);
select throws_like($$ select public.set_teammate_role('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000102', 'invoices_only') $$,
  '%REAUTH_REQUIRED%', 'role change needs a fresh sign-in');
select pg_temp.as_user('00000000-0000-0000-0000-000000000101');
select is(public.set_teammate_role('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000102', 'invoices_only', 50000) ->> 'ok',
  'true', 'owner changes a teammate''s role');
select throws_like($$ select public.set_teammate_role('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000102', 'owner') $$,
  '%INVALID_INPUT%', 'cannot make a second owner');
select throws_like($$ select public.set_teammate_role('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000101', 'can_join') $$,
  '%WRONG_STATE%', 'the owner''s own role cannot be changed');
select throws_like($$ select public.set_teammate_role('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000103', 'can_join') $$,
  '%NOT_FOUND%', 'cannot set the role of someone outside the team');

-- Export payload is server-only
select throws_like($$ select private.export_payload('00000000-0000-0000-0000-000000000101') $$,
  '%permission denied%', 'members cannot call the export payload directly');
reset role;
select is(private.export_payload('00000000-0000-0000-0000-000000000101') #>> '{profile,full_name}', 'Olu Owner', 'export has the profile');
select is(jsonb_array_length(private.export_payload('00000000-0000-0000-0000-000000000101') #> '{businesses,0,cards}'), 2,
  'owner export lists the business cards');
select is(jsonb_array_length(private.export_payload('00000000-0000-0000-0000-000000000102') #> '{businesses,0,cards}'), 0,
  'a teammate''s export leaves out the cards');

-- Delete account
set local role authenticated;
select pg_temp.as_user('00000000-0000-0000-0000-000000000101', false);
select throws_like($$ select public.delete_account() $$, '%REAUTH_REQUIRED%', 'deleting needs a fresh sign-in');
reset role;
-- give Owner Biz an open seat
insert into auth.users (id, email) values ('00000000-0000-0000-0000-000000000900', 'v@test.local');
insert into public.vendors (id, business_name, country_code, company_number, status, created_by)
  values ('00000000-0000-0000-0000-00000000a000', 'Brightly Ltd', 'GB', '11111111', 'approved', '00000000-0000-0000-0000-000000000900');
insert into public.products (id, vendor_id, name, normal_price_minor, currency, status, start_at)
  values ('00000000-0000-0000-0000-00000000b000', '00000000-0000-0000-0000-00000000a000', 'Brightly CRM', 3000, 'GBP', 'live', 3);
insert into public.pools (id, product_id, number, created_by) values ('00000000-0000-0000-0000-00000000c000', '00000000-0000-0000-0000-00000000b000', 1, '00000000-0000-0000-0000-000000000101');
insert into public.pool_seats (id, pool_id, product_id, business_id, joined_by, payment_method_id, terms_accepted_at)
  values ('00000000-0000-0000-0000-00000000d000', '00000000-0000-0000-0000-00000000c000', '00000000-0000-0000-0000-00000000b000',
          '00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000302', now());
set local role authenticated;
select pg_temp.as_user('00000000-0000-0000-0000-000000000101');
select throws_like($$ select public.delete_account() $$, '%HAS_ACTIVE_SEATS%', 'cannot delete while the business is in a pool');
reset role;
update public.pool_seats set status = 'cancelled' where id = '00000000-0000-0000-0000-00000000d000';
set local role authenticated;
select pg_temp.as_user('00000000-0000-0000-0000-000000000101');
reset role;
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-000000000101', 'inspector', 'Olu');
set local role authenticated;
select pg_temp.as_user('00000000-0000-0000-0000-000000000101');
select throws_like($$ select public.delete_account() $$, '%WRONG_STATE%', 'active staff cannot delete their own account');
reset role;
update public.staff set active = false where user_id = '00000000-0000-0000-0000-000000000101';
update public.businesses set invoice_email = 'accounts@ownerbiz.test' where id = '00000000-0000-0000-0000-000000000201';
insert into private.known_devices (user_id, device_hash) values ('00000000-0000-0000-0000-000000000101', 'abc');
set local role authenticated;
select pg_temp.as_user('00000000-0000-0000-0000-000000000101');
select is(public.delete_account() ->> 'ok', 'true', 'owner deletes their account once pools end');
reset role;
select ok((select deleted_at is not null and full_name is null and phone is null
             from public.profiles where id = '00000000-0000-0000-0000-000000000101'), 'profile is scrubbed');
select is((select count(*)::int from public.business_members where business_id = '00000000-0000-0000-0000-000000000201'), 0,
  'the owned business is closed: no members left');
select ok((select invoice_email is null from public.businesses where id = '00000000-0000-0000-0000-000000000201')
          and not exists (select 1 from private.known_devices where user_id = '00000000-0000-0000-0000-000000000101'),
  'invoice email and known devices are removed');

select * from finish();
rollback;
