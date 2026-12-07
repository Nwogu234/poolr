-- Vendor portal gaps: payouts details, dashboard counts, leave dates, inspector name, audit actor, alert de-dupe.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(14);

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

select pg_temp.as_('00000000-0000-0000-0000-000000000900');
select is((public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') ->> 'business_count')::int, 3, 'dashboard counts businesses');
select is((public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') ->> 'pool_count')::int, 1, 'and pools');
select ok(public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') -> 'todos' @> '[{"kind": "reply", "business_name": "Biz 1"}]',
  'a question to-do names the business');
select is(public.vendor_payouts('00000000-0000-0000-0000-00000000a000') #>> '{bank,cop_status}', 'no_bank', 'payouts show the bank check state');
select is((public.vendor_payouts('00000000-0000-0000-0000-00000000a000') ->> 'strike_count')::int, 0, 'and the strike count');
select is(public.vendor_payouts('00000000-0000-0000-0000-00000000a000') -> 'bank_payouts', '[]'::jsonb, 'and money sent on to the bank');
select ok(public.pool_members((select id from pool1)) -> 0 ? 'leaves_at', 'the vendor team sees leaves_at');
select pg_temp.as_(pg_temp.u(2));
select is(public.pool_members((select id from pool1)) #>> '{0,leaves_at}', null, 'members do not');
select pg_temp.as_('00000000-0000-0000-0000-000000000900');

reset role;
insert into public.inspections (vendor_id, quarter, status, period_from, period_to, inspector_id, published_at)
  values ('00000000-0000-0000-0000-00000000a000', '2026-Q3', 'published', now() - interval '90 days', now(),
          '00000000-0000-0000-0000-0000000000a1', now());
select ok(not (public.inspection_report('00000000-0000-0000-0000-00000000a000') ? 'inspector_name'), 'public reports never name staff');
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-000000000900');
select is(public.vendor_inspection_inspector((select id from public.inspections limit 1)) ->> 'inspector_name', 'Ada',
  'the vendor team sees the inspector name');
select pg_temp.as_(pg_temp.u(1));
select throws_ok($$ select public.vendor_inspection_inspector((select id from public.inspections limit 1)) $$, 'P0001', null,
  'members and other vendors do not');
reset role;
-- A held payout shows fixed wording, never the staff note.
insert into public.payouts (vendor_id, gross_minor, amount_minor, currency, status, scheduled_for, held, hold_reason)
  values ('00000000-0000-0000-0000-00000000a000', 100, 100, 'GBP', 'scheduled', current_date, true, 'suspected fraud, see Biz 2');
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-000000000900');
select is((select r ->> 'hold_reason' from jsonb_array_elements(public.vendor_payouts('00000000-0000-0000-0000-00000000a000') -> 'rows') r
            where (r ->> 'held')::boolean), 'Held by Poolr', 'hold reasons use fixed wording');
reset role;

select private.audit_for('00000000-0000-0000-0000-000000000900', 'vendor.stripe_dashboard_opened', 'vendor',
                         '00000000-0000-0000-0000-00000000a000');
select is((select actor::text from private.audit_log where action = 'vendor.stripe_dashboard_opened'),
  '00000000-0000-0000-0000-000000000900', 'edge-function audits name the person as actor');

select private.payout_schedule_reset('acct_test', 'daily');
select private.payout_schedule_reset('acct_test', 'daily');
select is((select count(*)::int from private.outbox where kind = 'staff.payout_schedule_reset'), 1,
  'one schedule alert per vendor in 10 minutes');

select * from finish();
rollback;
