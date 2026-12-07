-- Vendor portal follow-ups: dashboard tip on object area scores, dispute amounts, vendor notices.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(10);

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

reset role;
select is((select count(*)::int from private.outbox where kind = 'pool.question' and vendor_id = '00000000-0000-0000-0000-00000000a000'),
  1, 'a member question tells the vendor team');

-- A published report stores area scores as objects; the dashboard tip still works.
insert into public.inspections (vendor_id, quarter, status, period_from, period_to, area_scores)
  select '00000000-0000-0000-0000-00000000a000', '2026-Q3', 'published', now() - interval '90 days', now(),
         (select jsonb_object_agg(w.key, jsonb_build_object('weight', w.value::int, 'ai', 1, 'inspector', 2))
            from jsonb_each_text(private.inspection_weights()) w);
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-000000000900');
select lives_ok($$ select public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') $$, 'the dashboard reads object area scores');
select ok(public.vendor_dashboard('00000000-0000-0000-0000-00000000a000') #>> '{next_grade,tip}' like 'Most points to gain:%', 'and gives a tip');

-- A member reports a problem: the vendor sees the refundable maximum and the currency.
select pg_temp.as_(pg_temp.u(2));
select public.report_problem((select id from public.pool_seats where business_id = '00000000-0000-0000-0000-000000000202' limit 1),
  'not_delivered', 'Setup never happened', 'refund_this_month');
select pg_temp.as_('00000000-0000-0000-0000-000000000900');
select is(public.vendor_disputes('00000000-0000-0000-0000-00000000a000') #>> '{0,currency}', 'GBP', 'disputes show the currency');
select ok((public.vendor_disputes('00000000-0000-0000-0000-00000000a000') #>> '{0,refundable_minor}')::bigint
            >= (public.vendor_disputes('00000000-0000-0000-0000-00000000a000') #>> '{0,held_minor}')::bigint
          and (public.vendor_disputes('00000000-0000-0000-0000-00000000a000') #>> '{0,refundable_minor}')::bigint > 0,
  'refundable_minor is the member-paid maximum, not the vendor share');

-- A paid payout tells the vendor team.
reset role;
insert into public.payouts (id, vendor_id, gross_minor, amount_minor, currency, status, scheduled_for)
  values ('00000000-0000-0000-0000-00000000c000', '00000000-0000-0000-0000-00000000a000', 5000, 5000, 'GBP', 'sent', current_date);
select private.payout_result('00000000-0000-0000-0000-00000000c000', true, 'tr_test');
select is((select payload ->> 'amount_minor' from private.outbox where kind = 'payout.sent'), '5000', 'a sent payout tells the vendor');


-- Payout notices go to owner and finance, never support.
insert into private.outbox (kind, vendor_id, payload)
  values ('payout.scheduled', '00000000-0000-0000-0000-00000000a000', '{"amount_minor": 5000}');
select private.fanout_outbox();
select is((select array_agg(user_id order by user_id)::text from public.notifications where kind = 'payout.scheduled'),
  '{00000000-0000-0000-0000-000000000900,00000000-0000-0000-0000-000000000902}', 'payout.scheduled goes to owner and finance only');
select is((select count(*)::int from public.notifications where kind = 'payout.sent'
            and user_id = '00000000-0000-0000-0000-000000000901'), 0, 'support gets no payout notice');
select is((select count(*)::int from public.notifications where kind = 'payout.sent'
            and user_id in ('00000000-0000-0000-0000-000000000900', '00000000-0000-0000-0000-000000000902')), 2,
  'owner and finance get the payout notice');
select is((select count(*)::int from public.notifications where kind = 'pool.question'
            and user_id = '00000000-0000-0000-0000-000000000901'), 1, 'support still hears about questions');

select * from finish();
rollback;
