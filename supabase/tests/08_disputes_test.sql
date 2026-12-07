-- Dispute Lab: reports, holds, vendor fixes, Poolr decisions, refunds, strikes, removal, feedback.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(49);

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
reset role;
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000a1', 'admin@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a1', 'inspector', 'Sam');
insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id) select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff on conflict do nothing;  -- staff sign-in done (migration 0017)
insert into private.vendor_payment_accounts (vendor_id, stripe_account_id) values ('00000000-0000-0000-0000-00000000a000', 'acct_1');
update public.vendor_terms set payouts_enabled = true, first_delivery_at = now() - interval '200 days';
update public.charges set status = 'succeeded', paid_at = now() - interval '10 days';
update public.pool_seats set received_at = now() - interval '9 days';
update public.rules set value = to_jsonb(extract(isodow from current_date)::int) where key = 'grade.default_payout_weekday';
create temp table t as select
  (select id from public.pool_seats where business_id = '00000000-0000-0000-0000-000000000201') as seat1,
  (select id from public.pool_seats where business_id = '00000000-0000-0000-0000-000000000202') as seat2,
  (select id from public.pool_seats where business_id = '00000000-0000-0000-0000-000000000203') as seat3,
  (select id from public.charges where business_id = '00000000-0000-0000-0000-000000000201') as charge1,
  null::uuid as d;
grant select, update on t to authenticated;
create function pg_temp.as_vendor() returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-000000000900', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
create function pg_temp.as_staff() returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000a1', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
-- open, escalate and decide a case on a seat as user i (for strikes)
create function pg_temp.upheld_case(i int, seat uuid) returns jsonb language plpgsql as $$
declare v uuid;
begin
  perform pg_temp.as_user(i);
  v := (public.report_problem(seat, 'not_delivered', 'Setup never happened', 'refund_this_month') ->> 'dispute_id')::uuid;
  perform pg_temp.as_vendor();
  perform public.respond_dispute(v, 'ask_poolr', 'Please decide');
  perform pg_temp.as_staff();
  return public.decide_dispute(v, 'upheld', 'refund_this_month', 0, true, 'Setup was late.');
end $$;
grant execute on all functions in schema pg_temp to authenticated;

-- Reporting -------------------------------------------------------------------
set local role authenticated;
select pg_temp.as_user(1);
select throws_ok($$ select public.report_problem((select seat1 from t), 'charged_wrongly', 'card 4242 4242 4242 4242', 'refund_this_month') $$,
  'P0001', 'COMMENT_HAS_PAYMENT_DETAILS', 'C5: no card numbers in a problem report');
select throws_ok($$ select public.report_problem((select seat1 from t), 'charged_wrongly', 'x', 'refund_this_month',
  array['00000000-0000-0000-0000-000000000102/proof.pdf']) $$, 'P0001', 'INVALID_INPUT', 'only your own uploads as evidence');
update t set d = (public.report_problem((select seat1 from t), 'charged_wrongly', 'Charged for 6 payslips, plan covers 5',
  'refund_this_month', array['00000000-0000-0000-0000-000000000101/invoice-nov.pdf']) ->> 'dispute_id')::uuid;
select isnt((select d from t), null, 'a member reports a problem');
select throws_ok($$ select public.report_problem((select seat1 from t), 'poor_support', 'again', 'refund_this_month') $$,
  'P0001', 'WRONG_STATE', 'one open problem per seat');
select throws_ok($$ select public.escalate_dispute((select d from t)) $$, 'P0001', 'WRONG_STATE', 'the vendor gets time to reply first');
select is((select count(*) from public.dispute_events where dispute_id = (select d from t)), 2::bigint, 'report and hold notice in the thread');
select pg_temp.as_user(7);
select is((select count(*) from public.disputes), 0::bigint, 'other businesses cannot see the case');
reset role;
select ok((select held from public.charges where id = (select charge1 from t)), 'only that seat''s payment is held');
select ok(not (select held from public.charges where business_id = '00000000-0000-0000-0000-000000000202'), 'others pay as normal');
select ok((select vendor_reply_due > now() + interval '1 day' from public.disputes where id = (select d from t)), 'vendor reply due in working days');

-- Vendor refunds and closes ----------------------------------------------------
set local role authenticated;
select pg_temp.as_vendor();
select throws_ok($$ select public.respond_dispute((select d from t), 'refund_and_close', 'Sorry', 999999) $$,
  'P0001', 'INVALID_INPUT', 'a refund cannot exceed the money on hold');
