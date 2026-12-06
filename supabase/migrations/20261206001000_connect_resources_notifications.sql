-- Connect pools (vendor not on Poolr: matchmaking only, no money), the
-- Resources feed (posts, Claude check, staff review, events, community
-- savings card) and the notification inbox (preferences, push tokens,
-- fan-out from the outbox). Boards: Connect pool, Resources feed (member and
-- admin), Notifications, Inbox.

insert into public.rules (key, value, description) values
  ('connect.max_members', '20', 'Businesses that can join one Connect pool'),
  ('connect.daily_starts', '3', 'Connect pools a person can start per day'),
  ('resources.sponsored_every', '6', 'At most 1 in N feed posts is sponsored'),
  ('resources.daily_posts', '3', 'Resource posts a person can submit per day'),
  ('connect.daily_invites', '3', 'Vendor invite emails a person can trigger per day'),
  ('connect.invite_resend_days', '30', 'Days before the same address can get another vendor invite'),
  ('community.min_group', '5', 'Businesses pooling before the community card shows group totals')
on conflict on constraint rules_unique do nothing;

-- ===========================================================================
-- Connect pools
-- ===========================================================================
create table public.connect_pools (
  id uuid primary key default gen_random_uuid(),
  vendor_name text not null check (char_length(vendor_name) between 1 and 120),
  vendor_key text not null,                         -- normalised name, for demand counts
  vendor_website text check (vendor_website ~ '^https://[^\s/$.?#][^\s]*$' and char_length(vendor_website) <= 300),
  product_name text check (char_length(product_name) <= 120),
  country_code char(2) not null references public.countries (code),
  created_by uuid not null references auth.users (id),
  business_id uuid not null references public.businesses (id),   -- the starter
  share_slug text not null unique default private.random_slug(16),
  status text not null default 'open' check (status in ('open', 'closed', 'vendor_joined')),
  vendor_id uuid references public.vendors (id),                  -- set when the vendor joins Poolr
  created_at timestamptz not null default now()
);
create index connect_pools_vendor_key on public.connect_pools (vendor_key);

create table public.connect_pool_members (
  connect_pool_id uuid not null references public.connect_pools (id) on delete cascade,
  business_id uuid not null references public.businesses (id),
  user_id uuid not null references auth.users (id),
  joined_at timestamptz not null default now(),
  primary key (connect_pool_id, business_id)
);

