-- Leaving rules, protected prices and the Poolr price guarantee, the monthly
-- billing cycle, price changes as pools grow or shrink, and merging pools.
-- "Whoever breaks the pool pays for the pool." Every number comes from rules.

-- ---------------------------------------------------------------------------
-- Outbox: everything that should become a push/email (sent by notify-dispatch)
-- ---------------------------------------------------------------------------
create table private.outbox (
  id bigint generated always as identity primary key,
  kind text not null,
  business_id uuid,
  user_id uuid,
  vendor_id uuid,
  payload jsonb not null default '{}',
  created_at timestamptz not null default now(),
  sent_at timestamptz
);
create index outbox_unsent on private.outbox (id) where sent_at is null;

create or replace function private.notify(p_kind text, p_business uuid, p_payload jsonb default '{}',
  p_user uuid default null, p_vendor uuid default null) returns void
language sql security definer set search_path = '' as $$
  insert into private.outbox (kind, business_id, user_id, vendor_id, payload) values (p_kind, p_business, p_user, p_vendor, p_payload);
$$;

-- Tell every open seat's business in a pool.
create or replace function private.notify_pool(p_pool uuid, p_kind text, p_payload jsonb default '{}') returns void
language sql security definer set search_path = '' as $$
  insert into private.outbox (kind, business_id, payload)
  select p_kind, s.business_id, p_payload || jsonb_build_object('pool_id', p_pool)
  from public.pool_seats s where s.pool_id = p_pool and s.status in ('pledged', 'active', 'notice');
$$;

-- ---------------------------------------------------------------------------
-- Money that covers protected prices
-- ---------------------------------------------------------------------------
-- When a pool's price is protected after someone leaves, members keep paying
-- the old price; the gap to the real price is paid first from the leaver's
-- extra, then from Poolr's fee (the price guarantee). Charges record it.
alter table public.charges add column subsidy_minor bigint not null default 0 check (subsidy_minor >= 0);
-- A leaver's extra is not income for the vendor or Poolr: it is held in the
-- pool's leaver fund and reaches the vendor only through subsidised charges.
alter table public.charges add column fund_minor bigint not null default 0 check (fund_minor >= 0);
alter table public.charges drop constraint split_adds_up;
alter table public.charges add constraint split_adds_up
  check (tax_minor + fee_minor + vendor_minor + fund_minor = amount_minor + subsidy_minor);

-- Merges move seats between pools, so the size check also watches pool_id.
drop trigger pool_seats_size on public.pool_seats;
create constraint trigger pool_seats_size after insert or update of status, pool_id on public.pool_seats
  deferrable initially immediate for each row execute function private.check_pool_size();

-- Net amount to a gross price (adds VAT where prices include it).
create or replace function private.gross_from_net(p_net bigint, p_country char(2)) returns bigint
language sql stable security definer set search_path = '' as $$
  select p_net + coalesce((select (p_net * c.vat_rate_bps + 5000) / 10000 from public.countries c where c.code = p_country), 0);
$$;

alter table public.pools add column guarantee_left_minor bigint not null default 0;
alter table public.pools add column price_changed_at timestamptz;

create table public.ledger_entries (
  id bigint generated always as identity primary key,
  account text not null check (account in ('leaver_fund', 'guarantee', 'vendor_reserve', 'poolr_reserve')),
  vendor_id uuid references public.vendors (id),
  pool_id uuid references public.pools (id),
  amount_minor bigint not null,            -- + in, - out
  currency char(3) not null,
  reason text not null,
  charge_id uuid references public.charges (id),
  created_at timestamptz not null default now()
);
create index ledger_pool on public.ledger_entries (pool_id, account);

create table public.refunds (
  id uuid primary key default gen_random_uuid(),
  charge_id uuid not null references public.charges (id),
  business_id uuid not null references public.businesses (id),
  amount_minor bigint not null check (amount_minor > 0),
  source text not null check (source in ('poolr', 'vendor_payout', 'vendor_reserve', 'poolr_reserve')),
  reason text not null,
  status text not null default 'pending' check (status in ('pending', 'sent', 'failed')),
  created_at timestamptz not null default now()
);