select is(public.respond_dispute((select d from t), 'refund_and_close', 'Sorry, our billing counted a leaver twice. Refunded.', 400) ->> 'status',
  'decided', 'the vendor refunds and closes');
reset role;
select ok((select resolved_by_vendor and not strike_given from public.disputes where id = (select d from t)), 'resolved by the vendor, never a strike');
select is((select source from public.refunds where charge_id = (select charge1 from t)), 'vendor_payout', 'refund comes from the vendor''s payout');
select is((select status::text from public.charges where id = (select charge1 from t)), 'partially_refunded', 'charge marked partly refunded');
select ok(not (select held from public.charges where id = (select charge1 from t)), 'the hold is released');
select is(private.build_payouts(), 1, 'payout built');
select is((select i.vendor_minor from public.payout_items i where i.charge_id = (select charge1 from t)),
  (select vendor_minor - 400 from public.charges where id = (select charge1 from t)), 'vendor is paid its share less the refund');

-- Poolr decides ----------------------------------------------------------------
set local role authenticated;
select pg_temp.as_user(2);
update t set d = (public.report_problem((select seat2 from t), 'not_as_described', 'Phishing filter is now an add-on', 'give_what_promised') ->> 'dispute_id')::uuid;
select pg_temp.as_vendor();
select is(public.respond_dispute((select d from t), 'ask_poolr', 'It was always an add-on') ->> 'status', 'escalated', 'vendor asks Poolr to decide');
reset role;
select is((select count(*) from private.outbox where kind = 'dispute.ai_review'), 1::bigint, 'Claude review is queued');
insert into public.dispute_events (dispute_id, actor_role, body) select d, 'ai', 'Recommend: partly upheld' from t;
set local role authenticated;
select pg_temp.as_user(2);
select is((select count(*) from public.dispute_events where actor_role = 'ai'), 0::bigint, 'members never see Claude''s notes');
select pg_temp.as_vendor();
select throws_ok($$ select public.decide_dispute((select d from t), 'upheld', null, 0, false, 'x') $$, 'P0001', 'NOT_ALLOWED',
  'vendors cannot decide');
select pg_temp.as_staff();
select is((select count(*) from public.dispute_events where actor_role = 'ai'), 1::bigint, 'staff see Claude''s notes');
select throws_ok($$ select public.decide_dispute((select d from t), 'not_upheld', null, 100, false, 'x') $$, 'P0001', 'INVALID_INPUT',
  'not upheld means no refund');
select is((public.dispute_decision_preview((select d from t), 'partly_upheld', 1000, true) ->> 'strike_number')::int, 1,
  'preview: this would be strike 1');
select is((public.decide_dispute((select d from t), 'partly_upheld', 'give_what_promised', 1000, true, 'Listing said included.') ->> 'refund_minor')::bigint,
  1000::bigint, 'partly upheld with a refund from the hold');
reset role;
select is((select strike_count from public.vendor_terms), 1, 'strike 1 recorded');
select is((select fee_bps from public.vendor_terms), 1000, 'strikes 1 and 2 are warnings: no fee change');

-- Strikes 2 and 3 --------------------------------------------------------------
set local role authenticated;
select pg_temp.upheld_case(3, (select seat3 from t));
select pg_temp.upheld_case(3, (select seat3 from t));
reset role;
select is((select strike_count from public.vendor_terms), 3, 'three strikes');
select is((select fee_bps from public.vendor_terms), 1200, 'from the 3rd strike: higher fee');
select ok((select penalty_until > now() + interval '5 months' and reserve_bps = 1000 from public.vendor_terms),
  'and a Protection Reserve for 6 months');
set local role authenticated;
select pg_temp.as_vendor();
select is(public.vendor_dispute_record('00000000-0000-0000-0000-00000000a000') ->> 'resolved_by_you', '1', 'record: resolved by you');

-- Member removal ---------------------------------------------------------------
select pg_temp.as_vendor();
update t set d = (public.request_member_removal((select seat2 from t), 'Abusive messages to our support team') ->> 'dispute_id')::uuid;
select pg_temp.as_staff();
select lives_ok($$ select public.decide_dispute((select d from t), 'upheld', null, 0, false, 'Messages confirmed.') $$, 'Poolr upholds a removal');
reset role;
select is((select status::text from public.pool_seats where id = (select seat2 from t)), 'removed', 'the member is removed');

