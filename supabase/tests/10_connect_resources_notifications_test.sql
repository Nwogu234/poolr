-- Connect pools, the Resources feed, Claude post checks and the notification inbox.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(60);

-- Fixture: u1 (Pro) .. u4 own businesses b1..b4 in Enfield; an approved vendor; an admin.
insert into auth.users (id, email)
  select ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid, 'u' || i || '@test.local' from generate_series(1, 4) i;
insert into auth.users (id, email) values ('00000000-0000-0000-0000-000000000900', 'vendor@test.local'),
  ('00000000-0000-0000-0000-0000000000a1', 'admin@test.local');
update public.profiles set is_pro = true, full_name = 'Aisha Okafor' where id = '00000000-0000-0000-0000-000000000101';
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a1', 'admin', 'Ada');
insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id) select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff on conflict do nothing;  -- staff sign-in done (migration 0017)
insert into public.vendors (id, business_name, country_code, company_number, status, created_by, approved_at)
  values ('00000000-0000-0000-0000-00000000a000', 'Brightly Ltd', 'GB', '11111111', 'approved', '00000000-0000-0000-0000-000000000900', now()),
         ('00000000-0000-0000-0000-00000000a001', 'Acme Tools Ltd', 'GB', '22222222', 'vetting', '00000000-0000-0000-0000-000000000900', null);
insert into public.vendor_members values ('00000000-0000-0000-0000-00000000a000', '00000000-0000-0000-0000-000000000900', 'owner');
insert into public.businesses (id, name, country_code, town, created_by)
  select ('00000000-0000-0000-0000-0000000002' || lpad(i::text, 2, '0'))::uuid, 'Biz ' || i, 'GB', 'Enfield',
         ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid from generate_series(1, 4) i;
insert into public.business_members (business_id, user_id, role)
  select ('00000000-0000-0000-0000-0000000002' || lpad(i::text, 2, '0'))::uuid,
         ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid, 'owner' from generate_series(1, 4) i;

create temp table ids (k text primary key, v uuid, s text);
grant select, insert, update on ids to authenticated;
create function pg_temp.as_user(i int) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'),
    'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
create function pg_temp.as_vendor() returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-000000000900', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
create function pg_temp.as_staff() returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000a1', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
create function pg_temp.b(i int) returns uuid language sql as $$
  select ('00000000-0000-0000-0000-0000000002' || lpad(i::text, 2, '0'))::uuid;
$$;
create function pg_temp.id(p text) returns uuid language sql as $$ select v from ids where k = p $$;
grant execute on all functions in schema pg_temp to authenticated;

-- ---------------------------------------------------------------- Connect pools
set local role authenticated;
select pg_temp.as_user(2);
select throws_ok($$ select public.start_connect_pool('Acme Tools Ltd', null, 'Acme Rota', pg_temp.b(2)) $$,
  'P0001', 'PRO_REQUIRED', 'only Pro members start a Connect pool');
select pg_temp.as_user(1);
insert into ids select 'cp', (r ->> 'connect_pool_id')::uuid, r ->> 'share_slug'
  from public.start_connect_pool('Acme Tools Ltd', 'https://acme.example', 'Acme Rota', pg_temp.b(1)) r;
select isnt(pg_temp.id('cp'), null, 'a Pro member starts a Connect pool');
select throws_ok($$ select public.start_connect_pool('Brightly', null, null, pg_temp.b(1)) $$,
  'P0001', 'WRONG_STATE', 'a vendor already on Poolr gets a normal pool instead');
select throws_ok($$ select count(*) from public.connect_pools $$, '42501', null, 'Connect tables are read only through the RPCs');

select pg_temp.as_user(3);
select is((public.connect_pool(null, (select s from ids where k = 'cp')) ->> 'is_member')::boolean, false, 'a visitor opens the share link');
select is(public.connect_pool(null, (select s from ids where k = 'cp')) -> 'members', 'null'::jsonb, 'visitors do not see who has joined');
select is(public.connect_pool(pg_temp.id('cp')) ->> 'started_by', 'B1', 'visitors see the starter''s initials only (C1)');
select throws_ok($$ select public.post_connect_comment(pg_temp.id('cp'), 'Hello') $$, 'P0001', 'NOT_ALLOWED', 'join to comment');
select public.join_connect_pool(pg_temp.id('cp'), pg_temp.b(3));
select is(jsonb_array_length(public.connect_pool(pg_temp.id('cp')) -> 'members'), 2, 'joining is free and shows the members');
select public.post_connect_comment(pg_temp.id('cp'), 'We would take 3 seats.');
select throws_ok($$ select public.post_connect_comment(pg_temp.id('cp'), 'Pay me on 4242 4242 4242 4242') $$,
  'P0001', 'COMMENT_HAS_PAYMENT_DETAILS', 'card numbers are blocked in Connect comments');