alter table public.ledger_entries enable row level security;
alter table public.refunds enable row level security;
grant select on public.refunds to authenticated;
create policy refunds_biz on public.refunds for select to authenticated
  using (private.is_business_member(business_id, '{owner,invoices_only}') or private.is_staff('finance'));
grant select on public.ledger_entries to authenticated;
create policy ledger_read on public.ledger_entries for select to authenticated
  using (private.is_staff('finance') or (account = 'vendor_reserve' and private.is_vendor_member(vendor_id, '{owner,finance}')));

-- ---------------------------------------------------------------------------
-- Prices
-- ---------------------------------------------------------------------------
-- The price a pool of its current size really costs per seat.
create or replace function private.real_price(p_pool uuid) returns bigint
language sql stable security definer set search_path = '' as $$
  select case
    when p.ends_at is not null and p.ends_at <= now() and pr.price_after_minor is not null then pr.price_after_minor
    else coalesce(private.tier_price(pr.id, private.open_seats(p.id)), pr.normal_price_minor) end
  from public.pools p join public.products pr on pr.id = p.product_id where p.id = p_pool;
$$;

-- Set the pool's member price for the next bills.
-- Lower real price: applies from the next bill. Protected: stays at the old price.
-- Higher real price after protection: moves up one tier per month.
create or replace function private.reprice_pool(p_pool uuid) returns bigint
language plpgsql security definer set search_path = '' as $$
declare p public.pools; v_real bigint; v_new bigint; v_product uuid;
begin
  select * into p from public.pools where id = p_pool for update;
  if p.status <> 'live' then return p.current_price_minor; end if;
  v_product := p.product_id;
  v_real := private.real_price(p_pool);
  if p.protected_until is not null and p.protected_until > now() then
    v_new := least(p.protected_price_minor, v_real);
  elsif v_real <= p.current_price_minor then
    v_new := v_real;
  elsif p.price_changed_at is not null and p.price_changed_at > now() - interval '1 month' then
    v_new := p.current_price_minor;                    -- one step per month
  else
    v_new := coalesce((select min(price_minor) from public.product_tiers
                        where product_id = v_product and price_minor > p.current_price_minor and price_minor <= v_real), v_real);
  end if;
  if p.protected_until is not null and p.protected_until <= now() then
    update public.pools set protected_until = null, protected_price_minor = null where id = p_pool;
  end if;
  if v_new is distinct from p.current_price_minor then
    update public.pools set current_price_minor = v_new, price_changed_at = now() where id = p_pool;
    insert into public.pool_events (pool_id, kind, seats_now) values (p_pool, 'price_changed', private.open_seats(p_pool));
    perform private.notify_pool(p_pool, 'pool.price_changed', jsonb_build_object('from_minor', p.current_price_minor, 'to_minor', v_new));
  end if;
  return v_new;
end $$;

-- A charge where the member pays p_amount but the vendor is paid on p_real;
-- the gap comes from the pool's leaver fund, then the Poolr guarantee (never
-- more than Poolr's own fee on that charge). Returns the charge id.
create or replace function private.charge_seat(p_seat uuid, p_kind public.charge_kind, p_amount bigint,
  p_period_start timestamptz, p_period_end timestamptz) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  s record; v_real bigint; v_tax bigint; v_real_net bigint; v_fee bigint; v_vendor bigint;
  v_gap bigint; v_fund bigint; v_from_fund bigint := 0; v_from_guarantee bigint := 0; v_amount bigint := p_amount; v_id uuid;
