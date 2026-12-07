-- Poolr Pro status follows Stripe's subscription events.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(10);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-000000000101', 'u1@test.local');
select private.set_pro_customer('00000000-0000-0000-0000-000000000101', 'cus_pro1');
select private.set_pro_subscription('00000000-0000-0000-0000-000000000101', 'sub_1');

select private.pro_subscription_changed('sub_1', 'cus_pro1', 'incomplete', false, now() + interval '1 month');
select is((select pro_status from public.profiles where id = '00000000-0000-0000-0000-000000000101'), 'none',
  'an unpaid checkout does not give Pro');
select private.pro_subscription_changed('sub_1', 'cus_pro1', 'active', false, now() + interval '1 month');
select ok((select is_pro and pro_status = 'active' and pro_renews_at > now() from public.profiles
            where id = '00000000-0000-0000-0000-000000000101'), 'payment confirmed: Pro is on');
select is((select count(*)::int from private.outbox where kind = 'account.pro_started'), 1, 'the member is told');
select private.pro_subscription_changed('sub_1', 'cus_pro1', 'active', false, now() + interval '1 month');
select is((select count(*)::int from private.outbox where kind = 'account.pro_started'), 1, 'a repeated event tells them once');
select private.pro_subscription_changed('sub_1', 'cus_pro1', 'past_due', false, now() + interval '1 month');
select ok((select is_pro and pro_status = 'past_due' from public.profiles where id = '00000000-0000-0000-0000-000000000101'),
  'Pro stays on while Stripe retries a failed payment');
select private.pro_subscription_changed('sub_1', 'cus_pro1', 'unpaid', false, now() + interval '1 month');
select ok((select not is_pro and pro_status = 'none' from public.profiles where id = '00000000-0000-0000-0000-000000000101'),
  'once Stripe stops retrying (unpaid), Pro ends');
select private.pro_subscription_changed('sub_1', 'cus_pro1', 'active', true, now() + interval '20 days');
select ok((select is_pro and pro_status = 'cancelling' from public.profiles where id = '00000000-0000-0000-0000-000000000101'),
  'after cancelling, Pro lasts to the end of the paid month');
select private.pro_subscription_changed('sub_old', 'cus_pro1', 'canceled', false, now());
select is((select pro_status from public.profiles where id = '00000000-0000-0000-0000-000000000101'), 'cancelling',
  'a late event from an older subscription changes nothing');
select private.pro_subscription_changed('sub_1', 'cus_pro1', 'canceled', false, now());
select ok((select not is_pro and pro_status = 'none' and pro_renews_at is null from public.profiles
            where id = '00000000-0000-0000-0000-000000000101'), 'when it ends, Pro is off');
select private.pro_subscription_changed('sub_x', 'cus_unknown', 'active', false, now());
select is((select count(*)::int from public.profiles where is_pro), 0, 'unknown customers change nothing');

select * from finish();
rollback;
