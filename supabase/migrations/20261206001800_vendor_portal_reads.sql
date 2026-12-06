-- Vendor portal reads (V0-V8, M2-M3), shaped for the screens. Every read is
-- for members of that vendor's team (finance-only reads say so) or staff.

insert into public.rules (key, value, description) values
  ('vetting.stage_working_days', '5', 'Working days Poolr aims to take on each vetting stage'),
  ('vetting.reply_hours', '24', 'Hours Poolr''s vetting team aims to reply to a vendor')
on conflict on constraint rules_unique do nothing;

alter table public.vendors add column address text check (char_length(address) <= 300);
alter table public.vendors add column vat_number text check (vat_number ~ '^[A-Z0-9 ]{4,20}$');
alter table private.vendor_payment_accounts add column bank_name text check (char_length(bank_name) <= 80);
alter table private.vendor_payment_accounts add column bank_last4 char(4) check (bank_last4 ~ '^[0-9]{4}$');

-- Staff asking a vendor in vetting for something more ("Add a test login").
create table private.vetting_requests (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references public.vendors (id) on delete cascade,
  kind text not null check (kind in ('document', 'test_login', 'question', 'other')),
  title text not null check (char_length(title) between 1 and 120),
  body text check (char_length(body) <= 1000),
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);
create index vetting_requests_open on private.vetting_requests (vendor_id) where resolved_at is null;

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
create or replace function private.require_vendor_member(p_vendor_id uuid, p_roles public.vendor_role[] default null)
returns void language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not (private.is_vendor_member(p_vendor_id, p_roles) or private.is_staff()) then
    perform private.err('NOT_ALLOWED');
  end if;
end $$;

-- When a seat's set-up is due: working days after it started.
create or replace function private.setup_due_at(p_activated_at timestamptz) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select private.add_working_days(p_activated_at, private.rule_int('inspection.setup_on_time_days')::int)
$$;

-- A pool's short label for vendor screens: "Pool 3 · Leeds" (first business's town).
create or replace function private.pool_label(p_pool_id uuid) returns text
language sql stable security definer set search_path = '' as $$
  select 'Pool ' || p.number || coalesce(' · ' || (
           select b.town from public.pool_seats s join public.businesses b on b.id = s.business_id
            where s.pool_id = p.id and b.town is not null order by s.pledged_at limit 1), '')
    from public.pools p where p.id = p_pool_id
$$;

