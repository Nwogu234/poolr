-- Poolr Pro (9c): a monthly subscription per person (£9 example price; the
-- Stripe price id is set at go-live). Only Stripe's webhook changes Pro status.

alter table public.profiles add column pro_status text not null default 'none'
  check (pro_status in ('none', 'active', 'cancelling', 'past_due'));
alter table public.profiles add column pro_renews_at timestamptz;

create table private.pro_subscriptions (
  user_id uuid primary key references auth.users (id) on delete cascade,
  stripe_customer_id text not null unique,
  stripe_subscription_id text unique,
  status text,                      -- Stripe's subscription status
  updated_at timestamptz not null default now()
);

create or replace function private.pro_account(p_uid uuid)
returns table (stripe_customer_id text, stripe_subscription_id text, status text)
language sql stable security definer set search_path = '' as $$
  select stripe_customer_id, stripe_subscription_id, status from private.pro_subscriptions where user_id = p_uid
$$;

create or replace function private.set_pro_customer(p_uid uuid, p_customer text) returns void
language sql security definer set search_path = '' as $$
  insert into private.pro_subscriptions (user_id, stripe_customer_id) values (p_uid, p_customer)
  on conflict (user_id) do nothing
$$;

create or replace function private.set_pro_subscription(p_uid uuid, p_subscription text) returns void
language sql security definer set search_path = '' as $$
  update private.pro_subscriptions set stripe_subscription_id = p_subscription, updated_at = now() where user_id = p_uid
$$;

-- From customer.subscription.* events (re-fetched from Stripe). Pro stays on
-- while Stripe retries a failed payment (past_due), and until the end of the
-- paid month after cancelling.
create or replace function private.pro_subscription_changed(p_subscription text, p_customer text, p_status text,
  p_cancel_at_period_end boolean, p_period_end timestamptz) returns void
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid; v_old text; v_new text;
begin
  select user_id into v_uid from private.pro_subscriptions where stripe_customer_id = p_customer;
  if v_uid is null then return; end if;             -- not one of ours
  update private.pro_subscriptions set stripe_subscription_id = p_subscription, status = p_status, updated_at = now()
   where user_id = v_uid and (stripe_subscription_id is null or stripe_subscription_id = p_subscription
                              or p_status in ('active', 'trialing'));
  if not found then return; end if;                 -- an old subscription's late event
  v_new := case when p_status in ('active', 'trialing') and p_cancel_at_period_end then 'cancelling'
                when p_status in ('active', 'trialing') then 'active'
                when p_status = 'past_due' then 'past_due'           -- unpaid (retries over) ends Pro
                else 'none' end;
  select pro_status into v_old from public.profiles where id = v_uid;
  update public.profiles set pro_status = v_new, is_pro = v_new <> 'none',
         pro_renews_at = case when v_new = 'none' then null else p_period_end end
   where id = v_uid;
  if v_old is distinct from v_new then
    perform private.notify(case v_new when 'active' then 'account.pro_started' when 'cancelling' then 'account.pro_cancelling'
                                      when 'past_due' then 'account.pro_payment_failed' else 'account.pro_ended' end,
                           null, jsonb_build_object('renews_at', p_period_end), v_uid);
    perform private.audit_as('stripe', 'pro.' || v_new, 'user', v_uid::text);
  end if;
end $$;

revoke all on function private.pro_account(uuid) from public, anon, authenticated;
grant execute on function private.pro_account(uuid) to service_role;
revoke all on function private.set_pro_customer(uuid, text) from public, anon, authenticated;
grant execute on function private.set_pro_customer(uuid, text) to service_role;
revoke all on function private.set_pro_subscription(uuid, text) from public, anon, authenticated;
grant execute on function private.set_pro_subscription(uuid, text) to service_role;
revoke all on function private.pro_subscription_changed(text, text, text, boolean, timestamptz) from public, anon, authenticated;
grant execute on function private.pro_subscription_changed(text, text, text, boolean, timestamptz) to service_role;
