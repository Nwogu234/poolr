-- Joining pools, pledges, kickstart, charges, member privacy.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(27);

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

select pg_temp.as_user(1);
select throws_ok($$ select public.join_pool('00000000-0000-0000-0000-00000000b000', '00000000-0000-0000-0000-000000000201',
  '00000000-0000-0000-0000-000000000301', false) $$, 'P0001', 'TERMS_NOT_ACCEPTED', 'terms must be accepted');
select throws_ok($$ select public.join_pool('00000000-0000-0000-0000-00000000b000', '00000000-0000-0000-0000-000000000201',
  '00000000-0000-0000-0000-000000000302', true) $$, 'P0001', 'NO_PAYMENT_METHOD', 'cannot use another business''s card');
select is(pg_temp.join(1) ->> 'seats_to_start', '2', 'first pledge: 2 more to start');
select throws_ok($$ select pg_temp.join(1) $$, 'P0001', 'ALREADY_IN_POOL', 'one seat per business per deal');
select is((select status::text from public.pool_seats), 'pledged', 'a pledge is not charged');
select is((select count(*) from public.charges), 0::bigint, 'no charge before the pool starts');

select pg_temp.as_user(2);
select is(pg_temp.join(2) ->> 'kicked_off', 'false', 'second pledge does not start the pool');
select pg_temp.as_user(3);
select is(pg_temp.join(3) ->> 'kicked_off', 'true', 'third pledge kicks the pool off');
select is((select count(*) from public.pool_seats where status = 'active'), 1::bigint, 'member sees only their own seat, now active');

reset role;
select is((select count(*) from public.charges where amount_minor = 2400), 3::bigint, 'everyone is charged the 3-seat price');
select is((select tax_minor || '/' || fee_minor || '/' || vendor_minor from public.charges limit 1), '400/200/1800',
  '£24 splits into £4 VAT, £2 Poolr fee, £18 vendor');
select is((select current_price_minor from public.pools), 2400::bigint, 'pool price is the 3-seat tier');
set local role authenticated;

select pg_temp.as_user(4);
select is(pg_temp.join(4) ->> 'status', 'active', 'joining a live pool starts the seat at once');
select pg_temp.as_user(5);
select lives_ok($$ select pg_temp.join(5) $$, 'fifth business joins');
select pg_temp.as_user(6);
select is(pg_temp.join(6) ->> 'pool_number', '2', 'a full pool sends the next joiner to a new pool');
select is((select count(*) from public.pool_seats s join public.pools p on p.id = s.pool_id where p.number = 1), 0::bigint,
  'a business outside pool 1 cannot see its seats');
select throws_ok($$ select public.pool_members((select id from public.pools where number = 1)) $$, 'P0001', 'NOT_FOUND',
  'a business outside the pool cannot list its members');
select lives_ok($$ select public.cancel_pledge((select id from public.pool_seats where status = 'pledged')) $$, 'a pledge can be cancelled');

select pg_temp.as_user(1);
select is(jsonb_array_length(public.pool_members((select id from public.pools where number = 1))), 5, 'pool members see all five businesses');
select throws_ok($$ select fee_minor from public.charges $$, '42501', null, 'members cannot see Poolr''s fee');
select throws_ok($$ select public.cancel_pledge((select id from public.pool_seats limit 1)) $$, 'P0001', 'WRONG_STATE',
  'an active seat cannot be cancelled as a pledge');

select pg_temp.as_user(6);
select throws_ok($$ select share_slug from public.pools $$, '42501', null, 'share links cannot be listed');

reset role;
select throws_ok($$ insert into public.pool_seats (pool_id, product_id, business_id, joined_by, terms_accepted_at)
  select (select id from public.pools where number = 2), '00000000-0000-0000-0000-00000000b000',
         '00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000101', now() $$,
  '23505', null, 'the database refuses a second open seat for one business on one deal');
create temp table slugs as select number, share_slug, status from public.pools;
grant select on slugs to anon;

set local role anon;
select set_config('request.jwt.claims', '', true);
select is((select seats_to_start from public.deals_v), 3, 'deals tab: pool 2 is empty again and needs 3');
select is(jsonb_array_length(public.pool_preview((select share_slug from slugs where number = 1)) -> 'members'), 5,
  'invite page works signed out and lists member businesses');
select throws_ok($$ select public.pool_preview('not-a-real-slug') $$, 'P0001', 'NOT_FOUND', 'a bad link shows not found');
select throws_ok($$ select public.pool_preview((select share_slug from slugs where number = 2)) $$, 'P0001', 'NOT_FOUND',
  'a closed pool''s link shows not found');

select * from finish();
rollback;
