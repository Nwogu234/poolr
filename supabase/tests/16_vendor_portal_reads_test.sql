-- Vendor portal reads: who can see what, and the shapes the screens use.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(33);

insert into auth.users (id, email)
  select ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid, 'u' || i || '@test.local' from generate_series(1, 3) i;
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-000000000900', 'owner@vendor.test'),
  ('00000000-0000-0000-0000-000000000901', 'support@vendor.test'),
  ('00000000-0000-0000-0000-000000000902', 'finance@vendor.test'),
  ('00000000-0000-0000-0000-0000000000a1', 'staff@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a1', 'admin', 'Ada');
do $$ begin  -- password step (staff sign-in, migration 0017) once it is on main
  if to_regclass('private.staff_signins') is not null then
    execute $q$insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id)
      select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff$q$;
  end if;
end $$;
update public.profiles set full_name = 'Vera Vendor' where id = '00000000-0000-0000-0000-000000000900';
insert into public.vendors (id, business_name, country_code, company_number, status, created_by, score, grade, approved_at)
  values ('00000000-0000-0000-0000-00000000a000', 'Brightly Ltd', 'GB', '11111111', 'approved', '00000000-0000-0000-0000-000000000900',
          70, 'good', now() - interval '200 days');
insert into public.vendor_terms (vendor_id, fee_bps) values ('00000000-0000-0000-0000-00000000a000', 1000);
insert into public.vendor_members values
  ('00000000-0000-0000-0000-00000000a000', '00000000-0000-0000-0000-000000000900', 'owner'),
  ('00000000-0000-0000-0000-00000000a000', '00000000-0000-0000-0000-000000000901', 'support'),
  ('00000000-0000-0000-0000-00000000a000', '00000000-0000-0000-0000-000000000902', 'finance');
insert into public.vetting_applications (vendor_id, stage, submitted_at, decided_at)
  values ('00000000-0000-0000-0000-00000000a000', 'approved', now() - interval '210 days', now() - interval '200 days');
insert into private.vendor_payment_accounts (vendor_id, stripe_account_id, bank_name, bank_last4)
  values ('00000000-0000-0000-0000-00000000a000', 'acct_test', 'Monzo', '1234');
insert into public.products (id, vendor_id, name, normal_price_minor, currency, status, start_at)
  values ('00000000-0000-0000-0000-00000000b000', '00000000-0000-0000-0000-00000000a000', 'Brightly CRM', 3000, 'GBP', 'live', 3);
insert into public.product_tiers values ('00000000-0000-0000-0000-00000000b000', 3, 2400),
  ('00000000-0000-0000-0000-00000000b000', 4, 2250), ('00000000-0000-0000-0000-00000000b000', 5, 2000);
insert into public.businesses (id, name, country_code, created_by, town)
  select ('00000000-0000-0000-0000-0000000002' || lpad(i::text, 2, '0'))::uuid, 'Biz ' || i, 'GB',
         ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid, 'Leeds' from generate_series(1, 3) i;
insert into public.business_members (business_id, user_id, role)
  select ('00000000-0000-0000-0000-0000000002' || lpad(i::text, 2, '0'))::uuid,
         ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid, 'owner' from generate_series(1, 3) i;
insert into public.payment_methods (id, business_id, brand, last4, exp_month, exp_year)
  select ('00000000-0000-0000-0000-0000000003' || lpad(i::text, 2, '0'))::uuid,
         ('00000000-0000-0000-0000-0000000002' || lpad(i::text, 2, '0'))::uuid, 'visa', '4242', 12, 2030 from generate_series(1, 3) i;

create function pg_temp.as_(p_id text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated', 'session_id', 'test-session',
    'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
create function pg_temp.u(i int) returns text language sql as $$ select '00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0') $$;
create function pg_temp.join(i int) returns jsonb language sql as $$
  select public.join_pool('00000000-0000-0000-0000-00000000b000',
    ('00000000-0000-0000-0000-0000000002' || lpad(i::text, 2, '0'))::uuid,
    ('00000000-0000-0000-0000-0000000003' || lpad(i::text, 2, '0'))::uuid, true);
$$;
create temp table ids (k text primary key, v uuid);
grant all on ids to authenticated;
grant execute on all functions in schema pg_temp to authenticated;

