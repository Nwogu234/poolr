-- Landing-page waitlist (poolr.co.uk). Sign-ups go through join_waitlist()
-- only: the public key has no grant on the table, so it can neither read the
-- list nor write to it directly. The function caps sign-ups per hour and in
-- total (so nobody can fill the database), and answers the same way for a new
-- email and one already on the list (so it never tells anyone who signed up).

create table if not exists public.waitlist (
  id                    uuid primary key default gen_random_uuid(),
  created_at            timestamptz not null default now(),
  submitted_at          timestamptz,
  name                  text not null check (char_length(name) between 1 and 200),
  email                 text not null check (char_length(email) between 3 and 320 and email like '%@%'),
  business_name         text not null check (char_length(business_name) between 1 and 200),
  sector                text not null check (char_length(sector) <= 100),
  business_size         text check (char_length(business_size) <= 50),
  location              text check (char_length(location) <= 120),
  cannot_afford_alone   text check (char_length(cannot_afford_alone) <= 100),
  group_deal_interests  text check (char_length(group_deal_interests) <= 1000),
  monthly_spend         text check (char_length(monthly_spend) <= 50),
  buying_timeline       text check (char_length(buying_timeline) <= 50),
  team_up_shared_cost   text check (char_length(team_up_shared_cost) <= 50),
  would_use_poolr       text check (char_length(would_use_poolr) <= 60),
  lead_temperature      text check (lead_temperature in ('Hot', 'Warm', 'Cool')),
  pool_tags             text check (char_length(pool_tags) <= 1200),
  source                text check (char_length(source) <= 100)
);
create unique index if not exists waitlist_email_unique on public.waitlist (lower(email));
create index if not exists waitlist_created on public.waitlist (created_at);

alter table public.waitlist enable row level security;
revoke all on public.waitlist from public, anon, authenticated;
-- No policies: only the owner (dashboard) and join_waitlist() touch the rows.

insert into public.rules (key, value, description) values
  ('waitlist.max_per_hour', '300',   'Landing-page sign-ups accepted per hour, all visitors together'),
  ('waitlist.max_total',    '20000', 'Most rows the waitlist may hold')
on conflict on constraint rules_unique do nothing;

create or replace function public.join_waitlist(p jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_email text := lower(btrim(p ->> 'email'));
begin
  if jsonb_typeof(p) <> 'object' or v_email is null or v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'
     or char_length(v_email) > 320 then
    perform private.err('INVALID_INPUT', 'Please check the email address.');
  end if;
  -- One sign-up at a time, so the caps below can't be raced past.
  perform pg_advisory_xact_lock(hashtext('public.join_waitlist'));
  if (select count(*) from public.waitlist where created_at > now() - interval '1 hour')
       >= private.rule_int('waitlist.max_per_hour')
     or (select count(*) from public.waitlist) >= private.rule_int('waitlist.max_total') then
    perform private.err('RATE_LIMITED', 'Lots of people are joining right now. Please try again later.');
  end if;
  insert into public.waitlist (submitted_at, name, email, business_name, sector, business_size, location,
      cannot_afford_alone, group_deal_interests, monthly_spend, buying_timeline, team_up_shared_cost,
      would_use_poolr, lead_temperature, pool_tags, source)
  values (now(), btrim(p ->> 'name'), v_email, btrim(p ->> 'business_name'), coalesce(p ->> 'sector', ''),
      p ->> 'business_size', p ->> 'location', p ->> 'cannot_afford_alone', p ->> 'group_deal_interests',
      p ->> 'monthly_spend', p ->> 'buying_timeline', p ->> 'team_up_shared_cost', p ->> 'would_use_poolr',
      p ->> 'lead_temperature', p ->> 'pool_tags', left(p ->> 'source', 100))
  on conflict ((lower(email))) do nothing;
  -- Same answer whether the email was new or already on the list.
  return jsonb_build_object('ok', true);
exception when check_violation or not_null_violation then
  perform private.err('INVALID_INPUT', 'Please fill in every required field.');
end $$;
revoke all on function public.join_waitlist(jsonb) from public, authenticated;
grant execute on function public.join_waitlist(jsonb) to anon; -- security-reviewed: capped, answers identically for new and known emails, no table grant

-- Public total for the landing page's counter (a number, never rows).
create or replace function public.waitlist_count()
returns bigint language sql stable security definer set search_path = '' as $$
  select count(*) from public.waitlist
$$;
revoke all on function public.waitlist_count() from public, authenticated;
grant execute on function public.waitlist_count() to anon; -- security-reviewed: returns a count only