create table public.connect_pool_comments (
  id uuid primary key default gen_random_uuid(),
  connect_pool_id uuid not null references public.connect_pools (id) on delete cascade,
  parent_id uuid references public.connect_pool_comments (id),
  author_id uuid not null references auth.users (id),
  business_id uuid not null references public.businesses (id),
  body text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index connect_comments_pool on public.connect_pool_comments (connect_pool_id, created_at desc);

-- "Invite this vendor to Poolr": each member's ask; the email goes once per pool.
create table private.vendor_invites (
  connect_pool_id uuid not null references public.connect_pools (id) on delete cascade,
  business_id uuid not null references public.businesses (id),
  email extensions.citext,
  invited_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  primary key (connect_pool_id, business_id)
);

-- Every address Poolr has emailed a vendor invite to: one email per address
-- per connect.invite_resend_days across all pools, and a one-click unsubscribe.
create table private.invite_recipients (
  email extensions.citext primary key,
  last_sent_at timestamptz,
  unsubscribe_token text not null unique default private.random_slug(24),
  unsubscribed_at timestamptz
);

alter table public.connect_pools enable row level security;
alter table public.connect_pool_members enable row level security;
alter table public.connect_pool_comments enable row level security;
-- Read through the RPCs below (names are shared with members only).

create or replace function private.is_connect_member(p_pool uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.connect_pool_members cm join public.business_members m on m.business_id = cm.business_id
                 where cm.connect_pool_id = p_pool and m.user_id = auth.uid() and m.role in ('owner', 'can_join'));
$$;

create or replace function private.vendor_key(p_name text) returns text
language sql immutable set search_path = '' as $$
  select btrim(regexp_replace(regexp_replace(lower(p_name), '\m(ltd|limited|inc|llc|plc|co)\M\.?', '', 'g'), '[^a-z0-9]+', ' ', 'g'));
$$;

create or replace function public.start_connect_pool(p_vendor_name text, p_vendor_website text, p_product_name text, p_business_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid; v_slug text; v_country char(2); v_name text := btrim(coalesce(p_vendor_name, ''));
begin
  perform private.uid();
  if not private.is_business_member(p_business_id, '{owner,can_join}') then perform private.err('NOT_ALLOWED'); end if;
  if not coalesce((select is_pro from public.profiles where id = auth.uid()), false) then
    perform private.err('PRO_REQUIRED', 'Starting a Connect pool is part of Poolr Pro. Joining is free.');
  end if;
  if v_name = '' or char_length(v_name) > 120 then perform private.err('INVALID_INPUT', 'Add the vendor''s name.'); end if;
  if p_vendor_website is not null and p_vendor_website !~ '^https://[^\s/$.?#][^\s]*$' then
    perform private.err('INVALID_INPUT', 'Website must start with https://');
  end if;
  if exists (select 1 from public.vendors where private.vendor_key(coalesce(trading_name, business_name)) = private.vendor_key(v_name)
               and status = 'approved') then
    perform private.err('WRONG_STATE', 'This vendor is already on Poolr: start a normal pool instead.');
  end if;
  if not private.rate_limit('connect_start:' || auth.uid()::text, private.rule_int('connect.daily_starts')::int, interval '1 day') then
    perform private.err('RATE_LIMITED');
  end if;
  select country_code into v_country from public.businesses where id = p_business_id;
  insert into public.connect_pools (vendor_name, vendor_key, vendor_website, product_name, country_code, created_by, business_id)
  values (v_name, private.vendor_key(v_name), p_vendor_website, nullif(btrim(p_product_name), ''), v_country, auth.uid(), p_business_id)
  returning id, share_slug into v_id, v_slug;
  insert into public.connect_pool_members (connect_pool_id, business_id, user_id) values (v_id, p_business_id, auth.uid());
  perform private.audit('connect.start', 'connect_pool', v_id::text);
  return jsonb_build_object('connect_pool_id', v_id, 'share_slug', v_slug);
end $$;

create or replace function public.join_connect_pool(p_connect_pool_id uuid, p_business_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare c public.connect_pools;
begin
  perform private.uid();
  if not private.is_business_member(p_business_id, '{owner,can_join}') then perform private.err('NOT_ALLOWED'); end if;
  select * into c from public.connect_pools where id = p_connect_pool_id for update;
  if c.id is null then perform private.err('NOT_FOUND'); end if;
  if c.status <> 'open' then perform private.err('WRONG_STATE'); end if;
  if (select count(*) from public.connect_pool_members where connect_pool_id = c.id) >= private.rule_int('connect.max_members') then
    perform private.err('POOL_FULL');
  end if;
  insert into public.connect_pool_members (connect_pool_id, business_id, user_id) values (c.id, p_business_id, auth.uid())
  on conflict do nothing;
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.leave_connect_pool(p_connect_pool_id uuid, p_business_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_business_member(p_business_id, '{owner,can_join}') then perform private.err('NOT_ALLOWED'); end if;
  delete from public.connect_pool_members where connect_pool_id = p_connect_pool_id and business_id = p_business_id;
  if not found then perform private.err('NOT_FOUND'); end if;
  delete from private.vendor_invites where connect_pool_id = p_connect_pool_id and business_id = p_business_id;
  return jsonb_build_object('ok', true);
end $$;

-- The Connect pool page. Signed-in visitors see the starter's initials (C1)
-- and a count; members see who's interested and the comments.
create or replace function public.connect_pool(p_connect_pool_id uuid default null, p_share_slug text default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare c public.connect_pools; v_member boolean;
begin
  perform private.uid();
  select * into c from public.connect_pools where id = p_connect_pool_id or share_slug = p_share_slug limit 1;
  if c.id is null then perform private.err('NOT_FOUND'); end if;
  v_member := private.is_connect_member(c.id);
  return jsonb_build_object(
    'connect_pool_id', c.id, 'vendor_name', c.vendor_name, 'vendor_website', c.vendor_website, 'product_name', c.product_name,
    'status', c.status, 'vendor_id', c.vendor_id, 'is_member', v_member,
    'started_by', (select case when v_member then name else private.initials(name) end from public.businesses where id = c.business_id),
    'member_count', (select count(*) from public.connect_pool_members where connect_pool_id = c.id),
    'invite_asks', (select count(*) from private.vendor_invites where connect_pool_id = c.id),
    'asked_by_me', exists (select 1 from private.vendor_invites i where i.connect_pool_id = c.id
                            and private.is_business_member(i.business_id, '{owner,can_join}')),
    'members', case when v_member then (select jsonb_agg(jsonb_build_object('business_name', b.name, 'is_starter', b.id = c.business_id,
                                                'joined_at', cm.joined_at) order by cm.joined_at)
                                          from public.connect_pool_members cm join public.businesses b on b.id = cm.business_id
                                         where cm.connect_pool_id = c.id) end,
    'comments', case when v_member then coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'parent_id', x.parent_id,
                    'body', case when x.deleted_at is null then x.body else '[deleted]' end, 'created_at', x.created_at,
                    'author_first_name', split_part(coalesce(pf.full_name, ''), ' ', 1), 'author_business_name', b.name,
                    'is_mine', x.author_id = auth.uid()) order by x.created_at desc)
                  from public.connect_pool_comments x join public.businesses b on b.id = x.business_id
                  left join public.profiles pf on pf.id = x.author_id
                 where x.connect_pool_id = c.id), '[]') end);
end $$;

create or replace function public.post_connect_comment(p_connect_pool_id uuid, p_body text, p_parent_id uuid default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_business uuid; v_id uuid; v_body text;
begin
  perform private.uid();
  select cm.business_id into v_business from public.connect_pool_members cm join public.business_members m on m.business_id = cm.business_id
   where cm.connect_pool_id = p_connect_pool_id and m.user_id = auth.uid() and m.role in ('owner', 'can_join') limit 1;
  if v_business is null then perform private.err('NOT_ALLOWED', 'Join to comment.'); end if;
  v_body := private.check_comment_body(p_body);                -- payment details blocked, 30 an hour
  if p_parent_id is not null and not exists (select 1 from public.connect_pool_comments where id = p_parent_id
                                               and connect_pool_id = p_connect_pool_id) then
    perform private.err('NOT_FOUND');
  end if;
  insert into public.connect_pool_comments (connect_pool_id, parent_id, author_id, business_id, body)
  values (p_connect_pool_id, p_parent_id, auth.uid(), v_business, v_body) returning id into v_id;
  return jsonb_build_object('comment_id', v_id);
end $$;

create or replace function public.delete_connect_comment(p_comment_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  update public.connect_pool_comments set deleted_at = now(), body = '[deleted]'
   where id = p_comment_id and deleted_at is null and (author_id = auth.uid() or private.is_staff('admin'));
  if not found then perform private.err('NOT_FOUND'); end if;
  return jsonb_build_object('ok', true);
end $$;

-- A member asks Poolr to invite the vendor. Poolr sends the email itself: it
-- names the vendor as plain text and links only to Poolr's vendor sign-up
-- (never to an address a member typed), with an unsubscribe link. One email
-- per address per 30 days across all pools; each person can trigger 3 a day;
-- unsubscribed addresses get nothing. Every ask still counts as demand.
create or replace function public.invite_vendor_to_poolr(p_connect_pool_id uuid, p_business_id uuid, p_email text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_email text := lower(btrim(p_email)); r private.invite_recipients; v_sent boolean := false;
begin
  perform private.uid();
  if not private.is_business_member(p_business_id, '{owner,can_join}')
     or not exists (select 1 from public.connect_pool_members where connect_pool_id = p_connect_pool_id and business_id = p_business_id) then
    perform private.err('NOT_ALLOWED');
  end if;
  if v_email is not null and (v_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' or char_length(v_email) > 254) then
    perform private.err('INVALID_INPUT', 'Please check the email address.');
  end if;
  if not exists (select 1 from public.connect_pools where id = p_connect_pool_id and status = 'open') then
    perform private.err('WRONG_STATE');
  end if;
  insert into private.vendor_invites (connect_pool_id, business_id, email, invited_by)
  values (p_connect_pool_id, p_business_id, v_email, auth.uid())
  on conflict (connect_pool_id, business_id) do update set email = coalesce(private.vendor_invites.email, excluded.email);
  if v_email is not null
     and not exists (select 1 from private.vendor_invites where connect_pool_id = p_connect_pool_id and email is not null
                       and business_id <> p_business_id) then
    insert into private.invite_recipients (email) values (v_email) on conflict (email) do nothing;
    select * into r from private.invite_recipients where email = v_email for update;
    if r.unsubscribed_at is null
       and (r.last_sent_at is null or r.last_sent_at < now() - make_interval(days => private.rule_int('connect.invite_resend_days')::int)) then
      if not private.rate_limit('vendor_invite:' || auth.uid()::text, private.rule_int('connect.daily_invites')::int, interval '1 day') then
        perform private.err('RATE_LIMITED');
      end if;
      update private.invite_recipients set last_sent_at = now() where email = v_email;
      insert into private.outbox (kind, payload) values ('connect.vendor_invite',
        jsonb_build_object('to', v_email, 'connect_pool_id', p_connect_pool_id, 'unsubscribe_token', r.unsubscribe_token));
      v_sent := true;
    end if;
  end if;
  return jsonb_build_object('ok', true, 'email_sent', v_sent,
                            'asks', (select count(*) from private.vendor_invites where connect_pool_id = p_connect_pool_id));
end $$;

-- The unsubscribe link in a vendor invite (no sign-in needed).
create or replace function public.unsubscribe_vendor_invites(p_token text)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  update private.invite_recipients set unsubscribed_at = coalesce(unsubscribed_at, now())
   where unsubscribe_token = p_token and char_length(coalesce(p_token, '')) = 24;
  return jsonb_build_object('ok', true);            -- same answer either way
end $$;

-- Admin: Connect demand per vendor (recruiting signal).
create or replace function public.connect_demand(p_country_code char(2) default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(x order by x.businesses desc) from (
    select min(c.vendor_name) as vendor_name, c.vendor_key, count(distinct c.id) as pools,
           count(distinct cm.business_id) as businesses,
           (select count(*) from private.vendor_invites i join public.connect_pools c2 on c2.id = i.connect_pool_id
             where c2.vendor_key = c.vendor_key) as invite_asks,
           max(c.vendor_website) as website
      from public.connect_pools c left join public.connect_pool_members cm on cm.connect_pool_id = c.id
     where c.status = 'open' and (p_country_code is null or c.country_code = p_country_code)
     group by c.vendor_key) x), '[]');
end $$;

-- When a vendor is approved, its Connect pools can become real pools. Names
-- must match; where both sides gave a website the domains must match too.
-- Same name but a different website goes to staff to check by hand.
create or replace function private.web_host(p_url text) returns text
language sql immutable set search_path = '' as $$
  select nullif(regexp_replace(lower(substring(p_url from '^https?://([^/:?#]+)')), '^www\.', ''), '');
$$;

create or replace function private.link_connect_pools() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_key text := private.vendor_key(coalesce(new.trading_name, new.business_name)); v_host text := private.web_host(new.website);
begin
  if new.status = 'approved' and old.status is distinct from 'approved' then
    with linked as (
      update public.connect_pools set status = 'vendor_joined', vendor_id = new.id
       where status = 'open' and vendor_key = v_key
         and (v_host is null or private.web_host(vendor_website) is null or private.web_host(vendor_website) = v_host)
       returning id)
    insert into private.outbox (kind, business_id, payload)
    select 'connect.vendor_joined', cm.business_id, jsonb_build_object('connect_pool_id', cm.connect_pool_id, 'vendor_id', new.id)
      from public.connect_pool_members cm join linked l on l.id = cm.connect_pool_id;
    insert into private.outbox (kind, payload)
    select 'staff.connect_check', jsonb_build_object('connect_pool_id', c.id, 'vendor_id', new.id)
      from public.connect_pools c
     where c.status = 'open' and c.vendor_key = v_key and private.web_host(c.vendor_website) is distinct from v_host;
  end if;
  return new;
end $$;
create trigger vendors_link_connect after update of status on public.vendors
  for each row execute function private.link_connect_pools();

-- ===========================================================================
-- Resources feed
-- ===========================================================================
create table public.resource_posts (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('freebie', 'guide', 'member_guide', 'event', 'sponsored')),
  title text not null check (char_length(title) between 1 and 140),
  body text not null check (char_length(body) between 1 and 4000),
  link text check (link ~ '^https://[^\s/$.?#][^\s]*$' and char_length(link) <= 500),
  image_path text check (char_length(image_path) <= 300),
  author_id uuid not null references auth.users (id),
  business_id uuid references public.businesses (id),     -- member posts
  vendor_id uuid references public.vendors (id),          -- vendor posts (freebies, sponsored)
  category_id uuid references public.categories (id),
  country_code char(2) references public.countries (code), -- null = all countries
  town text check (char_length(town) <= 80),              -- events
  event_at timestamptz,
  read_minutes int check (read_minutes between 1 and 60),
  status text not null default 'pending' check (status in ('pending', 'question', 'published', 'rejected', 'withdrawn')),
  ai_check jsonb,
  review_note text check (char_length(review_note) <= 1000),
  reviewed_by uuid references auth.users (id),
  published_at timestamptz,
  created_at timestamptz not null default now(),
  constraint event_has_time check (kind <> 'event' or event_at is not null),
  constraint sponsored_from_vendor check (kind <> 'sponsored' or vendor_id is not null)
);
create index resource_posts_feed on public.resource_posts (status, published_at desc);

create table public.event_rsvps (
  post_id uuid not null references public.resource_posts (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

alter table public.resource_posts enable row level security;
alter table public.event_rsvps enable row level security;
-- Claude's notes and who reviewed stay with staff (read via resource_review_queue).
grant select (id, kind, title, body, link, image_path, author_id, business_id, vendor_id, category_id, country_code, town,
              event_at, read_minutes, status, review_note, published_at, created_at) on public.resource_posts to authenticated;
create policy resource_posts_read on public.resource_posts for select to authenticated
  using (status = 'published' or author_id = (select auth.uid()) or private.is_staff());
grant select on public.event_rsvps to authenticated;
create policy event_rsvps_own on public.event_rsvps for select to authenticated using (user_id = (select auth.uid()));

-- Members share guides and events; Poolr staff post guides; vetted vendors post
-- freebies and sponsored posts. Everything waits for a Claude check and staff.
create or replace function public.submit_resource_post(p_kind text, p_title text, p_body text, p_link text default null,
  p_image_path text default null, p_event_at timestamptz default null, p_town text default null,
  p_business_id uuid default null, p_vendor_id uuid default null, p_category_id uuid default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid; v_country char(2);
begin
  perform private.uid();
  if p_kind in ('member_guide', 'event') and p_vendor_id is null then
    if p_business_id is null or not private.is_business_member(p_business_id, '{owner,can_join}') then perform private.err('NOT_ALLOWED'); end if;
    select country_code into v_country from public.businesses where id = p_business_id;
  elsif p_kind in ('freebie', 'sponsored', 'event') and p_vendor_id is not null then
    if not private.is_vendor_member(p_vendor_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
    if not exists (select 1 from public.vendors where id = p_vendor_id and status = 'approved') then
      perform private.err('VENDOR_NOT_APPROVED', 'Only vetted vendors can post.');
    end if;
    select country_code into v_country from public.vendors where id = p_vendor_id;
  elsif p_kind = 'guide' then
    if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  else
    perform private.err('INVALID_INPUT');
  end if;
  if p_link is not null and p_link !~ '^https://[^\s/$.?#][^\s]*$' then perform private.err('INVALID_INPUT', 'Links must start with https://'); end if;
  if p_image_path is not null and p_image_path !~ ('^' || auth.uid()::text || '/[A-Za-z0-9._-]{1,120}$') then
    perform private.err('INVALID_INPUT', 'That image was not uploaded by you.');
  end if;
  if not private.rate_limit('resource_post:' || auth.uid()::text, private.rule_int('resources.daily_posts')::int, interval '1 day') then
    perform private.err('RATE_LIMITED');
  end if;
  insert into public.resource_posts (kind, title, body, link, image_path, author_id, business_id, vendor_id, category_id,
                                     country_code, town, event_at)
  values (p_kind, private.check_dispute_text(p_title, 140), private.check_dispute_text(p_body, 4000), p_link, p_image_path,
          auth.uid(), case when p_vendor_id is null then p_business_id end, p_vendor_id, p_category_id, v_country,
          nullif(btrim(p_town), ''), p_event_at)
  returning id into v_id;
  insert into private.outbox (kind, payload) values ('resource.ai_check', jsonb_build_object('post_id', v_id));
  return jsonb_build_object('post_id', v_id, 'status', 'pending');
end $$;

create or replace function public.withdraw_resource_post(p_post_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  update public.resource_posts set status = 'withdrawn' where id = p_post_id and author_id = auth.uid() and status <> 'withdrawn';
  if not found then perform private.err('NOT_FOUND'); end if;
  return jsonb_build_object('ok', true);
end $$;

-- Staff: Publish, Ask a question, or Reject.
create or replace function public.review_resource_post(p_post_id uuid, p_action text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare r public.resource_posts;
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  select * into r from public.resource_posts where id = p_post_id for update;
  if r.id is null then perform private.err('NOT_FOUND'); end if;
  if r.vendor_id is not null and private.is_vendor_member(r.vendor_id) then perform private.err('NOT_ALLOWED'); end if;
  if r.status not in ('pending', 'question') then perform private.err('WRONG_STATE'); end if;
  if p_action not in ('publish', 'question', 'reject') then perform private.err('INVALID_INPUT'); end if;
  if p_action in ('question', 'reject') and coalesce(btrim(p_note), '') = '' then perform private.err('INVALID_INPUT', 'Add a note for the author.'); end if;
  update public.resource_posts set status = case p_action when 'publish' then 'published' when 'question' then 'question' else 'rejected' end,
         review_note = case when p_action = 'publish' then null else left(p_note, 1000) end, reviewed_by = auth.uid(),
         published_at = case when p_action = 'publish' then now() end
   where id = r.id;
  perform private.notify('resource.' || p_action, null, jsonb_build_object('post_id', r.id), r.author_id);
  perform private.audit('resource.review', 'resource_post', r.id::text, jsonb_build_object('action', p_action));
  return jsonb_build_object('status', case p_action when 'publish' then 'published' when 'question' then 'question' else 'rejected' end);
end $$;

-- Staff: the review queue with Claude's notes.
create or replace function public.resource_review_queue(p_status text default 'pending', p_limit int default 50)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(to_jsonb(x) order by x.created_at) from (
    select p.id, p.kind, p.title, p.body, p.link, p.image_path, p.event_at, p.town, p.status, p.ai_check, p.review_note,
           p.created_at, p.vendor_id, p.business_id,
           case when p.vendor_id is not null then (select coalesce(v.trading_name, v.business_name) from public.vendors v where v.id = p.vendor_id)
                when p.business_id is not null then (select name from public.businesses where id = p.business_id) else 'Poolr' end as author_name
      from public.resource_posts p
     where p.status = coalesce(p_status, 'pending')
       and not (p.vendor_id is not null and private.is_vendor_member(p.vendor_id))
     order by p.created_at limit least(greatest(coalesce(p_limit, 50), 1), 200)) x), '[]');
end $$;

-- The member feed. Filters: for_you, freebies, new, guides, events. New vendors
-- (approved in the last 30 days) appear as "New on Poolr" cards. Sponsored
-- posts are always labelled and placed at most every Nth card (rule
-- resources.sponsored_every), never two together. Page with p_before = the
-- "at" of the last card that is not sponsored.
create or replace function public.resources_feed(p_business_id uuid, p_filter text default 'for_you', p_before timestamptz default null,
  p_limit int default 20)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare b public.businesses; v_limit int := least(greatest(coalesce(p_limit, 20), 1), 50); v_every int;
begin
  perform private.uid();
  if not private.is_business_member(p_business_id) then perform private.err('NOT_ALLOWED'); end if;
  select * into b from public.businesses where id = p_business_id;
  v_every := greatest(private.rule_int('resources.sponsored_every')::int, 2);
  return coalesce((
    with posts as (
      select p.id, p.kind, p.title, p.body, p.link, p.image_path, p.event_at, p.town, p.read_minutes,
             coalesce(p.published_at, p.created_at) as at, p.kind = 'sponsored' as is_sponsored,
             case when p.vendor_id is not null then (select coalesce(v.trading_name, v.business_name) from public.vendors v where v.id = p.vendor_id)
                  when p.business_id is not null then (select name from public.businesses where id = p.business_id) else 'Poolr' end as author_name,
             p.vendor_id, p.category_id,
             (select count(*) from public.event_rsvps e where e.post_id = p.id) as going,
             exists (select 1 from public.event_rsvps e where e.post_id = p.id and e.user_id = auth.uid()) as i_am_going
        from public.resource_posts p
       where p.status = 'published' and (p.country_code is null or p.country_code = b.country_code)
         and (p_before is null or p.published_at < p_before)
         and (p.kind <> 'event' or p.event_at > now())),
    cards as (
      (select * from posts
        where not is_sponsored
          and case coalesce(p_filter, 'for_you')
                when 'freebies' then kind = 'freebie'
                when 'guides' then kind in ('guide', 'member_guide')
                when 'events' then kind = 'event'
                when 'new' then false
                else category_id is null or category_id in (select mi.category_id from public.member_interests mi where mi.user_id = auth.uid())
              end
        order by at desc limit v_limit)
      union all
      (select v.id, 'new_vendor', coalesce(v.trading_name, v.business_name), v.about, null, v.logo_path, null, null, null,
              v.approved_at, false, coalesce(v.trading_name, v.business_name), v.id, v.category_id, 0, false
         from public.vendors v
        where v.status = 'approved' and v.approved_at > now() - interval '30 days' and v.country_code = b.country_code
          and coalesce(p_filter, 'for_you') in ('for_you', 'new') and (p_before is null or v.approved_at < p_before)
        order by v.approved_at desc limit 5)),
    numbered as (
      select c.*, (row_number() over (order by c.at desc))::numeric as pos from cards c),
    ads as (
      -- the k-th sponsored post goes after card k*(N-1), only if that card exists
      select s.*, (row_number() over (order by s.at desc) * (v_every - 1))::numeric + 0.5 as pos
        from posts s where s.is_sponsored and coalesce(p_filter, 'for_you') = 'for_you')
    select jsonb_agg(to_jsonb(x) - 'pos' order by x.pos)
      from (select * from numbered
            union all
            select * from ads where ads.pos < (select count(*) from numbered)) x), '[]');
end $$;

create or replace function public.rsvp_event(p_post_id uuid, p_going boolean default true)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  if not exists (select 1 from public.resource_posts where id = p_post_id and kind = 'event' and status = 'published' and event_at > now()) then
    perform private.err('NOT_FOUND');
  end if;
  if p_going then
    insert into public.event_rsvps (post_id, user_id) values (p_post_id, auth.uid()) on conflict do nothing;
  else
    delete from public.event_rsvps where post_id = p_post_id and user_id = auth.uid();
  end if;
  return jsonb_build_object('going', (select count(*) from public.event_rsvps where post_id = p_post_id));
end $$;

-- "Your community" card: businesses in the same town and sector, savings this
-- year, your own savings, and the category with most forming pools nearby.
create or replace function public.community_stats(p_business_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare b public.businesses;
begin
  perform private.uid();
  if not private.is_business_member(p_business_id) then perform private.err('NOT_ALLOWED'); end if;
  select * into b from public.businesses where id = p_business_id;
  return (with peers as (
            select x.id from public.businesses x
             where x.country_code = b.country_code and x.town is not distinct from b.town and x.sector is not distinct from b.sector),
          saved as (
            select c.business_id, sum(greatest(pr.normal_price_minor - c.amount_minor, 0)) as s
              from public.charges c join public.pools p on p.id = c.pool_id join public.products pr on pr.id = p.product_id
             where c.status = 'succeeded' and c.kind in ('pool_period', 'one_off') and c.paid_at >= date_trunc('year', now())
               and c.business_id in (select id from peers)
             group by c.business_id)
    select jsonb_build_object(
      'town', b.town, 'sector', b.sector,
      'currency', (select currency from public.countries where code = b.country_code),
      -- group totals only when enough businesses pool that no one's spend can be worked out
      'saved_this_year_minor', case when (select count(*) from saved where s > 0) >= private.rule_int('community.min_group')
                                    then coalesce((select sum(s) from saved), 0) end,
      'businesses_pooling', case when (select count(*) from saved where s > 0) >= private.rule_int('community.min_group')
                                 then (select count(*) from saved where s > 0) end,
      'you_saved_minor', coalesce((select s from saved where business_id = b.id), 0),
      'top_category', (select jsonb_build_object('name', cat.name, 'forming_pools', count(*))
                         from public.pools p join public.products pr on pr.id = p.product_id
                         join public.categories cat on cat.id = pr.category_id
                         join public.vendors v on v.id = pr.vendor_id
                        where p.status = 'forming' and v.country_code = b.country_code
                          and exists (select 1 from public.pool_seats s join public.businesses sb on sb.id = s.business_id
                                       where s.pool_id = p.id and sb.town is not distinct from b.town)
                        group by cat.name order by count(*) desc limit 1)));
end $$;

-- Claude's check of a post (ai-runner): notes for staff only.
create or replace function private.resource_context(p_post uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('kind', kind, 'title', title, 'body', body, 'link', link, 'event_at', event_at,
                            'from_vendor', vendor_id is not null)
    from public.resource_posts where id = p_post;
$$;

create or replace function private.save_resource_ai(p_post uuid, p_result jsonb) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if jsonb_typeof(p_result -> 'notes') <> 'string' or (p_result ->> 'suggestion') not in ('publish', 'question', 'reject') then
    perform private.err('INVALID_INPUT');
  end if;
  update public.resource_posts set ai_check = jsonb_build_object('notes', left(p_result ->> 'notes', 1000),
                                                                 'suggestion', p_result ->> 'suggestion', 'checked_at', now())
   where id = p_post;
end $$;

-- Claude jobs now include post checks. Jobs finished before this change are
-- marked done so the reclaim below never runs them again.
update private.outbox set next_attempt_at = 'infinity'
 where kind in ('inspection.draft', 'dispute.ai_review') and sent_at is not null and failed_at is null;

drop function if exists private.claim_ai_jobs(int);
create function private.claim_ai_jobs(p_limit int default 2)
returns table (job_id bigint, kind text, target_id uuid)
language plpgsql security definer set search_path = '' as $$
declare v_stuck bigint;
begin
  -- A run that died part-way leaves a job with no result. After 15 minutes it
  -- is claimed again, unless it has used its 3 tries: then staff take over.
  for v_stuck in
    select o.id from private.outbox o
     where o.kind in ('inspection.draft', 'dispute.ai_review', 'resource.ai_check') and o.failed_at is null
       and o.sent_at < now() - interval '15 minutes' and o.next_attempt_at is distinct from 'infinity'
       and o.attempts >= 3
  loop
    perform private.fail_ai_job(v_stuck, 'No result after 3 tries.');
  end loop;
  return query
  with j as (
    select o.id from private.outbox o
     where o.kind in ('inspection.draft', 'dispute.ai_review', 'resource.ai_check') and o.failed_at is null
       and ((o.sent_at is null and (o.next_attempt_at is null or o.next_attempt_at <= now()))
            or (o.sent_at < now() - interval '15 minutes' and o.next_attempt_at is distinct from 'infinity'))
     order by o.id limit greatest(least(p_limit, 20), 1) for update skip locked)
  update private.outbox o set sent_at = now(), attempts = o.attempts + 1 from j where o.id = j.id
  returning o.id, o.kind, coalesce(o.payload ->> 'inspection_id', o.payload ->> 'dispute_id', o.payload ->> 'post_id')::uuid;
end $$;
revoke all on function private.claim_ai_jobs(int) from public;

-- Giving up on a post check sends it to staff without Claude's notes.
create or replace function private.fail_ai_job(p_job bigint, p_error text) returns void
language plpgsql security definer set search_path = '' as $$
declare o private.outbox; v_inspector uuid;
begin
  update private.outbox set failed_at = now(), sent_at = now(), last_error = left(p_error, 500)
   where id = p_job and failed_at is null returning * into o;
  if o.id is null then return; end if;
  if o.kind = 'inspection.draft' then
    select inspector_id into v_inspector from public.inspections where id = (o.payload ->> 'inspection_id')::uuid;
    perform private.notify('staff.ai_failed', null, jsonb_build_object('inspection_id', o.payload ->> 'inspection_id',
      'message', 'Claude couldn''t draft this inspection; score it by hand.'), v_inspector);
  elsif o.kind = 'resource.ai_check' then
    perform private.notify('staff.ai_failed', null, jsonb_build_object('post_id', o.payload ->> 'post_id',
      'message', 'Claude couldn''t check this post; review it by hand.'));
  else
    perform private.notify('staff.ai_failed', null, jsonb_build_object('dispute_id', o.payload ->> 'dispute_id',
      'message', 'Claude couldn''t review this dispute; decide it from the evidence.'));
  end if;
  perform private.audit_as('system', 'ai.job_failed', 'outbox', p_job::text, jsonb_build_object('kind', o.kind));
end $$;

-- A finished job is marked done so it is never reclaimed.
create or replace function private.finish_ai_job(p_job bigint) returns void
language sql security definer set search_path = '' as $$
  update private.outbox set next_attempt_at = 'infinity', last_error = null where id = p_job;
$$;

-- ===========================================================================
-- Notifications: inbox, preferences, push tokens
-- ===========================================================================
-- The app renders copy from kind + payload (localised); emails and pushes are
-- sent by the notify-dispatch function according to preferences.
create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null,
  category text not null check (category in ('money', 'pools', 'resources', 'account', 'vendor', 'staff')),
  business_id uuid references public.businesses (id),
  vendor_id uuid references public.vendors (id),
  payload jsonb not null default '{}',
  needs_action boolean not null default false,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  push_sent_at timestamptz,
  email_sent_at timestamptz
);
create index notifications_user on public.notifications (user_id, created_at desc);
create index notifications_undelivered on public.notifications (created_at) where push_sent_at is null or email_sent_at is null;

create table public.notification_prefs (
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind ~ '^[a-z_]+(\.[a-z_]+)*$'),
  push boolean not null default true,
  email boolean not null default true,
  primary key (user_id, kind)
);

create table private.push_tokens (
  token text primary key check (char_length(token) between 20 and 4096),
  user_id uuid not null references auth.users (id) on delete cascade,
  platform text not null check (platform in ('ios', 'android', 'web')),
  updated_at timestamptz not null default now()
);
create index push_tokens_user on private.push_tokens (user_id);

alter table public.notifications enable row level security;
alter table public.notification_prefs enable row level security;
grant select on public.notifications to authenticated;
create policy notifications_own on public.notifications for select to authenticated using (user_id = (select auth.uid()));
grant select on public.notification_prefs to authenticated;
create policy notification_prefs_own on public.notification_prefs for select to authenticated using (user_id = (select auth.uid()));
alter publication supabase_realtime add table public.notifications;

-- Money messages are always on (never charged without warning).
create or replace function private.notification_category(p_kind text) returns text
language sql immutable set search_path = '' as $$
  select case
    when p_kind ~ '^(charge|payment|card|refund|billing|seat\.leaver)' then 'money'
    when p_kind ~ '^(payout|vendor|dispute\.opened|inspection\.draft_ready)' and p_kind !~ '^vendor\.strike' then 'vendor'
    when p_kind ~ '^(staff|approval)' then 'staff'
    when p_kind ~ '^(resource|connect\.vendor_joined)' then 'resources'
    when p_kind ~ '^(security|account|team)' then 'account'
    else 'pools' end;
$$;

create or replace function public.mark_notifications_read(p_ids uuid[] default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  perform private.uid();
  update public.notifications set read_at = now()
   where user_id = auth.uid() and read_at is null and (p_ids is null or id = any (p_ids));
  get diagnostics n = row_count;
  return jsonb_build_object('count', n);
end $$;

create or replace function public.set_notification_pref(p_kind text, p_push boolean, p_email boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  if p_kind !~ '^[a-z_]+(\.[a-z_]+)*$' or char_length(p_kind) > 60 then perform private.err('INVALID_INPUT'); end if;
  if private.notification_category(p_kind) in ('money', 'account') and not (p_push and p_email) then
    perform private.err('WRONG_STATE', 'Money and security messages are always on.');
  end if;
  insert into public.notification_prefs (user_id, kind, push, email) values (auth.uid(), p_kind, p_push, p_email)
  on conflict (user_id, kind) do update set push = excluded.push, email = excluded.email;
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.register_push_token(p_token text, p_platform text)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  if p_platform not in ('ios', 'android', 'web') or char_length(coalesce(p_token, '')) not between 20 and 4096 then
    perform private.err('INVALID_INPUT');
  end if;
  insert into private.push_tokens (token, user_id, platform) values (p_token, auth.uid(), p_platform)
  on conflict (token) do update set user_id = excluded.user_id, platform = excluded.platform, updated_at = now();
  -- Keep the 10 most recent tokens per person.
  delete from private.push_tokens where user_id = auth.uid() and token not in
    (select token from private.push_tokens where user_id = auth.uid() order by updated_at desc limit 10);
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.remove_push_token(p_token text)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  delete from private.push_tokens where token = p_token and user_id = auth.uid();
  return jsonb_build_object('ok', true);
end $$;

-- Fan-out: turn outbox events into inbox rows for the right people. Business
-- events go to owners and can_join members (invoices_only get money only);
-- vendor events to the vendor team; user events to that person. Emails to
-- people outside Poolr (invites) stay in the outbox for notify-dispatch.
create or replace function private.fanout_outbox(p_limit int default 500) returns int
language plpgsql security definer set search_path = '' as $$
declare o record; n int := 0; v_cat text;
begin
  if not pg_try_advisory_xact_lock(hashtextextended('job:fanout_outbox', 0)) then return 0; end if;
  for o in
    select * from private.outbox
     where sent_at is null and kind not in ('inspection.draft', 'dispute.ai_review', 'resource.ai_check',
                                            'pool.invite_email', 'connect.vendor_invite')
     order by id limit p_limit for update skip locked
  loop
    v_cat := private.notification_category(o.kind);
    insert into public.notifications (user_id, kind, category, business_id, vendor_id, payload, needs_action)
    select distinct r.user_id, o.kind, v_cat, o.business_id, o.vendor_id, o.payload,
           o.kind in ('card.expiring', 'charge.failed', 'seat.offered', 'dispute.vendor_replied', 'inspection.draft_ready', 'dispute.opened')
      from (
        select m.user_id from public.business_members m
         where o.business_id is not null and m.business_id = o.business_id
           and (m.role in ('owner', 'can_join') or (m.role = 'invoices_only' and v_cat = 'money'))
        union
        select vm.user_id from public.vendor_members vm where o.vendor_id is not null and vm.vendor_id = o.vendor_id
        union
        select o.user_id where o.user_id is not null
        union
        select s.user_id from public.staff s where v_cat = 'staff' and o.user_id is null and s.active
      ) r;
    update private.outbox set sent_at = now() where id = o.id;
    n := n + 1;
  end loop;
  return n;
end $$;

-- For notify-dispatch: undelivered inbox rows with the person's preferences.
create or replace function private.claim_deliveries(p_limit int default 100)
returns table (notification_id uuid, user_id uuid, email text, kind text, category text, payload jsonb,
               want_push boolean, want_email boolean, tokens text[])
language sql security definer set search_path = '' as $$
  with d as (
    select n.id from public.notifications n
     where (n.push_sent_at is null or n.email_sent_at is null) and n.created_at > now() - interval '2 days'
     order by n.created_at limit greatest(least(p_limit, 500), 1) for update skip locked),
  u as (
    update public.notifications n set push_sent_at = coalesce(n.push_sent_at, now()), email_sent_at = coalesce(n.email_sent_at, now())
      from d where n.id = d.id returning n.*)
  select u.id, u.user_id, au.email::text, u.kind, u.category, u.payload,
         u.category in ('money', 'account') or coalesce(p.push, true),
         u.category in ('money', 'account') or coalesce(p.email, u.category <> 'pools'),
         (select coalesce(array_agg(t.token), '{}') from private.push_tokens t where t.user_id = u.user_id)
    from u join auth.users au on au.id = u.user_id
    left join public.notification_prefs p on p.user_id = u.user_id and p.kind = u.kind;
$$;

-- Push tokens the push service rejected are dropped.
create or replace function private.drop_push_token(p_token text) returns void
language sql security definer set search_path = '' as $$
  delete from private.push_tokens where token = p_token;
$$;

-- ===========================================================================
-- Storage: resource images (private until the post is published) and logos
-- ===========================================================================
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('resource-images', 'resource-images', false, 5242880, array['image/png', 'image/jpeg', 'image/webp']),
       ('logos', 'logos', true, 2097152, array['image/png', 'image/jpeg', 'image/webp'])
on conflict (id) do update set public = excluded.public, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create or replace function private.can_read_resource_image(p_path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select (storage.foldername(p_path))[1] = auth.uid()::text
      or private.is_staff()
      or exists (select 1 from public.resource_posts where image_path = p_path and status = 'published');
$$;

-- logos/business/<business id>/<file> (business owners), logos/vendor/<vendor id>/<file> (vendor owners)
create or replace function private.can_write_logo(p_path text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare f text[] := storage.foldername(p_path);
begin
  if array_length(f, 1) is distinct from 2 or f[2] !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return false;
  end if;
  return (f[1] = 'business' and private.is_business_member(f[2]::uuid, '{owner}'))
      or (f[1] = 'vendor' and private.is_vendor_member(f[2]::uuid, '{owner}'));
end $$;
grant execute on function private.can_read_resource_image(text) to anon, authenticated; -- security-reviewed: anon may read images of published posts only
grant execute on function private.can_write_logo(text) to authenticated;

create policy resource_images_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'resource-images' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy resource_images_read on storage.objects for select to anon, authenticated
  using (bucket_id = 'resource-images' and private.can_read_resource_image(name));
create policy logos_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'logos' and private.can_write_logo(name));
create policy logos_update on storage.objects for update to authenticated
  using (bucket_id = 'logos' and private.can_write_logo(name)) with check (bucket_id = 'logos' and private.can_write_logo(name));
create policy logos_delete on storage.objects for delete to authenticated
  using (bucket_id = 'logos' and private.can_write_logo(name));

-- ===========================================================================
-- Grants
-- ===========================================================================
do $$
declare f text;
begin
  foreach f in array array[
    'start_connect_pool(text,text,text,uuid)', 'join_connect_pool(uuid,uuid)', 'leave_connect_pool(uuid,uuid)',
    'connect_pool(uuid,text)', 'post_connect_comment(uuid,text,uuid)', 'delete_connect_comment(uuid)',
    'invite_vendor_to_poolr(uuid,uuid,text)', 'connect_demand(char)',
    'submit_resource_post(text,text,text,text,text,timestamptz,text,uuid,uuid,uuid)', 'withdraw_resource_post(uuid)',
    'review_resource_post(uuid,text,text)', 'resources_feed(uuid,text,timestamptz,int)', 'rsvp_event(uuid,boolean)',
    'community_stats(uuid)', 'resource_review_queue(text,int)', 'mark_notifications_read(uuid[])', 'set_notification_pref(text,boolean,boolean)',
    'register_push_token(text,text)', 'remove_push_token(text)'
  ] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
grant execute on function private.is_connect_member(uuid) to authenticated;
revoke all on function public.unsubscribe_vendor_invites(text) from public;
grant execute on function public.unsubscribe_vendor_invites(text) to anon, authenticated; -- security-reviewed: email unsubscribe link, token-only, same answer either way
grant execute on function private.claim_ai_jobs(int) to service_role;
grant execute on function private.finish_ai_job(bigint) to service_role;
grant execute on function private.resource_context(uuid) to service_role;
grant execute on function private.save_resource_ai(uuid, jsonb) to service_role;
grant execute on function private.fanout_outbox(int) to service_role;
grant execute on function private.claim_deliveries(int) to service_role;
grant execute on function private.drop_push_token(text) to service_role;