-- Three businesses join: the pool starts and the first charges are made.
set local role authenticated;
select pg_temp.as_(pg_temp.u(1)); select pg_temp.join(1);
select pg_temp.as_(pg_temp.u(2)); select pg_temp.join(2);
select pg_temp.as_(pg_temp.u(3)); select pg_temp.join(3);
reset role;
update public.charges set status = 'succeeded', paid_at = now();
create temp table pool1 as select id from public.pools limit 1;
grant select on pool1 to authenticated;
set local role authenticated;
-- A member asks a question.
select pg_temp.as_(pg_temp.u(1));
select public.post_comment((select id from pool1), 'Does it sync with Xero?', null, true);

-- my_vendors
select pg_temp.as_('00000000-0000-0000-0000-000000000901');
select is(public.my_vendors() #>> '{0,role}', 'support', 'my_vendors shows the vendor and my role');
select is(public.my_vendors() #>> '{0,currency}', 'GBP', 'my_vendors includes the currency');
select pg_temp.as_(pg_temp.u(1));
select is(jsonb_array_length(public.my_vendors()), 0, 'a member with no vendor gets none');

-- Access
select throws_ok($$ select public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') $$, 'P0001', 'NOT_ALLOWED',
  'members cannot read a vendor dashboard');
select throws_ok($$ select public.vendor_pools('00000000-0000-0000-0000-00000000a000') $$, 'P0001', 'NOT_ALLOWED',
  'members cannot read vendor pools');
select pg_temp.as_('00000000-0000-0000-0000-000000000901');
select throws_ok($$ select public.vendor_payouts('00000000-0000-0000-0000-00000000a000') $$, 'P0001', 'NOT_ALLOWED',
  'support staff at the vendor cannot read payouts');

-- Dashboard
select is(public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') #>> '{next_grade,grade}', 'outstanding',
  'next grade up from Good is Outstanding');
select ok((public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') #>> '{next_grade,points_needed}')::int > 0,
  'points needed is positive');
select ok(public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') -> 'todos' @> '[{"kind": "reply"}]',
  'an unanswered question is a to-do');
select ok(public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') -> 'todos' @> '[{"kind": "confirm_setup"}]',
  'seats waiting for set-up are to-dos');
select ok(public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') -> 'pools_needing_you' @> '[{"status": "question_waiting"}]',
  'the pool with a question needs the vendor');
select is(public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') -> 'member_quotes', '[]'::jsonb,
  'no quotes before members give feedback');
select pg_temp.as_(pg_temp.u(1));
select public.give_feedback((select id from public.pool_seats where business_id = '00000000-0000-0000-0000-000000000201'),
  '{"delivery": 5, "support": 4}', 'Set up in a day');
select pg_temp.as_(pg_temp.u(2));
select public.give_feedback((select id from public.pool_seats where business_id = '00000000-0000-0000-0000-000000000202'),
  '{"delivery": 2}', 'Slow to reply', false);
select pg_temp.as_('00000000-0000-0000-0000-000000000901');
select is(public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') -> 'member_quotes',
  '[{"text": "Set up in a day", "business_type": null, "town": "Leeds", "tone": "good"}]'::jsonb,
  'only quotes members chose to show, with no names or ids');
select pg_temp.as_(pg_temp.u(1));
select public.set_feedback_visibility((select id from public.pool_seats where business_id = '00000000-0000-0000-0000-000000000201'), false);
select pg_temp.as_('00000000-0000-0000-0000-000000000901');
select is(jsonb_array_length(public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') -> 'member_quotes'), 0,
  'a member can hide their quote at any time');
select pg_temp.as_(pg_temp.u(1));
select public.give_feedback((select id from public.pool_seats where business_id = '00000000-0000-0000-0000-000000000201'),
  '{"delivery": 5}', 'Set up in a day, edited');
select pg_temp.as_('00000000-0000-0000-0000-000000000901');
select is(jsonb_array_length(public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') -> 'member_quotes'), 0,
  'editing feedback without the switch keeps it off');
select pg_temp.as_(pg_temp.u(2));
select throws_ok($$ select public.set_feedback_visibility((select id from public.pool_seats where business_id = '00000000-0000-0000-0000-000000000201'), true) $$,
  'P0001', 'NOT_FOUND', 'only the author changes the switch');
select pg_temp.as_('00000000-0000-0000-0000-000000000901');

-- Pools and members
select is((public.vendor_pools('00000000-0000-0000-0000-00000000a000') #>> '{pools,0,seats_now}')::int, 3, 'pool shows 3 seats');
select is(public.vendor_pools('00000000-0000-0000-0000-00000000a000') #>> '{pools,0,label}', 'Pool 1 · Leeds', 'pool label uses the town');
select is(jsonb_array_length(public.vendor_pools('00000000-0000-0000-0000-00000000a000') #> '{products,0,tiers}'), 3,
  'products carry their tiers');
select ok(public.pool_members((select id from pool1)) #>> '{0,setup_due_at}' is not null, 'vendors see when set-up is due');
select pg_temp.as_(pg_temp.u(2));
select ok(public.pool_members((select id from pool1)) #>> '{0,setup_due_at}' is null, 'members do not see set-up dates');

-- Payouts
select pg_temp.as_('00000000-0000-0000-0000-000000000902');
select ok((public.vendor_payouts('00000000-0000-0000-0000-00000000a000') #>> '{held_until_delivery,amount_minor}')::bigint > 0,
  'money waiting for set-up shows as held until delivery');
select is(public.vendor_payouts('00000000-0000-0000-0000-00000000a000') #>> '{bank,last4}', '1234', 'payouts show the bank last 4');

-- Money figures are for owner and finance only
select pg_temp.as_('00000000-0000-0000-0000-000000000901');
select ok(public.vendor_settings('00000000-0000-0000-0000-00000000a000') -> 'bank' = 'null'::jsonb, 'support does not see the bank');
select ok(not (public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') -> 'todos' @> '[{"kind": "confirm_setup"}]'
           and (public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') #>> '{todos,0,amount_minor}') is not null)
          and public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') -> 'next_payouts' = '[]'::jsonb,
  'support does not see payout amounts');
select pg_temp.as_('00000000-0000-0000-0000-000000000902');
select is(public.vendor_settings('00000000-0000-0000-0000-00000000a000') #>> '{bank,last4}', '1234', 'finance sees the bank');

-- Settings
select is(public.vendor_settings('00000000-0000-0000-0000-00000000a000') #>> '{team,0,full_name}', 'Vera Vendor', 'settings list the team');

-- Vetting requests: staff ask, vendors see
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
select throws_ok($$ select public.request_vetting_info('00000000-0000-0000-0000-00000000a000', 'test_login', 'Add a test login') $$,
  'P0001', 'WRONG_STATE', 'no requests once vetting is decided');
reset role;
update public.vetting_applications set decided_at = null, stage = 'product_review';
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
insert into ids select 'req', (public.request_vetting_info('00000000-0000-0000-0000-00000000a000', 'test_login', 'Add a test login') ->> 'request_id')::uuid;
select pg_temp.as_('00000000-0000-0000-0000-000000000900');
select is(public.vendor_vetting_status('00000000-0000-0000-0000-00000000a000') #>> '{requests,0,title}', 'Add a test login',
  'the vendor sees the staff request');
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
select is(public.resolve_vetting_request((select v from ids where k = 'req')) ->> 'ok', 'true', 'staff resolve the request');
select pg_temp.as_('00000000-0000-0000-0000-000000000900');
select is(jsonb_array_length(public.vendor_vetting_status('00000000-0000-0000-0000-00000000a000') -> 'requests'), 0,
  'a resolved request disappears');
reset role;
update public.vetting_applications set decided_at = now() - interval '200 days', stage = 'approved';
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-000000000900');
select is(public.vendor_vetting_status('00000000-0000-0000-0000-00000000a000') #>> '{stages,4,status}', 'done',
  'an approved vendor sees every stage done');

-- Deleting an account takes the comment off the vendor's dashboard
reset role;
update public.member_feedback set visible_to_vendor = true;
update public.pool_seats set status = 'cancelled' where business_id = '00000000-0000-0000-0000-000000000201';
set local role authenticated;
select pg_temp.as_(pg_temp.u(1));
select public.delete_account();
reset role;
select ok((select comment is null and not visible_to_vendor from public.member_feedback f join public.pool_seats s on s.id = f.seat_id
            where s.business_id = '00000000-0000-0000-0000-000000000201'), 'a deleted account''s comment is removed and hidden');

select * from finish();
rollback;
