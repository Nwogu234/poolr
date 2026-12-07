-- Admin portal: risk queue, demand, rules with second approval, staff roles, audit log.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(28);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'ada@test.local'), ('00000000-0000-0000-0000-0000000000a2', 'bo@test.local'),
  ('00000000-0000-0000-0000-0000000000a3', 'cy@test.local'), ('00000000-0000-0000-0000-000000000101', 'u1@test.local'),
  ('00000000-0000-0000-0000-000000000900', 'vendor@test.local');
insert into public.staff (user_id, role, display_name) values ('00000000-0000-0000-0000-0000000000a1', 'admin', 'Ada'),
  ('00000000-0000-0000-0000-0000000000a2', 'admin', 'Bo'), ('00000000-0000-0000-0000-0000000000a3', 'inspector', 'Cy');
insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id) select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff on conflict do nothing;  -- staff sign-in done (migration 0017)
insert into public.categories (id, slug, name) values ('00000000-0000-0000-0000-00000000ca00', 'crm', 'CRM');
insert into public.vendors (id, business_name, country_code, company_number, status, created_by, category_id)
  values ('00000000-0000-0000-0000-00000000a000', 'Brightly Ltd', 'GB', '11111111', 'vetting', '00000000-0000-0000-0000-000000000900',
          '00000000-0000-0000-0000-00000000ca00');
insert into public.vetting_applications (vendor_id, stage, submitted_at)
  values ('00000000-0000-0000-0000-00000000a000', 'product_review', now() - interval '10 days');
insert into public.resource_posts (kind, title, body, author_id, status, country_code)
  values ('guide', 'Cut card fees', 'x', '00000000-0000-0000-0000-0000000000a1', 'pending', 'GB');

create function pg_temp.as_(p_id text, p_aal text default 'aal2') returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated', 'session_id', 'test-session', 'aal', p_aal,
    'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
create temp table ids (k text primary key, v uuid);
grant select, insert on ids to authenticated;
grant execute on all functions in schema pg_temp to authenticated;

update private.staff_signins set password_at = now() - interval '13 hours' where user_id = '00000000-0000-0000-0000-0000000000a3';
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000a3', 'role', 'authenticated', 'session_id', 'test-session',
  'amr', json_build_array(json_build_object('method', 'password', 'timestamp', extract(epoch from now())::bigint - 13 * 3600)))::text, true);
select throws_ok($$ select public.risk_queue() $$, 'P0001', 'NOT_ALLOWED', 'a staff sign-in older than 12 hours stops working');
reset role;
update private.staff_signins set password_at = now() - interval '1 minute' where user_id = '00000000-0000-0000-0000-0000000000a3';
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-000000000101');
select throws_ok($$ select public.risk_queue() $$, 'P0001', 'NOT_ALLOWED', 'members cannot open the risk queue');
select public.record_search('Rota  Software', 0, null, 'GB');
select public.record_search('rota software', 0, null, 'GB');

select pg_temp.as_('00000000-0000-0000-0000-0000000000a3');
select ok(public.risk_queue('GB') -> 'items' @> '[{"type": "vetting", "risk": "medium"}]', 'vetting waiting over 5 working days is in the queue');
select ok(public.risk_queue('GB') -> 'items' @> '[{"type": "resources_post"}]', 'posts to check are in the queue');
select is(jsonb_array_length(public.risk_queue('US') -> 'items'), 0, 'the country switcher filters the queue');
select is(jsonb_array_length(public.risk_queue('GB', 'disputes') -> 'items'), 0, 'filters narrow the queue');
select ok((public.risk_queue() -> 'totals') ? 'inspections_due_this_month', 'the queue has its totals');
select is(public.unmet_demand('GB') -> 'searches' -> 0 ->> 'query', 'rota software', 'searches with no results show as unmet demand');
select is((public.unmet_demand('GB') -> 'searches' -> 0 ->> 'searches')::int, 2, 'and are counted');
select is(public.admin_vendors('GB', 'vetting') -> 0 ->> 'category', 'CRM', 'vendors list with category');
select is((select (e ->> 'waitlist')::int from jsonb_array_elements(public.admin_categories('GB')) e where e ->> 'name' = 'CRM'), 1,
  'category panel counts vendors waiting');
