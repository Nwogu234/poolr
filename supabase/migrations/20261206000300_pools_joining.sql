-- Pools: joining, pledges, kickstart, waitlist, payment methods, charges.
-- Leaving rules, billing cycle and merging follow in the next migration.


-- ---------------------------------------------------------------------------
-- Payment methods (card details stay at Stripe; we keep display fields)
-- ---------------------------------------------------------------------------
create table public.payment_methods (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  brand text not null,
  last4 char(4) not null,
  exp_month int not null check (exp_month between 1 and 12),
  exp_year int not null,
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  removed_at timestamptz
);
create index payment_methods_business on public.payment_methods (business_id) where removed_at is null;

create table private.payment_method_refs (
  payment_method_id uuid primary key references public.payment_methods (id) on delete cascade,
  stripe_payment_method_id text not null unique,
  stripe_customer_id text not null
);

create table private.stripe_customers (
  business_id uuid primary key references public.businesses (id) on delete cascade,
  stripe_customer_id text not null unique
);

-- ---------------------------------------------------------------------------
-- Pools and seats
-- ---------------------------------------------------------------------------
create table public.pools (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products (id),
  number int not null,
  status public.pool_status not null default 'forming',
  share_slug text not null unique default private.random_slug(10),
  started_at timestamptz,
  ends_at timestamptz,                 -- time-limited pools
  current_price_minor bigint,          -- price per seat at the pool's size now
  protected_price_minor bigint,        -- held after a leaver (leaving rules)
  protected_until timestamptz,
  merged_into uuid references public.pools (id),
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  unique (product_id, number)
);
create index pools_product_status on public.pools (product_id, status);

create table public.pool_seats (
  id uuid primary key default gen_random_uuid(),
  pool_id uuid not null references public.pools (id),
  product_id uuid not null references public.products (id),  -- copy of pools.product_id for the index below
  business_id uuid not null references public.businesses (id),
  joined_by uuid not null references auth.users (id),
  status public.seat_status not null default 'pledged',
  payment_method_id uuid references public.payment_methods (id),
  pledged_at timestamptz not null default now(),
  activated_at timestamptz,
  period_end timestamptz,              -- end of the period paid for (monthly)
  committed_until timestamptz,         -- fixed-term pools
  notice_at timestamptz,
  leaves_at timestamptz,
  left_at timestamptz,
  setup_confirmed_at timestamptz,      -- vendor says set up
  received_at timestamptz,             -- member says received
  terms_accepted_at timestamptz not null
);
-- One open seat per business per pool.
create unique index pool_seats_one_per_business on public.pool_seats (pool_id, business_id)
  where status in ('pledged', 'active', 'notice');
-- One open seat per business per deal, across all of that deal's pools.
create unique index pool_seats_one_per_deal on public.pool_seats (product_id, business_id)
  where status in ('pledged', 'active', 'notice');
create index pool_seats_business on public.pool_seats (business_id, status);
create index pool_seats_pool on public.pool_seats (pool_id, status);

