-- Payouts, reserves, bank-change pause, second approvals, and security choices C1-C5.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(26);

-- Fixture: an approved vendor with a live monthly deal (starts at 3: £24, 4: £22.50, 5: £20).
insert into auth.users (id, email)
  select ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid, 'u' || i || '@test.local' from generate_series(1, 7) i;
insert into auth.users (id, email) values ('00000000-0000-0000-0000-000000000900', 'vendor@test.local');
insert into public.vendors (id, business_name, country_code, company_number, status, created_by)
  values ('00000000-0000-0000-0000-00000000a000', 'Brightly Ltd', 'GB', '11111111', 'approved', '00000000-0000-0000-0000-000000000900');
insert into public.vendor_terms (vendor_id, fee_bps) values ('00000000-0000-0000-0000-00000000a000', 1000);
insert into public.vendor_members values ('00000000-0000-0000-0000-00000000a000', '00000000-0000-0000-0000-000000000900', 'owner');
insert into public.products (id, vendor_id, name, normal_price_minor, currency, status, start_at)
  values ('00000000-0000-0000-0000-00000000b000', '00000000-0000-0000-0000-00000000a000', 'Brightly CRM', 3000, 'GBP', 'live', 3);
insert into public.product_tiers values ('00000000-0000-0000-0000-00000000b000', 3, 2400),
  ('00000000-0000-0000-0000-00000000b000', 4, 2250), ('00000000-0000-0000-0000-00000000b000', 5, 2000);
-- Businesses b1..b7, each owned by u1..u7, each with a card.
insert into public.businesses (id, name, country_code, created_by)
  select ('00000000-0000-0000-0000-0000000002' || lpad(i::text, 2, '0'))::uuid, 'Biz ' || i, 'GB',
         ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid from generate_series(1, 7) i;
insert into public.business_members (business_id, user_id, role)
  select ('00000000-0000-0000-0000-0000000002' || lpad(i::text, 2, '0'))::uuid,
         ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid, 'owner' from generate_series(1, 7) i;
insert into public.payment_methods (id, business_id, brand, last4, exp_month, exp_year)
  select ('00000000-0000-0000-0000-0000000003' || lpad(i::text, 2, '0'))::uuid,
         ('00000000-0000-0000-0000-0000000002' || lpad(i::text, 2, '0'))::uuid, 'visa', '4242', 12, 2030 from generate_series(1, 7) i;

-- join as user i for business i with card i
create function pg_temp.as_user(i int) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'),
    'email', 'u' || i || '@test.local', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)),
    'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
create function pg_temp.join(i int) returns jsonb language sql as $$
  select public.join_pool('00000000-0000-0000-0000-00000000b000',
    ('00000000-0000-0000-0000-0000000002' || lpad(i::text, 2, '0'))::uuid,
    ('00000000-0000-0000-0000-0000000003' || lpad(i::text, 2, '0'))::uuid, true);
$$;
grant execute on all functions in schema pg_temp to authenticated;
set local role authenticated;
select pg_temp.as_user(1); select pg_temp.join(1);
select pg_temp.as_user(2); select pg_temp.join(2);
select pg_temp.as_user(3); select pg_temp.join(3);
reset role;
update public.profiles set full_name = 'Aisha Okafor' where id = '00000000-0000-0000-0000-000000000101';
update public.businesses set name = 'Bright Dental Ltd' where id = '00000000-0000-0000-0000-000000000201';
create temp table slug as select share_slug from public.pools;
grant select on slug to anon, authenticated;

-- C1 -------------------------------------------------------------------------
select is(private.initials('Bright Dental Ltd'), 'BD', 'initials skip company suffixes');
set local role anon;
select set_config('request.jwt.claims', '', true);
select is(public.pool_preview((select share_slug from slug)) -> 'members' -> 0 ->> 'business_name', null,
  'signed out: no business names');
select is(public.pool_preview((select share_slug from slug)) -> 'members' -> 0 ->> 'business_initials', 'BD', 'signed out: initials');
select is(public.pool_preview((select share_slug from slug)) ->> 'member_count', '3', 'signed out: a member count');
select is(public.pool_preview((select share_slug from slug)) -> 'inviter' ->> 'full_name', null, 'signed out: inviter''s full name hidden');
select is(public.pool_preview((select share_slug from slug)) -> 'inviter' ->> 'first_name', 'Aisha', 'signed out: inviter''s first name on the invite page');
set local role authenticated;
select pg_temp.as_user(7);
select is(public.pool_preview((select share_slug from slug)) -> 'members' -> 0 ->> 'business_name', 'Bright Dental Ltd',
  'signed in: business names');
reset role;

-- Payouts --------------------------------------------------------------------
insert into private.vendor_payment_accounts (vendor_id, stripe_account_id) values ('00000000-0000-0000-0000-00000000a000', 'acct_1');
update public.vendor_terms set payouts_enabled = true, first_delivery_at = now() - interval '40 days';
update public.vendors set approved_at = now() - interval '60 days';
update public.charges set status = 'succeeded', paid_at = now() - interval '10 days';
update public.pool_seats set received_at = now() - interval '9 days';
update public.charges set held = true where business_id = '00000000-0000-0000-0000-000000000203';
update public.rules set value = to_jsonb(extract(isodow from current_date)::int) where key = 'grade.default_payout_weekday';

