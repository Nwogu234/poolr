-- Companies House lookups (UK): sign-up fills the company name and town, and
-- vetting shows "company active at Companies House" with the directors. The
-- company-lookup function fetches and caches; the database keeps the result.

create table private.company_checks (
  country_code char(2) not null references public.countries (code),
  company_number text not null check (company_number ~ '^[A-Z0-9]{8}$'),
  found boolean not null,
  data jsonb not null default '{}',   -- {name, status, type, incorporated_on, town, postcode, sic_codes, officers: [{name, role}]}
  checked_at timestamptz not null default now(),
  primary key (country_code, company_number)
);

insert into public.rules (key, value, description) values
  ('company.lookups_per_hour', '20', 'Company lookups one person can make per hour'),
  ('company.cache_hours', '24', 'Hours a Companies House answer is reused')
on conflict on constraint rules_unique do nothing;

-- For company-lookup: a recent answer if there is one.
create or replace function private.cached_company(p_country char(2), p_number text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('found', found, 'data', data) from private.company_checks
   where country_code = p_country and company_number = p_number
     and checked_at > now() - make_interval(hours => private.rule_int('company.cache_hours')::int);
$$;

create or replace function private.save_company(p_country char(2), p_number text, p_found boolean, p_data jsonb) returns void
language sql security definer set search_path = '' as $$
  insert into private.company_checks (country_code, company_number, found, data) values (p_country, p_number, p_found, coalesce(p_data, '{}'))
  on conflict (country_code, company_number) do update set found = excluded.found, data = excluded.data, checked_at = now();
$$;

-- Names match when they are the same after dropping case, punctuation and
-- "Ltd"/"Limited"-style endings.
create or replace function private.same_company_name(a text, b text) returns boolean
language sql immutable set search_path = '' as $$
  select private.vendor_key(a) = private.vendor_key(b) and private.vendor_key(a) <> '';
$$;

-- A2 vetting checklist: the Companies House line for a vendor.
create or replace function public.vetting_company_check(p_vendor_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v public.vendors; c private.company_checks;
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  select * into v from public.vendors where id = p_vendor_id;
  if v.id is null then perform private.err('NOT_FOUND'); end if;
  select * into c from private.company_checks where country_code = v.country_code and company_number = v.company_number;
  if c.company_number is null then
    return jsonb_build_object('checked', false, 'company_number', v.company_number);
  end if;
  return jsonb_build_object(
    'checked', true, 'checked_at', c.checked_at, 'company_number', c.company_number, 'found', c.found,
    'active', c.found and c.data ->> 'status' = 'active',
    'name_matches', c.found and private.same_company_name(c.data ->> 'name', v.business_name),
    'registered_name', c.data ->> 'name', 'status', c.data ->> 'status', 'incorporated_on', c.data ->> 'incorporated_on',
    'officers', coalesce(c.data -> 'officers', '[]'));
end $$;

revoke all on function private.cached_company(char, text) from public;
revoke all on function private.save_company(char, text, boolean, jsonb) from public;
grant execute on function private.cached_company(char, text) to service_role;
grant execute on function private.save_company(char, text, boolean, jsonb) to service_role;
revoke all on function public.vetting_company_check(uuid) from public, anon;
grant execute on function public.vetting_company_check(uuid) to authenticated;
