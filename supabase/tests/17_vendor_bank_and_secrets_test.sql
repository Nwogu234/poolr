-- Vendor bank details, bank-change pause, and the reviewer test login in Vault.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(19);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-000000000900', 'owner@vendor.test'),
  ('00000000-0000-0000-0000-000000000901', 'support@vendor.test'),
  ('00000000-0000-0000-0000-0000000000a1', 'staff@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a1', 'admin', 'Ada');
do $$ begin  -- staff sign-in (migration 0017) once it is on main
  if to_regclass('private.staff_signins') is not null then
    execute $q$insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id)
      select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff$q$;
  end if;
end $$;
insert into public.vendors (id, business_name, country_code, company_number, status, created_by)
  values ('00000000-0000-0000-0000-00000000a000', 'Brightly Ltd', 'GB', '11111111', 'vetting', '00000000-0000-0000-0000-000000000900');
insert into public.vendor_members values
  ('00000000-0000-0000-0000-00000000a000', '00000000-0000-0000-0000-000000000900', 'owner'),
  ('00000000-0000-0000-0000-00000000a000', '00000000-0000-0000-0000-000000000901', 'support');
insert into public.vetting_applications (vendor_id, stage, submitted_at)
  values ('00000000-0000-0000-0000-00000000a000', 'product_review', now() - interval '2 days');
insert into private.vetting_requests (vendor_id, kind, title, created_by)
  values ('00000000-0000-0000-0000-00000000a000', 'test_login', 'Add a test login', '00000000-0000-0000-0000-0000000000a1');

-- Bank details from Stripe (service role): only a different bank counts as a change
select private.set_vendor_stripe_account('00000000-0000-0000-0000-00000000a000', 'acct_test');
select is(private.vendor_bank_seen('acct_test', 'fp1', 'Monzo', '1234', 'BRIGHTLY LIMITED') ->> 'name_matches', 'true',
  'holder name matching the company (Ltd = Limited) passes');
select ok(private.payouts_paused_until('00000000-0000-0000-0000-00000000a000') > now() + interval '2 days', 'a new bank pauses payouts');
select private.vendor_bank_seen('acct_test', 'fp1', 'Monzo', '1234', 'BRIGHTLY LIMITED');
select is((select count(*)::int from private.outbox where kind = 'vendor.bank_changed'), 1, 'the same bank seen twice tells the owner once');
select is(private.vendor_bank_seen('acct_test', 'fp2', 'Barclays', '9876', 'J Smith') ->> 'name_matches', 'false',
  'a personal name does not match the company');
select is((select count(*)::int from private.outbox where kind = 'vendor.bank_changed'), 2, 'a different bank a minute later is a new change');
select is((select bank_last4 from private.vendor_payment_accounts where stripe_account_id = 'acct_test'), '9876',
  'settings show the bank payouts go to');
select is(private.vendor_bank_seen('acct_other', 'fp3', 'X', '0000', 'Y'), null, 'events for unknown accounts change nothing');

create function pg_temp.as_(p_id text, p_fresh boolean default true) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated', 'session_id', 'test-session',
    'amr', json_build_array(json_build_object('method', 'otp',
      'timestamp', extract(epoch from now() - case when p_fresh then interval '0' else interval '1 hour' end)::bigint)))::text, true);
$$;
grant execute on all functions in schema pg_temp to authenticated;
set local role authenticated;

-- Test login
select pg_temp.as_('00000000-0000-0000-0000-000000000901');
select throws_ok($$ select public.set_vendor_test_login('00000000-0000-0000-0000-00000000a000', 'user: demo / pass: x') $$,
  'P0001', 'NOT_ALLOWED', 'only the vendor owner sets the test login');
select pg_temp.as_('00000000-0000-0000-0000-000000000900');
select throws_ok($$ select public.set_vendor_test_login('00000000-0000-0000-0000-00000000a000', 'card 4242 4242 4242 4242') $$,
  'P0001', 'INVALID_INPUT', 'card numbers are refused');
select throws_ok($$ select public.set_vendor_test_login('00000000-0000-0000-0000-00000000a000', repeat('x', 501)) $$,
  'P0001', 'INVALID_INPUT', 'the length is capped');
select is(public.set_vendor_test_login('00000000-0000-0000-0000-00000000a000', 'user: demo / pass: s3cret') ->> 'ok', 'true',
  'the owner saves a test login');
select is(public.vendor_test_login_status('00000000-0000-0000-0000-00000000a000') ->> 'saved', 'true', 'the vendor sees it is saved');
select ok(public.vendor_test_login_status('00000000-0000-0000-0000-00000000a000')::text !~ 's3cret', 'but never the value');
select throws_like($$ select * from private.vendor_secrets $$, '%permission denied%', 'the table is not reachable');
select throws_ok($$ select public.reveal_vendor_test_login('00000000-0000-0000-0000-00000000a000') $$,
  'P0001', 'NOT_ALLOWED', 'the vendor cannot reveal it');

-- Staff reveal: recent sign-in, audited
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1', false);
select throws_ok($$ select public.reveal_vendor_test_login('00000000-0000-0000-0000-00000000a000') $$,
  'P0001', 'REAUTH_REQUIRED', 'revealing needs a recent sign-in');
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
select is(public.reveal_vendor_test_login('00000000-0000-0000-0000-00000000a000') ->> 'value', 'user: demo / pass: s3cret',
  'staff reveal the test login');
reset role;
select is((select count(*)::int from private.audit_log where action = 'vendor.test_login_revealed'), 1, 'every reveal is audited');
select ok((select resolved_at is not null from private.vetting_requests where kind = 'test_login'), 'saving it closes the test-login request');

select * from finish();
rollback;