select is(public.connect_pool(pg_temp.id('cp')) -> 'comments' -> 0 ->> 'body', 'We would take 3 seats.', 'members read the thread');

select pg_temp.as_user(1);
select public.invite_vendor_to_poolr(pg_temp.id('cp'), pg_temp.b(1), 'sales@acme.example');
select pg_temp.as_user(3);
select is(public.invite_vendor_to_poolr(pg_temp.id('cp'), pg_temp.b(3), 'other@acme.example') -> 'email_sent', null,
  'the result never says whether an email went out');
select is((public.connect_pool(pg_temp.id('cp')) ->> 'invite_asks')::int, 2, 'each member''s ask is counted');
select throws_ok($$ select public.invite_vendor_to_poolr(pg_temp.id('cp'), pg_temp.b(4)) $$, 'P0001', 'NOT_ALLOWED',
  'only members can ask');
select throws_ok($$ select public.connect_demand() $$, 'P0001', 'NOT_ALLOWED', 'demand is staff only');
select pg_temp.as_staff();
select is((public.connect_demand('GB') -> 0 ->> 'businesses')::int, 2, 'staff see Connect demand per vendor');
reset role;
select is((select count(*) from private.outbox where kind = 'connect.vendor_invite'), 1::bigint, 'Poolr emails the vendor once per pool');
select is((select payload - 'unsubscribe_token' from private.outbox where kind = 'connect.vendor_invite'),
  jsonb_build_object('to', 'sales@acme.example', 'connect_pool_id', pg_temp.id('cp')), 'the email carries no member-typed link');
-- A second Connect pool for the same address within 30 days sends nothing; unsubscribing stops it for good.
insert into public.connect_pools (id, vendor_name, vendor_key, country_code, created_by, business_id)
  values ('00000000-0000-0000-0000-00000000c002', 'Acme', 'acme', 'GB', '00000000-0000-0000-0000-000000000104', '00000000-0000-0000-0000-000000000204');
insert into public.connect_pool_members values ('00000000-0000-0000-0000-00000000c002', '00000000-0000-0000-0000-000000000204',
  '00000000-0000-0000-0000-000000000104');
set local role authenticated;
select pg_temp.as_user(4);
select public.invite_vendor_to_poolr('00000000-0000-0000-0000-00000000c002', pg_temp.b(4), 'SALES@acme.example');
reset role;
select is((select count(*) from private.outbox where kind = 'connect.vendor_invite'), 1::bigint, 'one invite per address per 30 days across pools');
insert into ids select 'unsub', null, unsubscribe_token from private.invite_recipients where email = 'sales@acme.example';
grant select on ids to anon;
set local role anon;
select public.unsubscribe_vendor_invites((select s from ids where k = 'unsub'));
reset role;
update private.invite_recipients set last_sent_at = now() - interval '40 days';
set local role authenticated;
select pg_temp.as_user(4);
select public.invite_vendor_to_poolr('00000000-0000-0000-0000-00000000c002', pg_temp.b(4), 'sales@acme.example');
reset role;
select is((select count(*) from private.outbox where kind = 'connect.vendor_invite'), 1::bigint, 'an unsubscribed address gets nothing');

-- The vendor is approved: the Connect pool links to it and members are told.
update public.vendors set status = 'approved', approved_at = now() where id = '00000000-0000-0000-0000-00000000a001';
select is((select status from public.connect_pools where id = pg_temp.id('cp')), 'vendor_joined', 'approval links the Connect pool');
select is((select count(*) from private.outbox where kind = 'connect.vendor_joined' and payload ->> 'connect_pool_id' = pg_temp.id('cp')::text),
  2::bigint, 'every member is told the vendor joined');
set local role authenticated;
select pg_temp.as_user(4);
select throws_ok($$ select public.join_connect_pool(pg_temp.id('cp'), pg_temp.b(4)) $$, 'P0001', 'WRONG_STATE',
  'a linked Connect pool takes no new members');
select pg_temp.as_user(3);
select public.leave_connect_pool(pg_temp.id('cp'), pg_temp.b(3));
select is((public.connect_pool(pg_temp.id('cp')) ->> 'is_member')::boolean, false, 'a member can leave');

