-- Payments with Stripe: saved cards, the charge runner's queue, payment
-- results, missed payments, webhooks and chargebacks. Edge functions call
-- these with the service role; apps never do.

-- Webhook events seen (dedupe by Stripe event id).
create table private.stripe_events (
  id text primary key,
  type text not null,
  received_at timestamptz not null default now(),
  processed_at timestamptz,
  error text
);

-- Invoice numbers: POOLR-<year>-<sequence>.
create sequence private.invoice_seq;

-- When the runner claimed a charge (to find ones stuck in 'processing').
alter table public.charges add column claimed_at timestamptz;
-- When the current attempt began (not moved by reconcile passes).
alter table public.charges add column attempt_started_at timestamptz;

-- Simple sliding-window rate limits for edge functions.
create table private.rate_events (
  key text not null,
  at timestamptz not null default now()
);
create index rate_events_key on private.rate_events (key, at);

-- True (and counted) if under the limit; false if the caller must wait.
create or replace function private.rate_limit(p_key text, p_max int, p_window interval) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(hashtextextended('rate:' || p_key, 0));
  if (select count(*) from private.rate_events where key = p_key and at > now() - p_window) >= p_max then
    return false;
  end if;
  insert into private.rate_events (key) values (p_key);
  delete from private.rate_events where key = p_key and at < now() - interval '2 days';
  return true;
end $$;

-- ---------------------------------------------------------------------------
-- Customers and cards
-- ---------------------------------------------------------------------------
create or replace function private.set_stripe_customer(p_business uuid, p_customer text) returns void
language sql security definer set search_path = '' as $$
  insert into private.stripe_customers (business_id, stripe_customer_id) values (p_business, p_customer)
  on conflict (business_id) do nothing;
$$;

create or replace function private.stripe_customer_for(p_business uuid) returns text
language sql stable security definer set search_path = '' as $$
  select stripe_customer_id from private.stripe_customers where business_id = p_business;
$$;

-- Called from the webhook after a SetupIntent succeeds (card saved, not charged).
create or replace function private.record_payment_method(p_business uuid, p_stripe_pm text, p_customer text,
  p_brand text, p_last4 text, p_exp_month int, p_exp_year int) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  if private.stripe_customer_for(p_business) is distinct from p_customer then
    raise exception 'customer does not belong to business';
  end if;
  select payment_method_id into v_id from private.payment_method_refs where stripe_payment_method_id = p_stripe_pm;
  if v_id is not null then return v_id; end if;
  insert into public.payment_methods (business_id, brand, last4, exp_month, exp_year, is_default)
  values (p_business, p_brand, p_last4, p_exp_month, p_exp_year,
          not exists (select 1 from public.payment_methods where business_id = p_business and removed_at is null))
  returning id into v_id;
  insert into private.payment_method_refs (payment_method_id, stripe_payment_method_id, stripe_customer_id)
  values (v_id, p_stripe_pm, p_customer);
  perform private.audit_as('stripe', 'card.saved', 'business', p_business::text, jsonb_build_object('payment_method_id', v_id));
  return v_id;
end $$;

