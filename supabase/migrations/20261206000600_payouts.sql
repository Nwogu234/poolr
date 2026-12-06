-- Vendor payouts, reserves, bank-change pause, refund approvals, and the
-- security choices the product owner made on 2026-12-06 (C1-C4).

-- ---------------------------------------------------------------------------
-- New admin settings (rules)
-- ---------------------------------------------------------------------------
insert into public.rules (key, value, description) values
  ('payout.new_vendor_reserve_bps',   '1000',  'C2: share of payouts held in reserve for a new vendor'),
  ('payout.new_vendor_reserve_days',  '90',    'C2: how long a vendor counts as new for the reserve'),
  ('payout.bank_change_hold_days',    '3',     'C3: payouts pause after a vendor changes bank account'),
  ('refund.second_approval_minor',    '50000', 'C4: refunds and payout releases above this need a second staff approval (minor units)'),
  ('auth.reauth_minutes',             '5',     'C5: sensitive changes need a sign-in this recent');

-- ---------------------------------------------------------------------------
-- C1: invite pages show initials to signed-out visitors
-- ---------------------------------------------------------------------------
create or replace function private.initials(p_text text) returns text
language sql immutable set search_path = '' as $$
  select coalesce(string_agg(upper(left(w, 1)), '' order by n), '')
  from unnest(string_to_array(regexp_replace(coalesce(p_text, ''), '[^[:alnum:] ]', '', 'g'), ' ')) with ordinality as t(w, n)
  where w <> '' and lower(w) not in ('ltd', 'limited', 'llc', 'inc', 'plc', 'llp', 'the', 'and', 'of')
    and n <= 6;
$$;

create or replace function public.pool_preview(p_share_slug text)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
-- Invite page for whoever holds the link. Decision C1: signed out, members
-- appear as initials plus a count; signed in, as business names. The
-- inviter's business is shown as on board 1. No ids or money details.
-- Product owner (2026-12-06): the inviter's first name is shown signed out too,
-- on this invite page only ("Aisha from Bright Dental Ltd has invited you").
declare v_pool public.pools; pr public.products; v public.vendors; v_seats int; v_signed_in boolean := auth.uid() is not null;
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
    'inviter', (select jsonb_build_object(
                  'full_name', case when v_signed_in then pf.full_name end,
                  'first_name', nullif(split_part(btrim(coalesce(pf.full_name, '')), ' ', 1), ''),
                  'initials', private.initials(pf.full_name), 'business_name', b.name, 'town', b.town)
                from public.pool_seats s join public.businesses b on b.id = s.business_id
                left join public.profiles pf on pf.id = s.joined_by
                where s.pool_id = v_pool.id and s.joined_by = v_pool.created_by order by s.pledged_at limit 1),
    'member_count', v_seats,
    'members', coalesce((select jsonb_agg(jsonb_build_object(
                  'business_name', case when v_signed_in then b.name end,
                  'business_initials', private.initials(b.name), 'joined_at', s.pledged_at) order by s.pledged_at)
                from public.pool_seats s join public.businesses b on b.id = s.business_id
                where s.pool_id = v_pool.id and s.status in ('pledged', 'active', 'notice')), '[]'::jsonb),
    'vendor', jsonb_build_object('id', v.id, 'name', coalesce(v.trading_name, v.business_name), 'logo_path', v.logo_path,
       'about', v.about, 'grade', v.grade, 'score', v.score));
end $$;

-- Longer, CSPRNG link codes for new pools (C1: "random link code").
alter table public.pools alter column share_slug set default private.random_slug(16);

-- ---------------------------------------------------------------------------
-- Payouts
-- ---------------------------------------------------------------------------
alter table private.vendor_payment_accounts add column bank_changed_at timestamptz;

create table public.payouts (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references public.vendors (id),
  gross_minor bigint not null check (gross_minor >= 0),     -- vendor shares included
  reserve_minor bigint not null default 0 check (reserve_minor >= 0),
  amount_minor bigint not null check (amount_minor >= 0),   -- sent to the vendor
  currency char(3) not null,
  status public.payout_status not null default 'scheduled',
  held boolean not null default false,
  hold_reason text,
  scheduled_for date not null,
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  constraint payout_adds_up check (gross_minor = reserve_minor + amount_minor)
);
create index payouts_vendor on public.payouts (vendor_id, created_at desc);