-- ---------------------------------------------------------------- Resources
select pg_temp.as_user(1);
insert into ids select 'post', (public.submit_resource_post('member_guide', 'How we cut card fees', 'Three things that worked.',
  p_business_id => pg_temp.b(1)) ->> 'post_id')::uuid;
select is((select status from public.resource_posts where id = pg_temp.id('post')), 'pending', 'member posts wait for review');
select throws_ok($$ select public.submit_resource_post('guide', 'T', 'B') $$, 'P0001', 'NOT_ALLOWED', 'Poolr guides are staff only');
select throws_ok($$ select public.submit_resource_post('sponsored', 'T', 'B', p_business_id => pg_temp.b(1)) $$,
  'P0001', 'INVALID_INPUT', 'members cannot post sponsored content');
select pg_temp.as_user(2);
select is((select count(*) from public.resource_posts where id = pg_temp.id('post')), 0::bigint, 'others do not see a pending post');
select pg_temp.as_vendor();
select is(public.submit_resource_post('sponsored', 'Try Brightly', 'Free month.', p_vendor_id => '00000000-0000-0000-0000-00000000a000') ->> 'status',
  'pending', 'a vetted vendor submits a sponsored post');
reset role;

-- Claude check: the runner claims it, saves notes, and finished jobs are never reclaimed.
select is((select count(*) from private.claim_ai_jobs(2) where kind = 'resource.ai_check'), 2::bigint, 'post checks are claimed two at a time');
select throws_ok($$ select private.save_resource_ai(pg_temp.id('post'), '{"notes": "ok", "suggestion": "approve"}') $$,
  'P0001', 'INVALID_INPUT', 'Claude can only suggest publish, question or reject');
select private.save_resource_ai(pg_temp.id('post'), '{"notes": "Useful and plain.", "suggestion": "publish"}');
select is((select ai_check ->> 'suggestion' from public.resource_posts where id = pg_temp.id('post')), 'publish', 'Claude''s notes are saved for staff');
set local role authenticated;
select pg_temp.as_user(1);
select throws_ok($$ select ai_check from public.resource_posts where id = pg_temp.id('post') $$, '42501', null,
  'members (even the author) cannot read Claude''s notes');
select pg_temp.as_staff();
select is(public.resource_review_queue() -> 0 -> 'ai_check' ->> 'suggestion', 'publish', 'staff see Claude''s notes in the queue');
reset role;
select private.finish_ai_job(id) from private.outbox where kind = 'resource.ai_check' and payload ->> 'post_id' = pg_temp.id('post')::text;
update private.outbox set sent_at = now() - interval '20 minutes' where kind = 'resource.ai_check';
select is((select count(*) from private.claim_ai_jobs(5)), 1::bigint, 'a job from a run that died is claimed again; a finished one is not');
update private.outbox set sent_at = now() - interval '20 minutes', attempts = 3 where kind = 'resource.ai_check' and next_attempt_at is distinct from 'infinity';
select is((select count(*) from private.claim_ai_jobs(5)), 0::bigint, 'after 3 tries it is not claimed again');
select isnt((select failed_at from private.outbox where kind = 'resource.ai_check' and next_attempt_at is distinct from 'infinity'), null,
  'and staff are told to review it by hand');

set local role authenticated;
select pg_temp.as_staff();
select throws_ok($$ select public.review_resource_post(pg_temp.id('post'), 'question') $$, 'P0001', 'INVALID_INPUT',
  'asking a question needs a note');
select is(public.review_resource_post(pg_temp.id('post'), 'publish') ->> 'status', 'published', 'staff publish a post');
select pg_temp.as_user(2);
select is(public.resources_feed(pg_temp.b(2)) -> 0 ->> 'title', 'How we cut card fees', 'members see it in their feed');
select ok(exists (select 1 from jsonb_array_elements(public.resources_feed(pg_temp.b(2), 'new')) e where e ->> 'kind' = 'new_vendor'),
  'new vendors appear as New on Poolr cards');
reset role;

-- Sponsored spacing: with N = 6, the first sponsored post sits after card 5; a second needs 10 cards.
update public.vendors set approved_at = now() - interval '60 days';
insert into public.resource_posts (kind, title, body, author_id, vendor_id, status, published_at)
  select 'sponsored', 'Ad ' || i, 'x', '00000000-0000-0000-0000-000000000900', '00000000-0000-0000-0000-00000000a000', 'published', now() - make_interval(mins => i)
  from generate_series(1, 2) i;
