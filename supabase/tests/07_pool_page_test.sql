-- Pool page: comments, invite by email, payment history, My Pools summary, invoice email.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(38);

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
update public.profiles set full_name = 'Aisha Okafor' where id = '00000000-0000-0000-0000-000000000101';
update public.businesses set name = 'Bright Dental Ltd' where id = '00000000-0000-0000-0000-000000000201';
update public.vendors set trading_name = 'Brightly';
create temp table t as select (select id from public.pools) as pool_id,
  (select id from public.pool_seats where business_id = '00000000-0000-0000-0000-000000000201') as seat1;
grant select on t to authenticated;
create function pg_temp.as_vendor() returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-000000000900', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
grant execute on all functions in schema pg_temp to authenticated;

-- Comments -------------------------------------------------------------------
select ok(not has_table_privilege('authenticated', 'public.pool_comments', 'select')
  and not has_table_privilege('anon', 'public.pool_comments', 'select'), 'comment tables are closed; read through pool_comments()');
set local role authenticated;
select pg_temp.as_user(1);
select lives_ok($$ select public.post_comment((select pool_id from t), 'Does the CRM include the email add-on?', null, true) $$,
  'a member asks a question');
select throws_ok($$ select public.post_comment((select pool_id from t), 'pay me on 4242 4242 4242 4242') $$,
  'P0001', 'COMMENT_HAS_PAYMENT_DETAILS', 'C5: card numbers are blocked in comments');
select throws_ok($$ select public.post_comment((select pool_id from t), '   ') $$, 'P0001', 'INVALID_INPUT', 'empty comments are refused');
select throws_ok($$ select public.post_poolr_notice((select pool_id from t), 'hello') $$, 'P0001', 'NOT_ALLOWED',
  'members cannot post Poolr notices');
select pg_temp.as_user(7);
select throws_ok($$ select public.post_comment((select pool_id from t), 'hi') $$, 'P0001', 'NOT_ALLOWED', 'a non-member cannot comment');
select throws_ok($$ select public.pool_comments((select pool_id from t)) $$, 'P0001', 'NOT_FOUND', 'a non-member cannot read comments');
reset role;
update public.pool_comments set created_at = now() - interval '3 hours';
alter table t add column q uuid;
update t set q = (select id from public.pool_comments where is_question);
set local role authenticated;
select pg_temp.as_vendor();
select lives_ok($$ select public.vendor_post_comment((select pool_id from t), 'Yes, it is included.',
  (select q from t)) $$, 'the vendor replies');
select throws_ok($$ select public.post_comment((select pool_id from t), 'hi') $$, 'P0001', 'NOT_ALLOWED',
  'the vendor cannot post as a member');
reset role;
select isnt((select answered_at from public.pool_comments where is_question), null, 'a vendor reply answers the question');
set local role authenticated;
select pg_temp.as_user(2);
create temp table pc as select public.pool_comments((select pool_id from t)) as j;
select is(jsonb_array_length((select j from pc) -> 'comments'), 2, 'members see the thread');
select is((select j from pc) ->> 'vendor_reply_hours', '3.0', 'typical vendor reply time in hours');
select is((select j from pc) -> 'comments' -> 0 ->> 'author_business_name', 'Brightly', 'newest first; vendor shown by trading name');
select is((select j from pc) -> 'comments' -> 1 ->> 'author_first_name', 'Aisha', 'members shown by first name only');
select is((select j from pc) -> 'comments' -> 1 ->> 'author_business_name', 'Bright Dental Ltd', 'and their business');
select is((select j from pc) -> 'comments' -> 1 ->> 'is_mine', 'false', 'is_mine is per viewer');
select is(public.like_comment((select q from t)) ->> 'likes', '1', 'a member likes a comment');
select throws_ok($$ select public.edit_comment((select q from t), 'changed') $$,
  'P0001', 'NOT_FOUND', 'only the author can edit');
select pg_temp.as_user(1);
select lives_ok($$ select public.delete_comment((select q from t)) $$, 'the author deletes');
select is(public.pool_comments((select pool_id from t)) -> 'comments' -> 1 ->> 'body', '[deleted]', 'deleted text is removed');

-- Invite by email ------------------------------------------------------------
select is(public.invite_to_pool((select pool_id from t), 'friend@example.com') ->> 'ok', 'true', 'a member invites by email');
select throws_ok($$ select public.invite_to_pool((select pool_id from t), 'not-an-email') $$, 'P0001', 'INVALID_INPUT',
  'bad addresses are refused');