-- Never more than pool.max_seats taken seats (backs up the RPC's row lock).
create or replace function private.check_pool_size() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  -- Seats on notice don't count: a newcomer may take one, and the leaver goes.
  if (select count(*) from public.pool_seats where pool_id = new.pool_id and status in ('pledged', 'active'))
     > private.rule_int('pool.max_seats') then
    raise exception using errcode = 'P0001', message = 'POOL_FULL', hint = 'This pool is full.';
  end if;
  return new;
end $$;
create constraint trigger pool_seats_size after insert or update of status on public.pool_seats
  deferrable initially immediate for each row execute function private.check_pool_size();

create table public.seat_waitlist (
  product_id uuid not null references public.products (id) on delete cascade,
  business_id uuid not null references public.businesses (id) on delete cascade,
  added_by uuid not null references auth.users (id),
  is_pro boolean not null default false,
  created_at timestamptz not null default now(),
  primary key (product_id, business_id)
);

-- Safe, small events for realtime (no personal or money fields).
create table public.pool_events (
  id bigint generated always as identity primary key,
  pool_id uuid not null references public.pools (id),
  kind text not null,                  -- seat_pledged, seat_cancelled, kicked_off, price_changed, seat_left...
  seats_now int,
  created_at timestamptz not null default now()
);
create index pool_events_pool on public.pool_events (pool_id, id);

-- ---------------------------------------------------------------------------
-- Charges (money rows first; the charge runner sends them to Stripe)
-- ---------------------------------------------------------------------------
create table public.charges (
  id uuid primary key default gen_random_uuid(),
  seat_id uuid not null references public.pool_seats (id),
  business_id uuid not null references public.businesses (id),
  pool_id uuid not null references public.pools (id),
  vendor_id uuid not null references public.vendors (id),
  kind public.charge_kind not null,
  period_start timestamptz,
  period_end timestamptz,
  amount_minor bigint not null check (amount_minor >= 0),
  tax_minor bigint not null default 0,
  fee_minor bigint not null default 0,
  vendor_minor bigint not null default 0,
  currency char(3) not null,
  status public.charge_status not null default 'pending',
  attempts int not null default 0,
  next_attempt_at timestamptz default now(),
  release_at timestamptz,              -- when the vendor's share may be paid out
  held boolean not null default false, -- frozen by an open problem report
  invoice_number text unique,
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  constraint split_adds_up check (tax_minor + fee_minor + vendor_minor = amount_minor),
  -- one charge per seat per period: the Stripe idempotency key is the row id
  constraint one_charge_per_period unique (seat_id, kind, period_start)
);
create index charges_due on public.charges (next_attempt_at) where status in ('pending', 'failed');
create index charges_business on public.charges (business_id, created_at desc);

create table private.charge_refs (
  charge_id uuid primary key references public.charges (id),
  stripe_payment_intent_id text unique,
  last_error text
);

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
create or replace function private.can_see_pool(p_pool uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select private.is_staff()
      or exists (select 1 from public.pool_seats s join public.business_members m on m.business_id = s.business_id
                 where s.pool_id = p_pool and m.user_id = auth.uid() and s.status <> 'cancelled')
      or exists (select 1 from public.pools p join public.products pr on pr.id = p.product_id
                 where p.id = p_pool and private.is_vendor_member(pr.vendor_id));
$$;
grant execute on function private.can_see_pool(uuid) to authenticated, service_role;

-- Pool size for pricing: everyone still paying, including those on notice.
create or replace function private.open_seats(p_pool uuid) returns int
language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.pool_seats where pool_id = p_pool and status in ('pledged', 'active', 'notice');
$$;

-- Seats nobody can take: a seat on notice can be taken by a new business,
-- which lets the leaver go straight away, free (leaving rules).
create or replace function private.taken_seats(p_pool uuid) returns int
language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.pool_seats where pool_id = p_pool and status in ('pledged', 'active');
$$;

-- Price per seat for a pool of p_seats: the biggest tier at or below that size.
create or replace function private.tier_price(p_product uuid, p_seats int) returns bigint
language sql stable security definer set search_path = '' as $$
  select price_minor from public.product_tiers where product_id = p_product and seats <= p_seats
  order by seats desc limit 1;
$$;

-- Insert a charge with the fee/tax split for one seat.
create or replace function private.create_charge(p_seat uuid, p_kind public.charge_kind, p_amount bigint,
  p_period_start timestamptz, p_period_end timestamptz) returns uuid
language plpgsql security definer set search_path = '' as $$
declare s record; v_tax bigint; v_fee bigint; v_id uuid;
begin
  select ps.id, ps.pool_id, ps.business_id, pr.vendor_id, pr.currency, b.country_code, t.fee_bps
    into s
    from public.pool_seats ps join public.pools p on p.id = ps.pool_id
    join public.products pr on pr.id = p.product_id
    join public.businesses b on b.id = ps.business_id
    join public.vendor_terms t on t.vendor_id = pr.vendor_id
   where ps.id = p_seat;
  v_tax := private.tax_inside_minor(p_amount, s.country_code);
  v_fee := least(private.fee_minor(p_amount - v_tax, s.fee_bps, s.country_code), p_amount - v_tax);
  insert into public.charges (seat_id, business_id, pool_id, vendor_id, kind, period_start, period_end,
                              amount_minor, tax_minor, fee_minor, vendor_minor, currency)
  values (s.id, s.business_id, s.pool_id, s.vendor_id, p_kind, p_period_start, p_period_end,
          p_amount, v_tax, v_fee, p_amount - v_tax - v_fee, s.currency)
  on conflict on constraint one_charge_per_period do nothing
  returning id into v_id;
  return v_id;
end $$;

-- Turn one seat on: active, first period, first charge.
create or replace function private.activate_seat(p_seat uuid, p_price bigint) returns void
language plpgsql security definer set search_path = '' as $$
declare v_deal public.deal_type; v_term public.pool_term; v_months int; v_end timestamptz;
begin
  select pr.deal_type, pr.term, pr.term_months into v_deal, v_term, v_months
    from public.pool_seats s join public.pools p on p.id = s.pool_id join public.products pr on pr.id = p.product_id
   where s.id = p_seat;
  v_end := case when v_deal = 'monthly' then now() + interval '1 month' end;
  update public.pool_seats set status = 'active', activated_at = now(), period_end = v_end,
         committed_until = case when v_term = 'fixed' then now() + make_interval(months => v_months) end
   where id = p_seat;
  perform private.create_charge(p_seat, case when v_deal = 'monthly' then 'pool_period' else 'one_off' end::public.charge_kind,
                                p_price, now(), v_end);
end $$;

-- ---------------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------------
alter table public.payment_methods enable row level security;
alter table public.pools enable row level security;
alter table public.pool_seats enable row level security;
alter table public.seat_waitlist enable row level security;
alter table public.pool_events enable row level security;
alter table public.charges enable row level security;

grant select on public.payment_methods to authenticated;
create policy payment_methods_biz on public.payment_methods for select to authenticated
  using (private.is_business_member(business_id, '{owner,can_join}'));

-- Column list leaves out created_by and share_slug (members get their pool's
-- link from my_pools; listing slugs would make invites a directory). Forming pools of live deals are open to
-- anyone (the Deals tab and invite pages show them).
-- security-reviewed: forming pools of live deals are public; no user ids exposed
grant select (id, product_id, number, status, started_at, ends_at, current_price_minor,
              protected_price_minor, protected_until, merged_into, created_at) on public.pools to anon, authenticated;
create policy pools_read on public.pools for select to authenticated
  using (private.can_see_pool(id) or (status = 'forming' and private.product_visible(product_id)));
create policy pools_read_forming on public.pools for select to anon
  using (status = 'forming' and private.product_visible(product_id));

grant select on public.pool_seats to authenticated;
create policy seats_read on public.pool_seats for select to authenticated
  using (private.is_business_member(business_id) or private.is_staff()
         or exists (select 1 from public.pools p join public.products pr on pr.id = p.product_id
                    where p.id = pool_id and private.is_vendor_member(pr.vendor_id)));

grant select on public.seat_waitlist to authenticated;
create policy waitlist_biz on public.seat_waitlist for select to authenticated
  using (private.is_business_member(business_id) or private.is_staff());

grant select on public.pool_events to authenticated;
create policy pool_events_read on public.pool_events for select to authenticated
  using (private.can_see_pool(pool_id));

-- Members see what they paid, never Poolr's fee or the vendor's share.
grant select (id, seat_id, business_id, pool_id, kind, period_start, period_end, amount_minor, tax_minor,
              currency, status, invoice_number, paid_at, created_at) on public.charges to authenticated;
create policy charges_biz on public.charges for select to authenticated
  using (private.is_business_member(business_id, '{owner,invoices_only}')
         or (private.is_business_member(business_id)
             and exists (select 1 from public.pool_seats s where s.id = seat_id and s.joined_by = auth.uid()))
         or private.is_staff('finance'));

alter publication supabase_realtime add table public.pool_events;

-- ---------------------------------------------------------------------------
-- Joining
-- ---------------------------------------------------------------------------
create or replace function public.join_pool(p_product_id uuid, p_business_id uuid, p_payment_method_id uuid,
  p_accept_terms boolean, p_pool_id uuid default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := private.uid();
  pr public.products;
  v_vendor public.vendors;
  v_biz public.businesses;
  v_member public.business_members;
  v_pool public.pools;
  v_seat uuid;
  v_seats int;
  v_price bigint;
  v_kicked boolean := false;
  v_limit int;
  r record;
begin
  if not coalesce(p_accept_terms, false) then perform private.err('TERMS_NOT_ACCEPTED', 'Please accept the pool terms.'); end if;
  select * into v_member from public.business_members where business_id = p_business_id and user_id = v_uid;
  if not found or v_member.role = 'invoices_only' then perform private.err('NOT_ALLOWED', 'You cannot join pools for this business.'); end if;
  if (select frozen or banned from public.profiles where id = v_uid) then perform private.err('ACCOUNT_FROZEN'); end if;
  select * into v_biz from public.businesses where id = p_business_id;

  select * into pr from public.products where id = p_product_id;
  select * into v_vendor from public.vendors where id = pr.vendor_id;
  if pr.id is null or pr.status <> 'live' or v_vendor.status <> 'approved' or v_vendor.grade = 'inadequate' then
    perform private.err('PRODUCT_NOT_LIVE', 'This deal is not open right now.');
  end if;
  if exists (select 1 from public.product_regions where product_id = pr.id)
       and not exists (select 1 from public.product_regions where product_id = pr.id and country_code = v_biz.country_code)
     or (select currency from public.countries where code = v_biz.country_code) <> pr.currency then
    perform private.err('NOT_IN_REGION', 'This deal is not offered where your business is.');
  end if;
  if not exists (select 1 from public.payment_methods where id = p_payment_method_id and business_id = p_business_id and removed_at is null) then
    perform private.err('NO_PAYMENT_METHOD', 'Please add a card for this business.');
  end if;
  if exists (select 1 from public.pool_seats s join public.pools p on p.id = s.pool_id
             where p.product_id = pr.id and s.business_id = p_business_id and s.status in ('pledged', 'active', 'notice')) then
    perform private.err('ALREADY_IN_POOL', 'Your business is already in a pool for this deal.');
  end if;
  v_limit := private.rule_int(case when (select is_pro from public.profiles where id = v_uid)
                                   then 'pool.pro_member_max_pools' else 'pool.free_member_max_pools' end);
  if (select count(*) from public.pool_seats where business_id = p_business_id and status in ('pledged', 'active', 'notice')) >= v_limit then
    perform private.err('POOL_LIMIT_REACHED', 'You have reached the number of pools your plan allows.');
  end if;
  if v_member.monthly_limit_minor is not null and pr.deal_type = 'monthly' and
     coalesce((select sum(coalesce(p.current_price_minor, private.tier_price(p.product_id, p2.start_at)))
               from public.pool_seats s join public.pools p on p.id = s.pool_id join public.products p2 on p2.id = p.product_id
               where s.joined_by = v_uid and s.business_id = p_business_id and s.status in ('pledged', 'active', 'notice')), 0)
     + private.tier_price(pr.id, pr.start_at) > v_member.monthly_limit_minor then
    perform private.err('SPEND_LIMIT', 'This would go over your monthly limit for this business.');
  end if;

  -- Serialise joins per deal: stops a double tap landing one business in two
  -- pools, and two first joiners both creating "Pool #1". The pool row lock
  -- below still guards the last seat.
  perform pg_advisory_xact_lock(hashtextextended('join:' || pr.id::text, 0));
  if exists (select 1 from public.pool_seats where product_id = pr.id and business_id = p_business_id
             and status in ('pledged', 'active', 'notice')) then
    perform private.err('ALREADY_IN_POOL', 'Your business is already in a pool for this deal.');
  end if;

  -- Pick the pool, under a row lock so two joiners can't both take the last seat.
  if p_pool_id is not null then
    select * into v_pool from public.pools where id = p_pool_id and product_id = pr.id for update;
    if not found or v_pool.status not in ('forming', 'live') then perform private.err('NOT_FOUND', 'This pool is no longer open.'); end if;
  else
    -- A live pool with room (when nobody is waiting), else the forming pool closest to starting.
    select p.* into v_pool from public.pools p
     where p.product_id = pr.id and p.status = 'live' and private.taken_seats(p.id) < private.rule_int('pool.max_seats')
       and pr.deal_type = 'monthly'
       and not exists (select 1 from public.seat_waitlist w where w.product_id = pr.id and w.business_id <> p_business_id)
     order by private.open_seats(p.id) desc, p.number limit 1 for update;
    if not found then
      select p.* into v_pool from public.pools p
       where p.product_id = pr.id and p.status = 'forming'
       order by private.open_seats(p.id) desc, p.number limit 1 for update;
    end if;
    if not found then
      insert into public.pools (product_id, number, created_by)
      values (pr.id, coalesce((select max(number) from public.pools where product_id = pr.id), 0) + 1, v_uid)
      returning * into v_pool;
    end if;
  end if;
  if private.taken_seats(v_pool.id) >= private.rule_int('pool.max_seats') then perform private.err('POOL_FULL', 'This pool is full.'); end if;
  if v_pool.status = 'live' and pr.deal_type <> 'monthly' then perform private.err('WRONG_STATE', 'This pool has already started.'); end if;

  begin
    insert into public.pool_seats (pool_id, product_id, business_id, joined_by, payment_method_id, terms_accepted_at)
    values (v_pool.id, pr.id, p_business_id, v_uid, p_payment_method_id, now()) returning id into v_seat;
  exception when unique_violation then
    perform private.err('ALREADY_IN_POOL', 'Your business is already in a pool for this deal.');
  end;
  delete from public.seat_waitlist where product_id = pr.id and business_id = p_business_id;
  v_seats := private.open_seats(v_pool.id);

  if v_pool.status = 'live' then
    -- Joining a running pool: pay today's pool price; everyone's price drops from their next bill.
    perform private.activate_seat(v_seat, v_pool.current_price_minor);
  elsif v_seats >= pr.start_at then
    -- Kickstart: the pool starts and every pledged seat is charged.
    v_price := private.tier_price(pr.id, v_seats);
    update public.pools set status = 'live', started_at = now(), current_price_minor = v_price,
           ends_at = case when pr.ends_after_months is not null then now() + make_interval(months => pr.ends_after_months) end
     where id = v_pool.id;
    for r in select id from public.pool_seats where pool_id = v_pool.id and status = 'pledged' loop
      perform private.activate_seat(r.id, v_price);
    end loop;
    v_kicked := true;
    insert into public.pool_events (pool_id, kind, seats_now) values (v_pool.id, 'kicked_off', v_seats);
  end if;
  insert into public.pool_events (pool_id, kind, seats_now) values (v_pool.id, 'seat_joined', v_seats);
  perform private.audit('pool.join', 'pool_seat', v_seat::text, jsonb_build_object('pool_id', v_pool.id, 'kicked_off', v_kicked));

  select * into v_pool from public.pools where id = v_pool.id;
  return jsonb_build_object(
    'seat_id', v_seat, 'pool_id', v_pool.id, 'pool_number', v_pool.number,
    'status', (select status from public.pool_seats where id = v_seat),
    'seats_now', v_seats, 'start_at', pr.start_at, 'seats_to_start', greatest(pr.start_at - v_seats, 0),
    'price_now_minor', coalesce(v_pool.current_price_minor, private.tier_price(pr.id, greatest(v_seats, pr.start_at))),
    'kicked_off', v_kicked);
end $$;

create or replace function public.join_by_link(p_share_slug text, p_business_id uuid, p_payment_method_id uuid, p_accept_terms boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_pool public.pools;
begin
  select * into v_pool from public.pools where share_slug = p_share_slug;
  if not found then perform private.err('NOT_FOUND', 'This invite link is not valid.'); end if;
  return public.join_pool(v_pool.product_id, p_business_id, p_payment_method_id, p_accept_terms, v_pool.id);
end $$;

-- Invite page data for whoever holds the link. Works signed out. Shows the
-- inviter's name and the member businesses' names (open choice C1 for the product owner),
-- never people's names other than the inviter, ids of members, or money details.
create or replace function public.pool_preview(p_share_slug text)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_pool public.pools; pr public.products; v public.vendors; v_seats int;
begin
  select * into v_pool from public.pools where share_slug = p_share_slug and status in ('forming', 'live');
  if not found then perform private.err('NOT_FOUND', 'This invite link is not valid.'); end if;
  select * into pr from public.products where id = v_pool.product_id and status = 'live';
  select * into v from public.vendors where id = pr.vendor_id and status = 'approved';
  if pr.id is null or v.id is null then perform private.err('PRODUCT_NOT_LIVE'); end if;
  v_seats := private.open_seats(v_pool.id);
  return jsonb_build_object(
    'pool_id', v_pool.id, 'pool_number', v_pool.number, 'status', v_pool.status,
    'seats_now', v_seats, 'start_at', pr.start_at, 'max_seats', private.rule_int('pool.max_seats'),
    'price_now_minor', coalesce(v_pool.current_price_minor, private.tier_price(pr.id, greatest(v_seats, pr.start_at))),
    'product', jsonb_build_object('id', pr.id, 'name', pr.name, 'summary', pr.summary, 'deal_type', pr.deal_type,
       'term', pr.term, 'term_months', pr.term_months, 'normal_price_minor', pr.normal_price_minor, 'currency', pr.currency,
       'includes', pr.includes, 'lifetime_terms', pr.lifetime_terms,
       'notice_days', coalesce(pr.notice_days, private.rule_int('leave.notice_days')),
       'ends_after_months', pr.ends_after_months, 'price_after_minor', pr.price_after_minor),
    'tiers', (select jsonb_agg(jsonb_build_object('seats', seats, 'price_minor', price_minor) order by seats)
              from public.product_tiers where product_id = pr.id),
    -- The person who started the pool chose to share it, so their name and business show.
    'inviter', (select jsonb_build_object('full_name', pf.full_name, 'business_name', b.name, 'town', b.town)
                from public.pool_seats s join public.businesses b on b.id = s.business_id
                left join public.profiles pf on pf.id = s.joined_by
                where s.pool_id = v_pool.id and s.joined_by = v_pool.created_by order by s.pledged_at limit 1),
    -- Everyone else: business names and join dates only.
    'members', coalesce((select jsonb_agg(jsonb_build_object('business_name', b.name, 'joined_at', s.pledged_at) order by s.pledged_at)
                from public.pool_seats s join public.businesses b on b.id = s.business_id
                where s.pool_id = v_pool.id and s.status in ('pledged', 'active', 'notice')), '[]'::jsonb),
    'vendor', jsonb_build_object('id', v.id, 'name', coalesce(v.trading_name, v.business_name), 'logo_path', v.logo_path,
       'about', v.about, 'grade', v.grade, 'score', v.score));
end $$;

create or replace function public.cancel_pledge(p_seat_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare s public.pool_seats;
begin
  perform private.uid();
  select * into s from public.pool_seats where id = p_seat_id;
  if not found or not (s.joined_by = auth.uid() or private.is_business_member(s.business_id, '{owner}')) then
    perform private.err('NOT_FOUND');
  end if;
  perform 1 from public.pools where id = s.pool_id for update;
  update public.pool_seats set status = 'cancelled', left_at = now() where id = s.id and status = 'pledged';
  if not found then perform private.err('WRONG_STATE', 'Only a pledge that has not started can be cancelled.'); end if;
  if private.open_seats(s.pool_id) = 0 then
    update public.pools set status = 'closed' where id = s.pool_id and status = 'forming';
  end if;
  insert into public.pool_events (pool_id, kind, seats_now) values (s.pool_id, 'seat_cancelled', private.open_seats(s.pool_id));
  perform private.audit('pool.cancel_pledge', 'pool_seat', s.id::text);
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.join_waitlist(p_product_id uuid, p_business_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v_pro boolean;
begin
  if not private.is_business_member(p_business_id, '{owner,can_join}') then perform private.err('NOT_ALLOWED'); end if;
  if not private.product_visible(p_product_id) then perform private.err('NOT_FOUND'); end if;
  select is_pro into v_pro from public.profiles where id = v_uid;
  insert into public.seat_waitlist (product_id, business_id, added_by, is_pro) values (p_product_id, p_business_id, v_uid, v_pro)
  on conflict do nothing;
  return jsonb_build_object('position', (
    select count(*) from public.seat_waitlist w, public.seat_waitlist me
     where me.product_id = p_product_id and me.business_id = p_business_id and w.product_id = p_product_id
       and ((w.is_pro and not me.is_pro) or (w.is_pro = me.is_pro and w.created_at <= me.created_at))));
end $$;

-- Member confirms they received what they paid for (starts the payout clock).
create or replace function public.confirm_received(p_seat_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare s public.pool_seats; v_vendor uuid;
begin
  perform private.uid();
  select * into s from public.pool_seats where id = p_seat_id;
  if not found or not private.is_business_member(s.business_id, '{owner,can_join}') then perform private.err('NOT_FOUND'); end if;
  if s.status not in ('active', 'notice') then perform private.err('WRONG_STATE'); end if;
  update public.pool_seats set received_at = coalesce(received_at, now()) where id = s.id;
  select pr.vendor_id into v_vendor from public.pools p join public.products pr on pr.id = p.product_id where p.id = s.pool_id;
  update public.vendor_terms set first_delivery_at = coalesce(first_delivery_at, now()) where vendor_id = v_vendor;
  perform private.audit('seat.received', 'pool_seat', s.id::text);
  return jsonb_build_object('ok', true);
end $$;

-- Vendor says the business is set up. This alone never releases money.
create or replace function public.confirm_setup(p_seat_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_vendor uuid;
begin
  perform private.uid();
  select pr.vendor_id into v_vendor from public.pool_seats s join public.pools p on p.id = s.pool_id
    join public.products pr on pr.id = p.product_id where s.id = p_seat_id and s.status in ('active', 'notice');
  if v_vendor is null or not private.is_vendor_member(v_vendor, '{owner,support}') then perform private.err('NOT_FOUND'); end if;
  update public.pool_seats set setup_confirmed_at = coalesce(setup_confirmed_at, now()) where id = p_seat_id;
  perform private.audit('seat.setup_confirmed', 'pool_seat', p_seat_id::text);
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------------
-- Pool reads that cross businesses (security definer, filtered)
-- ---------------------------------------------------------------------------
-- Members of a pool: business name, first name, standing, join date, status. Nothing else.
create or replace function public.pool_members(p_pool_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.can_see_pool(p_pool_id) then perform private.err('NOT_FOUND'); end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'seat_id', s.id, 'business_name', b.name, 'business_logo_path', b.logo_path,
      'first_name', split_part(coalesce(pf.full_name, ''), ' ', 1), 'standing', pf.standing,
      'status', s.status, 'joined_at', s.pledged_at, 'is_mine', private.is_business_member(s.business_id))
      order by s.pledged_at)
    from public.pool_seats s join public.businesses b on b.id = s.business_id
    left join public.profiles pf on pf.id = s.joined_by
    where s.pool_id = p_pool_id and s.status in ('pledged', 'active', 'notice')), '[]'::jsonb);
end $$;

-- The My Pools tab.
create or replace function public.my_pools(p_business_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_business_member(p_business_id) then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'seat_id', s.id, 'seat_status', s.status, 'pool_id', p.id, 'pool_number', p.number, 'pool_status', p.status,
      'share_slug', p.share_slug, 'product_id', pr.id, 'product_name', pr.name, 'deal_type', pr.deal_type,
      'vendor_name', coalesce(v.trading_name, v.business_name), 'vendor_logo_path', v.logo_path, 'grade', v.grade,
      'seats_now', private.open_seats(p.id), 'start_at', pr.start_at,
      'price_now_minor', coalesce(p.current_price_minor, private.tier_price(pr.id, greatest(private.open_seats(p.id), pr.start_at))),
      'next_tier', (select jsonb_build_object('seats', t.seats, 'price_minor', t.price_minor) from public.product_tiers t
                    where t.product_id = pr.id and t.seats > private.open_seats(p.id) order by t.seats limit 1),
      'normal_price_minor', pr.normal_price_minor, 'currency', pr.currency,
      'next_bill_at', s.period_end, 'leaves_at', s.leaves_at, 'committed_until', s.committed_until)
      order by s.pledged_at desc)
    from public.pool_seats s join public.pools p on p.id = s.pool_id
    join public.products pr on pr.id = p.product_id join public.vendors v on v.id = pr.vendor_id
    where s.business_id = p_business_id and s.status in ('pledged', 'active', 'notice')), '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array[
    'join_pool(uuid,uuid,uuid,boolean,uuid)', 'join_by_link(text,uuid,uuid,boolean)', 'cancel_pledge(uuid)',
    'join_waitlist(uuid,uuid)', 'confirm_received(uuid)', 'confirm_setup(uuid)', 'pool_members(uuid)', 'my_pools(uuid)'
  ] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
revoke all on function public.pool_preview(text) from public;
grant execute on function public.pool_preview(text) to anon, authenticated; -- security-reviewed: invite page data, no member names or ids beyond the pool

-- ---------------------------------------------------------------------------
-- Deals tab and onboarding O7 (runs with the caller's rights, so RLS applies)
-- ---------------------------------------------------------------------------
create view public.deals_v with (security_invoker = true) as
select pr.id as product_id, pr.name, pr.summary, pr.category_id, pr.kind, pr.deal_type, pr.term, pr.term_months,
       pr.start_at, pr.normal_price_minor, pr.currency,
       v.id as vendor_id, coalesce(v.trading_name, v.business_name) as vendor_name, v.logo_path as vendor_logo_path,
       v.grade, v.score,
       (select min(t.price_minor) from public.product_tiers t where t.product_id = pr.id) as best_price_minor,
       (select round(100.0 * (pr.normal_price_minor - min(t.price_minor)) / pr.normal_price_minor)::int
          from public.product_tiers t where t.product_id = pr.id) as best_saving_pct,
       fp.id as forming_pool_id, coalesce(fp.seats_now, 0) as seats_now,
       greatest(pr.start_at - coalesce(fp.seats_now, 0), 0) as seats_to_start,
       (select count(*) from public.pools p where p.product_id = pr.id and p.status = 'forming')::int as forming_pools
from public.products pr
join public.vendors v on v.id = pr.vendor_id
left join lateral (
  select p.id, private.open_seats(p.id) as seats_now from public.pools p
   where p.product_id = pr.id and p.status = 'forming'
   order by private.open_seats(p.id) desc, p.number limit 1) fp on true
where pr.status = 'live' and v.status = 'approved';

grant select on public.deals_v to anon, authenticated; -- security-reviewed: security_invoker view over public deal data
grant execute on function private.open_seats(uuid) to anon, authenticated; -- security-reviewed: returns a seat count only
grant execute on function private.tier_price(uuid, int) to service_role;