insert into public.resource_posts (kind, title, body, author_id, status, published_at)
  select 'guide', 'Guide ' || i, 'x', '00000000-0000-0000-0000-0000000000a1', 'published', now() - make_interval(hours => i)
  from generate_series(1, 6) i;
insert into public.resource_posts (kind, title, body, author_id, business_id, status, published_at, event_at)
  values ('event', 'Enfield breakfast', 'x', '00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000201', 'published',
          now() - interval '10 hours', now() + interval '3 days'),
         ('event', 'Old meetup', 'x', '00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000201', 'published',
          now() - interval '11 hours', now() - interval '1 day');
set local role authenticated;
select pg_temp.as_user(2);
select is((select count(*) from jsonb_array_elements(public.resources_feed(pg_temp.b(2))) e where (e ->> 'is_sponsored')::boolean),
  1::bigint, 'at most one sponsored post per 6 cards');
select is((select ord from jsonb_array_elements(public.resources_feed(pg_temp.b(2))) with ordinality a(e, ord)
            where (e ->> 'is_sponsored')::boolean), 6::bigint, 'the sponsored post is the 6th card');
select is(jsonb_array_length(public.resources_feed(pg_temp.b(2), 'events')), 1, 'past events drop out of the feed');
select is((public.rsvp_event((select id from public.resource_posts where title = 'Enfield breakfast')) ->> 'going')::int, 1, 'members RSVP to events');
select throws_ok($$ select public.rsvp_event((select id from public.resource_posts where title = 'Old meetup')) $$, 'P0001', 'NOT_FOUND',
  'no RSVP to past events');
select is(public.community_stats(pg_temp.b(2)) ->> 'town', 'Enfield', 'the community card is for the member''s town');
select is(public.community_stats(pg_temp.b(2)) -> 'saved_this_year_minor', 'null'::jsonb, 'group totals stay hidden below 5 businesses');
-- Storage: resource images are private until published; logos only by the team's owner.
reset role;
grant select, insert on storage.objects to authenticated;   -- as on Supabase; policies decide
insert into storage.objects (bucket_id, name) values ('resource-images', '00000000-0000-0000-0000-000000000101/pic.png'),
  ('resource-images', '00000000-0000-0000-0000-000000000101/draft.png');
update public.resource_posts set image_path = '00000000-0000-0000-0000-000000000101/pic.png' where id = pg_temp.id('post');
set local role authenticated;
select pg_temp.as_user(2);
select is((select count(*) from storage.objects where bucket_id = 'resource-images'), 1::bigint, 'others see only images of published posts');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('resource-images', '00000000-0000-0000-0000-000000000101/x.png') $$,
  '42501', null, 'uploads only into your own folder');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('logos', 'business/00000000-0000-0000-0000-000000000201/l.png') $$,
  '42501', null, 'only a business''s owner uploads its logo');
select lives_ok($$ insert into storage.objects (bucket_id, name) values ('logos', 'business/00000000-0000-0000-0000-000000000202/l.png') $$,
  'owners upload their logo');

-- ---------------------------------------------------------------- Notifications
reset role;
select ok(private.fanout_outbox() > 0, 'outbox events fan out to the inbox');
select is((select count(*) from public.notifications where kind = 'resource.publish' and user_id = '00000000-0000-0000-0000-000000000101'),
  1::bigint, 'the author is told the post was published');
select is((select count(*) from private.outbox where kind = 'connect.vendor_invite' and sent_at is null), 1::bigint,
  'emails to people outside Poolr stay for the email sender');
set local role authenticated;
select pg_temp.as_user(3);
select is((select count(*) from public.notifications where user_id <> auth.uid()), 0::bigint, 'people only see their own inbox');
select throws_ok($$ select public.set_notification_pref('charge.failed', false, true) $$, 'P0001', 'WRONG_STATE',
  'money messages are always on');
select pg_temp.as_user(1);
select public.set_notification_pref('resource.publish', false, false);
select public.register_push_token('token-' || lpad(i::text, 20, '0'), 'ios') from generate_series(1, 12) i;
reset role;
select is((select count(*) from private.push_tokens where user_id = '00000000-0000-0000-0000-000000000101'), 10::bigint,
  'only the 10 newest push tokens are kept');
select is((select want_push::text || want_email::text from private.claim_deliveries() where kind = 'resource.publish'
             and user_id = '00000000-0000-0000-0000-000000000101'), 'falsefalse', 'deliveries follow the person''s choices');
set local role authenticated;
select pg_temp.as_user(1);
select is((public.mark_notifications_read() ->> 'count')::int > 0, true, 'mark all as read');

select * from finish();
rollback;