select throws_ok($$ select public.request_rule_change('[{"key": "fee.standard_bps", "value": 900}]', 'test') $$, 'P0001', 'NOT_ALLOWED',
  'only admins change rules');

-- Rules: Ada asks, Ada cannot approve, Bo approves.
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
select throws_ok($$ select public.request_rule_change('[{"key": "fee.standard_bps", "value": "nine"}]', 'test') $$, 'P0001', 'INVALID_INPUT',
  'a value of the wrong kind is refused');
insert into ids select 'req', (public.request_rule_change('[{"key": "fee.standard_bps", "country_code": "US", "value": 900}]',
  'Launch offer in the US') ->> 'request_id')::uuid;
select throws_ok($$ select public.decide_rule_change((select v from ids where k = 'req'), true) $$, 'P0001', 'SECOND_ADMIN_REQUIRED',
  'the admin who asked cannot approve');
select pg_temp.as_('00000000-0000-0000-0000-0000000000a2');
select is(public.decide_rule_change((select v from ids where k = 'req'), true) ->> 'status', 'approved', 'a second admin approves');
select is((select value from public.rules where key = 'fee.standard_bps' and country_code = 'US'), '900'::jsonb, 'the change applies for that country');
select is(public.rule_change_log() -> 0 ->> 'approved_by', 'Bo', 'the change log shows who approved');

-- Staff roles: raising someone to finance or admin waits for a second admin,
-- and the newly raised person can't approve anything for 24 hours.
select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
select is(public.set_staff('00000000-0000-0000-0000-000000000101', 'inspector', true) ->> 'status', 'pending',
  'one admin alone cannot add staff, even an inspector');
select is(public.set_staff('00000000-0000-0000-0000-0000000000a3', 'finance', true) ->> 'status', 'pending',
  'one admin alone cannot make a finance approver');
reset role;
select is((select role::text from public.staff where user_id = '00000000-0000-0000-0000-0000000000a3'), 'inspector', 'the role is unchanged until approved');
insert into ids select 'staffreq', id from public.rule_change_requests where kind = 'staff_role' and changes ->> 'role' = 'finance';
set local role authenticated;
select throws_ok($$ select public.decide_rule_change((select v from ids where k = 'staffreq'), true) $$, 'P0001', 'SECOND_ADMIN_REQUIRED',
  'the admin who asked cannot approve the role');
select pg_temp.as_('00000000-0000-0000-0000-0000000000a2');
select public.decide_rule_change((select v from ids where k = 'staffreq'), true);
insert into ids select 'req2', (public.request_rule_change('[{"key": "fee.standard_bps", "country_code": "GB", "value": 950}]', 'test') ->> 'request_id')::uuid;
select pg_temp.as_('00000000-0000-0000-0000-0000000000a3');
select throws_ok($$ select public.decide_rule_change((select v from ids where k = 'req2'), true) $$, 'P0001', 'NOT_ALLOWED',
  'someone newly raised cannot approve for 24 hours');
reset role;
select ok((select count(*) from private.outbox where kind = 'staff.rule_change_requested') >= 3, 'every staff and rule request alerts the staff');
set local role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000000a2');
select is(public.set_staff('00000000-0000-0000-0000-0000000000a1', 'admin', false) ->> 'status', 'applied', 'switching off an admin applies at once');
select throws_ok($$ select public.set_staff('00000000-0000-0000-0000-0000000000a2', 'admin', false) $$, 'P0001', 'WRONG_STATE',
  'Poolr always keeps one active admin');
select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000a2', 'role', 'authenticated', 'session_id', 'test-session', 'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)),
  'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint - 3600)))::text, true);
select throws_ok($$ select public.set_staff('00000000-0000-0000-0000-0000000000a3', 'inspector', true) $$, 'P0001', 'REAUTH_REQUIRED',
  'staff changes need a fresh sign-in');
select pg_temp.as_('00000000-0000-0000-0000-0000000000a3');
select throws_ok($$ select public.audit_log() $$, 'P0001', 'NOT_ALLOWED', 'the audit log is for admins');
select pg_temp.as_('00000000-0000-0000-0000-0000000000a2');
select ok(public.audit_log(p_entity => 'rule') -> 0 ->> 'action' = 'rules.changed', 'admins read the audit log');

select * from finish();
rollback;
