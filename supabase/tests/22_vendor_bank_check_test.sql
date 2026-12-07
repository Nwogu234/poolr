-- Vendor bank check (Confirmation of Payee): number in Vault, staff reveal and
-- record, tied to the current bank, and the payout gate.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(33);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-000000000900', 'owner@vendor.test'),
  ('00000000-0000-0000-0000-000000000901', 'support@vendor.test'),
  ('00000000-0000-0000-0000-0000000000a1', 'ada@test.local'),
  ('00000000-0000-0000-0000-0000000000a2', 'bo@test.local'),
  ('00000000-0000-0000-0000-0000000000a3', 'cy@test.local');
insert into public.staff (user_id, role, display_name) values
  ('00000000-0000-0000-0000-0000000000a1', 'admin', 'Ada'), ('00000000-0000-0000-0000-0000000000a2', 'admin', 'Bo'),
  ('00000000-0000-0000-0000-0000000000a3', 'inspector', 'Cy');
insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id)
  select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff;
insert into public.vendors (id, business_name, country_code, company_number, status, created_by)
  values ('00000000-0000-0000-0000-00000000a000', 'Brightly Ltd', 'GB', '11111111', 'vetting', '00000000-0000-0000-0000-000000000900');
insert into public.vendor_members values
  ('00000000-0000-0000-0000-00000000a000', '00000000-0000-0000-0000-000000000900', 'owner'),
  ('00000000-0000-0000-0000-00000000a000', '00000000-0000-0000-0000-000000000901', 'support');
insert into private.vendor_payment_accounts (vendor_id, stripe_account_id) values ('00000000-0000-0000-0000-00000000a000', 'acct_test');
select private.vendor_bank_seen('acct_test', 'fp_one', 'Monzo', '5678', 'Brightly Ltd');
select private.store_bank_check_number('00000000-0000-0000-0000-00000000a000', 'fp_one', '040004', '12345678', '00000000-0000-0000-0000-000000000900');
select throws_ok($$ select private.store_bank_check_number('00000000-0000-0000-0000-00000000a000', 'fp_other', '040004', '12345678', '00000000-0000-0000-0000-000000000900') $$,
  'P0001', 'BANK_CHANGED', 'a number is only kept for the current bank');

