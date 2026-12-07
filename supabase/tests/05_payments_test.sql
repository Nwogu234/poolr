-- Payments: saved cards, charge queue, results, missed payments, chargebacks.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(22);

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
insert into private.stripe_customers values ('00000000-0000-0000-0000-000000000201', 'cus_1');
insert into private.payment_method_refs
  select id, 'pm_' || right(id::text, 2), 'cus_' || right(id::text, 1) from public.payment_methods;

select ok(not has_function_privilege('authenticated', 'private.claim_due_charges(int)', 'execute'), 'apps cannot run the charge queue');
select ok(not has_function_privilege('authenticated', 'private.charge_result(uuid,boolean,text,text,boolean)', 'execute'), 'apps cannot report payment results');

select isnt(private.record_payment_method('00000000-0000-0000-0000-000000000201', 'pm_new', 'cus_1', 'visa', '1881', 1, 2031), null,
  'webhook saves a new card for the business');
select throws_ok($$ select private.record_payment_method('00000000-0000-0000-0000-000000000202', 'pm_x', 'cus_1', 'visa', '0000', 1, 2031) $$,
  'P0001', null, 'a card cannot be saved to a business that does not own the Stripe customer');

-- Hold one charge (problem reported): the runner must skip it.
update public.charges set held = true where business_id = '00000000-0000-0000-0000-000000000203';
select is((select count(*) from private.claim_due_charges(50)), 2::bigint, 'runner claims the two due charges, skipping the held one');
select is((select count(*) from private.claim_due_charges(50)), 0::bigint, 'a claimed charge is not claimed twice');

select is(private.charge_result((select id from public.charges where business_id = '00000000-0000-0000-0000-000000000201'), true, 'pi_1'),
  'succeeded', 'a successful payment is recorded');
select matches((select invoice_number from public.charges where business_id = '00000000-0000-0000-0000-000000000201'),
  '^POOLR-\d{4}-\d{7}$', 'and gets an invoice number');
select is(private.charge_result((select id from public.charges where business_id = '00000000-0000-0000-0000-000000000201'), false, 'pi_1', 'late'),
  'succeeded', 'a late failure cannot undo a success');

-- Business 2's card keeps failing: 3 retries, then removal and freeze.
create function pg_temp.fail2() returns text language sql as $$
  update public.charges set status = 'processing', attempts = attempts + 1 where business_id = '00000000-0000-0000-0000-000000000202';
  select private.charge_result((select id from public.charges where business_id = '00000000-0000-0000-0000-000000000202'), false, 'pi_2', 'card_declined');
$$;
select is((select private.charge_result((select id from public.charges where business_id = '00000000-0000-0000-0000-000000000202'), false, 'pi_2', 'card_declined')),
  'retry', 'first failure schedules a retry');
select ok((select next_attempt_at > now() + interval '1 day' from public.charges where business_id = '00000000-0000-0000-0000-000000000202'),
  'the retry is a couple of days later');
select is(pg_temp.fail2() || ',' || pg_temp.fail2(), 'retry,retry', 'second and third failures retry again');
select is(pg_temp.fail2(), 'removed', 'after three retries the seat is removed');
select is((select frozen from public.profiles where id = '00000000-0000-0000-0000-000000000102'), true, 'and the account is frozen');

-- A late failure for an old PaymentIntent is ignored.
select is((select private.charge_result((select id from public.charges where business_id = '00000000-0000-0000-0000-000000000202'), false, 'pi_old', 'card_declined')),
  'stale', 'a failure from an earlier attempt cannot fail the current one');
-- Money that arrives after the seat was removed is refunded.
select is(private.charge_result((select id from public.charges where business_id = '00000000-0000-0000-0000-000000000202'), true, 'pi_2'),
  'refunded_late', 'a payment that lands after removal is recorded and refunded');
select is((select count(*) from public.refunds where business_id = '00000000-0000-0000-0000-000000000202'), 1::bigint, 'one refund is queued');

-- Stuck charges are reclaimed with the same attempt number (same Stripe key).
update public.charges set status = 'processing', claimed_at = now() - interval '20 minutes',
       attempt_started_at = now() - interval '20 minutes', attempts = 1
 where business_id = '00000000-0000-0000-0000-000000000203';
select is((select attempt from private.claim_stuck_charges(10)), 1, 'a stuck charge is retried as the same attempt');
update public.charges set claimed_at = now() - interval '20 minutes', attempt_started_at = now() - interval '25 hours'
 where business_id = '00000000-0000-0000-0000-000000000203';
select is((select count(*) from private.claim_stuck_charges(10)), 0::bigint, 'an attempt older than Stripe''s key window is never re-created');

select is((select bool_and(private.rate_limit('t:u1', 2, interval '1 hour')) from generate_series(1, 2))
          and not private.rate_limit('t:u1', 2, interval '1 hour'), true, 'rate limit allows 2 then refuses');

set local role authenticated;
select pg_temp.as_user(1);
select throws_ok($$ select public.remove_payment_method('00000000-0000-0000-0000-000000000301') $$, 'P0001', 'CARD_IN_USE',
  'a card paying for a pool cannot be removed');
reset role;

select private.chargeback('pi_1', 'lost');
select is((select banned from public.profiles where id = '00000000-0000-0000-0000-000000000101'), true, 'losing a chargeback bans the member');

select * from finish();
rollback;
