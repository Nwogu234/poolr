-- Inspections: schedule, Claude draft, inspector scores, sign-off, vendor reply, publish, grade and fee.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(24);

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
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000a1', 'sam@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a1', 'inspector', 'Sam');
insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id) select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff on conflict do nothing;  -- staff sign-in done (migration 0017)
update public.pool_seats set received_at = now();
create temp table t (i uuid, q text);
insert into t values (null, to_char(now(), 'YYYY') || '-Q' || to_char(now(), 'Q'));
grant select, update on t to authenticated, anon;
create function pg_temp.as_vendor() returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-000000000900', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
create function pg_temp.as_staff() returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000a1', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
create function pg_temp.draft(d int, r int, di int, f int, re int, l int) returns jsonb language sql as $$
  select jsonb_build_object('area_scores', jsonb_build_object('delivery', d, 'renewals', r, 'disputes', di, 'feedback', f,
    'responsiveness', re, 'listing', l), 'summary', 'Delivers reliably; replies are slow.',
    'strengths', jsonb_build_array('Every setup on time.'), 'improvements', jsonb_build_array('First replies take 22 hours.'),
    'evidence', jsonb_build_object('delivery', '3 setups'));
$$;
grant execute on all functions in schema pg_temp to authenticated, anon;
create function pg_temp.vid() returns uuid language sql as $$ select '00000000-0000-0000-0000-00000000a000'::uuid $$;

set local role authenticated;
select pg_temp.as_vendor();
select throws_ok($$ select public.schedule_inspection(pg_temp.vid(), (select q from t)) $$, 'P0001', 'NOT_ALLOWED', 'vendors cannot schedule');
select pg_temp.as_staff();
update t set i = (public.schedule_inspection(pg_temp.vid(), (select q from t)) ->> 'inspection_id')::uuid;
select isnt((select i from t), null, 'an inspector schedules the quarter');
select throws_ok($$ select public.schedule_inspection(pg_temp.vid(), (select q from t)) $$, 'P0001', 'WRONG_STATE', 'once per quarter');
reset role;
select is((select (metrics ->> 'setups_on_time')::int from public.inspections), 3, 'metrics: setups on time');
select is((select count(*) from private.outbox where kind = 'inspection.draft'), 1::bigint, 'Claude draft queued');
select throws_ok($$ select private.save_inspection_draft((select i from t), pg_temp.draft(30, 17, 14, 11, 5, 3)) $$,
  'P0001', 'INVALID_INPUT', 'scores cannot exceed an area''s weight');
select private.save_inspection_draft((select i from t), pg_temp.draft(24, 17, 14, 11, 5, 3));
select is((select score || ' ' || grade from public.inspections), '74 good', 'draft scored 74, Good');
set local role authenticated;
select pg_temp.as_vendor();
select is((select count(*) from public.inspections), 0::bigint, 'vendors cannot see a draft under review');
select pg_temp.as_staff();
select is(public.save_inspection((select i from t), '{"delivery": 24, "renewals": 17, "disputes": 14, "feedback": 11, "responsiveness": 8, "listing": 3}',
  'Delivers reliably; replies are slow.', array['Every setup on time.'], array['First replies take 22 hours.']) ->> 'score', '77',
  'the inspector changes a score');
select throws_ok($$ select public.sign_off_inspection((select i from t), true, true, false) $$, 'P0001', 'INVALID_INPUT',
  'every check must be confirmed');
select is(public.sign_off_inspection((select i from t), true, true, true) ->> 'status', 'sent_to_vendor', 'signed off and sent');
set local role anon;
select set_config('request.jwt.claims', '', true);
select throws_ok($$ select public.inspection_report(pg_temp.vid()) $$, 'P0001', 'NOT_FOUND', 'nothing public before publishing');
set local role authenticated;
select pg_temp.as_staff();
select throws_ok($$ select public.publish_inspection((select i from t)) $$, 'P0001', 'WRONG_STATE', 'the vendor''s reply window comes first');
select pg_temp.as_vendor();
select is((select count(*) from public.inspections), 1::bigint, 'the vendor sees the draft report');
select public.reply_inspection((select i from t), 'missing_context', 'Six slow replies were over the bank holiday.', '{}', false);
select pg_temp.as_staff();
select is(public.publish_inspection((select i from t)) ->> 'status', 'published', 'published after reading the reply');
reset role;
select is((select grade::text || ' ' || score from public.vendors where id = pg_temp.vid()), 'good 77', 'vendor grade and score updated');
set local role anon;
select is(public.inspection_report(pg_temp.vid()) ->> 'vendor_reply', null, 'reply hidden unless the vendor chose to show it');
select is(public.inspection_report(pg_temp.vid()) -> 'areas' -> 'responsiveness' ->> 'score', '8', 'public report shows area scores');
reset role;

-- Claude job retries are capped; staff are told -----------------------------------
insert into private.outbox (kind, payload) select 'inspection.draft', jsonb_build_object('inspection_id', i) from t;
create temp table job as select max(id) as id from private.outbox where kind = 'inspection.draft';
update private.outbox set sent_at = now() where kind = 'inspection.draft' and id <> (select id from job);
select private.claim_ai_jobs(5);
select private.retry_ai_job((select id from job), 'schema mismatch');
select is((select count(*) from private.claim_ai_jobs(5)), 0::bigint, 'a failed job waits before its retry');
update private.outbox set next_attempt_at = now() - interval '1 second' where id = (select id from job);
select private.claim_ai_jobs(5);
select private.retry_ai_job((select id from job), 'schema mismatch');
update private.outbox set next_attempt_at = now() - interval '1 second' where id = (select id from job);
select private.claim_ai_jobs(5);
select private.retry_ai_job((select id from job), 'schema mismatch');
select ok((select failed_at is not null and attempts = 3 from private.outbox where id = (select id from job)), 'gives up after 3 tries');
select is((select count(*) from private.outbox where kind = 'staff.ai_failed'), 1::bigint, 'staff are told to score it by hand');

-- Outstanding lowers the fee; Inadequate pauses new pools ----------------------
update public.inspections set quarter = '2020-Q1';
set local role authenticated;
select pg_temp.as_staff();
update t set i = (public.schedule_inspection(pg_temp.vid(), (select q from t)) ->> 'inspection_id')::uuid;
reset role;
select private.save_inspection_draft((select i from t), pg_temp.draft(25, 20, 15, 14, 14, 9));
set local role authenticated;
select pg_temp.as_staff();
select public.sign_off_inspection((select i from t), true, true, true);
select pg_temp.as_vendor();
select public.accept_inspection((select i from t));
reset role;
select is((select fee_bps from public.vendor_terms), 700, 'Outstanding: lower fee');
update public.inspections set quarter = '2020-Q2' where id = (select i from t);
set local role authenticated;
select pg_temp.as_staff();
update t set i = (public.schedule_inspection(pg_temp.vid(), (select q from t)) ->> 'inspection_id')::uuid;
select is(public.save_inspection((select i from t), '{"delivery": 5, "renewals": 5, "disputes": 5, "feedback": 5, "responsiveness": 5, "listing": 5}',
  'Scored by hand.', array['Some setups done.'], array['Most setups late.']) ->> 'grade', 'inadequate', 'an inspector can score by hand without a Claude draft');
select public.sign_off_inspection((select i from t), true, true, true);
reset role;
update public.inspections set vendor_reply_due = now() - interval '1 minute' where id = (select i from t);
select private.publish_due_inspections();
select is((select status::text from public.products where id = '00000000-0000-0000-0000-00000000b000'), 'paused',
  'Inadequate (published when the window ends): new pools paused');

select * from finish();
rollback;
