-- Emails to people outside Poolr: what notify-dispatch gets, and suppression.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(15);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-000000000101', 'u1@test.local'),
  ('00000000-0000-0000-0000-000000000900', 'vendor@test.local');
update public.profiles set full_name = 'Aisha Okafor' where id = '00000000-0000-0000-0000-000000000101';
insert into public.vendors (id, business_name, country_code, company_number, status, created_by)
  values ('00000000-0000-0000-0000-00000000a000', 'Brightly Ltd', 'GB', '11111111', 'approved', '00000000-0000-0000-0000-000000000900');
insert into public.products (id, vendor_id, name, normal_price_minor, currency, status, start_at)
  values ('00000000-0000-0000-0000-00000000b000', '00000000-0000-0000-0000-00000000a000', 'Brightly CRM', 3000, 'GBP', 'live', 3);
insert into public.businesses (id, name, country_code, created_by)
  values ('00000000-0000-0000-0000-000000000201', 'Bright Dental Ltd', 'GB', '00000000-0000-0000-0000-000000000101');
insert into public.pools (id, product_id, number, created_by, share_slug)
  values ('00000000-0000-0000-0000-00000000c000', '00000000-0000-0000-0000-00000000b000', 1, '00000000-0000-0000-0000-000000000101', 'abcdefghij');
insert into public.connect_pools (id, vendor_name, vendor_key, country_code, created_by, business_id)
  values ('00000000-0000-0000-0000-00000000c001', '<b>Acme</b>', 'acme', 'GB', '00000000-0000-0000-0000-000000000101',
          '00000000-0000-0000-0000-000000000201');
insert into private.outbox (kind, business_id, user_id, payload) values
  ('pool.invite_email', '00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000101',
   '{"to": "friend@example.com", "share_slug": "abcdefghij", "pool_id": "00000000-0000-0000-0000-00000000c000"}'),
  ('connect.vendor_invite', null, null, '{"to": "sales@acme.example", "connect_pool_id": "00000000-0000-0000-0000-00000000c001"}'),
  ('pool.invite_email', '00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000101',
   '{"to": "gone@example.com", "share_slug": "abcdefghij", "pool_id": "00000000-0000-0000-0000-00000000c000"}');
insert into private.invite_recipients (email, unsubscribed_at) values ('gone@example.com', now());

create temp table got as select * from private.claim_external_emails(10);
select is((select count(*) from got), 2::bigint, 'unsubscribed addresses are skipped');
select is((select data ->> 'inviter_first_name' from got where kind = 'pool.invite_email'), 'Aisha', 'the invite names the inviter''s first name');
select is((select data ->> 'business_name' from got where kind = 'pool.invite_email'), 'Bright Dental Ltd', 'and their business');
select is((select data from got where kind = 'connect.vendor_invite'), '{"vendor_name": "<b>Acme</b>", "member_count": 0}'::jsonb,
  'vendor invites carry the name (escaped by the sender) and a count only');
select is((select count(*) from got where unsubscribe_token is null), 0::bigint, 'every invite has an unsubscribe token');
select is((select count(*) from private.claim_external_emails(10)), 0::bigint, 'each email is claimed once');


-- A fourth pool invite to the same address in a week is not sent.
insert into private.outbox (kind, business_id, user_id, payload)
  select 'pool.invite_email', '00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000101',
         '{"to": "busy@example.com", "share_slug": "abcdefghij", "pool_id": "00000000-0000-0000-0000-00000000c000"}'
  from generate_series(1, 4);
select is((select count(*) from private.claim_external_emails(10)), 3::bigint, 'at most 3 pool invites per address a week');

-- Names that go into emails can't carry links.
select throws_ok($$ update public.businesses set name = 'Claim £500 at https://poolr-pay.com' where id = '00000000-0000-0000-0000-000000000201' $$,
  'P0001', 'INVALID_INPUT', 'business names cannot contain a link');
select lives_ok($$ update public.businesses set name = 'Monday.com Ltd' where id = '00000000-0000-0000-0000-000000000201' $$,
  'a real company name with a domain is allowed (defanged in emails)');
select throws_ok($$ update public.businesses set name = 'Ask me@evil.example' where id = '00000000-0000-0000-0000-000000000201' $$,
  'P0001', 'INVALID_INPUT', 'or an email address');
select throws_ok($$ update public.connect_pools set vendor_name = 'Acme https://evil.example' where id = '00000000-0000-0000-0000-00000000c001' $$,
  'P0001', 'INVALID_INPUT', 'Connect vendor names cannot contain a link');
select lives_ok($$ update public.connect_pools set vendor_name = 'monday.com' where id = '00000000-0000-0000-0000-00000000c001' $$,
  'a vendor named after its domain is allowed (defanged in emails)');


-- Share codes and tokens use a cryptographic source.
select ok(position('random()' in pg_get_functiondef('private.random_slug(int)'::regprocedure)) = 0, 'random_slug does not use random()');
select is(char_length(private.random_slug(24)), 24, 'random_slug gives the length asked for');
select ok(private.random_slug(200) ~ '^[a-hj-km-np-z2-9]+$', 'random_slug uses only the 31-character alphabet');

select * from finish();
rollback;