create function pg_temp.as_(p_id text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated', 'session_id', 'test-session',
    'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
create temp table ids (k text primary key, v uuid);
grant all on ids to authenticated;
grant execute on all functions in schema pg_temp to authenticated;
set local role authenticated;

select pg_temp.as_('00000000-0000-0000-0000-000000000900');
select is(public.vendor_bank_check_status('00000000-0000-0000-0000-00000000a000') ->> 'status', 'needed', 'the owner sees the check is needed');
select is((public.vendor_bank_check_status('00000000-0000-0000-0000-00000000a000') ->> 'number_on_file')::boolean, true,
  'and that the number is on file');
select ok(public.vendor_bank_check_status('00000000-0000-0000-0000-00000000a000') ->> 'account_number' is null, 'but never the number');
select throws_ok($$ select public.reveal_vendor_bank_for_check('00000000-0000-0000-0000-00000000a000') $$, 'P0001', 'NOT_ALLOWED',
  'vendors cannot reveal the number');
select pg_temp.as_('00000000-0000-0000-0000-000000000901');
select throws_ok($$ select public.vendor_bank_check_status('00000000-0000-0000-0000-00000000a000') $$, 'P0001', 'NOT_ALLOWED',
  'support people do not see bank status');
select pg_temp.as_('00000000-0000-0000-0000-0000000000a3');
select throws_ok($$ select public.reveal_vendor_bank_for_check('00000000-0000-0000-0000-00000000a000') $$, 'P0001', 'NOT_ALLOWED',
  'inspectors cannot reveal the number');

select is(public.vendor_bank_check_status('00000000-0000-0000-0000-00000000a000') ->> 'last4', null,
  'staff below finance see the status only');

select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
insert into ids select 'c1', (public.reveal_vendor_bank_for_check('00000000-0000-0000-0000-00000000a000') ->> 'check_id')::uuid;
select is(public.reveal_vendor_bank_for_check('00000000-0000-0000-0000-00000000a000') ->> 'account_number', '12345678',
  'finance or admin see the number for the check');
select is(public.reveal_vendor_bank_for_check('00000000-0000-0000-0000-00000000a000') ->> 'check_id', (select v::text from ids where k = 'c1'),
  'the same open check for the same bank');
select throws_ok($$ select public.reveal_vendor_bank_for_check('00000000-0000-0000-0000-00000000a000') $$, 'P0001', 'RATE_LIMITED',
  'at most three views per bank account');
select is(public.bank_checks_needed() #>> '{0,open_check_id}', (select v::text from ids where k = 'c1'),
  'finance and admin see the open check and its views');
select throws_ok($$ select public.record_vendor_bank_check((select v from ids where k = 'c1'), 'probably') $$, 'P0001', 'INVALID_INPUT',
  'only the four bank answers');

-- The vendor changes bank before the answer is recorded.
reset role;
select private.vendor_bank_seen('acct_test', 'fp_two', 'Starling', '9999', 'Brightly Ltd');
select is((select count(*)::int from private.vendor_bank_check_numbers), 0, 'a bank change drops the old number');
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
select throws_ok($$ select public.record_vendor_bank_check((select v from ids where k = 'c1'), 'match') $$, 'P0001', 'BANK_CHANGED',
  'a result cannot be recorded for the old bank');

reset role;
select private.store_bank_check_number('00000000-0000-0000-0000-00000000a000', 'fp_two', '608371', '87659999', '00000000-0000-0000-0000-000000000900');
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
insert into ids select 'c2', (public.reveal_vendor_bank_for_check('00000000-0000-0000-0000-00000000a000') ->> 'check_id')::uuid;
select is(public.record_vendor_bank_check((select v from ids where k = 'c2'), 'match', 'BRIGHTLY LTD') ->> 'payouts_allowed', 'true',
  'a match is recorded');
select is(public.vendor_bank_check_status('00000000-0000-0000-0000-00000000a000') ->> 'status', 'match', 'staff see the match');
select throws_ok($$ select public.reveal_vendor_bank_for_check('00000000-0000-0000-0000-00000000a000') $$, 'P0001', 'WRONG_STATE',
  'no more views once checked');

reset role;
select is((select count(*)::int from vault.secrets where name like 'vendor_bank_check_%'), 0, 'recording deletes the number from Vault');
select is((select count(*)::int from private.outbox where kind = 'staff.bank_check_recorded'), 2, 'every admin is told');
select ok(not exists (select 1 from private.outbox where kind like '%bank_check%' and payload::text like '%87659999%'),
  'the number is in no notice');
select ok(not exists (select 1 from private.audit_log where detail::text like '%87659999%' or detail::text like '%12345678%'),
  'or in the audit log');

-- Payout gate: a match, and no bank-change pause.
select is((select count(*)::int from private.bank_payouts_due()), 0, 'no bank payout during the bank-change pause');
update private.vendor_payment_accounts set bank_changed_at = now() - interval '10 days';
select is((select count(*)::int from private.bank_payouts_due()), 1, 'payouts open with a match and no pause');
select is(private.start_bank_payout('00000000-0000-0000-0000-00000000a000', 'fp_one', 'ba_1', 5000, 'gbp'), null,
  'never to a bank other than the checked one');
insert into ids select 'bp', private.start_bank_payout('00000000-0000-0000-0000-00000000a000', 'fp_two', 'ba_2', 5000, 'gbp');
select is(private.bank_payout_seen('acct_test', 'po_ours', (select v::text from ids where k = 'bp')), true,
  'payout.created for our payout saves the Stripe id');
select is(private.bank_payout_seen('acct_test', 'po_theirs', null), false, 'a payout we did not make is flagged');
select is((select count(*)::int from private.outbox where kind = 'staff.unexpected_payout'), 2, 'and every admin is alerted');
select private.bank_payout_status('po_unknown', 'paid');
select is((select count(*)::int from private.outbox where kind = 'staff.unexpected_payout'), 4, 'payout.paid with no row alerts too');
select private.vendor_bank_seen('acct_test', 'fp_three', 'Barclays', '1111', 'Brightly Ltd');
select is((select count(*)::int from private.bank_payouts_due()), 0, 'a new bank needs a new check');

-- Stripe onboarding link flag: false with no row, first time kept.
select is(private.connect_link_made('00000000-0000-0000-0000-00000000ffff'), false, 'no account means no link');
select private.mark_connect_link('00000000-0000-0000-0000-00000000a000');
update private.vendor_payment_accounts set stripe_link_at = stripe_link_at - interval '1 day';
select private.mark_connect_link('00000000-0000-0000-0000-00000000a000');
select ok((select stripe_link_at < now() - interval '23 hours' from private.vendor_payment_accounts), 'the first link time is kept');
select is(private.connect_link_made('00000000-0000-0000-0000-00000000a000'), true, 'and the link is known');

select * from finish();
rollback;
