-- People, businesses, teams, categories, vendors, vetting, products.
-- Reads: RLS. Writes: RPCs below only (no table write grants to app roles).

-- ---------------------------------------------------------------------------
-- Shared RPC helpers
-- ---------------------------------------------------------------------------
create or replace function private.err(p_code text, p_hint text default null) returns void
language plpgsql as $$
begin
  raise exception using errcode = 'P0001', message = p_code, hint = coalesce(p_hint, p_code);
end $$;

-- The caller's user id, or NOT_SIGNED_IN.
create or replace function private.uid() returns uuid
language plpgsql stable as $$
declare v uuid := auth.uid();
begin
  if v is null then perform private.err('NOT_SIGNED_IN', 'Please sign in.'); end if;
  return v;
end $$;

grant execute on function private.err(text, text) to authenticated, service_role;
grant execute on function private.uid() to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Categories
-- ---------------------------------------------------------------------------
create table public.categories (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,
  icon text,
  sort int not null default 0
);

insert into public.categories (slug, name, icon, sort) values
  ('software', 'Software & SaaS', 'apps', 1),
  ('marketing', 'Marketing', 'campaign', 2),
  ('finance', 'Accounting & finance', 'account_balance', 3),
  ('it', 'IT & security', 'shield', 4),
  ('office', 'Office & supplies', 'inventory_2', 5),
  ('people', 'HR & people', 'groups', 6),
  ('services', 'Local services', 'storefront', 7);

create table public.category_slots (
  category_id uuid not null references public.categories (id) on delete cascade,
  country_code char(2) not null references public.countries (code),
  max_vendors int not null check (max_vendors >= 0),
  waitlist_open boolean not null default true,
  primary key (category_id, country_code)
);

-- ---------------------------------------------------------------------------
-- Profiles (one per auth user, created by trigger)
-- ---------------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text check (char_length(full_name) <= 120),
  avatar_path text,
  job_title text check (char_length(job_title) <= 80),
  phone text check (char_length(phone) <= 32),
  standing public.standing_level not null default 'member',
  is_pro boolean not null default false,
  frozen boolean not null default false,
  frozen_reason text,
  banned boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger profiles_updated before update on public.profiles
  for each row execute function private.set_updated_at();

create or replace function private.on_auth_user_created() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id) values (new.id) on conflict do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function private.on_auth_user_created();

-- ---------------------------------------------------------------------------
-- Businesses and their team
-- ---------------------------------------------------------------------------
create table public.businesses (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 160),
  country_code char(2) not null references public.countries (code),
  company_number text check (char_length(company_number) <= 20),
  sector text,
  size_band text,
  postcode text,
  town text check (char_length(town) <= 80),   -- Companies House locality, shown on invite pages
  logo_path text,
  verified_at timestamptz,
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index businesses_verified_company on public.businesses (country_code, company_number)
  where verified_at is not null;
create trigger businesses_updated before update on public.businesses
  for each row execute function private.set_updated_at();

