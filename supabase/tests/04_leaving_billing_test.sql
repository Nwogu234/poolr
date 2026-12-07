-- Leaving rules, protected prices, billing cycle, merging.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(30);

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
-- Pool #1 fills with businesses 1-5 (starts at 3 for £24; 4 and 5 join at £24).
set local role authenticated;
select pg_temp.as_user(1); select pg_temp.join(1);
select pg_temp.as_user(2); select pg_temp.join(2);
select pg_temp.as_user(3); select pg_temp.join(3);
select pg_temp.as_user(4); select pg_temp.join(4);
select pg_temp.as_user(5); select pg_temp.join(5);
reset role;
create function pg_temp.seat(i int) returns uuid language sql as $$
  select id from public.pool_seats where business_id = ('00000000-0000-0000-0000-0000000002' || lpad(i::text, 2, '0'))::uuid
   order by pledged_at desc limit 1;
$$;
create temp table p1 as select id from public.pools where number = 1;
grant select on p1 to authenticated;
create function pg_temp.pool1() returns uuid language sql as $$ select id from p1 $$;
grant execute on all functions in schema pg_temp to authenticated;

-- A month passes: everyone renews at the 5-seat price.
update public.pool_seats set period_end = now() - interval '1 second';
select is(private.run_billing_cycle(), 5, 'billing cycle renews all five seats');
select is((select current_price_minor from public.pools where number = 1), 2000::bigint, 'a full pool drops to the 5-seat price from the next bill');
select is((select count(*) from public.charges where kind = 'pool_period' and amount_minor = 2000), 5::bigint, 'renewals are at £20');

set local role authenticated;
select pg_temp.as_user(1);
select is(public.leave_quote(pg_temp.seat(1)) ->> 'extra_minor', '1000', 'leaving: last month at the normal price is £10 extra');
select is(public.give_notice(pg_temp.seat(1)) ->> 'charged_minor', '1000', 'giving notice charges the £10 extra now');
select pg_temp.as_user(2);
select is(public.pool_outlook(pg_temp.pool1()) -> 'leaver' ->> 'business_name', 'Biz 1',
  'other members see who is leaving');
select is((public.pool_outlook(pg_temp.pool1()) ->> 'price_after_minor')::bigint, 2250::bigint,
  'and the 4-seat price if the seat stays empty');
select is((public.pool_outlook(pg_temp.pool1()) ->> 'price_now_minor')::bigint, 2000::bigint,
  'the price holds for now');
select ok((public.pool_outlook(pg_temp.pool1()) ->> 'guarantee_until')::timestamptz
          > (public.pool_outlook(pg_temp.pool1()) ->> 'protected_until')::timestamptz,
  'the Poolr guarantee follows the leaver-funded month');
select pg_temp.as_user(6);
select throws_ok($$ select public.pool_outlook(pg_temp.pool1()) $$, 'P0001', 'NOT_ALLOWED',
  'only members see the outlook');
select pg_temp.as_user(1);
select is(public.withdraw_notice(pg_temp.seat(1)) ->> 'status', 'active', 'notice can be withdrawn');
reset role;
select is((select status::text from public.charges where seat_id = pg_temp.seat(1) and kind = 'leaver_month'), 'cancelled',
  'withdrawing cancels the unpaid extra');

-- Fixed-term seats are committed.
update public.pool_seats set committed_until = now() + interval '2 months' where id = pg_temp.seat(5);
set local role authenticated;
select pg_temp.as_user(5);
select throws_ok($$ select public.give_notice(pg_temp.seat(5)) $$, 'P0001', 'COMMITTED', 'a fixed-term seat cannot give notice');

-- Seat taken: business 2 gives notice, business 6 joins and takes the seat; 2 leaves free.
select pg_temp.as_user(2);
select public.give_notice(pg_temp.seat(2));
reset role;
update public.charges set status = 'succeeded' where seat_id = pg_temp.seat(2) and kind = 'leaver_month';
select is((select fee_minor || '/' || vendor_minor || '/' || fund_minor from public.charges where seat_id = pg_temp.seat(2) and kind = 'leaver_month'),
  '0/0/834', 'the leaver''s extra goes to the pool''s fund, not to the vendor or Poolr');
set local role authenticated;
select pg_temp.as_user(6);
select is(pg_temp.join(6) ->> 'pool_number', '1', 'a new business can take a seat on notice');
reset role;
select is((select status::text from public.pool_seats where id = pg_temp.seat(2)), 'left', 'the leaver leaves straight away');
select is((select amount_minor from public.refunds where business_id = '00000000-0000-0000-0000-000000000202'), 1000::bigint,
  'and gets the £10 extra back');