select private.vendor_bank_changed('acct_1');
select is(private.build_payouts(), 0, 'C3: no payout within 3 days of a bank change');
select is((select count(*) from private.outbox where kind = 'vendor.bank_changed'), 1::bigint, 'C3: the vendor owner is told');
update private.vendor_payment_accounts set bank_changed_at = now() - interval '4 days';

select is(private.build_payouts(), 1, 'a payout is built on payout day');
select is((select gross_minor || '/' || reserve_minor || '/' || amount_minor from public.payouts), '3600/360/3240',
  'two £18 vendor shares; C2 keeps 10% in reserve for a new vendor; the held charge waits');
select is(private.build_payouts(), 0, 'charges are never paid out twice');
select ok((select sum(gross_minor) from public.payouts) <= (select sum(vendor_minor) from public.charges where status = 'succeeded'),
  'payouts never exceed the vendor shares of paid charges');
select is((select sum(amount_minor)::bigint from public.ledger_entries where account = 'vendor_reserve'), 360::bigint, 'reserve is on the ledger');

-- C4 -------------------------------------------------------------------------
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000009a1', 'fin1@test.local'), ('00000000-0000-0000-0000-0000000009a2', 'fin2@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000009a1', 'finance', 'F1'), ('00000000-0000-0000-0000-0000000009a2', 'admin', 'F2');
insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id) select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff on conflict do nothing;  -- staff sign-in done (migration 0017)
insert into public.refunds (charge_id, business_id, amount_minor, source, reason, requested_by)
  select id, business_id, 60000, 'vendor_payout', 'test', '00000000-0000-0000-0000-0000000009a1' from public.charges
   where business_id = '00000000-0000-0000-0000-000000000201';
select is((select status from public.refunds where amount_minor = 60000), 'awaiting_approval', 'C4: a £600 refund waits for approval');
create function pg_temp.as_staff(id text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', id, 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
grant execute on all functions in schema pg_temp to authenticated;
set local role authenticated;
select pg_temp.as_staff('00000000-0000-0000-0000-0000000009a1');
select throws_ok($$ select public.decide_approval((select id from public.approval_requests), true) $$, 'P0001', 'SECOND_ADMIN_REQUIRED',
  'C4: the requester cannot approve their own refund');
select pg_temp.as_staff('00000000-0000-0000-0000-0000000009a2');
select is(public.decide_approval((select id from public.approval_requests), true) ->> 'status', 'approved', 'C4: a second person approves');
reset role;
select is((select status from public.refunds where amount_minor = 60000), 'pending', 'C4: the refund can now be sent');
insert into public.refunds (charge_id, business_id, amount_minor, source, reason)
  select id, business_id, 60000, 'poolr', 'rule refund' from public.charges where business_id = '00000000-0000-0000-0000-000000000202';
select is((select status from public.refunds where reason = 'rule refund'), 'pending', 'automatic refunds from the rules need no approval');

-- Splitting doesn't dodge approval: two £300 refunds on one charge.
insert into public.refunds (charge_id, business_id, amount_minor, source, reason, requested_by)
  select id, business_id, 30000, 'vendor_payout', 'split a', '00000000-0000-0000-0000-0000000009a1' from public.charges
   where business_id = '00000000-0000-0000-0000-000000000203';
insert into public.refunds (charge_id, business_id, amount_minor, source, reason, requested_by)
  select id, business_id, 30000, 'vendor_payout', 'split b', '00000000-0000-0000-0000-0000000009a1' from public.charges
   where business_id = '00000000-0000-0000-0000-000000000203';
select is((select status from public.refunds where reason = 'split a'), 'pending', 'C4: a £300 refund alone needs no approval');
select is((select status from public.refunds where reason = 'split b'), 'awaiting_approval',
  'C4: a second £300 refund that takes the total over £500 needs approval');

-- C5 -------------------------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-000000000101', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)),
  'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now() - interval '1 hour')::bigint)))::text, true);
select throws_ok($$ select public.invite_teammate('00000000-0000-0000-0000-000000000201', 'x@test.local', 'can_join') $$,
  'P0001', 'REAUTH_REQUIRED', 'C5: inviting a teammate needs a recent sign-in');
select is(public.register_device('device-aaaa-1111') ->> 'new_device', 'true', 'first device is recorded');
select public.register_device('device-bbbb-2222');
reset role;
select is((select count(*) from private.outbox where kind = 'security.new_device_sign_in'), 1::bigint, 'C5: a second device queues an email');
select ok(private.has_payment_details('my card is 4242 4242 4242 4242 thanks') and private.has_payment_details('sort 20-00-00 acc 12345678'),
  'C5: card numbers and bank details are detected');
select ok(not private.has_payment_details('call 07700 900123 or order 1234567812345678') ,
  'C5: phone numbers and non-card digits are allowed');

select * from finish();
rollback;