-- Member removes a card.
create or replace function public.remove_payment_method(p_payment_method_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_business uuid;
begin
  perform private.uid();
  select business_id into v_business from public.payment_methods where id = p_payment_method_id and removed_at is null;
  if v_business is null or not private.is_business_member(v_business, '{owner}') then perform private.err('NOT_FOUND'); end if;
  if exists (select 1 from public.pool_seats where payment_method_id = p_payment_method_id and status in ('pledged', 'active', 'notice')) then
    perform private.err('CARD_IN_USE', 'Move your pools to another card first.');
  end if;
  update public.payment_methods set removed_at = now(), is_default = false where id = p_payment_method_id;
  perform private.audit('card.remove', 'payment_method', p_payment_method_id::text);
  -- Detaching the card at Stripe is done by the charge runner's housekeeping.
  return jsonb_build_object('ok', true);
end $$;

-- Point a seat at another of the business's cards (also used to retry a missed payment).
create or replace function public.change_seat_card(p_seat_id uuid, p_payment_method_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare s public.pool_seats;
begin
  perform private.uid();
  select * into s from public.pool_seats where id = p_seat_id;
  if not found or not private.is_business_member(s.business_id, '{owner,can_join}') then perform private.err('NOT_FOUND'); end if;
  if not exists (select 1 from public.payment_methods where id = p_payment_method_id and business_id = s.business_id and removed_at is null) then
    perform private.err('NO_PAYMENT_METHOD');
  end if;
  update public.pool_seats set payment_method_id = p_payment_method_id where id = s.id;
  -- A failed charge on this seat is retried straight away with the new card.
  update public.charges set next_attempt_at = now() where seat_id = s.id and status = 'failed';
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------------
-- Charge runner queue
-- ---------------------------------------------------------------------------
-- Claim up to p_limit due charges (skip-locked so parallel runners never take
-- the same one). Returns what the runner needs to create PaymentIntents.
create or replace function private.claim_due_charges(p_limit int default 50)
returns table (charge_id uuid, attempt int, amount_minor bigint, currency char(3), stripe_customer_id text,
               stripe_payment_method_id text, pool_id uuid, business_id uuid, description text)
language plpgsql security definer set search_path = '' as $$
begin
  return query
  with due as (
    select c.id from public.charges c
     where c.status in ('pending', 'failed') and c.next_attempt_at <= now() and not c.held
     order by c.next_attempt_at
     limit p_limit
     for update skip locked
  ), claimed as (
    update public.charges c set status = 'processing', attempts = c.attempts + 1, claimed_at = now(), attempt_started_at = now()
      from due where c.id = due.id
    returning c.id, c.attempts, c.amount_minor, c.currency, c.seat_id, c.pool_id, c.business_id, c.kind
  )
  select cl.id, cl.attempts, cl.amount_minor, cl.currency, sc.stripe_customer_id, r.stripe_payment_method_id,
         cl.pool_id, cl.business_id,
         format('Poolr: %s, Pool #%s', pr.name, p.number)
    from claimed cl
    join public.pool_seats s on s.id = cl.seat_id
    join public.pools p on p.id = cl.pool_id
    join public.products pr on pr.id = p.product_id
    left join private.stripe_customers sc on sc.business_id = cl.business_id
    left join private.payment_method_refs r on r.payment_method_id = s.payment_method_id;
end $$;

-- Charges left in 'processing' (runner died, or Stripe timed out). The runner
-- repeats the same attempt with the same idempotency key, so Stripe returns
-- the original PaymentIntent instead of charging again, and settles from it.
create or replace function private.claim_stuck_charges(p_limit int default 50)
returns table (charge_id uuid, attempt int, amount_minor bigint, currency char(3), stripe_customer_id text,
               stripe_payment_method_id text, pool_id uuid, business_id uuid, description text)
language plpgsql security definer set search_path = '' as $$
begin
  return query
  with stuck as (
    select c.id from public.charges c
     where c.status = 'processing' and c.claimed_at < now() - interval '15 minutes'
       -- Stripe keeps idempotency keys for 24 hours; older attempts are never
       -- re-created. They stay processing for finance to settle by hand.
       and c.attempt_started_at > now() - interval '23 hours'
     order by c.claimed_at limit p_limit
     for update skip locked
  ), claimed as (
    update public.charges c set claimed_at = now() from stuck where c.id = stuck.id
    returning c.id, c.attempts, c.amount_minor, c.currency, c.seat_id, c.pool_id, c.business_id
  )
  select cl.id, cl.attempts, cl.amount_minor, cl.currency, sc.stripe_customer_id, r.stripe_payment_method_id,
         cl.pool_id, cl.business_id, format('Poolr: %s, Pool #%s', pr.name, p.number)
    from claimed cl
    join public.pool_seats s on s.id = cl.seat_id
    join public.pools p on p.id = cl.pool_id
    join public.products pr on pr.id = p.product_id
    left join private.stripe_customers sc on sc.business_id = cl.business_id
    left join private.payment_method_refs r on r.payment_method_id = s.payment_method_id;
end $$;

-- Remember the PaymentIntent of the current attempt (before its outcome is known).
create or replace function private.record_payment_intent(p_charge uuid, p_payment_intent text) returns void
language sql security definer set search_path = '' as $$
  insert into private.charge_refs (charge_id, stripe_payment_intent_id) values (p_charge, p_payment_intent)
  on conflict (charge_id) do update set stripe_payment_intent_id = excluded.stripe_payment_intent_id;
$$;

-- Remove a seat for missed payments: it leaves (the others are protected),
-- the joiner's account is frozen and their standing drops.
create or replace function private.remove_for_non_payment(p_seat uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare s public.pool_seats;
begin
  select * into s from public.pool_seats where id = p_seat;
  if s.status not in ('pledged', 'active', 'notice') then return; end if;
  perform private.seat_leaves(s.id, false);
  update public.pool_seats set status = 'removed' where id = s.id;
  update public.profiles set frozen = true, frozen_reason = 'missed_payments', standing = 'member' where id = s.joined_by;
  perform private.notify('seat.removed_non_payment', s.business_id, jsonb_build_object('pool_id', s.pool_id));
  perform private.audit_as('charge-runner', 'seat.removed_non_payment', 'pool_seat', s.id::text);
end $$;

-- Record the outcome of a payment attempt (runner or webhook). Idempotent.
create or replace function private.charge_result(p_charge uuid, p_succeeded boolean, p_payment_intent text,
  p_error text default null, p_requires_action boolean default false) returns text
language plpgsql security definer set search_path = '' as $$
declare c public.charges; v_retries int; v_over int; v_next interval; v_latest text; v_seat public.seat_status;
begin
  select * into c from public.charges where id = p_charge for update;
  if not found then raise exception 'unknown charge %', p_charge; end if;
  select stripe_payment_intent_id into v_latest from private.charge_refs where charge_id = c.id;
  -- A late failure from an earlier attempt must not fail the current one.
  if not p_succeeded and p_payment_intent is not null and v_latest is not null and v_latest <> p_payment_intent then
    return 'stale';
  end if;
  -- A failure only counts while the charge is being attempted.
  if not p_succeeded and c.status <> 'processing' then return c.status::text; end if;
  insert into private.charge_refs (charge_id, stripe_payment_intent_id, last_error) values (c.id, p_payment_intent, p_error)
  on conflict (charge_id) do update set stripe_payment_intent_id = coalesce(excluded.stripe_payment_intent_id, private.charge_refs.stripe_payment_intent_id),
                                        last_error = excluded.last_error;
  if c.status in ('succeeded', 'refunded', 'partially_refunded') then return c.status::text; end if;

  if p_succeeded then
    select status into v_seat from public.pool_seats where id = c.seat_id;
    if c.status = 'cancelled' or v_seat in ('removed', 'left', 'cancelled') and c.status = 'failed' then
      -- Money arrived for a charge we had given up on: record it and give it back.
      update public.charges set status = 'succeeded', paid_at = now(), next_attempt_at = null where id = c.id;
      insert into public.refunds (charge_id, business_id, amount_minor, source, reason)
      values (c.id, c.business_id, c.amount_minor, 'poolr', 'Payment arrived after the charge was closed');
      perform private.audit_as('stripe', 'charge.late_success_refunded', 'charge', c.id::text);
      return 'refunded_late';
    end if;
    update public.charges set status = 'succeeded', paid_at = now(), next_attempt_at = null,
           invoice_number = coalesce(invoice_number, 'POOLR-' || to_char(now(), 'YYYY') || '-' || lpad(nextval('private.invoice_seq')::text, 7, '0'))
     where id = c.id;
    perform private.notify('charge.succeeded', c.business_id, jsonb_build_object('charge_id', c.id, 'amount_minor', c.amount_minor));
    return 'succeeded';
  end if;

  v_retries := private.rule_int('billing.retries')::int;
  v_over := private.rule_int('billing.retry_over_days')::int;
  if c.attempts > v_retries then
    update public.charges set status = 'failed', next_attempt_at = null where id = c.id;
    perform private.remove_for_non_payment(c.seat_id);
    return 'removed';
  end if;
  -- Spread retries over the window (3 retries over 7 days: about day 2, 4 and 7).
  v_next := case when p_requires_action then make_interval(days => greatest(v_over / v_retries, 1))
                 else make_interval(days => greatest(round(v_over::numeric * c.attempts / v_retries)::int
                                                   - round(v_over::numeric * (c.attempts - 1) / v_retries)::int, 1)) end;
  update public.charges set status = 'failed', next_attempt_at = now() + v_next where id = c.id;
  perform private.notify(case when p_requires_action then 'charge.needs_action' else 'charge.failed' end, c.business_id,
    jsonb_build_object('charge_id', c.id, 'next_attempt_at', now() + v_next));
  return 'retry';
end $$;

-- Chargeback: the charge is frozen; if the business loses, the joiner is banned.
create or replace function private.chargeback(p_payment_intent text, p_status text) returns void
language plpgsql security definer set search_path = '' as $$
declare c public.charges; v_joiner uuid;
begin
  select ch.* into c from public.charges ch join private.charge_refs r on r.charge_id = ch.id
   where r.stripe_payment_intent_id = p_payment_intent;
  if not found then return; end if;
  select joined_by into v_joiner from public.pool_seats where id = c.seat_id;
  update public.charges set held = true where id = c.id;
  update public.profiles set frozen = true, frozen_reason = 'chargeback' where id = v_joiner;
  if p_status = 'lost' then
    update public.profiles set banned = true where id = v_joiner;
    perform private.remove_for_non_payment(c.seat_id);
  end if;
  perform private.audit_as('stripe', 'charge.chargeback', 'charge', c.id::text, jsonb_build_object('status', p_status));
end $$;

-- Refund rows waiting to be sent to Stripe.
create or replace function private.claim_due_refunds(p_limit int default 50)
returns table (refund_id uuid, stripe_payment_intent_id text, amount_minor bigint)
language plpgsql security definer set search_path = '' as $$
begin
  return query
  select f.id, r.stripe_payment_intent_id, f.amount_minor
    from public.refunds f join private.charge_refs r on r.charge_id = f.charge_id
   where f.status = 'pending' and r.stripe_payment_intent_id is not null
   order by f.created_at limit p_limit
   for update of f skip locked;
end $$;

create or replace function private.refund_result(p_refund uuid, p_ok boolean) returns void
language sql security definer set search_path = '' as $$
  update public.refunds set status = case when p_ok then 'sent' else 'failed' end where id = p_refund and status = 'pending';
$$;

-- Unfreeze is an admin action (missed payment settled or chargeback won).
create or replace function public.unfreeze_member(p_user_id uuid, p_reason text)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff('admin') then perform private.err('NOT_ALLOWED'); end if;
  update public.profiles set frozen = false, frozen_reason = null where id = p_user_id and not banned;
  perform private.audit('member.unfreeze', 'profile', p_user_id::text, jsonb_build_object('reason', p_reason));
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.freeze_member(p_user_id uuid, p_reason text)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff('admin') or p_user_id = auth.uid() then perform private.err('NOT_ALLOWED'); end if;
  update public.profiles set frozen = true, frozen_reason = left(p_reason, 200) where id = p_user_id;
  perform private.audit('member.freeze', 'profile', p_user_id::text, jsonb_build_object('reason', p_reason));
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------------
-- Grants: edge functions (service role) only, apart from the member RPCs
-- ---------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array[
    'set_stripe_customer(uuid,text)', 'stripe_customer_for(uuid)',
    'record_payment_method(uuid,text,text,text,text,int,int)', 'claim_due_charges(int)',
    'charge_result(uuid,boolean,text,text,boolean)', 'chargeback(text,text)', 'remove_for_non_payment(uuid)',
    'claim_stuck_charges(int)', 'record_payment_intent(uuid,text)', 'rate_limit(text,int,interval)',
    'claim_due_refunds(int)', 'refund_result(uuid,boolean)'
  ] loop
    execute format('revoke all on function private.%s from public, anon, authenticated', f);
    execute format('grant execute on function private.%s to service_role', f);
  end loop;
  foreach f in array array['remove_payment_method(uuid)', 'change_seat_card(uuid,uuid)',
                           'unfreeze_member(uuid,text)', 'freeze_member(uuid,text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
grant usage on sequence private.invoice_seq to service_role;
