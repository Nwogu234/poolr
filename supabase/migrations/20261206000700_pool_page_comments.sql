-- Pool page: threaded comments (9f), invite by email (9b), payment history,
-- My Pools summary (8) and the business invoice email (6).

-- ---------------------------------------------------------------------------
-- Invoice email
-- ---------------------------------------------------------------------------
alter table public.businesses add column invoice_email extensions.citext
  check (invoice_email is null or invoice_email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$');

create or replace function public.set_invoice_email(p_business_id uuid, p_email text)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  perform private.require_recent_auth();                     -- C5
  if not private.is_business_member(p_business_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  if p_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then perform private.err('INVALID_INPUT', 'Please check the email address.'); end if;
  update public.businesses set invoice_email = lower(btrim(p_email)) where id = p_business_id;
  perform private.audit('business.invoice_email', 'business', p_business_id::text);
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------------
-- Comments
-- ---------------------------------------------------------------------------
create table public.pool_comments (
  id uuid primary key default gen_random_uuid(),
  pool_id uuid not null references public.pools (id),
  parent_id uuid references public.pool_comments (id),
  author_id uuid not null references auth.users (id),
  business_id uuid references public.businesses (id),   -- member comments
  as_vendor boolean not null default false,
  as_poolr boolean not null default false,              -- Poolr notices (staff)
  body text not null check (char_length(body) between 1 and 2000),
  is_question boolean not null default false,
  answered_at timestamptz,
  pinned boolean not null default false,
  created_at timestamptz not null default now(),
  edited_at timestamptz,
  deleted_at timestamptz
);
create index pool_comments_pool on public.pool_comments (pool_id, created_at desc);

create table public.pool_comment_likes (
  comment_id uuid not null references public.pool_comments (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  primary key (comment_id, user_id)
);

alter table public.pool_comments enable row level security;
alter table public.pool_comment_likes enable row level security;
-- Read through pool_comments(); the tables themselves are closed to apps.
-- (No grants to anon or authenticated.)

-- Live pool access is for open seats only (pledged, active, notice). Seats that
-- left or were removed lose the member list, events and comments; leavers keep
-- read-only comment history up to the day they left (see pool_comments).
create or replace function private.can_see_pool(p_pool uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select private.is_staff()
      or exists (select 1 from public.pool_seats s join public.business_members m on m.business_id = s.business_id
                 where s.pool_id = p_pool and m.user_id = auth.uid() and s.status in ('pledged', 'active', 'notice'))
      or exists (select 1 from public.pools p join public.products pr on pr.id = p.product_id
                 where p.id = p_pool and private.is_vendor_member(pr.vendor_id));
$$;

-- Can this user post in this pool, and as whom?
create or replace function private.pool_poster(p_pool uuid, out business_id uuid, out is_vendor boolean, out is_staff boolean)
language plpgsql stable security definer set search_path = '' as $$
begin
  select s.business_id into business_id from public.pool_seats s join public.business_members m on m.business_id = s.business_id
   where s.pool_id = p_pool and m.user_id = auth.uid() and m.role in ('owner', 'can_join')
     and s.status in ('pledged', 'active', 'notice') limit 1;
  select exists (select 1 from public.pools p join public.products pr on pr.id = p.product_id
                 where p.id = p_pool and private.is_vendor_member(pr.vendor_id, '{owner,support}')) into is_vendor;
  is_staff := private.is_staff('admin');
end $$;

create or replace function private.check_comment_body(p_body text) returns text
language plpgsql set search_path = '' as $$
declare v text := btrim(coalesce(p_body, ''));
begin
  if v = '' or char_length(v) > 2000 then perform private.err('INVALID_INPUT', 'Comments are 1 to 2,000 characters.'); end if;
  if private.has_payment_details(v) then
    perform private.err('COMMENT_HAS_PAYMENT_DETAILS', 'Please don''t share card or bank details in comments.');
  end if;
  if not private.rate_limit('comment:' || auth.uid()::text, 30, interval '1 hour') then perform private.err('RATE_LIMITED'); end if;
  return v;
end $$;

create or replace function private.insert_comment(p_pool uuid, p_body text, p_parent uuid, p_question boolean,
  p_business uuid, p_vendor boolean, p_poolr boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_id uuid; v_body text := private.check_comment_body(p_body);
begin
  if p_parent is not null and not exists (select 1 from public.pool_comments where id = p_parent and pool_id = p_pool and deleted_at is null) then
    perform private.err('NOT_FOUND', 'That comment is gone.');
  end if;
  insert into public.pool_comments (pool_id, parent_id, author_id, business_id, as_vendor, as_poolr, body, is_question)
  values (p_pool, p_parent, auth.uid(), p_business, p_vendor, p_poolr, v_body, coalesce(p_question, false) and p_parent is null)
  returning id into v_id;
  -- A vendor (or Poolr) reply answers the question it replies to.
  if (p_vendor or p_poolr) and p_parent is not null then
    update public.pool_comments set answered_at = coalesce(answered_at, now()) where id = p_parent and is_question;
  end if;
  insert into public.pool_events (pool_id, kind, seats_now) values (p_pool, 'comment', private.open_seats(p_pool));
  return jsonb_build_object('comment_id', v_id);
end $$;

create or replace function public.post_comment(p_pool_id uuid, p_body text, p_parent_id uuid default null, p_is_question boolean default false)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v record;
begin
  perform private.uid();
  select * into v from private.pool_poster(p_pool_id);
  if v.business_id is null then perform private.err('NOT_ALLOWED', 'Join this pool to comment.'); end if;
  return private.insert_comment(p_pool_id, p_body, p_parent_id, p_is_question, v.business_id, false, false);
end $$;

create or replace function public.vendor_post_comment(p_pool_id uuid, p_body text, p_parent_id uuid default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v record;
begin
  perform private.uid();
  select * into v from private.pool_poster(p_pool_id);
  if not v.is_vendor then perform private.err('NOT_ALLOWED'); end if;
  return private.insert_comment(p_pool_id, p_body, p_parent_id, false, null, true, false);
end $$;

create or replace function public.post_poolr_notice(p_pool_id uuid, p_body text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v record; v_out jsonb;
begin
  perform private.uid();
  select * into v from private.pool_poster(p_pool_id);
  if not v.is_staff then perform private.err('NOT_ALLOWED'); end if;
  v_out := private.insert_comment(p_pool_id, p_body, null, false, null, false, true);
  update public.pool_comments set pinned = true where id = (v_out ->> 'comment_id')::uuid;
  perform private.audit('pool.notice', 'pool', p_pool_id::text);
  return v_out;
end $$;

create or replace function public.edit_comment(p_comment_id uuid, p_body text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_body text;
begin
  perform private.uid();
  v_body := private.check_comment_body(p_body);
  update public.pool_comments set body = v_body, edited_at = now()
   where id = p_comment_id and author_id = auth.uid() and deleted_at is null;
  if not found then perform private.err('NOT_FOUND'); end if;
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.delete_comment(p_comment_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  update public.pool_comments set deleted_at = now(), body = '[deleted]'
   where id = p_comment_id and deleted_at is null and (author_id = auth.uid() or private.is_staff('admin'));
  if not found then perform private.err('NOT_FOUND'); end if;
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.like_comment(p_comment_id uuid, p_like boolean default true)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_pool uuid;
begin
  perform private.uid();
  select pool_id into v_pool from public.pool_comments where id = p_comment_id and deleted_at is null;
  if v_pool is null or not private.can_see_pool(v_pool) then perform private.err('NOT_FOUND'); end if;
  if p_like then
    insert into public.pool_comment_likes values (p_comment_id, auth.uid()) on conflict do nothing;
  else
    delete from public.pool_comment_likes where comment_id = p_comment_id and user_id = auth.uid();
  end if;
  return jsonb_build_object('likes', (select count(*) from public.pool_comment_likes where comment_id = p_comment_id));
end $$;

create or replace function public.pin_comment(p_comment_id uuid, p_pinned boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
-- Product owner (2026-12-06): vendors pin and unpin their own comments in their own
-- pools; only staff pin or unpin anything else, including Poolr's notice.
declare c public.pool_comments; v record;
begin
  perform private.uid();
  select * into c from public.pool_comments where id = p_comment_id and deleted_at is null;
  if c.id is null then perform private.err('NOT_FOUND'); end if;
  if not private.is_staff('admin') then
    select * into v from private.pool_poster(c.pool_id);
    if not (v.is_vendor and c.as_vendor and not c.as_poolr) then perform private.err('NOT_ALLOWED'); end if;
  end if;
  update public.pool_comments set pinned = p_pinned where id = p_comment_id;
  perform private.audit('pool.comment_pin', 'pool_comment', p_comment_id::text);
  return jsonb_build_object('ok', true);
end $$;

-- The pool page's comments, newest first, with authors as first name, business
-- and standing only.
create or replace function public.pool_comments(p_pool_id uuid, p_before timestamptz default null, p_limit int default 50)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_vendor uuid; v_until timestamptz;
begin
  perform private.uid();
  if not private.can_see_pool(p_pool_id) then
    -- A business that left keeps read-only history up to when it left; removed seats get nothing.
    select max(s.left_at) into v_until from public.pool_seats s join public.business_members m on m.business_id = s.business_id
     where s.pool_id = p_pool_id and m.user_id = auth.uid() and s.status = 'left';
    if v_until is null then perform private.err('NOT_FOUND'); end if;
  end if;
  select pr.vendor_id into v_vendor from public.pools p join public.products pr on pr.id = p.product_id where p.id = p_pool_id;
  return jsonb_build_object(
    -- Typical (median) hours for this vendor to answer a question, last 90 days.
    'vendor_reply_hours', (select round(percentile_cont(0.5) within group (order by extract(epoch from c.answered_at - c.created_at) / 3600)::numeric, 1)
                             from public.pool_comments c join public.pools p on p.id = c.pool_id join public.products pr on pr.id = p.product_id
                            where pr.vendor_id = v_vendor and c.is_question and c.answered_at is not null
                              and c.created_at > now() - interval '90 days'),
    'comments', coalesce((select jsonb_agg(x order by x.created_at desc) from (
      select c.id, c.parent_id, c.body, c.created_at, c.edited_at, c.is_question, c.answered_at, c.pinned,
             c.as_vendor as is_vendor, c.as_poolr as is_poolr, c.deleted_at is not null as deleted,
             case when c.as_poolr then 'Poolr' else split_part(coalesce(pf.full_name, ''), ' ', 1) end as author_first_name,
             case when c.as_vendor then coalesce(v.trading_name, v.business_name) when c.as_poolr then null else b.name end as author_business_name,
             case when c.as_vendor or c.as_poolr then null else pf.standing end as author_standing,
             (select count(*) from public.pool_comment_likes l where l.comment_id = c.id) as likes,
             exists (select 1 from public.pool_comment_likes l where l.comment_id = c.id and l.user_id = auth.uid()) as liked_by_me,
             c.author_id = auth.uid() as is_mine
        from public.pool_comments c
        left join public.profiles pf on pf.id = c.author_id
        left join public.businesses b on b.id = c.business_id
        left join public.vendors v on v.id = v_vendor
       where c.pool_id = p_pool_id and (p_before is null or c.created_at < p_before)
         and (v_until is null or c.created_at <= v_until)
       order by c.created_at desc limit least(greatest(coalesce(p_limit, 50), 1), 100)) x), '[]'::jsonb));
end $$;

-- ---------------------------------------------------------------------------
-- Invite by email (9b)
-- ---------------------------------------------------------------------------
create or replace function public.invite_to_pool(p_pool_id uuid, p_email text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v record; v_slug text;
begin
  perform private.uid();
  select * into v from private.pool_poster(p_pool_id);
  if v.business_id is null then perform private.err('NOT_ALLOWED', 'Join this pool to invite others.'); end if;
  if p_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then perform private.err('INVALID_INPUT', 'Please check the email address.'); end if;
  if not private.rate_limit('pool_invite:' || auth.uid()::text, 10, interval '1 day') then perform private.err('RATE_LIMITED'); end if;
  select share_slug into v_slug from public.pools where id = p_pool_id and status in ('forming', 'live');
  if v_slug is null then perform private.err('WRONG_STATE', 'This pool is not open.'); end if;
  insert into private.outbox (kind, business_id, user_id, payload)
  values ('pool.invite_email', v.business_id, auth.uid(), jsonb_build_object('to', lower(btrim(p_email)), 'share_slug', v_slug, 'pool_id', p_pool_id));
  perform private.audit('pool.invite_email', 'pool', p_pool_id::text);
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------------
-- Payments on the pool page, and the My Pools header
-- ---------------------------------------------------------------------------
create or replace function public.pool_payments(p_seat_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_business uuid;
begin
  perform private.uid();
  select business_id into v_business from public.pool_seats where id = p_seat_id;
  if v_business is null or not private.is_business_member(v_business) then perform private.err('NOT_FOUND'); end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'charge_id', c.id, 'kind', c.kind, 'period_start', c.period_start, 'period_end', c.period_end,
      'amount_minor', c.amount_minor, 'currency', c.currency, 'status', c.status,
      'invoice_number', c.invoice_number, 'paid_at', c.paid_at, 'created_at', c.created_at) order by c.created_at desc)
    from public.charges c where c.seat_id = p_seat_id), '[]'::jsonb);
end $$;

create or replace function public.my_pools_summary(p_business_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_business_member(p_business_id) then perform private.err('NOT_ALLOWED'); end if;
  return jsonb_build_object(
    'currency', (select c.currency from public.businesses b join public.countries c on c.code = b.country_code where b.id = p_business_id),
    'monthly_total_minor', coalesce((select sum(p.current_price_minor) from public.pool_seats s
        join public.pools p on p.id = s.pool_id join public.products pr on pr.id = p.product_id
       where s.business_id = p_business_id and s.status in ('active', 'notice') and pr.deal_type = 'monthly'), 0),
    -- What the business would have paid at normal prices, less what it paid, this calendar year.
    'saved_this_year_minor', coalesce((select sum(greatest(pr.normal_price_minor - c.amount_minor, 0)) from public.charges c
        join public.pools p on p.id = c.pool_id join public.products pr on pr.id = p.product_id
       where c.business_id = p_business_id and c.status = 'succeeded' and c.kind in ('pool_period', 'one_off')
         and c.paid_at >= date_trunc('year', now())), 0),
    'next_payment', (select jsonb_build_object('amount_minor', p.current_price_minor, 'due_at', s.period_end,
                       'product_name', pr.name, 'vendor_name', coalesce(v.trading_name, v.business_name))
        from public.pool_seats s join public.pools p on p.id = s.pool_id
        join public.products pr on pr.id = p.product_id join public.vendors v on v.id = pr.vendor_id
       where s.business_id = p_business_id and s.status = 'active' and pr.deal_type = 'monthly' and s.period_end is not null
       order by s.period_end limit 1));
end $$;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array[
    'set_invoice_email(uuid,text)', 'post_comment(uuid,text,uuid,boolean)', 'vendor_post_comment(uuid,text,uuid)',
    'post_poolr_notice(uuid,text)', 'edit_comment(uuid,text)', 'delete_comment(uuid)', 'like_comment(uuid,boolean)',
    'pin_comment(uuid,boolean)', 'pool_comments(uuid,timestamptz,int)', 'invite_to_pool(uuid,text)',
    'pool_payments(uuid)', 'my_pools_summary(uuid)'
  ] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
