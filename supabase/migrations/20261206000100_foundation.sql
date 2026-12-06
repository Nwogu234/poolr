-- Poolr foundation: schemas, extensions, helpers, countries, rules, staff, audit.
-- Never touches public.waitlist (the landing page's table).

create extension if not exists pgcrypto with schema extensions;
create extension if not exists citext with schema extensions;

-- Internal objects live in "private", which the Data API does not expose.
-- App roles get usage only so RLS policies can call the helper functions we
-- grant one by one; private tables carry no grants for them.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to anon, authenticated, service_role; -- security-reviewed: usage only, so policies can call granted helpers; no table grants

-- Start from deny: drop Supabase's default grants to app roles on new objects.
-- Each table and RPC grants exactly what it needs.
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;
alter default privileges in schema public revoke execute on functions from public, anon, authenticated;
alter default privileges in schema private revoke execute on functions from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------
create type public.country_status as enum ('live', 'setting_up', 'off');
create type public.staff_role as enum ('inspector', 'admin', 'finance');
create type public.member_role as enum ('owner', 'can_join', 'invoices_only');
create type public.vendor_role as enum ('owner', 'support', 'finance');
create type public.standing_level as enum ('member', 'trusted', 'long_standing');
create type public.grade as enum ('vetted', 'outstanding', 'good', 'requires_improvement', 'inadequate');
create type public.vendor_status as enum ('applying', 'vetting', 'approved', 'declined', 'suspended', 'left');
create type public.vetting_stage as enum ('application', 'identity_company', 'product_review', 'terms_check', 'approved');
create type public.product_kind as enum ('software', 'local_service');
create type public.deal_type as enum ('monthly', 'one_off', 'lifetime');
create type public.pool_term as enum ('rolling', 'fixed');
create type public.product_status as enum ('draft', 'in_review', 'live', 'paused', 'retired');
create type public.pool_status as enum ('forming', 'live', 'ended', 'closed', 'merged');
create type public.seat_status as enum ('pledged', 'active', 'notice', 'left', 'removed', 'cancelled');
create type public.charge_kind as enum ('pool_period', 'one_off', 'leaver_month');
create type public.charge_status as enum ('pending', 'processing', 'succeeded', 'failed', 'refunded', 'partially_refunded', 'cancelled');
create type public.dispute_status as enum ('open', 'vendor_replied', 'escalated', 'decided', 'withdrawn');
create type public.dispute_category as enum ('not_as_described', 'not_delivered', 'charged_wrongly', 'poor_support', 'something_else');
create type public.dispute_fix as enum ('give_what_promised', 'refund_this_month', 'leave_free');
create type public.dispute_outcome as enum ('upheld', 'partly_upheld', 'not_upheld');
create type public.inspection_status as enum ('drafting', 'in_review', 'sent_to_vendor', 'published');
create type public.post_kind as enum ('freebie', 'new_vendor', 'guide', 'member_guide', 'event', 'sponsored');
create type public.post_status as enum ('pending', 'published', 'rejected', 'question_asked');
create type public.payout_status as enum ('scheduled', 'sent', 'paid', 'failed');

-- ---------------------------------------------------------------------------
-- Generic helpers
-- ---------------------------------------------------------------------------
create or replace function private.set_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

-- Short, human-friendly random slug.
create or replace function private.random_slug(len int default 10) returns text
language sql volatile as $$
  select string_agg(substr('abcdefghjkmnpqrstuvwxyz23456789', 1 + floor(random() * 31)::int, 1), '')
  from generate_series(1, len);
$$;

-- ---------------------------------------------------------------------------
-- Countries
-- ---------------------------------------------------------------------------
create table public.countries (
  code char(2) primary key,
  name text not null,
  currency char(3) not null,
  tax_label text not null,            -- e.g. 'VAT 20%' or 'Sales tax'
  vat_rate_bps int,                   -- 2000 = 20%; null where Stripe Tax decides (US)
  business_check text not null,       -- 'companies_house' | 'ein_state_registry'
  status public.country_status not null default 'setting_up'
);

insert into public.countries (code, name, currency, tax_label, vat_rate_bps, business_check, status) values
  ('GB', 'United Kingdom', 'GBP', 'VAT 20%', 2000, 'companies_house', 'live'),
  ('US', 'United States', 'USD', 'Sales tax, Stripe Tax', null, 'ein_state_registry', 'setting_up');

-- ---------------------------------------------------------------------------
-- Staff (Poolr team) and audit
-- ---------------------------------------------------------------------------
create table public.staff (
  user_id uuid primary key references auth.users (id) on delete cascade,
  role public.staff_role not null,
  display_name text not null,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create or replace function private.is_staff(min_role public.staff_role default 'inspector') returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.staff s
    where s.user_id = auth.uid() and s.active
      and (min_role = 'inspector' or s.role = min_role or s.role = 'admin')
  );
$$;

create table private.audit_log (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  actor uuid,                         -- auth user, null for system jobs
  action text not null,
  entity text not null,
  entity_id text,
  detail jsonb not null default '{}'
);

create or replace function private.audit(p_action text, p_entity text, p_entity_id text, p_detail jsonb default '{}')
returns void language sql security definer set search_path = '' as $$
  insert into private.audit_log (actor, action, entity, entity_id, detail)
  values (auth.uid(), p_action, p_entity, p_entity_id, coalesce(p_detail, '{}'));
$$;

-- ---------------------------------------------------------------------------
-- Rules: every number that runs Poolr (admin page A7). country_code null = global default.
-- ---------------------------------------------------------------------------
create table public.rules (
  key text not null,
  country_code char(2) references public.countries (code),
  value jsonb not null,
  description text,
  updated_at timestamptz not null default now(),
  constraint rules_unique unique nulls not distinct (key, country_code)
);

insert into public.rules (key, value, description) values
  -- Poolr fee (basis points: 1000 = 10%)
  ('fee.standard_bps',              '1000',  'Standard Poolr fee'),
  ('fee.min_per_seat_minor',        '200',   'Minimum fee per seat per month (minor units)'),
  ('fee.lower_rate_threshold_minor','50000', 'Part of a price above this pays the lower rate'),
  ('fee.lower_rate_bps',            '600',   'Lower rate above the threshold'),
  -- Member standing
  ('standing.trusted_months',       '6',     'On-time months to reach Trusted'),
  ('standing.long_standing_months', '12',    'Months with no missed payments to reach Long-standing'),
  -- Grade brackets: score from, fee, payout cadence
  ('grade.outstanding_from',        '85',    null),
  ('grade.good_from',               '60',    null),
  ('grade.requires_improvement_from','40',   null),
  ('grade.outstanding_fee_bps',     '700',   null),
  ('grade.good_fee_bps',            '1000',  null),
  ('grade.requires_improvement_fee_bps','1000', null),
  ('grade.outstanding_payout_days', '2',     'Payouts every N days at Outstanding'),
  ('grade.default_payout_weekday',  '2',     'Weekly payout day (ISO: 1 = Monday, 2 = Tuesday)'),
  -- Strikes
  ('strike.warnings',               '2',     'Strikes that are warnings only'),
  ('strike.penalty_fee_bps',        '1200',  'Fee from the next strike'),
  ('strike.reserve_bps',            '1000',  'Protection Reserve share of each payout'),
  ('strike.penalty_months',         '6',     null),
  ('strike.suspend_at',             '5',     null),
  ('strike.expire_clean_months',    '12',    null),
  -- Pools and payouts
  ('pool.default_start_at',         '3',     null),
  ('pool.max_seats',                '5',     null),
  ('pool.free_member_max_pools',    '5',     null),
  ('pool.pro_member_max_pools',     '15',    null),
  ('pool.one_off_close_days',       '14',    'Days a one-off pool stays open if it has not started'),
  ('payout.new_vendor_first_hold_days','30', null),
  ('payout.setup_hold_days',        '7',     null),
  ('leave.notice_days',             '30',    null),
  -- Leaving and seats
  ('leave.leaver_months',           '1',     'Months of protection paid for by the leaver'),
  ('leave.guarantee_months',        '2',     'Extra months under the Poolr price guarantee'),
  ('leave.guarantee_cap_minor',     '15000', 'Guarantee cap per seat (minor units)'),
  -- Missed payments
  ('billing.retries',               '3',     null),
  ('billing.retry_over_days',       '7',     null),
  ('billing.poolr_reserve_bps',     '500',   'Share of Poolr fee kept as the Poolr reserve'),
  ('billing.reminder_days',         '3',     'Days before a charge to remind the member'),
  -- Disputes
  ('dispute.vendor_reply_working_days','2',  null),
  ('dispute.escalate_after_days',   '5',     null),
  ('dispute.decide_working_days',   '5',     null),
  -- Inspections
  ('inspection.vendor_reply_working_days','10', null),
  -- Resources feed
  ('feed.max_sponsored_ratio',      '0.1667', 'At most 1 in 6 posts sponsored');

create or replace function private.rule(p_key text, p_country char(2) default null) returns jsonb
language sql stable security definer set search_path = '' as $$
  select value from public.rules
  where key = p_key and (country_code = p_country or country_code is null)
  order by country_code nulls last
  limit 1;
$$;

create or replace function private.rule_int(p_key text, p_country char(2) default null) returns bigint
language sql stable security definer set search_path = '' as $$
  select (private.rule(p_key, p_country))::text::bigint;
$$;

-- Rule changes need a second admin's approval (A7).
create table public.rule_change_requests (
  id uuid primary key default gen_random_uuid(),
  requested_by uuid not null references auth.users (id),
  changes jsonb not null,             -- [{key, country_code, value}]
  reason text,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  decided_by uuid references auth.users (id),
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  constraint second_admin check (decided_by is null or decided_by <> requested_by)
);

-- ---------------------------------------------------------------------------
-- Grants and row level security for the tables above
-- ---------------------------------------------------------------------------
revoke all on public.countries, public.staff, public.rules, public.rule_change_requests from anon, authenticated;
revoke all on private.audit_log from public, anon, authenticated;

grant execute on function private.is_staff(public.staff_role) to authenticated, service_role;
grant execute on function private.rule(text, char) to service_role;
grant execute on function private.rule_int(text, char) to service_role;
grant execute on function private.audit(text, text, text, jsonb) to service_role;

alter table public.countries enable row level security;
alter table public.staff enable row level security;
alter table public.rules enable row level security;
alter table public.rule_change_requests enable row level security;

-- Countries are public reference data (shown on sign-up and invite pages).
grant select on public.countries to anon, authenticated; -- security-reviewed: read-only public reference data
create policy countries_read on public.countries for select to anon, authenticated
  using (true); -- security-reviewed: public reference data, no personal fields

-- Rules are the numbers the apps show (notice days, fee bands); nothing secret.
grant select on public.rules to authenticated;
create policy rules_read on public.rules for select to authenticated
  using (true); -- security-reviewed: published platform settings, no personal fields

grant select on public.staff to authenticated;
create policy staff_read on public.staff for select to authenticated
  using (private.is_staff());

grant select on public.rule_change_requests to authenticated;
create policy rule_changes_read on public.rule_change_requests for select to authenticated
  using (private.is_staff('admin'));