create table public.payout_items (
  charge_id uuid primary key references public.charges (id),   -- a charge is paid out once, ever
  payout_id uuid not null references public.payouts (id),
  vendor_minor bigint not null
);
create index payout_items_payout on public.payout_items (payout_id);

create table private.payout_refs (
  payout_id uuid primary key references public.payouts (id),
  stripe_transfer_id text unique,
  last_error text
);

alter table public.payouts enable row level security;
alter table public.payout_items enable row level security;
grant select on public.payouts to authenticated;
create policy payouts_read on public.payouts for select to authenticated
  using (private.is_vendor_member(vendor_id, '{owner,finance}') or private.is_staff('finance'));
grant select on public.payout_items to authenticated;
create policy payout_items_read on public.payout_items for select to authenticated
  using (exists (select 1 from public.payouts p where p.id = payout_id
                 and (private.is_vendor_member(p.vendor_id, '{owner,finance}') or private.is_staff('finance'))));

-- When a seat counts as delivered: the member confirmed, or the vendor
-- confirmed set-up and the member raised nothing within the set-up hold.
create or replace function private.delivered_at(p_seat uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select coalesce(received_at, setup_confirmed_at + make_interval(days => private.rule_int('payout.setup_hold_days')::int))
  from public.pool_seats where id = p_seat;
$$;

-- Is today a payout day for this vendor? Outstanding: every N days; others weekly.
create or replace function private.is_payout_day(p_vendor uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select case when v.grade = 'outstanding'
              then coalesce((select max(scheduled_for) from public.payouts where vendor_id = v.id), date '2000-01-01')
                   <= current_date - private.rule_int('grade.outstanding_payout_days')::int
              else extract(isodow from current_date) = private.rule_int('grade.default_payout_weekday') end
  from public.vendors v where v.id = p_vendor;
$$;

-- Build today's payouts. A charge's vendor share is payable once it is paid,
-- not held by a problem report, delivered, past the set-up hold, and (for a
-- new vendor) past the first-payout hold. Never pays fund_minor.
create or replace function private.build_payouts() returns int
language plpgsql security definer set search_path = '' as $$
declare v record; v_ids uuid[]; v_gross bigint; v_reserve_bps int; v_reserve bigint; v_payout uuid; n int := 0;
begin
  if not pg_try_advisory_xact_lock(hashtextextended('job:build_payouts', 0)) then return 0; end if;
  for v in
    select ve.id, ve.grade, ve.approved_at, t.first_delivery_at, t.reserve_bps, t.penalty_until, a.bank_changed_at,
           (select c.currency from public.countries c where c.code = ve.country_code) as currency
      from public.vendors ve join public.vendor_terms t on t.vendor_id = ve.id
      join private.vendor_payment_accounts a on a.vendor_id = ve.id
     where ve.status = 'approved' and ve.grade <> 'inadequate'      -- Inadequate holds payouts
       and t.payouts_enabled and a.stripe_account_id is not null
       and (a.bank_changed_at is null
            or a.bank_changed_at < now() - make_interval(days => private.rule_int('payout.bank_change_hold_days')::int))
       and t.first_delivery_at is not null
       and t.first_delivery_at < now() - make_interval(days => private.rule_int('payout.new_vendor_first_hold_days')::int)
  loop
    continue when not private.is_payout_day(v.id);
    perform pg_advisory_xact_lock(hashtextextended('payout:' || v.id::text, 0));
    select coalesce(array_agg(c.id), '{}'), coalesce(sum(c.vendor_minor), 0) into v_ids, v_gross
      from public.charges c
     where c.vendor_id = v.id and c.status = 'succeeded' and not c.held and c.vendor_minor > 0
       and c.paid_at < now() - make_interval(days => private.rule_int('payout.setup_hold_days')::int)
       and private.delivered_at(c.seat_id) <= now()
       and not exists (select 1 from public.payout_items i where i.charge_id = c.id)
       and not exists (select 1 from public.refunds f where f.charge_id = c.id);
    continue when v_gross = 0;
    -- Reserve: new vendors (C2) and vendors under a strike penalty; the larger applies.
    v_reserve_bps := greatest(
      case when v.first_delivery_at > now() - make_interval(days => private.rule_int('payout.new_vendor_reserve_days')::int)
           then private.rule_int('payout.new_vendor_reserve_bps')::int else 0 end,
      case when v.penalty_until > now() then v.reserve_bps else 0 end);
    v_reserve := v_gross * v_reserve_bps / 10000;
    insert into public.payouts (vendor_id, gross_minor, reserve_minor, amount_minor, currency, scheduled_for)
    values (v.id, v_gross, v_reserve, v_gross - v_reserve, v.currency, current_date) returning id into v_payout;
    insert into public.payout_items (charge_id, payout_id, vendor_minor)
      select id, v_payout, vendor_minor from public.charges where id = any (v_ids);
    if v_reserve > 0 then
      insert into public.ledger_entries (account, vendor_id, amount_minor, currency, reason)
      values ('vendor_reserve', v.id, v_reserve, v.currency, 'held from payout ' || v_payout);
    end if;
    perform private.notify('payout.scheduled', null, jsonb_build_object('payout_id', v_payout, 'amount_minor', v_gross - v_reserve),
                           null, v.id);
    n := n + 1;
  end loop;
  return n;
end $$;

-- Payout runner queue: scheduled, not held, and still not held by any charge.
create or replace function private.claim_due_payouts(p_limit int default 20)
returns table (payout_id uuid, amount_minor bigint, currency char(3), stripe_account_id text, vendor_id uuid)
language plpgsql security definer set search_path = '' as $$
begin
  return query
  with due as (
    select p.id from public.payouts p
     where p.status = 'scheduled' and not p.held and p.scheduled_for <= current_date
       and not exists (select 1 from public.payout_items i join public.charges c on c.id = i.charge_id
                       where i.payout_id = p.id and c.held)
     order by p.created_at limit p_limit
     for update skip locked
  ), sent as (
    update public.payouts p set status = 'sent' from due where p.id = due.id
    returning p.id, p.amount_minor, p.currency, p.vendor_id
  )
  select s.id, s.amount_minor, s.currency, a.stripe_account_id, s.vendor_id
    from sent s join private.vendor_payment_accounts a on a.vendor_id = s.vendor_id;
end $$;

create or replace function private.payout_result(p_payout uuid, p_ok boolean, p_transfer text, p_error text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  insert into private.payout_refs (payout_id, stripe_transfer_id, last_error) values (p_payout, p_transfer, p_error)
  on conflict (payout_id) do update set stripe_transfer_id = coalesce(excluded.stripe_transfer_id, private.payout_refs.stripe_transfer_id),
                                        last_error = excluded.last_error;
  update public.payouts set status = case when p_ok then 'paid'::public.payout_status else 'failed'::public.payout_status end,
         paid_at = case when p_ok then now() end
   where id = p_payout and status = 'sent';
end $$;

-- The bank account on a vendor's Stripe account changed (webhook): pause payouts (C3).
create or replace function private.vendor_bank_changed(p_stripe_account text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_vendor uuid;
begin
  update private.vendor_payment_accounts set bank_changed_at = now() where stripe_account_id = p_stripe_account
  returning vendor_id into v_vendor;
  if v_vendor is not null then
    -- Tell the vendor's owner and finance people (an unexpected change is a takeover sign).
    insert into private.outbox (kind, user_id, vendor_id, payload)
    select 'vendor.bank_changed', m.user_id, v_vendor, jsonb_build_object('payouts_paused_days', private.rule_int('payout.bank_change_hold_days'))
      from public.vendor_members m where m.vendor_id = v_vendor and m.role in ('owner', 'finance');
    insert into private.outbox (kind, payload) values ('staff.vendor_bank_changed', jsonb_build_object('vendor_id', v_vendor));
    perform private.audit_as('stripe', 'vendor.bank_changed', 'vendor', v_vendor::text);
  end if;
end $$;

-- Finance can hold or release a payout; a payout with a held charge cannot be released.
create or replace function public.hold_payout(p_payout_id uuid, p_reason text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_vendor uuid;
begin
  perform private.uid();
  select vendor_id into v_vendor from public.payouts where id = p_payout_id;
  if not private.is_staff('finance') or private.is_vendor_member(v_vendor) then perform private.err('NOT_ALLOWED'); end if;
  update public.payouts set held = true, hold_reason = left(p_reason, 300) where id = p_payout_id and status = 'scheduled';
  if not found then perform private.err('WRONG_STATE'); end if;
  perform private.audit('payout.hold', 'payout', p_payout_id::text, jsonb_build_object('reason', p_reason));
  return jsonb_build_object('status', 'scheduled', 'held', true);
end $$;

create or replace function public.release_payout(p_payout_id uuid, p_reason text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_vendor uuid;
begin
  perform private.uid();
  select vendor_id into v_vendor from public.payouts where id = p_payout_id;
  if not private.is_staff('finance') or private.is_vendor_member(v_vendor) then perform private.err('NOT_ALLOWED'); end if;
  if exists (select 1 from public.payout_items i join public.charges c on c.id = i.charge_id where i.payout_id = p_payout_id and c.held) then
    perform private.err('WRONG_STATE', 'A charge in this payout is held by an open problem report.');
  end if;
  -- Over the threshold, releasing needs a second staff approval (C4).
  if (select p.amount_minor > private.rule_int('refund.second_approval_minor', v.country_code)
        from public.payouts p join public.vendors v on v.id = p.vendor_id where p.id = p_payout_id) then
    insert into public.approval_requests (kind, target_id, vendor_id, amount_minor, currency, reason, requested_by)
    select 'payout_release', p.id, p.vendor_id, p.amount_minor, p.currency, p_reason, auth.uid()
      from public.payouts p where p.id = p_payout_id and p.held and p.status = 'scheduled';
    if not found then perform private.err('WRONG_STATE'); end if;
    perform private.audit('payout.release_requested', 'payout', p_payout_id::text, jsonb_build_object('reason', p_reason));
    return jsonb_build_object('status', 'scheduled', 'held', true, 'approval_needed', true);
  end if;
  update public.payouts set held = false, hold_reason = null where id = p_payout_id and status = 'scheduled' and held;
  if not found then perform private.err('WRONG_STATE'); end if;
  perform private.audit('payout.release', 'payout', p_payout_id::text, jsonb_build_object('reason', p_reason));
  return jsonb_build_object('status', 'scheduled', 'held', false, 'approval_needed', false);
end $$;

-- ---------------------------------------------------------------------------
-- C4: money over the threshold needs a second staff approval
-- ---------------------------------------------------------------------------
alter table public.refunds drop constraint refunds_status_check;
alter table public.refunds add constraint refunds_status_check
  check (status in ('awaiting_approval', 'pending', 'sent', 'failed', 'rejected'));
alter table public.refunds add column requested_by uuid references auth.users (id);

create table public.approval_requests (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('refund', 'payout_release')),
  target_id uuid not null,
  vendor_id uuid references public.vendors (id),
  amount_minor bigint not null,
  currency char(3) not null,
  reason text,
  requested_by uuid not null references auth.users (id),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  decided_by uuid references auth.users (id),
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  constraint second_person check (decided_by is null or decided_by <> requested_by)
);
alter table public.approval_requests enable row level security;
grant select on public.approval_requests to authenticated;
create policy approvals_staff on public.approval_requests for select to authenticated
  using (private.is_staff('finance'));

create or replace function private.over_approval_threshold(p_amount bigint, p_business uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select p_amount > private.rule_int('refund.second_approval_minor',
                                     (select country_code from public.businesses where id = p_business));
$$;

-- A refund raised by a person waits for a second person when it takes the
-- person-raised refunds on that charge, or for that business over 30 days,
-- above the threshold (so splitting a refund doesn't dodge approval).
-- Automatic refunds from the rules (a leaver's extra) have no requester.
create or replace function private.refund_needs_approval() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_charge_total bigint; v_business_total bigint;
begin
  if new.requested_by is null then return new; end if;
  perform pg_advisory_xact_lock(hashtextextended('refunds:' || new.business_id::text, 0));
  select coalesce(sum(amount_minor), 0) into v_charge_total from public.refunds
   where charge_id = new.charge_id and requested_by is not null and status not in ('rejected', 'failed');
  select coalesce(sum(amount_minor), 0) into v_business_total from public.refunds
   where business_id = new.business_id and requested_by is not null and status not in ('rejected', 'failed')
     and created_at > now() - interval '30 days';
  if private.over_approval_threshold(new.amount_minor + v_charge_total, new.business_id)
     or private.over_approval_threshold(new.amount_minor + v_business_total, new.business_id) then
    new.status := 'awaiting_approval';
  end if;
  return new;
end $$;
create trigger refunds_second_approval before insert on public.refunds
  for each row execute function private.refund_needs_approval();

create or replace function private.refund_approval_request() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.status = 'awaiting_approval' then
    insert into public.approval_requests (kind, target_id, vendor_id, amount_minor, currency, reason, requested_by)
    select 'refund', new.id, c.vendor_id, new.amount_minor, c.currency, new.reason, new.requested_by
      from public.charges c where c.id = new.charge_id;
  end if;
  return null;
end $$;
create trigger refunds_approval_request after insert on public.refunds
  for each row execute function private.refund_approval_request();

-- Admin or finance, not the requester, not on the vendor's team.
create or replace function public.decide_approval(p_request_id uuid, p_approve boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare r public.approval_requests;
begin
  perform private.uid();
  if not private.is_staff('finance') then perform private.err('NOT_ALLOWED'); end if;
  select * into r from public.approval_requests where id = p_request_id for update;
  if not found or r.status <> 'pending' then perform private.err('WRONG_STATE'); end if;
  if r.requested_by = auth.uid() then perform private.err('SECOND_ADMIN_REQUIRED', 'Someone else must approve this.'); end if;
  if r.vendor_id is not null and private.is_vendor_member(r.vendor_id) then perform private.err('NOT_ALLOWED'); end if;
  update public.approval_requests set status = case when p_approve then 'approved' else 'rejected' end,
         decided_by = auth.uid(), decided_at = now() where id = r.id;
  if r.kind = 'refund' then
    update public.refunds set status = case when p_approve then 'pending' else 'rejected' end
     where id = r.target_id and status = 'awaiting_approval';
  elsif p_approve then
    update public.payouts set held = false, hold_reason = null where id = r.target_id and status = 'scheduled';
  end if;
  perform private.audit('approval.decide', r.kind, r.target_id::text, jsonb_build_object('approve', p_approve, 'amount_minor', r.amount_minor));
  return jsonb_build_object('status', case when p_approve then 'approved' else 'rejected' end);
end $$;

-- ---------------------------------------------------------------------------
-- C5: new-device emails, recent sign-in for sensitive changes, no card
-- numbers in comments
-- ---------------------------------------------------------------------------
create table private.known_devices (
  user_id uuid not null references auth.users (id) on delete cascade,
  device_hash text not null,
  first_seen timestamptz not null default now(),
  last_seen timestamptz not null default now(),
  primary key (user_id, device_hash)
);

-- The app calls this after every sign-in with a stable per-install id. A new
-- device queues an email; it never blocks the sign-in.
create or replace function public.register_device(p_device_id text, p_label text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v_hash text; v_new boolean;
begin
  if coalesce(length(p_device_id), 0) not between 8 and 200 then perform private.err('INVALID_INPUT'); end if;
  v_hash := encode(extensions.digest(p_device_id, 'sha256'), 'hex');
  -- Keep at most 50 devices per person (oldest dropped) so the table can't be flooded.
  delete from private.known_devices where user_id = v_uid and device_hash <> v_hash and device_hash in (
    select device_hash from private.known_devices where user_id = v_uid order by last_seen desc offset 49);
  insert into private.known_devices (user_id, device_hash) values (v_uid, v_hash)
  on conflict (user_id, device_hash) do update set last_seen = now()
  returning (xmax = 0) into v_new;
  if v_new and exists (select 1 from private.known_devices where user_id = v_uid and device_hash <> v_hash) then
    perform private.notify('security.new_device_sign_in', null, jsonb_build_object('label', left(p_label, 80)), v_uid);
  end if;
  return jsonb_build_object('new_device', v_new);
end $$;

-- Sensitive changes need a sign-in within the last few minutes (JWT amr).
create or replace function private.require_recent_auth() returns void
language plpgsql stable security definer set search_path = '' as $$
declare v_last bigint;
begin
  select max((e ->> 'timestamp')::bigint) into v_last
    from jsonb_array_elements(coalesce(auth.jwt() -> 'amr', '[]'::jsonb)) e;
  if v_last is null or to_timestamp(v_last) < now() - make_interval(mins => private.rule_int('auth.reauth_minutes')::int) then
    perform private.err('REAUTH_REQUIRED', 'Please sign in again to make this change.');
  end if;
end $$;
grant execute on function private.require_recent_auth() to authenticated, service_role;

-- Card numbers (13-19 digits passing Luhn, spaces or dashes allowed) or a UK
-- sort code with an 8-digit account number.
create or replace function private.has_payment_details(p_text text) returns boolean
language plpgsql immutable set search_path = '' as $$
declare m text; d text; s int; i int; dig int; alt boolean;
begin
  if p_text ~ '\m\d{2}[- ]?\d{2}[- ]?\d{2}\M\D{0,20}\m\d{8}\M' then return true; end if;
  for m in select (regexp_matches(p_text, '(?:\d[ -]?){12,18}\d', 'g'))[1] loop
    d := regexp_replace(m, '[^0-9]', '', 'g');
    continue when length(d) not between 13 and 19;
    s := 0; alt := false;
    for i in reverse length(d)..1 loop
      dig := substr(d, i, 1)::int;
      if alt then dig := dig * 2; if dig > 9 then dig := dig - 9; end if; end if;
      s := s + dig; alt := not alt;
    end loop;
    if s % 10 = 0 then return true; end if;
  end loop;
  return false;
end $$;
grant execute on function private.has_payment_details(text) to authenticated, service_role;


-- C5: these sensitive changes now need a recent sign-in (same bodies as before plus the check).

create or replace function public.invite_teammate(
  p_business_id uuid, p_email text, p_role public.member_role, p_monthly_limit_minor bigint default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v_id uuid;
begin
  perform private.require_recent_auth();
  if not private.is_business_member(p_business_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  if p_role = 'owner' then perform private.err('INVALID_INPUT', 'A business has one owner.'); end if;
  if p_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then perform private.err('INVALID_INPUT', 'Please check the email address.'); end if;
  if (select count(*) from public.team_invites where invited_by = v_uid and created_at > now() - interval '1 day') >= 30 then
    perform private.err('RATE_LIMITED');
  end if;
  insert into public.team_invites (business_id, email, member_role, monthly_limit_minor, invited_by)
  values (p_business_id, lower(btrim(p_email)), p_role, p_monthly_limit_minor, v_uid) returning id into v_id;
  perform private.audit('business.invite', 'business', p_business_id::text, jsonb_build_object('invite_id', v_id, 'role', p_role));
  return jsonb_build_object('invite_id', v_id);
end $$;

create or replace function public.remove_teammate(p_business_id uuid, p_user_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_recent_auth();
  perform private.uid();
  if not private.is_business_member(p_business_id, '{owner}') and p_user_id <> auth.uid() then
    perform private.err('NOT_ALLOWED');
  end if;
  if exists (select 1 from public.business_members where business_id = p_business_id and user_id = p_user_id and role = 'owner') then
    perform private.err('WRONG_STATE', 'The owner cannot be removed.');
  end if;
  delete from public.business_members where business_id = p_business_id and user_id = p_user_id;
  perform private.audit('business.remove_member', 'business', p_business_id::text, jsonb_build_object('user_id', p_user_id));
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.invite_vendor_teammate(p_vendor_id uuid, p_email text, p_role public.vendor_role)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v_id uuid;
begin
  perform private.require_recent_auth();
  if not private.is_vendor_member(p_vendor_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  if p_role = 'owner' then perform private.err('INVALID_INPUT', 'A vendor has one owner.'); end if;
  if p_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then perform private.err('INVALID_INPUT', 'Please check the email address.'); end if;
  insert into public.team_invites (vendor_id, email, vendor_role, invited_by)
  values (p_vendor_id, lower(btrim(p_email)), p_role, v_uid) returning id into v_id;
  perform private.audit('vendor.invite', 'vendor', p_vendor_id::text, jsonb_build_object('invite_id', v_id, 'role', p_role));
  return jsonb_build_object('invite_id', v_id);
end $$;

create or replace function public.remove_payment_method(p_payment_method_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_business uuid;
begin
  perform private.require_recent_auth();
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

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array['build_payouts()', 'claim_due_payouts(int)', 'payout_result(uuid,boolean,text,text)',
                           'vendor_bank_changed(text)', 'delivered_at(uuid)', 'is_payout_day(uuid)'] loop
    execute format('revoke all on function private.%s from public, anon, authenticated', f);
    execute format('grant execute on function private.%s to service_role', f);
  end loop;
  foreach f in array array['hold_payout(uuid,text)', 'release_payout(uuid,text)', 'decide_approval(uuid,boolean)',
                           'register_device(text,text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