select is(private.open_seats((select id from public.pools where number = 1)), 5, 'the pool is still five strong');

-- Notice runs out with nobody taking the seat: protection kicks in.
set local role authenticated;
select pg_temp.as_user(3);
select public.give_notice(pg_temp.seat(3));
reset role;
update public.charges set status = 'succeeded' where seat_id = pg_temp.seat(3) and kind = 'leaver_month';
update public.pool_seats set leaves_at = now() - interval '1 second' where id = pg_temp.seat(3);
select is(private.process_leavers(), 1, 'a seat whose notice ran out leaves');
select is((select protected_price_minor from public.pools where number = 1), 2000::bigint, 'the others keep their £20 price');
select is((select sum(amount_minor)::bigint from public.ledger_entries where account = 'leaver_fund'), 834::bigint,
  'the leaver''s extra (net of VAT) funds the gap');
select is((select guarantee_left_minor from public.pools where number = 1), 15000::bigint, 'the Poolr guarantee is set up to £150');

-- Next renewal with 4 seats: members still pay £20; the vendor is paid on the 4-seat price.
update public.pool_seats set period_end = now() - interval '2 seconds' where status = 'active';
select private.run_billing_cycle();
select is((select amount_minor || '/' || subsidy_minor || '/' || vendor_minor from public.charges
            where seat_id = pg_temp.seat(1) and kind = 'pool_period' and period_start < now() - interval '1.5 seconds'),
  '2000/208/1675', 'member pays £20, £2.08 comes from the leaver fund, vendor gets its full share of £22.50');
-- Protection runs out part-way: the fund has 2p left and the guarantee is used up.
update public.pools set guarantee_left_minor = 0 where number = 1;
update public.pool_seats set period_end = now() - interval '3 seconds' where status = 'active';
select private.run_billing_cycle();
select is((select string_agg(amount_minor::text, ',' order by amount_minor) from public.charges
            where pool_id = (select id from public.pools where number = 1) and kind = 'pool_period'
              and period_start < now() - interval '2.5 seconds'),
  '2248,2250,2250,2250', 'when protection runs out members pay the real £22.50, less any gross subsidy left');
select is((select sum(subsidy_minor)::bigint from public.charges where pool_id = (select id from public.pools where number = 1)
            and period_start < now() - interval '2.5 seconds'), 2::bigint, 'only the 2p left in the fund is used');
select ok((select bool_and(tax_minor + fee_minor + vendor_minor + fund_minor = amount_minor + subsidy_minor) from public.charges), 'every charge adds up');
select is((select count(*) from public.charges where kind = 'leaver_month' and vendor_minor > 0), 0::bigint, 'vendors are never paid twice for a leaver');

-- Two forming pools of another deal merge.
insert into public.products (id, vendor_id, name, normal_price_minor, currency, status, start_at)
  values ('00000000-0000-0000-0000-00000000b001', '00000000-0000-0000-0000-00000000a000', 'Brightly Mail', 1000, 'GBP', 'live', 3);
insert into public.product_tiers values ('00000000-0000-0000-0000-00000000b001', 3, 800);
insert into public.pools (id, product_id, number, created_by) values
  ('00000000-0000-0000-0000-00000000c001', '00000000-0000-0000-0000-00000000b001', 1, '00000000-0000-0000-0000-000000000101'),
  ('00000000-0000-0000-0000-00000000c002', '00000000-0000-0000-0000-00000000b001', 2, '00000000-0000-0000-0000-000000000102');
insert into public.pool_seats (pool_id, product_id, business_id, joined_by, payment_method_id, terms_accepted_at) values
  ('00000000-0000-0000-0000-00000000c001', '00000000-0000-0000-0000-00000000b001', '00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000301', now()),
  ('00000000-0000-0000-0000-00000000c001', '00000000-0000-0000-0000-00000000b001', '00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000302', now()),
  ('00000000-0000-0000-0000-00000000c002', '00000000-0000-0000-0000-00000000b001', '00000000-0000-0000-0000-000000000203', '00000000-0000-0000-0000-000000000103', '00000000-0000-0000-0000-000000000303', now());
select ok(private.merge_pools() >= 1, 'pools of the same deal that fit together merge');
select is((select status::text from public.pools where id = '00000000-0000-0000-0000-00000000c001'), 'live',
  'and the merged pool starts once it reaches its size');
select throws_ok($$ update public.pool_seats set pool_id = (select id from public.pools where number = 1 and product_id = '00000000-0000-0000-0000-00000000b000')
                    where pool_id = '00000000-0000-0000-0000-00000000c001'
                      and business_id in ('00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000203') $$, 'P0001', 'POOL_FULL', 'moving seats can never overfill a pool');

select * from finish();
rollback;