-- C4: a dispute refund over the threshold that is rejected changes nothing --------
reset role;
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000a2', 'finance@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a2', 'finance', 'Fin');
insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id) select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff on conflict do nothing;  -- staff sign-in done (migration 0017)
update public.rules set value = '300' where key = 'refund.second_approval_minor' and country_code is null;
create temp table before as select
  (select status::text from public.charges where business_id = '00000000-0000-0000-0000-000000000203' order by created_at limit 1) as charge_status,
  (select sum(amount_minor) from public.payouts) as payouts_total,
  (select coalesce(sum(amount_minor), 0) from public.ledger_entries where account = 'vendor_reserve') as reserve;
set local role authenticated;
select pg_temp.as_user(3);
update t set d = (public.report_problem((select seat3 from t), 'charged_wrongly', 'Charged twice', 'refund_this_month') ->> 'dispute_id')::uuid;
select pg_temp.as_vendor();
select public.respond_dispute((select d from t), 'refund_and_close', 'Refunding', 400);
reset role;
select is((select status from public.refunds where dispute_id = (select d from t)), 'awaiting_approval', 'C4: over the threshold waits');
select is((select refund_minor from public.disputes where id = (select d from t)), 0::bigint, 'nothing counted as refunded yet');
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000a2', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
select public.decide_approval((select id from public.approval_requests where status = 'pending' limit 1), false);
reset role;
select ok((select charge_status = (select status::text from public.charges where business_id = '00000000-0000-0000-0000-000000000203' order by created_at limit 1)
             and payouts_total = (select sum(amount_minor) from public.payouts)
             and reserve = (select coalesce(sum(amount_minor), 0) from public.ledger_entries where account = 'vendor_reserve') from before),
  'rejected: charge, payouts and reserve unchanged');
select ok(exists (select 1 from public.dispute_events where dispute_id = (select d from t) and body like '%not approved%'),
  'the case says the refund was not approved');

-- Evidence bucket ---------------------------------------------------------------
grant select, insert on storage.objects to authenticated;
set local role authenticated;
select pg_temp.as_user(1);
select lives_ok($$ insert into storage.objects (bucket_id, name) values ('evidence', '00000000-0000-0000-0000-000000000101/invoice-nov.pdf') $$,
  'members upload under their own folder');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('evidence', '00000000-0000-0000-0000-000000000102/x.pdf') $$,
  '42501', null, 'not into someone else''s folder');
select pg_temp.as_vendor();
select is((select count(*) from storage.objects where bucket_id = 'evidence'), 1::bigint, 'the vendor on the case can read cited evidence');
select pg_temp.as_user(7);
select is((select count(*) from storage.objects where bucket_id = 'evidence'), 0::bigint, 'others cannot');

-- Feedback, withdrawal and upkeep ----------------------------------------------
set local role authenticated;
select pg_temp.as_user(1);
select is(public.give_feedback((select seat1 from t), '{"delivery": 4, "support": 5}', 'Good onboarding') ->> 'ok', 'true', 'private feedback');
select throws_ok($$ select public.give_feedback((select seat1 from t), '{"delivery": 9}') $$, 'P0001', 'INVALID_INPUT', 'ratings are 1 to 5');
select pg_temp.as_vendor();
select is((select count(*) from public.member_feedback), 0::bigint, 'vendors never see individual feedback');
select pg_temp.as_user(1);
update t set d = (public.report_problem((select seat1 from t), 'poor_support', 'No reply for a week', 'give_what_promised') ->> 'dispute_id')::uuid;
select is(public.withdraw_dispute((select d from t)) ->> 'status', 'withdrawn', 'a member withdraws');
update t set d = (public.report_problem((select seat1 from t), 'not_delivered', 'Never set up', 'leave_free') ->> 'dispute_id')::uuid;
select pg_temp.as_vendor();
select public.respond_dispute((select d from t), 'offer', 'Sorry, you can leave free', null, 'leave_free');
select pg_temp.as_user(1);
select is(public.accept_vendor_offer((select d from t)) ->> 'status', 'decided', 'member accepts leaving free');
reset role;
select ok((select status = 'left' from public.pool_seats where id = (select seat1 from t))
  and exists (select 1 from public.ledger_entries where account = 'leaver_fund' and reason like 'upheld problem%' and amount_minor > 0),
  'rule 6: leaves free, the vendor funds the others'' price');
update public.strikes set expires_at = now() - interval '1 minute';
update public.vendor_terms set penalty_until = now() - interval '1 minute';
select private.strike_upkeep();
select ok((select strike_count = 0 and fee_bps = 1000 and penalty_until is null from public.vendor_terms),
  'strikes expire after clean months and the fee returns');

select * from finish();
rollback;