create table public.business_members (
  business_id uuid not null references public.businesses (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role public.member_role not null,
  monthly_limit_minor bigint check (monthly_limit_minor >= 0),
  created_at timestamptz not null default now(),
  primary key (business_id, user_id)
);
create index business_members_user on public.business_members (user_id);

create table public.member_interests (
  user_id uuid not null references auth.users (id) on delete cascade,
  category_id uuid not null references public.categories (id) on delete cascade,
  primary key (user_id, category_id)
);

-- ---------------------------------------------------------------------------
-- Vendors
-- ---------------------------------------------------------------------------
-- Public face of a vendor (readable by everyone once approved).
create table public.vendors (
  id uuid primary key default gen_random_uuid(),
  business_name text not null check (char_length(business_name) between 1 and 160),
  trading_name text check (char_length(trading_name) <= 160),
  country_code char(2) not null references public.countries (code),
  company_number text not null check (char_length(company_number) <= 20),
  website text check (char_length(website) <= 300),
  logo_path text,
  about text check (char_length(about) <= 4000),
  category_id uuid references public.categories (id),
  status public.vendor_status not null default 'applying',
  grade public.grade not null default 'vetted',
  score int check (score between 0 and 100),
  approved_at timestamptz,
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
-- One vendor per company once it is in vetting or beyond, so nobody can lock a
-- real company out by typing its number into an application left unsubmitted.
create unique index vendors_company_once on public.vendors (country_code, company_number)
  where status in ('vetting', 'approved', 'suspended');
create trigger vendors_updated before update on public.vendors
  for each row execute function private.set_updated_at();

-- Commercial terms and standing: the vendor's own team and staff only.
create table public.vendor_terms (
  vendor_id uuid primary key references public.vendors (id) on delete cascade,
  fee_bps int not null check (fee_bps between 0 and 5000),
  reserve_bps int not null default 0 check (reserve_bps between 0 and 5000),
  strike_count int not null default 0,
  penalty_until timestamptz,
  first_delivery_at timestamptz,
  payouts_enabled boolean not null default false,
  updated_at timestamptz not null default now()
);

create table public.vendor_members (
  vendor_id uuid not null references public.vendors (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role public.vendor_role not null,
  created_at timestamptz not null default now(),
  primary key (vendor_id, user_id)
);
create index vendor_members_user on public.vendor_members (user_id);

create table public.vetting_applications (
  vendor_id uuid primary key references public.vendors (id) on delete cascade,
  stage public.vetting_stage not null default 'application',
  answers jsonb not null default '{}',
  documents text[] not null default '{}',
  submitted_at timestamptz,
  decided_at timestamptz,
  decision_note text,               -- shown to the vendor
  updated_at timestamptz not null default now()
);

-- Staff-only working notes and Claude's pre-check (never shown to vendors).
create table private.vetting_reviews (
  vendor_id uuid primary key references public.vendors (id) on delete cascade,
  ai_precheck jsonb,
  staff_notes text,
  decided_by uuid references auth.users (id)
);

-- Stripe and bank references: edge functions (service role) only.
create table private.vendor_payment_accounts (
  vendor_id uuid primary key references public.vendors (id) on delete cascade,
  stripe_account_id text unique,
  bank_name_matches boolean,
  identity_verified_at timestamptz
);

-- Invites to a business team or a vendor team.
create table public.team_invites (
  id uuid primary key default gen_random_uuid(),
  business_id uuid references public.businesses (id) on delete cascade,
  vendor_id uuid references public.vendors (id) on delete cascade,
  email extensions.citext not null,
  member_role public.member_role,
  vendor_role public.vendor_role,
  monthly_limit_minor bigint check (monthly_limit_minor >= 0),
  invited_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '14 days',
  accepted_at timestamptz,
  accepted_by uuid references auth.users (id),
  constraint one_target check ((business_id is null) <> (vendor_id is null)),
  constraint role_matches check (
    (business_id is not null and member_role is not null and member_role <> 'owner' and vendor_role is null)
    or (vendor_id is not null and vendor_role is not null and vendor_role <> 'owner' and member_role is null))
);

-- ---------------------------------------------------------------------------
-- Products (deals)
-- ---------------------------------------------------------------------------
create table public.products (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references public.vendors (id) on delete cascade,
  category_id uuid references public.categories (id),
  name text not null check (char_length(name) between 1 and 120),
  summary text check (char_length(summary) <= 300),
  description text check (char_length(description) <= 8000),
  kind public.product_kind not null default 'software',
  deal_type public.deal_type not null default 'monthly',
  term public.pool_term not null default 'rolling',
  term_months int check (term_months between 1 and 36),
  start_at int not null default 3 check (start_at between 2 and 5),
  normal_price_minor bigint not null check (normal_price_minor > 0),
  currency char(3) not null,
  includes jsonb not null default '[]',
  lifetime_terms jsonb,             -- features, limits, updates, support (lifetime deals)
  service_radius_km int check (service_radius_km between 1 and 500),
  service_postcode text,
  notice_days int,                  -- null = rules default
  ends_after_months int check (ends_after_months between 1 and 60),  -- time-limited pools
  price_after_minor bigint check (price_after_minor > 0),
  status public.product_status not null default 'draft',
  review_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint fixed_has_months check (term = 'rolling' or term_months is not null),
  constraint time_limit_has_price check ((ends_after_months is null) = (price_after_minor is null)),
  constraint local_has_radius check (kind = 'software' or service_radius_km is not null)
);
create index products_vendor on public.products (vendor_id);
create index products_live on public.products (status, category_id);
create trigger products_updated before update on public.products
  for each row execute function private.set_updated_at();

create table public.product_tiers (
  product_id uuid not null references public.products (id) on delete cascade,
  seats int not null check (seats between 2 and 5),
  price_minor bigint not null check (price_minor > 0),
  primary key (product_id, seats)
);

-- Empty = offered everywhere the vendor's currency is used (software is global).
create table public.product_regions (
  product_id uuid not null references public.products (id) on delete cascade,
  country_code char(2) not null references public.countries (code),
  primary key (product_id, country_code)
);

-- ---------------------------------------------------------------------------
-- Membership helpers (security definer so policies don't recurse)
-- ---------------------------------------------------------------------------
create or replace function private.is_business_member(p_business uuid, p_roles public.member_role[] default null)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.business_members m
    where m.business_id = p_business and m.user_id = auth.uid()
      and (p_roles is null or m.role = any (p_roles)));
$$;

create or replace function private.is_vendor_member(p_vendor uuid, p_roles public.vendor_role[] default null)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.vendor_members m
    where m.vendor_id = p_vendor and m.user_id = auth.uid()
      and (p_roles is null or m.role = any (p_roles)));
$$;

create or replace function private.product_visible(p_product uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.products p join public.vendors v on v.id = p.vendor_id
    where p.id = p_product
      and ((p.status = 'live' and v.status = 'approved')
           or private.is_vendor_member(p.vendor_id) or private.is_staff()));
$$;

grant execute on function private.is_business_member(uuid, public.member_role[]) to authenticated, service_role;
grant execute on function private.is_vendor_member(uuid, public.vendor_role[]) to authenticated, service_role;
grant execute on function private.product_visible(uuid) to anon, authenticated, service_role; -- security-reviewed: returns a boolean only

-- Fee for one seat's price, in minor units (A7 fee shape). Uses the vendor's
-- current rate (standard, Outstanding or penalty) for the part up to the threshold.
create or replace function private.fee_minor(p_net_minor bigint, p_fee_bps int, p_country char(2))
returns bigint language sql stable security definer set search_path = '' as $$
  select greatest(
    private.rule_int('fee.min_per_seat_minor', p_country),
    (least(p_net_minor, private.rule_int('fee.lower_rate_threshold_minor', p_country)) * p_fee_bps
     + greatest(p_net_minor - private.rule_int('fee.lower_rate_threshold_minor', p_country), 0)
       * least(p_fee_bps, private.rule_int('fee.lower_rate_bps', p_country))) / 10000);
$$;

-- Tax inside an all-in price. GB prices include VAT; US prices exclude sales
-- tax (Stripe Tax adds it at checkout), so the tax inside is 0.
create or replace function private.tax_inside_minor(p_price_minor bigint, p_country char(2))
returns bigint language sql stable security definer set search_path = '' as $$
  select coalesce((select p_price_minor * c.vat_rate_bps / (10000 + c.vat_rate_bps)
                   from public.countries c where c.code = p_country), 0);
$$;
grant execute on function private.fee_minor(bigint, int, char) to service_role;
grant execute on function private.tax_inside_minor(bigint, char) to service_role;

-- ---------------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------------
alter table public.categories enable row level security;
alter table public.category_slots enable row level security;
alter table public.profiles enable row level security;
alter table public.businesses enable row level security;
alter table public.business_members enable row level security;
alter table public.member_interests enable row level security;
alter table public.vendors enable row level security;
alter table public.vendor_terms enable row level security;
alter table public.vendor_members enable row level security;
alter table public.vetting_applications enable row level security;
alter table public.team_invites enable row level security;
alter table public.products enable row level security;
alter table public.product_tiers enable row level security;
alter table public.product_regions enable row level security;

grant select on public.categories to anon, authenticated; -- security-reviewed: public reference data
create policy categories_read on public.categories for select to anon, authenticated
  using (true); -- security-reviewed: public reference data

grant select on public.category_slots to authenticated;
create policy category_slots_staff on public.category_slots for select to authenticated
  using (private.is_staff());

grant select on public.profiles to authenticated;
create policy profiles_self on public.profiles for select to authenticated
  using (id = auth.uid() or private.is_staff('admin'));

grant select on public.businesses to authenticated;
create policy businesses_member on public.businesses for select to authenticated
  using (private.is_business_member(id) or private.is_staff());

grant select on public.business_members to authenticated;
create policy business_members_team on public.business_members for select to authenticated
  using (private.is_business_member(business_id) or private.is_staff());

grant select on public.member_interests to authenticated;
create policy interests_self on public.member_interests for select to authenticated
  using (user_id = auth.uid());

-- Column list leaves out created_by (a user id).
-- security-reviewed: approved vendor profiles are public (invite pages)
grant select (id, business_name, trading_name, country_code, company_number, website, logo_path, about,
              category_id, status, grade, score, approved_at, created_at, updated_at)
  on public.vendors to anon, authenticated; -- security-reviewed: approved vendor profiles are public (invite pages)
create policy vendors_read on public.vendors for select to anon, authenticated
  using (status = 'approved' or private.is_vendor_member(id) or private.is_staff());

grant select on public.vendor_terms to authenticated;
create policy vendor_terms_team on public.vendor_terms for select to authenticated
  using (private.is_vendor_member(vendor_id) or private.is_staff());

grant select on public.vendor_members to authenticated;
create policy vendor_members_team on public.vendor_members for select to authenticated
  using (private.is_vendor_member(vendor_id) or private.is_staff());

grant select on public.vetting_applications to authenticated;
create policy vetting_team on public.vetting_applications for select to authenticated
  using (private.is_vendor_member(vendor_id) or private.is_staff());

grant select on public.team_invites to authenticated;
create policy invites_read on public.team_invites for select to authenticated
  using (email = (auth.jwt() ->> 'email')::extensions.citext
         or (business_id is not null and private.is_business_member(business_id, '{owner}'))
         or (vendor_id is not null and private.is_vendor_member(vendor_id, '{owner}'))
         or private.is_staff());

grant select on public.products to anon, authenticated; -- security-reviewed: live deals are public (invite pages)
create policy products_read on public.products for select to anon, authenticated
  using (private.product_visible(id));

grant select on public.product_tiers to anon, authenticated; -- security-reviewed: prices of live deals are public
create policy tiers_read on public.product_tiers for select to anon, authenticated
  using (private.product_visible(product_id));

grant select on public.product_regions to anon, authenticated; -- security-reviewed: regions of live deals are public
create policy regions_read on public.product_regions for select to anon, authenticated
  using (private.product_visible(product_id));

-- ---------------------------------------------------------------------------
-- Member RPCs
-- ---------------------------------------------------------------------------
create or replace function public.complete_profile(p_full_name text, p_job_title text default null, p_phone text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v public.profiles;
begin
  if coalesce(btrim(p_full_name), '') = '' then perform private.err('INVALID_INPUT', 'Please add your name.'); end if;
  insert into public.profiles (id) values (v_uid) on conflict do nothing;
  update public.profiles set full_name = btrim(p_full_name), job_title = p_job_title, phone = p_phone
   where id = v_uid returning * into v;
  return jsonb_build_object('profile', to_jsonb(v) - 'frozen_reason');
end $$;

create or replace function public.create_business(
  p_name text, p_country_code char(2), p_company_number text default null,
  p_sector text default null, p_size_band text default null, p_postcode text default null, p_town text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v_id uuid;
begin
  if coalesce(btrim(p_name), '') = '' then perform private.err('INVALID_INPUT', 'Please add your business name.'); end if;
  if not exists (select 1 from public.countries where code = p_country_code and status = 'live') then
    perform private.err('INVALID_INPUT', 'Poolr is not open in that country yet.');
  end if;
  if (select count(*) from public.business_members where user_id = v_uid and role = 'owner') >= 5 then
    perform private.err('RATE_LIMITED', 'You already own the most businesses allowed.');
  end if;
  insert into public.businesses (name, country_code, company_number, sector, size_band, postcode, town, created_by)
  values (btrim(p_name), p_country_code, nullif(btrim(p_company_number), ''), p_sector, p_size_band, p_postcode, p_town, v_uid)
  returning id into v_id;
  insert into public.business_members (business_id, user_id, role) values (v_id, v_uid, 'owner');
  perform private.audit('business.create', 'business', v_id::text);
  return jsonb_build_object('business_id', v_id);
end $$;

create or replace function public.update_business(
  p_business_id uuid, p_name text default null, p_company_number text default null,
  p_sector text default null, p_size_band text default null, p_postcode text default null, p_logo_path text default null,
  p_town text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v public.businesses;
begin
  perform private.uid();
  if not private.is_business_member(p_business_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  if p_company_number is not null and exists (select 1 from public.businesses where id = p_business_id
      and verified_at is not null and company_number is distinct from nullif(btrim(p_company_number), '')) then
    perform private.err('WRONG_STATE', 'A verified business cannot change its company number. Contact Poolr support.');
  end if;
  if p_logo_path is not null and p_logo_path not like 'business/' || p_business_id || '/%' then
    perform private.err('INVALID_INPUT', 'Logo must be uploaded to this business''s folder.');
  end if;
  update public.businesses set
    name = coalesce(nullif(btrim(p_name), ''), name),
    company_number = coalesce(p_company_number, company_number),
    sector = coalesce(p_sector, sector), size_band = coalesce(p_size_band, size_band),
    postcode = coalesce(p_postcode, postcode), logo_path = coalesce(p_logo_path, logo_path), town = coalesce(p_town, town)
  where id = p_business_id returning * into v;
  return jsonb_build_object('business', to_jsonb(v));
end $$;

create or replace function public.set_interests(p_category_ids uuid[])
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid();
begin
  if coalesce(array_length(p_category_ids, 1), 0) > 20 then perform private.err('INVALID_INPUT'); end if;
  delete from public.member_interests where user_id = v_uid;
  insert into public.member_interests (user_id, category_id)
    select v_uid, c.id from public.categories c where c.id = any (p_category_ids);
  return jsonb_build_object('count', (select count(*) from public.member_interests where user_id = v_uid));
end $$;

create or replace function public.invite_teammate(
  p_business_id uuid, p_email text, p_role public.member_role, p_monthly_limit_minor bigint default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v_id uuid;
begin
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

create or replace function public.accept_invite(p_invite_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); i public.team_invites;
begin
  select * into i from public.team_invites where id = p_invite_id for update;
  if not found or i.email <> (auth.jwt() ->> 'email')::extensions.citext then perform private.err('NOT_FOUND'); end if;
  if i.accepted_at is not null or i.expires_at < now() then perform private.err('WRONG_STATE', 'This invite has expired or was used.'); end if;
  if i.business_id is not null then
    insert into public.business_members (business_id, user_id, role, monthly_limit_minor)
    values (i.business_id, v_uid, i.member_role, i.monthly_limit_minor)
    on conflict (business_id, user_id) do nothing;
  else
    insert into public.vendor_members (vendor_id, user_id, role)
    values (i.vendor_id, v_uid, i.vendor_role)
    on conflict (vendor_id, user_id) do nothing;
  end if;
  update public.team_invites set accepted_at = now(), accepted_by = v_uid where id = i.id;
  perform private.audit('invite.accept', 'invite', i.id::text);
  return jsonb_build_object('business_id', i.business_id, 'vendor_id', i.vendor_id);
end $$;

create or replace function public.remove_teammate(p_business_id uuid, p_user_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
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

-- ---------------------------------------------------------------------------
-- Vendor RPCs
-- ---------------------------------------------------------------------------
create or replace function public.vendor_apply(
  p_business_name text, p_country_code char(2), p_company_number text,
  p_website text default null, p_category_id uuid default null, p_answers jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v_id uuid;
begin
  if coalesce(btrim(p_business_name), '') = '' or coalesce(btrim(p_company_number), '') = '' then
    perform private.err('INVALID_INPUT', 'Business name and company number are needed.');
  end if;
  if not exists (select 1 from public.countries where code = p_country_code and status = 'live') then
    perform private.err('INVALID_INPUT', 'Poolr is not open in that country yet.');
  end if;
  if exists (select 1 from public.vendors where country_code = p_country_code and company_number = upper(btrim(p_company_number))
             and status in ('vetting', 'approved', 'suspended')) then
    perform private.err('INVALID_INPUT', 'This company already has a vendor account. Ask its owner for an invite.');
  end if;
  insert into public.vendors (business_name, country_code, company_number, website, category_id, status, created_by)
  values (btrim(p_business_name), p_country_code, upper(btrim(p_company_number)), p_website, p_category_id, 'applying', v_uid)
  returning id into v_id;
  insert into public.vendor_members (vendor_id, user_id, role) values (v_id, v_uid, 'owner');
  insert into public.vendor_terms (vendor_id, fee_bps) values (v_id, private.rule_int('fee.standard_bps', p_country_code));
  insert into public.vetting_applications (vendor_id, answers) values (v_id, coalesce(p_answers, '{}'));
  insert into private.vetting_reviews (vendor_id) values (v_id);
  perform private.audit('vendor.apply', 'vendor', v_id::text);
  return jsonb_build_object('vendor_id', v_id, 'stage', 'application');
end $$;

create or replace function public.update_application(p_vendor_id uuid, p_answers jsonb, p_document_paths text[] default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_stage public.vetting_stage;
begin
  perform private.uid();
  if not private.is_vendor_member(p_vendor_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  if exists (select 1 from unnest(coalesce(p_document_paths, '{}')) d where d not like p_vendor_id || '/%') then
    perform private.err('INVALID_INPUT', 'Documents must be uploaded to this vendor''s folder.');
  end if;
  update public.vetting_applications
     set answers = coalesce(p_answers, answers), documents = coalesce(p_document_paths, documents), updated_at = now()
   where vendor_id = p_vendor_id and decided_at is null
  returning stage into v_stage;
  if not found then perform private.err('WRONG_STATE', 'This application has been decided.'); end if;
  return jsonb_build_object('stage', v_stage);
end $$;

create or replace function public.submit_application(p_vendor_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_vendor_member(p_vendor_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  begin
    update public.vendors set status = 'vetting' where id = p_vendor_id and status = 'applying';
  exception when unique_violation then
    perform private.err('INVALID_INPUT', 'Another application for this company is already being checked.');
  end;
  if not found then perform private.err('WRONG_STATE'); end if;
  update public.vetting_applications set submitted_at = now(), stage = 'identity_company' where vendor_id = p_vendor_id;
  perform private.audit('vendor.submit', 'vendor', p_vendor_id::text);
  return jsonb_build_object('stage', 'identity_company');
end $$;

create or replace function public.update_vendor_profile(
  p_vendor_id uuid, p_trading_name text default null, p_about text default null,
  p_logo_path text default null, p_website text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v public.vendors;
begin
  perform private.uid();
  if not private.is_vendor_member(p_vendor_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  if p_logo_path is not null and p_logo_path not like 'vendor/' || p_vendor_id || '/%' then
    perform private.err('INVALID_INPUT', 'Logo must be uploaded to this vendor''s folder.');
  end if;
  update public.vendors set trading_name = coalesce(p_trading_name, trading_name), about = coalesce(p_about, about),
         logo_path = coalesce(p_logo_path, logo_path), website = coalesce(p_website, website)
   where id = p_vendor_id returning * into v;
  return jsonb_build_object('vendor', to_jsonb(v));
end $$;

create or replace function public.invite_vendor_teammate(p_vendor_id uuid, p_email text, p_role public.vendor_role)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v_id uuid;
begin
  if not private.is_vendor_member(p_vendor_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  if p_role = 'owner' then perform private.err('INVALID_INPUT', 'A vendor has one owner.'); end if;
  if p_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then perform private.err('INVALID_INPUT', 'Please check the email address.'); end if;
  insert into public.team_invites (vendor_id, email, vendor_role, invited_by)
  values (p_vendor_id, lower(btrim(p_email)), p_role, v_uid) returning id into v_id;
  perform private.audit('vendor.invite', 'vendor', p_vendor_id::text, jsonb_build_object('invite_id', v_id, 'role', p_role));
  return jsonb_build_object('invite_id', v_id);
end $$;

-- Tiers must be 2..5 seats, at most one per size, strictly cheaper as seats
-- grow, all below the normal price, and include the product's start size.
create or replace function private.check_tiers(p_tiers jsonb, p_normal bigint, p_start int) returns void
language plpgsql as $$
declare v_prev bigint := null; t record; v_n int := 0; v_has_start boolean := false;
begin
  if jsonb_typeof(p_tiers) <> 'array' or jsonb_array_length(p_tiers) = 0 then
    perform private.err('TIERS_INVALID', 'Add at least one price tier.');
  end if;
  for t in select (e ->> 'seats')::int as seats, (e ->> 'price_minor')::bigint as price
           from jsonb_array_elements(p_tiers) e order by (e ->> 'seats')::int loop
    v_n := v_n + 1;
    if t.seats is null or t.seats < 2 or t.seats > private.rule_int('pool.max_seats') then
      perform private.err('TIERS_INVALID', 'Tiers are for 2 to 5 seats.');
    end if;
    if t.price is null or t.price <= 0 or t.price >= p_normal then
      perform private.err('TIERS_INVALID', 'Each pool price must be below the normal price.');
    end if;
    if v_prev is not null and t.price >= v_prev then
      perform private.err('TIERS_INVALID', 'Prices must go down as the pool grows.');
    end if;
    if t.seats = p_start then v_has_start := true; end if;
    v_prev := t.price;
  end loop;
  if (select count(distinct (e ->> 'seats')) from jsonb_array_elements(p_tiers) e) <> v_n then
    perform private.err('TIERS_INVALID', 'One price per pool size.');
  end if;
  if not v_has_start then perform private.err('TIERS_INVALID', 'Add a price for the size the pool starts at.'); end if;
  if exists (select 1 from jsonb_array_elements(p_tiers) e where (e ->> 'seats')::int < p_start) then
    perform private.err('TIERS_INVALID', 'Tiers below the starting size are never used.');
  end if;
end $$;

create or replace function public.save_product(p_vendor_id uuid, p_product jsonb, p_tiers jsonb, p_regions text[] default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid := nullif(p_product ->> 'id', '')::uuid;
  v_vendor public.vendors;
  v_status public.product_status;
  v_normal bigint := (p_product ->> 'normal_price_minor')::bigint;
  v_start int := coalesce((p_product ->> 'start_at')::int, private.rule_int('pool.default_start_at')::int);
begin
  perform private.uid();
  if not private.is_vendor_member(p_vendor_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  select * into v_vendor from public.vendors where id = p_vendor_id;
  if v_vendor.status in ('declined', 'suspended', 'left') then perform private.err('VENDOR_NOT_APPROVED'); end if;
  if v_normal is null or v_normal <= 0 then perform private.err('INVALID_INPUT', 'Add the normal price.'); end if;
  perform private.check_tiers(p_tiers, v_normal, v_start);

  if v_id is not null then
    select status into v_status from public.products where id = v_id and vendor_id = p_vendor_id for update;
    if not found then perform private.err('NOT_FOUND'); end if;
    if v_status not in ('draft', 'paused') then
      perform private.err('WRONG_STATE', 'Pause the deal or wait for review before editing.');
    end if;
  end if;

  insert into public.products as p (id, vendor_id, category_id, name, summary, description, kind, deal_type, term,
      term_months, start_at, normal_price_minor, currency, includes, lifetime_terms, service_radius_km,
      service_postcode, notice_days, ends_after_months, price_after_minor, status)
  values (coalesce(v_id, gen_random_uuid()), p_vendor_id,
      nullif(p_product ->> 'category_id', '')::uuid, p_product ->> 'name', p_product ->> 'summary', p_product ->> 'description',
      coalesce((p_product ->> 'kind')::public.product_kind, 'software'),
      coalesce((p_product ->> 'deal_type')::public.deal_type, 'monthly'),
      coalesce((p_product ->> 'term')::public.pool_term, 'rolling'),
      (p_product ->> 'term_months')::int, v_start, v_normal,
      (select currency from public.countries where code = v_vendor.country_code),
      coalesce(p_product -> 'includes', '[]'), p_product -> 'lifetime_terms',
      (p_product ->> 'service_radius_km')::int, p_product ->> 'service_postcode',
      (p_product ->> 'notice_days')::int, (p_product ->> 'ends_after_months')::int,
      (p_product ->> 'price_after_minor')::bigint, 'draft')
  on conflict (id) do update set
      category_id = excluded.category_id, name = excluded.name, summary = excluded.summary,
      description = excluded.description, kind = excluded.kind, deal_type = excluded.deal_type, term = excluded.term,
      term_months = excluded.term_months, start_at = excluded.start_at, normal_price_minor = excluded.normal_price_minor,
      includes = excluded.includes, lifetime_terms = excluded.lifetime_terms,
      service_radius_km = excluded.service_radius_km, service_postcode = excluded.service_postcode,
      notice_days = excluded.notice_days, ends_after_months = excluded.ends_after_months,
      price_after_minor = excluded.price_after_minor, status = 'draft'
  returning p.id into v_id;

  delete from public.product_tiers where product_id = v_id;
  insert into public.product_tiers (product_id, seats, price_minor)
    select v_id, (e ->> 'seats')::int, (e ->> 'price_minor')::bigint from jsonb_array_elements(p_tiers) e;
  delete from public.product_regions where product_id = v_id;
  insert into public.product_regions (product_id, country_code)
    select v_id, c.code from public.countries c where c.code = any (coalesce(p_regions, '{}'));
  perform private.audit('product.save', 'product', v_id::text);
  return jsonb_build_object('product_id', v_id, 'status', 'draft');
exception when invalid_text_representation or check_violation or not_null_violation then
  perform private.err('INVALID_INPUT', 'Some deal details are missing or not valid.');
end $$;

create or replace function public.submit_product(p_product_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare p public.products;
begin
  perform private.uid();
  select * into p from public.products where id = p_product_id for update;
  if not found or not private.is_vendor_member(p.vendor_id, '{owner}') then perform private.err('NOT_FOUND'); end if;
  if p.status <> 'draft' then perform private.err('WRONG_STATE'); end if;
  if p.deal_type = 'lifetime' and (p.lifetime_terms is null or p.lifetime_terms = '{}'::jsonb) then
    perform private.err('INVALID_INPUT', 'Say exactly what lifetime includes: features, limits, updates and support.');
  end if;
  update public.products set status = 'in_review', review_note = null where id = p_product_id;
  perform private.audit('product.submit', 'product', p_product_id::text);
  return jsonb_build_object('status', 'in_review');
end $$;

create or replace function public.pause_product(p_product_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_vendor uuid;
begin
  perform private.uid();
  select vendor_id into v_vendor from public.products where id = p_product_id;
  if v_vendor is null or not private.is_vendor_member(v_vendor, '{owner}') then perform private.err('NOT_FOUND'); end if;
  update public.products set status = 'paused' where id = p_product_id and status = 'live';
  if not found then perform private.err('WRONG_STATE'); end if;
  perform private.audit('product.pause', 'product', p_product_id::text);
  return jsonb_build_object('status', 'paused');
end $$;

-- A paused deal that was approved goes straight back to live unless edited
-- (editing moves it to draft, which needs review again).
create or replace function public.resume_product(p_product_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_vendor uuid;
begin
  perform private.uid();
  select vendor_id into v_vendor from public.products where id = p_product_id;
  if v_vendor is null or not private.is_vendor_member(v_vendor, '{owner}') then perform private.err('NOT_FOUND'); end if;
  if (select grade from public.vendors where id = v_vendor) = 'inadequate' then
    perform private.err('WRONG_STATE', 'New pools are paused until your next inspection.');
  end if;
  update public.products set status = 'live' where id = p_product_id and status = 'paused';
  if not found then perform private.err('WRONG_STATE'); end if;
  perform private.audit('product.resume', 'product', p_product_id::text);
  return jsonb_build_object('status', 'live');
end $$;

-- Earnings calculator (vendor portal). Read-only.
create or replace function public.price_calculator(p_vendor_id uuid, p_normal_price_minor bigint, p_tiers jsonb)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_country char(2); v_fee_bps int;
begin
  perform private.uid();
  if not private.is_vendor_member(p_vendor_id) then perform private.err('NOT_ALLOWED'); end if;
  select v.country_code, t.fee_bps into v_country, v_fee_bps
    from public.vendors v join public.vendor_terms t on t.vendor_id = v.id where v.id = p_vendor_id;
  return jsonb_build_object('rows', coalesce((
    select jsonb_agg(jsonb_build_object(
      'seats', x.seats,
      'member_price_minor', x.price,
      'poolr_fee_minor', private.fee_minor(x.price - private.tax_inside_minor(x.price, v_country), v_fee_bps, v_country),
      'tax_minor', private.tax_inside_minor(x.price, v_country),
      'you_get_minor', x.price - private.tax_inside_minor(x.price, v_country)
                       - private.fee_minor(x.price - private.tax_inside_minor(x.price, v_country), v_fee_bps, v_country),
      'saving_pct', round(100.0 * (p_normal_price_minor - x.price) / nullif(p_normal_price_minor, 0))) order by x.seats)
    from (select (e ->> 'seats')::int seats, (e ->> 'price_minor')::bigint price from jsonb_array_elements(p_tiers) e) x
  ), '[]'::jsonb));
end $$;

-- ---------------------------------------------------------------------------
-- Admin RPCs (vetting, product review, category slots)
-- ---------------------------------------------------------------------------
create or replace function public.vetting_advance(p_vendor_id uuid, p_to_stage public.vetting_stage, p_note text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff('admin') or private.is_vendor_member(p_vendor_id) then perform private.err('NOT_ALLOWED'); end if;
  if p_to_stage = 'approved' then perform private.err('INVALID_INPUT', 'Use vetting_decide to approve.'); end if;
  update public.vetting_applications set stage = p_to_stage, updated_at = now()
   where vendor_id = p_vendor_id and decided_at is null;
  if not found then perform private.err('WRONG_STATE'); end if;
  update private.vetting_reviews set staff_notes = concat_ws(E'\n', staff_notes, p_note) where vendor_id = p_vendor_id and p_note is not null;
  perform private.audit('vetting.advance', 'vendor', p_vendor_id::text, jsonb_build_object('stage', p_to_stage));
  return jsonb_build_object('stage', p_to_stage);
end $$;

create or replace function public.vetting_decide(p_vendor_id uuid, p_approve boolean, p_note text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_status public.vendor_status := case when p_approve then 'approved' else 'declined' end;
begin
  perform private.uid();
  if not private.is_staff('admin') or private.is_vendor_member(p_vendor_id) then perform private.err('NOT_ALLOWED'); end if;
  update public.vendors set status = v_status, approved_at = case when p_approve then now() end
   where id = p_vendor_id and status = 'vetting';
  if not found then perform private.err('WRONG_STATE'); end if;
  update public.vetting_applications set decided_at = now(), decision_note = p_note,
         stage = case when p_approve then 'approved'::public.vetting_stage else stage end
   where vendor_id = p_vendor_id;
  update private.vetting_reviews set decided_by = auth.uid() where vendor_id = p_vendor_id;
  perform private.audit('vetting.decide', 'vendor', p_vendor_id::text, jsonb_build_object('approve', p_approve));
  return jsonb_build_object('status', v_status);
end $$;

create or replace function public.review_product(p_product_id uuid, p_approve boolean, p_note text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_status public.product_status := case when p_approve then 'live' else 'draft' end;
begin
  perform private.uid();
  if not private.is_staff('admin')
     or private.is_vendor_member((select vendor_id from public.products where id = p_product_id)) then
    perform private.err('NOT_ALLOWED');
  end if;
  if p_approve and exists (select 1 from public.products p join public.vendors v on v.id = p.vendor_id
                           where p.id = p_product_id and v.status <> 'approved') then
    perform private.err('VENDOR_NOT_APPROVED');
  end if;
  update public.products set status = v_status, review_note = p_note where id = p_product_id and status = 'in_review';
  if not found then perform private.err('WRONG_STATE'); end if;
  perform private.audit('product.review', 'product', p_product_id::text, jsonb_build_object('approve', p_approve));
  return jsonb_build_object('status', v_status);
end $$;

create or replace function public.set_category_slots(p_category_id uuid, p_country_code char(2), p_max_vendors int, p_waitlist_open boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff('admin') then perform private.err('NOT_ALLOWED'); end if;
  insert into public.category_slots (category_id, country_code, max_vendors, waitlist_open)
  values (p_category_id, p_country_code, p_max_vendors, p_waitlist_open)
  on conflict (category_id, country_code) do update set max_vendors = excluded.max_vendors, waitlist_open = excluded.waitlist_open;
  perform private.audit('category.slots', 'category', p_category_id::text,
    jsonb_build_object('country', p_country_code, 'max', p_max_vendors, 'waitlist', p_waitlist_open));
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------------
-- Execute grants: RPCs callable by signed-in users only
-- ---------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array[
    'complete_profile(text,text,text)',
    'create_business(text,char,text,text,text,text,text)',
    'update_business(uuid,text,text,text,text,text,text,text)',
    'set_interests(uuid[])',
    'invite_teammate(uuid,text,public.member_role,bigint)',
    'accept_invite(uuid)',
    'remove_teammate(uuid,uuid)',
    'vendor_apply(text,char,text,text,uuid,jsonb)',
    'update_application(uuid,jsonb,text[])',
    'submit_application(uuid)',
    'update_vendor_profile(uuid,text,text,text,text)',
    'invite_vendor_teammate(uuid,text,public.vendor_role)',
    'save_product(uuid,jsonb,jsonb,text[])',
    'submit_product(uuid)',
    'pause_product(uuid)',
    'resume_product(uuid)',
    'price_calculator(uuid,bigint,jsonb)',
    'vetting_advance(uuid,public.vetting_stage,text)',
    'vetting_decide(uuid,boolean,text)',
    'review_product(uuid,boolean,text)',
    'set_category_slots(uuid,char,int,boolean)'
  ] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;

-- ---------------------------------------------------------------------------
-- Hardening from security review 2026-12-06
-- ---------------------------------------------------------------------------
-- Share slugs come from a CSPRNG, not random().
create or replace function private.random_slug(len int default 10) returns text
language sql volatile set search_path = '' as $$
  select string_agg(substr('abcdefghjkmnpqrstuvwxyz23456789', 1 + (get_byte(b, i) % 31), 1), '')
  from (select extensions.gen_random_bytes(len) b) x, generate_series(0, len - 1) i;
$$;

-- Audit log is append-only for everyone, including the table owner's sessions.
create or replace function private.audit_log_append_only() returns trigger
language plpgsql as $$
begin
  raise exception 'audit_log is append-only';
end $$;
create trigger audit_log_no_change before update or delete on private.audit_log
  for each row execute function private.audit_log_append_only();
create trigger audit_log_no_truncate before truncate on private.audit_log
  for each statement execute function private.audit_log_append_only();

-- System jobs name themselves as the actor (auth.uid() is null under the service role).
create or replace function private.audit_as(p_actor_label text, p_action text, p_entity text, p_entity_id text, p_detail jsonb default '{}')
returns void language sql security definer set search_path = '' as $$
  insert into private.audit_log (actor, action, entity, entity_id, detail)
  values (auth.uid(), p_action, p_entity, p_entity_id, coalesce(p_detail, '{}') || jsonb_build_object('system', p_actor_label));
$$;
grant execute on function private.audit_as(text, text, text, text, jsonb) to service_role;

-- Applications never submitted expire after 30 days (run daily by the scheduler).
create or replace function private.expire_stale_applications() returns int
language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  update public.vendors set status = 'left'
   where status = 'applying' and created_at < now() - interval '30 days';
  get diagnostics n = row_count;
  if n > 0 then perform private.audit_as('scheduler', 'vendor.expire_applications', 'vendor', null, jsonb_build_object('count', n)); end if;
  return n;
end $$;
grant execute on function private.expire_stale_applications() to service_role;