-- ---------------------------------------------------------------------------
-- Sign-in: which vendors am I on
-- ---------------------------------------------------------------------------
create or replace function public.my_vendors() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v_uid uuid := private.uid();
begin
  return coalesce((select jsonb_agg(jsonb_build_object(
      'vendor_id', v.id, 'business_name', v.business_name, 'trading_name', v.trading_name,
      'country_code', v.country_code, 'currency', c.currency, 'status', v.status, 'role', m.role)
      order by v.business_name)
    from public.vendor_members m join public.vendors v on v.id = m.vendor_id
    join public.countries c on c.code = v.country_code
   where m.user_id = v_uid), '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------------------
-- V1 Vetting status
-- ---------------------------------------------------------------------------
create or replace function public.vendor_vetting_status(p_vendor_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare a public.vetting_applications; v public.vendors; v_cur int; v_stages jsonb := '[]';
        k public.vetting_stage; i int := 0; v_status text; v_done timestamptz;
begin
  perform private.require_vendor_member(p_vendor_id);
  select * into v from public.vendors where id = p_vendor_id;
  select * into a from public.vetting_applications where vendor_id = p_vendor_id;
  if a.vendor_id is null then perform private.err('NOT_FOUND'); end if;
  v_cur := array_position(enum_range(null::public.vetting_stage), a.stage);
  foreach k in array enum_range(null::public.vetting_stage) loop
    i := i + 1;
    v_status := case when i < v_cur or a.stage = 'approved' then 'done'
                     when i = v_cur then 'in_progress' when i = v_cur + 1 then 'next' else 'later' end;
    v_done := case when v_status <> 'done' then null
                   when k = 'application' then a.submitted_at
                   when k = 'approved' then a.decided_at
                   else coalesce((select min(l.at) from private.audit_log l
                                   where l.entity = 'vendor' and l.entity_id = p_vendor_id::text
                                     and l.action = 'vetting.advance'
                                     and array_position(enum_range(null::public.vetting_stage), (l.detail ->> 'stage')::public.vetting_stage) > i),
                                 a.decided_at) end;
    v_stages := v_stages || jsonb_build_object('key', k,
      'label', case k when 'application' then 'Your application' when 'identity_company' then 'ID and company check'
                      when 'product_review' then 'Product review' when 'terms_check' then 'Terms check' else 'Approved' end,
      'status', v_status, 'done_at', v_done,
      'due_at', case when v_status = 'in_progress' and a.decided_at is null
                     then private.add_working_days(coalesce(a.updated_at, a.submitted_at, now()),
                                                   private.rule_int('vetting.stage_working_days')::int) end);
  end loop;
  return jsonb_build_object(
    'business_name', coalesce(v.trading_name, v.business_name), 'status', v.status, 'stage', a.stage,
    'decided_at', a.decided_at, 'decision_note', case when v.status = 'declined' then a.decision_note end,
    'stages', v_stages,
    'requests', coalesce((select jsonb_agg(jsonb_build_object('request_id', r.id, 'kind', r.kind, 'title', r.title,
                    'body', r.body, 'created_at', r.created_at) order by r.created_at)
                  from private.vetting_requests r where r.vendor_id = p_vendor_id and r.resolved_at is null), '[]'),
    'answers', jsonb_build_object(
      'company', v.business_name || ' (' || v.company_number || ')', 'country', v.country_code,
      'category', (select c.name from public.categories c where c.id = v.category_id),
      'bank_verified', coalesce((select bank_name_matches from private.vendor_payment_accounts where vendor_id = p_vendor_id), false)),
    'contact', jsonb_build_object('name', 'Poolr vetting team', 'reply_hours', private.rule_int('vetting.reply_hours')));
end $$;

-- Staff: ask a vendor in vetting for something more, and close the ask.
create or replace function public.request_vetting_info(p_vendor_id uuid, p_kind text, p_title text, p_body text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  perform private.uid();
  if not private.is_staff() or private.is_vendor_member(p_vendor_id) then perform private.err('NOT_ALLOWED'); end if;
  if not exists (select 1 from public.vetting_applications where vendor_id = p_vendor_id and decided_at is null) then
    perform private.err('WRONG_STATE');
  end if;
  insert into private.vetting_requests (vendor_id, kind, title, body, created_by)
  values (p_vendor_id, p_kind, btrim(p_title), nullif(btrim(p_body), ''), auth.uid()) returning id into v_id;
  perform private.notify('vendor.vetting_request', null, jsonb_build_object('title', btrim(p_title)), null, p_vendor_id);
  perform private.audit('vetting.request', 'vendor', p_vendor_id::text, jsonb_build_object('request_id', v_id, 'kind', p_kind));
  return jsonb_build_object('request_id', v_id);
exception when check_violation then
  perform private.err('INVALID_INPUT', 'Please check the request.');
end $$;

create or replace function public.resolve_vetting_request(p_request_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_vendor uuid;
begin
  perform private.uid();
  select vendor_id into v_vendor from private.vetting_requests where id = p_request_id and resolved_at is null;
  if v_vendor is null then perform private.err('NOT_FOUND'); end if;
  if not private.is_staff() or private.is_vendor_member(v_vendor) then perform private.err('NOT_ALLOWED'); end if;
  update private.vetting_requests set resolved_at = now() where id = p_request_id;
  perform private.audit('vetting.request_resolved', 'vendor', v_vendor::text, jsonb_build_object('request_id', p_request_id));
  return jsonb_build_object('ok', true);
end $$;


-- ---------------------------------------------------------------------------
-- Member quotes on the vendor dashboard (product owner, 2026-12-06): the member
-- decides, with a "show to the vendor" switch that is on by default and can
-- be turned off any time. Vendors still never read member_feedback rows.
-- ---------------------------------------------------------------------------
alter table public.member_feedback add column visible_to_vendor boolean not null default true;

drop function public.give_feedback(uuid, jsonb, text);
create or replace function public.give_feedback(p_seat_id uuid, p_ratings jsonb, p_comment text default null,
  p_visible_to_vendor boolean default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare s record; k text; v jsonb;
begin
  perform private.uid();
  select ps.id, ps.business_id, ps.status, pr.vendor_id into s from public.pool_seats ps
    join public.pools p on p.id = ps.pool_id join public.products pr on pr.id = p.product_id where ps.id = p_seat_id;
  if s.id is null or not private.is_business_member(s.business_id, '{owner,can_join}') then perform private.err('NOT_FOUND'); end if;
  if s.status not in ('active', 'notice', 'left') then perform private.err('WRONG_STATE'); end if;
  if jsonb_typeof(p_ratings) <> 'object' or (select count(*) from jsonb_object_keys(p_ratings)) not between 1 and 8 then
    perform private.err('INVALID_INPUT');
  end if;
  for k, v in select * from jsonb_each(p_ratings) loop
    if k !~ '^[a-z_]{1,32}$' or jsonb_typeof(v) <> 'number' or (v::text)::numeric not in (1, 2, 3, 4, 5) then
      perform private.err('INVALID_INPUT', 'Ratings are 1 to 5.');
    end if;
  end loop;
  if p_comment is not null and btrim(p_comment) <> '' then p_comment := private.check_dispute_text(p_comment, 2000); else p_comment := null; end if;
  insert into public.member_feedback (seat_id, vendor_id, user_id, ratings, comment, visible_to_vendor)
  values (s.id, s.vendor_id, auth.uid(), p_ratings, p_comment, coalesce(p_visible_to_vendor, true))
  on conflict (seat_id) do update set ratings = excluded.ratings, comment = excluded.comment, user_id = excluded.user_id,
    visible_to_vendor = coalesce(p_visible_to_vendor, public.member_feedback.visible_to_vendor), updated_at = now();
  return jsonb_build_object('ok', true);
end $$;

-- The author turns the switch off (or back on) at any time.
create or replace function public.set_feedback_visibility(p_seat_id uuid, p_visible boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  update public.member_feedback set visible_to_vendor = coalesce(p_visible, false)
   where seat_id = p_seat_id and user_id = auth.uid();
  if not found then perform private.err('NOT_FOUND'); end if;
  return jsonb_build_object('ok', true);
end $$;

-- Deleting an account also takes the person's comments off vendor dashboards.
create or replace function public.delete_account()
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); v_owned uuid[];
begin
  perform private.require_recent_auth();                     -- C5
  if exists (select 1 from public.staff where user_id = v_uid and active) then
    perform private.err('WRONG_STATE', 'Ask another admin to remove your staff access first.');
  end if;
  if exists (select 1 from public.vendor_members where user_id = v_uid and role = 'owner') then
    perform private.err('WRONG_STATE', 'You own a vendor account. Contact Poolr to close it first.');
  end if;
  select coalesce(array_agg(business_id), '{}') into v_owned
    from public.business_members where user_id = v_uid and role = 'owner';
  if exists (select 1 from public.pool_seats where business_id = any (v_owned)
              and status in ('pledged', 'active', 'notice')) then
    perform private.err('HAS_ACTIVE_SEATS', 'Leave your pools first. You can delete your account once they end.');
  end if;
  if exists (select 1 from public.disputes where business_id = any (v_owned)
              and status in ('open', 'vendor_replied', 'escalated')) then
    perform private.err('WRONG_STATE', 'You have a problem report still open.');
  end if;

  update public.payment_methods set removed_at = now(), is_default = false
   where business_id = any (v_owned) and removed_at is null;
  update public.businesses set invoice_email = null where id = any (v_owned);
  update public.member_feedback set comment = null, visible_to_vendor = false where user_id = v_uid;  -- ratings stay for scores
  delete from public.team_invites where business_id = any (v_owned) and accepted_at is null;
  delete from public.business_members where business_id = any (v_owned) or user_id = v_uid;
  delete from public.vendor_members where user_id = v_uid;
  delete from public.member_interests where user_id = v_uid;
  delete from public.notification_prefs where user_id = v_uid;
  delete from public.notifications where user_id = v_uid;
  delete from private.push_tokens where user_id = v_uid;
  delete from private.known_devices where user_id = v_uid;
  delete from public.event_rsvps where user_id = v_uid;
  update public.search_events set user_id = null where user_id = v_uid;
  update public.profiles set full_name = null, job_title = null, phone = null, avatar_path = null,
         is_pro = false, deleted_at = now()
   where id = v_uid;
  perform private.audit('account.delete', 'user', v_uid::text, jsonb_build_object('businesses_closed', v_owned));
  return jsonb_build_object('ok', true);
end $$;


-- Up to 3 of this month's quotes the members chose to show: no names or ids.
create or replace function private.member_quotes(p_vendor_id uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(q order by at desc), '[]') from (
    select jsonb_build_object('text', left(f.comment, 300), 'business_type', b.sector, 'town', b.town,
             'tone', case when r.avg >= 4 then 'good' when r.avg >= 3 then 'mixed' else 'bad' end) as q, f.updated_at as at
      from public.member_feedback f join public.pool_seats s on s.id = f.seat_id join public.businesses b on b.id = s.business_id
      cross join lateral (select avg(v.value::numeric) as avg from jsonb_each_text(f.ratings) v) r
     where f.vendor_id = p_vendor_id and f.visible_to_vendor and f.comment is not null
       and f.updated_at >= date_trunc('month', now())
     order by f.updated_at desc limit 3) x
$$;

-- ---------------------------------------------------------------------------
-- V2 Dashboard / M2 Today
-- ---------------------------------------------------------------------------
create or replace function public.vendor_dashboard(p_vendor_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v public.vendors; t public.vendor_terms; m jsonb; v_next record; v_tip text; v_platform numeric;
        v_money boolean;
begin
  perform private.require_vendor_member(p_vendor_id);
  v_money := private.is_vendor_member(p_vendor_id, '{owner,finance}') or private.is_staff();   -- money figures: owner and finance
  select * into v from public.vendors where id = p_vendor_id;
  select * into t from public.vendor_terms where vendor_id = p_vendor_id;
  m := private.inspection_metrics(p_vendor_id, now() - interval '90 days', now());

  -- The next grade up and what it brings.
  select g.grade, g.at_score into v_next from (values
      ('requires_improvement', private.rule_int('grade.requires_improvement_from', v.country_code)),
      ('good', private.rule_int('grade.good_from', v.country_code)),
      ('outstanding', private.rule_int('grade.outstanding_from', v.country_code))) g(grade, at_score)
   where g.at_score > coalesce(v.score, 0) order by g.at_score limit 1;
  -- Tip: the area of the latest report with the most points left to win.
  select 'Most points to gain: ' || replace(w.key, '_', ' ') into v_tip
    from public.inspections i, jsonb_each_text(private.inspection_weights()) w
   where i.vendor_id = p_vendor_id and i.status in ('sent_to_vendor', 'published') and i.area_scores is not null
     and i.id = (select id from public.inspections where vendor_id = p_vendor_id and status in ('sent_to_vendor', 'published')
                  order by created_at desc limit 1)
   order by w.value::int - coalesce((i.area_scores ->> w.key)::int, 0) desc limit 1;
  -- Platform renewal rate over the same 90 days.
  select round(100.0 * count(*) filter (where s.left_at is null or s.left_at > now())
               / nullif(count(*), 0)) into v_platform
    from public.pool_seats s
   where s.activated_at < now() - interval '90 days' and (s.left_at is null or s.left_at > now() - interval '90 days');

  return jsonb_build_object(
    'grade', v.grade, 'score', v.score,
    'next_grade', case when v_next.grade is not null then jsonb_build_object(
        'grade', v_next.grade, 'at_score', v_next.at_score, 'points_needed', v_next.at_score - coalesce(v.score, 0),
        'tip', v_tip,
        'perks', to_jsonb(array_remove(array[
            case when private.rule_int('grade.' || v_next.grade || '_fee_bps', v.country_code) is not null
                 then 'Fee ' || round(private.rule_int('grade.' || v_next.grade || '_fee_bps', v.country_code) / 100.0, 1) || '%' end,
            case when v_next.grade = 'outstanding'
                 then 'Paid every ' || private.rule_int('grade.outstanding_payout_days') || ' days' end], null)))
      end,
    'fee_bps', t.fee_bps,
    'renewals', jsonb_build_object('renewed', m -> 'members_kept', 'total', m -> 'members_at_start',
                  'pct', m -> 'renewal_pct', 'platform_pct', v_platform),
    'first_reply_hours', jsonb_build_object('value', m -> 'median_first_reply_hours'),
    'on_time', jsonb_build_object('delivered', m -> 'setups_on_time', 'total', m -> 'setups', 'unit_label', 'set-ups'),
    'strikes', jsonb_build_object(
      'count', (select count(*) from public.strikes where vendor_id = p_vendor_id and active),
      'clean_since', coalesce((select max(given_at) from public.strikes where vendor_id = p_vendor_id), v.approved_at)),
    'pools_needing_you', coalesce((select jsonb_agg(x order by x ->> 'sort') from (
        select jsonb_build_object('pool_id', p.id, 'label', private.pool_label(p.id), 'seats_now', private.open_seats(p.id),
                 'max_seats', 5, 'start_at', pr.start_at,
                 'status', case when q.asked_at is not null then 'question_waiting'
                                when p.status = 'forming' then 'forming' else 'renewing' end,
                 'asked_at', q.asked_at, 'renews_at', r.renews_at,
                 'sort', coalesce(q.asked_at, r.renews_at, p.created_at)::text) as x
          from public.pools p join public.products pr on pr.id = p.product_id
          left join lateral (select min(c.created_at) as asked_at from public.pool_comments c
                              where c.pool_id = p.id and c.is_question and c.answered_at is null and c.deleted_at is null) q on true
          left join lateral (select min(s.period_end) as renews_at from public.pool_seats s
                              where s.pool_id = p.id and s.status = 'active' and s.period_end < now() + interval '7 days') r on true
         where pr.vendor_id = p_vendor_id
           and (q.asked_at is not null or p.status = 'forming' or (p.status = 'live' and r.renews_at is not null))
         limit 20) y), '[]'),
    'next_payouts', case when not v_money then '[]'::jsonb else coalesce((select jsonb_agg(jsonb_build_object('scheduled_for', scheduled_for, 'amount_minor', amount_minor,
                      'currency', currency) order by scheduled_for)
                    from (select * from public.payouts where vendor_id = p_vendor_id and status = 'scheduled'
                           order by scheduled_for limit 3) po), '[]') end,
    'todos', coalesce((select jsonb_agg(x order by x ->> 'due_at') from (
        select jsonb_build_object('kind', 'reply', 'pool_id', c.pool_id, 'comment_id', c.id,
                 'title', 'Question in ' || private.pool_label(c.pool_id), 'due_at', c.created_at + interval '1 day') as x
          from public.pool_comments c join public.pools p on p.id = c.pool_id join public.products pr on pr.id = p.product_id
         where pr.vendor_id = p_vendor_id and c.is_question and c.answered_at is null and c.deleted_at is null
        union all
        select jsonb_build_object('kind', 'confirm_setup', 'seat_id', s.id, 'pool_id', s.pool_id,
                 'title', 'Set up ' || b.name || ' (' || private.pool_label(s.pool_id) || ')',
                 'due_at', private.setup_due_at(s.activated_at),
                 'amount_minor', case when v_money then (select sum(ch.vendor_minor) from public.charges ch where ch.seat_id = s.id and ch.status = 'succeeded') end)
          from public.pool_seats s join public.products pr on pr.id = s.product_id join public.businesses b on b.id = s.business_id
         where pr.vendor_id = p_vendor_id and s.status in ('active', 'notice') and s.setup_confirmed_at is null and s.received_at is null
        union all
        select jsonb_build_object('kind', 'dispute', 'dispute_id', d.id, 'pool_id', d.pool_id,
                 'title', 'Problem report #' || d.case_number, 'due_at', d.vendor_reply_due,
                 'amount_minor', case when v_money then (select sum(ch.vendor_minor) from public.charges ch where ch.id = any (d.held_charge_ids)) end)
          from public.disputes d where d.vendor_id = p_vendor_id and d.status = 'open'
        limit 50) y), '[]'),
    'member_quotes', private.member_quotes(p_vendor_id));
end $$;

-- ---------------------------------------------------------------------------
-- V4 Pools and members
-- ---------------------------------------------------------------------------
create or replace function public.vendor_pools(p_vendor_id uuid, p_product_id uuid default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.require_vendor_member(p_vendor_id);
  return jsonb_build_object(
    'products', coalesce((select jsonb_agg(jsonb_build_object(
        'product_id', pr.id, 'name', pr.name, 'status', pr.status, 'start_at', pr.start_at,
        'normal_price_minor', pr.normal_price_minor, 'currency', pr.currency,
        'tiers', (select coalesce(jsonb_agg(jsonb_build_object('seats', t.seats, 'price_minor', t.price_minor) order by t.seats), '[]')
                    from public.product_tiers t where t.product_id = pr.id),
        'pools', (select count(*) from public.pools p where p.product_id = pr.id and p.status in ('forming', 'live')),
        'businesses', (select count(*) from public.pool_seats s where s.product_id = pr.id and s.status in ('pledged', 'active', 'notice'))
      ) order by pr.name)
      from public.products pr where pr.vendor_id = p_vendor_id), '[]'),
    'pools', coalesce((select jsonb_agg(jsonb_build_object(
        'pool_id', p.id, 'product_id', pr.id, 'number', p.number, 'label', private.pool_label(p.id),
        'status', p.status, 'seats_now', private.open_seats(p.id), 'max_seats', 5, 'start_at', pr.start_at,
        'seats_to_start', greatest(pr.start_at - private.open_seats(p.id), 0),
        'price_now_minor', coalesce(p.current_price_minor, private.tier_price(pr.id, greatest(private.open_seats(p.id), pr.start_at))),
        'currency', pr.currency, 'started_at', p.started_at,
        'needs_reply', exists (select 1 from public.pool_comments c where c.pool_id = p.id and c.is_question
                                 and c.answered_at is null and c.deleted_at is null),
        'renews_at', (select min(s.period_end) from public.pool_seats s where s.pool_id = p.id and s.status = 'active'),
        'next_tier', (select jsonb_build_object('seats', t.seats, 'price_minor', t.price_minor) from public.product_tiers t
                       where t.product_id = pr.id and t.seats > private.open_seats(p.id) order by t.seats limit 1),
        'seat_opening_at', (select min(s.leaves_at) from public.pool_seats s where s.pool_id = p.id and s.status = 'notice'))
      order by pr.name, p.number)
      from public.pools p join public.products pr on pr.id = p.product_id
     where pr.vendor_id = p_vendor_id and p.status in ('forming', 'live')
       and (p_product_id is null or pr.id = p_product_id)), '[]'));
end $$;

-- pool_members, now with set-up dates for the vendor's team and staff.
create or replace function public.pool_members(p_pool_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_vendor_view boolean;
begin
  perform private.uid();
  if not private.can_see_pool(p_pool_id) then perform private.err('NOT_FOUND'); end if;
  select private.is_vendor_member(pr.vendor_id) or private.is_staff() into v_vendor_view
    from public.pools p join public.products pr on pr.id = p.product_id where p.id = p_pool_id;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'seat_id', s.id, 'business_name', b.name, 'business_logo_path', b.logo_path,
      'first_name', split_part(coalesce(pf.full_name, ''), ' ', 1), 'standing', pf.standing,
      'status', s.status, 'joined_at', s.pledged_at, 'is_mine', private.is_business_member(s.business_id),
      'started_at', case when v_vendor_view then s.activated_at end,
      'setup_due_at', case when v_vendor_view and s.activated_at is not null then private.setup_due_at(s.activated_at) end,
      'setup_confirmed_at', case when v_vendor_view then s.setup_confirmed_at end,
      'received_at', case when v_vendor_view then s.received_at end)
      order by s.pledged_at)
    from public.pool_seats s join public.businesses b on b.id = s.business_id
    left join public.profiles pf on pf.id = s.joined_by
    where s.pool_id = p_pool_id and s.status in ('pledged', 'active', 'notice')), '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------------------
-- V5 Payouts (owner and finance)
-- ---------------------------------------------------------------------------
create or replace function public.vendor_payouts(p_vendor_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare a private.vendor_payment_accounts; t public.vendor_terms; v_next jsonb;
begin
  perform private.require_vendor_member(p_vendor_id, '{owner,finance}');
  select * into a from private.vendor_payment_accounts where vendor_id = p_vendor_id;
  select * into t from public.vendor_terms where vendor_id = p_vendor_id;
  select coalesce(jsonb_agg(jsonb_build_object('payout_id', id, 'scheduled_for', scheduled_for, 'amount_minor', amount_minor,
           'currency', currency, 'held', held) order by scheduled_for), '[]') into v_next
    from (select * from public.payouts where vendor_id = p_vendor_id and status = 'scheduled' order by scheduled_for limit 2) x;
  return jsonb_build_object(
    'next', v_next -> 0, 'after', v_next -> 1,
    'bank', jsonb_build_object('bank_name', a.bank_name, 'last4', a.bank_last4),
    'held_until_delivery', (select jsonb_build_object('amount_minor', coalesce(sum(c.vendor_minor), 0),
        'items', coalesce(jsonb_agg(jsonb_build_object('seat_id', s.id, 'pool_id', s.pool_id, 'pool_label', private.pool_label(s.pool_id),
                   'business_name', b.name, 'joined_at', s.pledged_at,
                   'setup_due_at', case when s.activated_at is not null then private.setup_due_at(s.activated_at) end,
                   'release_at', private.delivered_at(s.id), 'amount_minor', c.vendor_minor) order by s.pledged_at), '[]'))
      from public.charges c join public.pool_seats s on s.id = c.seat_id join public.businesses b on b.id = s.business_id
     where c.vendor_id = p_vendor_id and c.status = 'succeeded' and c.vendor_minor > 0
       and not exists (select 1 from public.payout_items i where i.charge_id = c.id)
       and (private.delivered_at(s.id) is null or private.delivered_at(s.id) > now())),
    'held_by_problem_reports_minor', (select coalesce(sum(c.vendor_minor), 0) from public.charges c
       where c.vendor_id = p_vendor_id and c.held and c.status = 'succeeded'
         and not exists (select 1 from public.payout_items i where i.charge_id = c.id)),
    'protection_reserve_minor', (select coalesce(sum(amount_minor), 0) from public.ledger_entries
                                  where account = 'vendor_reserve' and vendor_id = p_vendor_id),
    'new_vendor_reserve', case when t.first_delivery_at > now() - make_interval(days => private.rule_int('payout.new_vendor_reserve_days')::int)
      then jsonb_build_object('pct', private.rule_int('payout.new_vendor_reserve_bps') / 100.0,
             'release_at', t.first_delivery_at + make_interval(days => private.rule_int('payout.new_vendor_reserve_days')::int)) end,
    'payouts_paused_until', case when a.bank_changed_at > now() - make_interval(days => private.rule_int('payout.bank_change_hold_days')::int)
      then a.bank_changed_at + make_interval(days => private.rule_int('payout.bank_change_hold_days')::int) end,
    'rows', coalesce((select jsonb_agg(r order by r ->> 'date' desc) from (
        select jsonb_build_object('payout_id', po.id, 'date', po.scheduled_for, 'description', 'Payout',
                 'members_paid_minor', coalesce(sum(c.amount_minor), 0), 'fee_minor', coalesce(sum(c.fee_minor), 0),
                 'fee_pct', round(100.0 * sum(c.fee_minor) / nullif(sum(c.amount_minor), 0), 1),
                 'reserve_minor', po.reserve_minor, 'you_receive_minor', po.amount_minor,
                 'currency', po.currency, 'status', po.status, 'held', po.held) as r
          from public.payouts po left join public.payout_items i on i.payout_id = po.id
          left join public.charges c on c.id = i.charge_id
         where po.vendor_id = p_vendor_id
         group by po.id order by po.scheduled_for desc limit 100) y), '[]'));
end $$;

-- ---------------------------------------------------------------------------
-- V7 Disputes list, with the member business's name
-- ---------------------------------------------------------------------------
create or replace function public.vendor_disputes(p_vendor_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.require_vendor_member(p_vendor_id);
  return coalesce((select jsonb_agg(jsonb_build_object(
      'dispute_id', d.id, 'case_number', d.case_number, 'kind', d.kind, 'status', d.status, 'category', d.category,
      'business_name', b.name, 'pool_id', d.pool_id, 'pool_label', private.pool_label(d.pool_id), 'product_name', pr.name,
      'created_at', d.created_at, 'vendor_reply_due', d.vendor_reply_due, 'decide_by', d.decide_by, 'outcome', d.outcome,
      'held_minor', (select coalesce(sum(c.vendor_minor), 0) from public.charges c where c.id = any (d.held_charge_ids)))
      order by d.created_at desc)
    from public.disputes d join public.businesses b on b.id = d.business_id
    left join public.pools p on p.id = d.pool_id left join public.products pr on pr.id = p.product_id
   where d.vendor_id = p_vendor_id), '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------------------
-- V8 Settings
-- ---------------------------------------------------------------------------
create or replace function public.vendor_settings(p_vendor_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v public.vendors; a private.vendor_payment_accounts;
begin
  perform private.require_vendor_member(p_vendor_id);
  select * into v from public.vendors where id = p_vendor_id;
  select * into a from private.vendor_payment_accounts where vendor_id = p_vendor_id;
  return jsonb_build_object(
    'business', jsonb_build_object('name', v.business_name, 'trading_name', v.trading_name, 'company_number', v.company_number,
      'country_code', v.country_code, 'address', v.address, 'vat_number', v.vat_number, 'website', v.website,
      'companies_house_checked', exists (select 1 from private.company_checks c
                                          where c.country_code = v.country_code and c.company_number = v.company_number and c.found),
      'id_verified', a.identity_verified_at is not null),
    'products', coalesce((select jsonb_agg(jsonb_build_object('product_id', pr.id, 'name', pr.name, 'kind', pr.kind,
        'deal_type', pr.deal_type, 'regions', jsonb_build_array(v.country_code), 'currencies', jsonb_build_array(pr.currency),
        'radius_km', pr.service_radius_km, 'base_postcode', pr.service_postcode) order by pr.name)
      from public.products pr where pr.vendor_id = p_vendor_id), '[]'),
    'team', coalesce((select jsonb_agg(jsonb_build_object('user_id', m.user_id, 'full_name', pf.full_name, 'role', m.role,
        'can', case m.role when 'owner' then '["everything"]'::jsonb when 'support' then '["pools", "comments", "disputes"]'::jsonb
                           else '["payouts", "invoices"]'::jsonb end) order by m.role, pf.full_name)
      from public.vendor_members m left join public.profiles pf on pf.id = m.user_id
     where m.vendor_id = p_vendor_id), '[]'),
    'invites', coalesce((select jsonb_agg(jsonb_build_object('invite_id', i.id, 'email', i.email, 'role', i.vendor_role,
        'created_at', i.created_at, 'expires_at', i.expires_at) order by i.created_at desc)
      from public.team_invites i where i.vendor_id = p_vendor_id and i.accepted_at is null and i.expires_at > now()
        and private.is_vendor_member(p_vendor_id, '{owner}')), '[]'),
    'bank', case when private.is_vendor_member(p_vendor_id, '{owner,finance}') or private.is_staff()
                 then jsonb_build_object('bank_name', a.bank_name, 'last4', a.bank_last4) end);
end $$;

create or replace function public.update_vendor_business(p_vendor_id uuid, p_address text default null, p_vat_number text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_vendor_member(p_vendor_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  update public.vendors set address = coalesce(nullif(btrim(p_address), ''), address),
         vat_number = coalesce(nullif(upper(btrim(p_vat_number)), ''), vat_number)
   where id = p_vendor_id;
  perform private.audit('vendor.business_details', 'vendor', p_vendor_id::text);
  return jsonb_build_object('ok', true);
exception when check_violation then
  perform private.err('INVALID_INPUT', 'Please check the address and VAT number.');
end $$;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array['my_vendors()', 'vendor_vetting_status(uuid)', 'request_vetting_info(uuid,text,text,text)',
                           'resolve_vetting_request(uuid)', 'vendor_dashboard(uuid)', 'vendor_pools(uuid,uuid)',
                           'vendor_payouts(uuid)', 'vendor_disputes(uuid)', 'vendor_settings(uuid)',
                           'update_vendor_business(uuid,text,text)', 'give_feedback(uuid,jsonb,text,boolean)',
                           'set_feedback_visibility(uuid,boolean)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
  foreach f in array array['require_vendor_member(uuid,public.vendor_role[])', 'setup_due_at(timestamptz)', 'pool_label(uuid)'] loop
    execute format('revoke all on function private.%s from public, anon', f);
    execute format('grant execute on function private.%s to authenticated, service_role', f);
  end loop;
  revoke all on function private.member_quotes(uuid) from public, anon, authenticated;
  grant execute on function private.member_quotes(uuid) to service_role;
end $$;