begin
  select ps.id, ps.pool_id, ps.business_id, pr.vendor_id, pr.currency, b.country_code, t.fee_bps, p.guarantee_left_minor
    into s
    from public.pool_seats ps join public.pools p on p.id = ps.pool_id join public.products pr on pr.id = p.product_id
    join public.businesses b on b.id = ps.business_id join public.vendor_terms t on t.vendor_id = pr.vendor_id
   where ps.id = p_seat;
  v_real := greatest(private.real_price(s.pool_id), p_amount);
  v_real_net := v_real - private.tax_inside_minor(v_real, s.country_code);
  v_fee := least(private.fee_minor(v_real_net, s.fee_bps, s.country_code), v_real_net);
  v_vendor := v_real_net - v_fee;
  v_gap := v_real_net - (p_amount - private.tax_inside_minor(p_amount, s.country_code));
  if v_gap > 0 then
    v_fund := coalesce((select sum(amount_minor) from public.ledger_entries where pool_id = s.pool_id and account = 'leaver_fund'), 0);
    v_from_fund := least(v_gap, greatest(v_fund, 0));
    v_from_guarantee := least(v_gap - v_from_fund, s.guarantee_left_minor, v_fee);
    if v_from_fund + v_from_guarantee < v_gap then
      -- Protection has run out: the member pays the rest of the real price
      -- (the subsidy is net, so convert what the member owes back to gross).
      v_amount := private.gross_from_net(v_real_net - (v_from_fund + v_from_guarantee), s.country_code);
    end if;
  end if;
  v_tax := private.tax_inside_minor(v_amount, s.country_code);
  -- Poolr's guarantee comes out of its fee; the vendor is always paid in full.
  v_fee := v_amount - v_tax + v_from_fund + v_from_guarantee - v_vendor;
  insert into public.charges (seat_id, business_id, pool_id, vendor_id, kind, period_start, period_end,
                              amount_minor, tax_minor, fee_minor, vendor_minor, subsidy_minor, currency)
  values (s.id, s.business_id, s.pool_id, s.vendor_id, p_kind, p_period_start, p_period_end,
          v_amount, v_tax, v_fee, v_vendor, v_from_fund + v_from_guarantee, s.currency)
  on conflict on constraint one_charge_per_period do nothing
  returning id into v_id;
  if v_id is not null and v_from_fund > 0 then
    insert into public.ledger_entries (account, vendor_id, pool_id, amount_minor, currency, reason, charge_id)
    values ('leaver_fund', s.vendor_id, s.pool_id, -v_from_fund, s.currency, 'protected price', v_id);
  end if;
  if v_id is not null and v_from_guarantee > 0 then
    update public.pools set guarantee_left_minor = guarantee_left_minor - v_from_guarantee where id = s.pool_id;
    insert into public.ledger_entries (account, vendor_id, pool_id, amount_minor, currency, reason, charge_id)
    values ('guarantee', s.vendor_id, s.pool_id, -v_from_guarantee, s.currency, 'Poolr price guarantee', v_id);
  end if;
  return v_id;
end $$;

-- ---------------------------------------------------------------------------
-- Leaving
-- ---------------------------------------------------------------------------
create or replace function private.notice_days(p_product uuid) returns int
language sql stable security definer set search_path = '' as $$
  select coalesce(notice_days, private.rule_int('leave.notice_days')::int) from public.products where id = p_product;
$$;