select public.invite_to_pool((select pool_id from t), 'friend' || i || '@example.com') from generate_series(2, 10) i;
select throws_ok($$ select public.invite_to_pool((select pool_id from t), 'eleven@example.com') $$, 'P0001', 'RATE_LIMITED',
  'invites are limited to 10 a day');
select pg_temp.as_user(7);
select throws_ok($$ select public.invite_to_pool((select pool_id from t), 'x@example.com') $$, 'P0001', 'NOT_ALLOWED',
  'non-members cannot invite');

-- Payments and My Pools ------------------------------------------------------
select pg_temp.as_user(1);
select is(jsonb_array_length(public.pool_payments((select seat1 from t))), 1, 'a member sees their seat''s payments');
select is((public.my_pools_summary('00000000-0000-0000-0000-000000000201') ->> 'monthly_total_minor')::bigint, 2400::bigint,
  'My Pools: monthly total at the pool price');
select pg_temp.as_user(2);
select throws_ok($$ select public.pool_payments((select seat1 from t)) $$, 'P0001', 'NOT_FOUND',
  'another business cannot see those payments');

-- Invoice email (C5) ---------------------------------------------------------
select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-000000000101', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)),
  'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now() - interval '1 hour')::bigint)))::text, true);
select throws_ok($$ select public.set_invoice_email('00000000-0000-0000-0000-000000000201', 'ap@bright.example') $$,
  'P0001', 'REAUTH_REQUIRED', 'C5: changing the invoice email needs a recent sign-in');
select pg_temp.as_user(1);
select is(public.set_invoice_email('00000000-0000-0000-0000-000000000201', 'AP@bright.example') ->> 'ok', 'true',
  'the owner sets the invoice email');
reset role;

-- Pinning and former members -------------------------------------------------
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000a1', 'admin@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a1', 'admin', 'Admin');
insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id) select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff on conflict do nothing;  -- staff sign-in done (migration 0017)
insert into public.pool_comments (pool_id, author_id, business_id, body)
  select pool_id, '00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000201', 'member note' from t;
update t set q = (select id from public.pool_comments where body = 'member note');
set local role authenticated;
select pg_temp.as_vendor();
select throws_ok($$ select public.pin_comment((select q from t), true) $$, 'P0001', 'NOT_ALLOWED', 'vendors cannot pin members'' comments');
reset role;
update t set q = (select id from public.pool_comments where as_vendor);
set local role authenticated;
select pg_temp.as_vendor();
select lives_ok($$ select public.pin_comment((select q from t), true) $$, 'vendors pin their own comments');
select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000a1', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
select lives_ok($$ select public.post_poolr_notice((select pool_id from t), 'Never share card or bank details here.') $$,
  'staff post a Poolr notice');
reset role;
select is((select pinned from public.pool_comments where as_poolr), true, 'the Poolr notice is pinned');
update t set q = (select id from public.pool_comments where as_poolr);
set local role authenticated;
select pg_temp.as_vendor();
select throws_ok($$ select public.pin_comment((select q from t), false) $$, 'P0001', 'NOT_ALLOWED', 'vendors cannot unpin Poolr''s notice');
select pg_temp.as_user(1);
select throws_ok($$ select public.pin_comment((select q from t), false) $$, 'P0001', 'NOT_ALLOWED', 'nor can members');
reset role;
update public.pool_seats set status = 'removed', left_at = now() where business_id = '00000000-0000-0000-0000-000000000202';
update public.pool_seats set status = 'left', left_at = now() - interval '1 hour' where business_id = '00000000-0000-0000-0000-000000000203';
set local role authenticated;
select pg_temp.as_user(2);
select throws_ok($$ select public.pool_comments((select pool_id from t)) $$, 'P0001', 'NOT_FOUND',
  'a removed member loses the comments');
select throws_ok($$ select public.pool_members((select pool_id from t)) $$, 'P0001', 'NOT_FOUND',
  'and the member list');
select pg_temp.as_user(3);
select is(jsonb_array_length(public.pool_comments((select pool_id from t)) -> 'comments'), 1,
  'a leaver keeps read-only history up to when they left');
reset role;

select * from finish();
rollback;
