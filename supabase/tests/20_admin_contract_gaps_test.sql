-- Admin portal reads added for the contract gaps.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(13);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'ada@test.local'), ('00000000-0000-0000-0000-0000000000a3', 'cy@test.local'),
  ('00000000-0000-0000-0000-000000000900', 'vendor@test.local'), ('00000000-0000-0000-0000-000000000101', 'u1@test.local');
insert into public.staff (user_id, role, display_name) values
  ('00000000-0000-0000-0000-0000000000a1', 'admin', 'Ada'), ('00000000-0000-0000-0000-0000000000a3', 'inspector', 'Cy');
insert into private.staff_signins (user_id, token_hash, password_at, linked_at, session_id)
  select user_id, extensions.digest(user_id::text, 'sha256'), now() - interval '1 minute', now(), 'test-session' from public.staff;
insert into public.vendors (id, business_name, country_code, company_number, status, created_by)
  values ('00000000-0000-0000-0000-00000000a000', 'Brightly Ltd', 'GB', '11111111', 'vetting', '00000000-0000-0000-0000-000000000900');
insert into public.vendor_members values ('00000000-0000-0000-0000-00000000a000', '00000000-0000-0000-0000-000000000900', 'owner');
insert into public.vetting_applications (vendor_id, stage, submitted_at, answers)
  values ('00000000-0000-0000-0000-00000000a000', 'product_review', now() - interval '2 days', '{"why": "Fair prices"}');
insert into private.vetting_reviews (vendor_id, ai_precheck) values ('00000000-0000-0000-0000-00000000a000', '{"summary": "Looks solid"}');

create function pg_temp.as_(p_id text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated', 'session_id', 'test-session',
    'amr', json_build_array(json_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;
grant execute on all functions in schema pg_temp to authenticated;
set local role authenticated;

select pg_temp.as_('00000000-0000-0000-0000-0000000000a3');
select is(public.vetting_review('00000000-0000-0000-0000-00000000a000') #>> '{ai_precheck,summary}', 'Looks solid',
  'staff see Claude''s pre-check');
select is(public.vetting_review('00000000-0000-0000-0000-00000000a000') ->> 'waiting_on_vendor', 'false', 'not waiting on the vendor yet');
select ok(public.risk_queue_counts() ? 'vetting', 'risk queue counts come per filter');
select throws_ok($$ select public.approval_queue() $$, 'P0001', 'NOT_ALLOWED', 'inspectors do not see the second-approval queue');
select pg_temp.as_('00000000-0000-0000-0000-000000000900');
select throws_ok($$ select public.vetting_review('00000000-0000-0000-0000-00000000a000') $$, 'P0001', 'NOT_ALLOWED',
  'vendors cannot read their own review');

select pg_temp.as_('00000000-0000-0000-0000-0000000000a1');
select is(jsonb_array_length(public.approval_queue()), 0, 'admins see the approval queue');
select public.request_rule_change('[{"key": "fee.standard_bps", "value": 900}]', 'Try a lower fee');
select is(public.rule_change_requests_pending() #>> '{0,changes,0,old_value}', '1000', 'pending changes show the current value');
select ok(public.rule_change_requests_pending() #>> '{0,changes,0,label}' is not null, 'and a readable label');
select is((public.rule_change_requests_pending() #>> '{0,is_mine}')::boolean, true, 'the requester sees it is theirs');
select throws_ok($$ select public.decide_rule_change(((public.rule_change_requests_pending() -> 0) ->> 'request_id')::uuid, true) $$,
  'P0001', 'SECOND_ADMIN_REQUIRED', 'deciding your own change needs a second admin');

-- A staff role request shows the real account from auth.users, not the name the requester typed.
select public.set_staff('00000000-0000-0000-0000-000000000101', 'admin', true, 'Cy (trusted colleague)');
select is((select x #>> '{target,email}' from jsonb_array_elements(public.rule_change_requests_pending()) x where x ->> 'kind' = 'staff_role'),
  'u1@test.local', 'staff role rows show the target email from auth.users');
select is((select x #>> '{changes,requested_display_name}' from jsonb_array_elements(public.rule_change_requests_pending()) x
            where x ->> 'kind' = 'staff_role'), 'Cy (trusted colleague)', 'the typed name is kept apart as requested_display_name');
select is((select (x #>> '{target,currently_active}')::boolean from jsonb_array_elements(public.rule_change_requests_pending()) x
            where x ->> 'kind' = 'staff_role'), false, 'and whether the account is staff today');

select * from finish();
rollback;