create or replace function public.leave_quote(p_seat_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare s public.pool_seats; p public.pools; pr public.products; v_days int; v_extra bigint; v_waiting boolean;
begin
  perform private.uid();
  select * into s from public.pool_seats where id = p_seat_id;
  if not found or not private.is_business_member(s.business_id, '{owner,can_join}') then perform private.err('NOT_FOUND'); end if;
  select * into p from public.pools where id = s.pool_id;
  select * into pr from public.products where id = p.product_id;
  if s.status <> 'active' or pr.deal_type <> 'monthly' then perform private.err('WRONG_STATE'); end if;
  v_days := private.notice_days(pr.id);
  v_extra := greatest(pr.normal_price_minor - p.current_price_minor, 0);
  v_waiting := exists (select 1 from public.seat_waitlist where product_id = pr.id);
  if s.committed_until is not null and s.committed_until > now() then
    return jsonb_build_object('type', 'committed', 'committed_until', s.committed_until, 'replacement_waiting', v_waiting,
      'explanation', 'This pool has a fixed term. You can leave free if another business takes your seat.');
  end if;
  return jsonb_build_object(
    'type', case when v_waiting then 'replacement_likely' else 'notice' end,
    'notice_days', v_days, 'leaves_at', now() + make_interval(days => v_days),
    'last_month_minor', pr.normal_price_minor, 'extra_minor', v_extra, 'currency', pr.currency,
    'explanation', format('You give %s days'' notice. Your last month is at the normal price, so the others keep their price for a while. If another business takes your seat, you leave straight away and get the extra back.', v_days));
end $$;

create or replace function public.give_notice(p_seat_id uuid, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare s public.pool_seats; p public.pools; pr public.products; v_leaves timestamptz; v_extra bigint; v_charge uuid;
begin
  perform private.uid();
  select * into s from public.pool_seats where id = p_seat_id;
  if not found or not private.is_business_member(s.business_id, '{owner,can_join}') then perform private.err('NOT_FOUND'); end if;
  select * into p from public.pools where id = s.pool_id for update;
  select * into pr from public.products where id = p.product_id;
  if s.status <> 'active' or pr.deal_type <> 'monthly' then perform private.err('WRONG_STATE'); end if;
  if s.committed_until is not null and s.committed_until > now() then
    perform private.err('COMMITTED', 'This pool has a fixed term until ' || to_char(s.committed_until, 'DD Mon YYYY') || '.');
  end if;
  v_leaves := now() + make_interval(days => private.notice_days(pr.id));
  update public.pool_seats set status = 'notice', notice_at = now(), leaves_at = v_leaves where id = s.id;
  -- Last month at the normal price: the extra is charged now and held in the
  -- pool's leaver fund (no fee, nothing to the vendor directly).
  v_extra := greatest(pr.normal_price_minor - p.current_price_minor, 0);
  if v_extra > 0 then
    insert into public.charges (seat_id, business_id, pool_id, vendor_id, kind, period_start, period_end,
                                amount_minor, tax_minor, fee_minor, vendor_minor, fund_minor, currency)
    select s.id, s.business_id, p.id, pr.vendor_id, 'leaver_month', now(), v_leaves, v_extra,
           private.tax_inside_minor(v_extra, b.country_code), 0, 0,
           v_extra - private.tax_inside_minor(v_extra, b.country_code), pr.currency
      from public.businesses b where b.id = s.business_id
    on conflict on constraint one_charge_per_period do nothing
    returning id into v_charge;
  end if;
  insert into public.pool_events (pool_id, kind, seats_now) values (p.id, 'seat_notice', private.open_seats(p.id));
  perform private.notify_pool(p.id, 'pool.member_leaving', jsonb_build_object('leaves_at', v_leaves));
  perform private.audit('seat.notice', 'pool_seat', s.id::text, jsonb_build_object('reason', p_reason, 'extra_minor', v_extra));
  return jsonb_build_object('seat_id', s.id, 'status', 'notice', 'leaves_at', v_leaves, 'charged_minor', v_extra);
end $$;

-- Give back the leaver's extra (seat taken, or notice withdrawn).
create or replace function private.return_leaver_extra(p_seat uuid, p_reason text) returns void
language plpgsql security definer set search_path = '' as $$
declare c public.charges;
begin
  for c in select * from public.charges where seat_id = p_seat and kind = 'leaver_month' and status in ('pending', 'failed', 'succeeded') loop
    if c.status = 'succeeded' then
      insert into public.refunds (charge_id, business_id, amount_minor, source, reason) values (c.id, c.business_id, c.amount_minor, 'poolr', p_reason);
      update public.charges set status = 'refunded' where id = c.id;
    else
      update public.charges set status = 'cancelled', next_attempt_at = null where id = c.id;
    end if;
  end loop;
end $$;

create or replace function public.withdraw_notice(p_seat_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare s public.pool_seats;
begin
  perform private.uid();
  select * into s from public.pool_seats where id = p_seat_id;
  if not found or not private.is_business_member(s.business_id, '{owner,can_join}') then perform private.err('NOT_FOUND'); end if;
  perform 1 from public.pools where id = s.pool_id for update;
  update public.pool_seats set status = 'active', notice_at = null, leaves_at = null where id = s.id and status = 'notice';
  if not found then perform private.err('WRONG_STATE'); end if;
  perform private.return_leaver_extra(s.id, 'Notice withdrawn');
  insert into public.pool_events (pool_id, kind, seats_now) values (s.pool_id, 'seat_stayed', private.open_seats(s.pool_id));
  perform private.audit('seat.withdraw_notice', 'pool_seat', s.id::text);
  return jsonb_build_object('seat_id', s.id, 'status', 'active');
end $$;

-- A seat leaves the pool for good. p_replaced: another business took the seat.
create or replace function private.seat_leaves(p_seat uuid, p_replaced boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare s public.pool_seats; p public.pools; v_fund bigint; v_country char(2); v_currency char(3); v_vendor uuid;
begin
  select * into s from public.pool_seats where id = p_seat for update;
  select * into p from public.pools where id = s.pool_id for update;
  update public.pool_seats set status = 'left', left_at = now() where id = s.id;
  if p_replaced then
    perform private.return_leaver_extra(s.id, 'Your seat was taken, so you left free');
  else
    -- The leaver's extra (net of tax) funds the others' old price; then the
    -- Poolr guarantee runs for the configured months, up to the cap.
    select b.country_code, pr.currency, pr.vendor_id into v_country, v_currency, v_vendor
      from public.businesses b, public.products pr where b.id = s.business_id and pr.id = p.product_id;
    v_fund := coalesce((select sum(fund_minor) from public.charges
                         where seat_id = s.id and kind = 'leaver_month' and status = 'succeeded'), 0);
    if v_fund > 0 then
      insert into public.ledger_entries (account, vendor_id, pool_id, amount_minor, currency, reason)
      values ('leaver_fund', v_vendor, p.id, v_fund, v_currency, 'leaver''s last month');
    end if;
    if private.open_seats(p.id) > 0 then
      update public.pools set
        protected_price_minor = coalesce(protected_price_minor, current_price_minor),
        protected_until = greatest(coalesce(protected_until, now()),
          now() + make_interval(months => (private.rule_int('leave.leaver_months') + private.rule_int('leave.guarantee_months'))::int)),
        guarantee_left_minor = guarantee_left_minor + private.rule_int('leave.guarantee_cap_minor', v_country)
      where id = p.id;
    end if;
  end if;
  if private.open_seats(p.id) = 0 then
    update public.pools set status = 'ended' where id = p.id;
  end if;
  insert into public.pool_events (pool_id, kind, seats_now) values (p.id, 'seat_left', private.open_seats(p.id));
  perform private.notify(case when p_replaced then 'seat.left_free' else 'seat.left' end, s.business_id, jsonb_build_object('pool_id', p.id));
  -- Offer the free seat to businesses waiting for this deal (Pro first).
  if not p_replaced then
    insert into private.outbox (kind, business_id, payload)
    select 'seat.offered', w.business_id, jsonb_build_object('pool_id', p.id, 'product_id', p.product_id)
      from public.seat_waitlist w where w.product_id = p.product_id
     order by w.is_pro desc, w.created_at limit 3;
  end if;
  perform private.audit_as('system', 'seat.left', 'pool_seat', s.id::text, jsonb_build_object('replaced', p_replaced));
end $$;

-- When a new business takes a seat in a running pool, the first business on
-- notice leaves straight away, free.
create or replace function private.on_seat_activated() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_leaver uuid;
begin
  if new.status = 'active' and (tg_op = 'INSERT' or old.status = 'pledged') then
    select id into v_leaver from public.pool_seats
     where pool_id = new.pool_id and status = 'notice' and id <> new.id order by notice_at limit 1;
    if v_leaver is not null then perform private.seat_leaves(v_leaver, true); end if;
  end if;
  return null;
end $$;
create trigger pool_seats_replacement after insert or update of status on public.pool_seats
  for each row execute function private.on_seat_activated();

-- ---------------------------------------------------------------------------
-- Scheduled work
-- ---------------------------------------------------------------------------
-- Seats whose notice has run out leave.
create or replace function private.process_leavers() returns int
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  if not pg_try_advisory_xact_lock(hashtextextended('job:process_leavers', 0)) then return 0; end if;  -- one run at a time
  for r in select id from public.pool_seats where status = 'notice' and leaves_at <= now() loop
    perform private.seat_leaves(r.id, false); n := n + 1;
  end loop;
  return n;
end $$;

-- Next month's charge for every running monthly seat that is due.
create or replace function private.run_billing_cycle() returns int
language plpgsql security definer set search_path = '' as $$
declare r record; v_price bigint; n int := 0; v_pool uuid := null;
begin
  if not pg_try_advisory_xact_lock(hashtextextended('job:run_billing_cycle', 0)) then return 0; end if;  -- one run at a time
  for r in select s.id, s.pool_id, s.period_end, s.status, s.leaves_at
             from public.pool_seats s join public.pools p on p.id = s.pool_id join public.products pr on pr.id = p.product_id
            where s.status in ('active', 'notice') and p.status = 'live' and pr.deal_type = 'monthly'
              and s.period_end <= now()
            order by s.pool_id loop
    if r.status = 'notice' and r.leaves_at <= r.period_end then continue; end if;  -- leaves before this period
    if v_pool is distinct from r.pool_id then v_price := private.reprice_pool(r.pool_id); v_pool := r.pool_id; end if;
    perform private.charge_seat(r.id, 'pool_period', v_price, r.period_end, r.period_end + interval '1 month');
    update public.pool_seats set period_end = r.period_end + interval '1 month' where id = r.id;
    n := n + 1;
  end loop;
  return n;
end $$;

-- Start a forming pool that has reached its size (used by merging).
create or replace function private.kickoff_pool(p_pool uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare p public.pools; pr public.products; v_price bigint; r record;
begin
  select * into p from public.pools where id = p_pool for update;
  select * into pr from public.products where id = p.product_id;
  if p.status <> 'forming' or private.open_seats(p.id) < pr.start_at then return; end if;
  v_price := private.tier_price(pr.id, private.open_seats(p.id));
  update public.pools set status = 'live', started_at = now(), current_price_minor = v_price,
         ends_at = case when pr.ends_after_months is not null then now() + make_interval(months => pr.ends_after_months) end
   where id = p.id;
  for r in select id from public.pool_seats where pool_id = p.id and status = 'pledged' loop
    perform private.activate_seat(r.id, v_price);
  end loop;
  insert into public.pool_events (pool_id, kind, seats_now) values (p.id, 'kicked_off', private.open_seats(p.id));
  perform private.notify_pool(p.id, 'pool.kicked_off', jsonb_build_object('price_minor', v_price));
end $$;

-- Merge pools of the same deal when they fit in one pool and nobody's price
-- goes up. Forming pools merge (and start if big enough); live monthly pools
-- merge into the bigger one, with the lower price from each member's next bill.
create or replace function private.merge_pools() returns int
language plpgsql security definer set search_path = '' as $$
declare a record; b record; n int := 0; v_max int := private.rule_int('pool.max_seats')::int; v_price bigint;
begin
  if not pg_try_advisory_xact_lock(hashtextextended('job:merge_pools', 0)) then return 0; end if;  -- one run at a time
  for a in select p.id, p.product_id, p.status from public.pools p join public.products pr on pr.id = p.product_id
            where p.status in ('forming', 'live') and (p.status = 'forming' or pr.deal_type = 'monthly')
            order by private.open_seats(p.id) desc, p.number loop
    continue when (select status from public.pools where id = a.id) not in ('forming', 'live');
    for b in select p.id from public.pools p
              where p.product_id = a.product_id and p.status = a.status and p.id <> a.id
                and private.open_seats(p.id) <= private.open_seats(a.id)
                and private.open_seats(p.id) + private.open_seats(a.id) <= v_max
              order by private.open_seats(p.id) desc, p.number loop
      continue when (select status from public.pools where id = b.id) <> a.status;
      continue when private.open_seats(a.id) + private.open_seats(b.id) > v_max;
      perform pg_advisory_xact_lock(hashtextextended('join:' || a.product_id::text, 0));
      perform 1 from public.pools where id in (a.id, b.id) order by id for update;
      -- Re-check under the locks: a join may have landed since the loop read the sizes.
      continue when (select count(*) from public.pools where id in (a.id, b.id) and status = a.status) < 2;
      continue when private.taken_seats(a.id) + private.taken_seats(b.id) > v_max
                 or exists (select 1 from public.pool_seats where pool_id in (a.id, b.id) and status = 'notice');
      if a.status = 'live' then
        -- Only if the merged price is no higher than either pool pays now.
        v_price := private.tier_price(a.product_id, private.open_seats(a.id) + private.open_seats(b.id));
        continue when v_price > (select min(current_price_minor) from public.pools where id in (a.id, b.id))
                   or exists (select 1 from public.pools where id in (a.id, b.id) and protected_until > now());
      end if;
      perform private.notify_pool(b.id, 'pool.merged', jsonb_build_object('into_pool_id', a.id));
      update public.pool_seats set pool_id = a.id where pool_id = b.id and status in ('pledged', 'active', 'notice');
      update public.pools set status = 'merged', merged_into = a.id where id = b.id;
      insert into public.pool_events (pool_id, kind, seats_now) values (b.id, 'merged', 0), (a.id, 'merged_in', private.open_seats(a.id));
      perform private.audit_as('scheduler', 'pool.merge', 'pool', b.id::text, jsonb_build_object('into', a.id));
      n := n + 1;
      if a.status = 'forming' then perform private.kickoff_pool(a.id); exit; end if;
    end loop;
  end loop;
  return n;
end $$;

-- One-off and lifetime pools that never started close; pledges are released.
create or replace function private.close_stale_one_off_pools() returns int
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  if not pg_try_advisory_xact_lock(hashtextextended('job:close_stale_one_off_pools', 0)) then return 0; end if;  -- one run at a time
  for r in select p.id from public.pools p join public.products pr on pr.id = p.product_id
            where p.status = 'forming' and pr.deal_type in ('one_off', 'lifetime')
              and p.created_at < now() - make_interval(days => private.rule_int('pool.one_off_close_days')::int) loop
    perform private.notify_pool(r.id, 'pool.closed_unstarted');
    update public.pool_seats set status = 'cancelled', left_at = now() where pool_id = r.id and status = 'pledged';
    update public.pools set status = 'closed' where id = r.id;
    n := n + 1;
  end loop;
  return n;
end $$;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array['leave_quote(uuid)', 'give_notice(uuid,text)', 'withdraw_notice(uuid)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
  foreach f in array array['process_leavers()', 'run_billing_cycle()', 'merge_pools()', 'close_stale_one_off_pools()',
                           'reprice_pool(uuid)', 'kickoff_pool(uuid)'] loop
    execute format('grant execute on function private.%s to service_role', f);
  end loop;
end $$;
