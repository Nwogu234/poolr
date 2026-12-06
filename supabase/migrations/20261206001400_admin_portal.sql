-- Admin portal reads and actions: Risk queue
-- (A1), Vendors and categories (A5), Resources stats (A6), Rules and
-- countries with second-admin approval and change log (A7), staff roles and
-- the audit log. Every admin read takes a country (null = All).

insert into public.rules (key, value, description) values
  ('risk.high_hold_minor', '50000', 'Money held at or above this makes a dispute High risk (minor units)'),
  ('search.daily_per_person', '200', 'Searches recorded per person per day (demand signal)'),
  ('staff.session_hours', '12', 'Staff must sign in again after this many hours'),
  ('staff.money_actions_per_hour', '20', 'Refund and payout decisions one staff member can make per hour')
on conflict on constraint rules_unique do nothing;

-- Staff sessions end after staff.session_hours from the last sign-in (the
-- JWT's amr time, which token refreshes keep), so a stolen session stops
-- working the same day.
create or replace function private.is_staff(min_role public.staff_role default 'inspector') returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.staff s
    where s.user_id = auth.uid() and s.active
      and (min_role = 'inspector' or s.role = min_role or s.role = 'admin')
  ) and coalesce((select max((e ->> 'timestamp')::bigint) from jsonb_array_elements(coalesce(auth.jwt() -> 'amr', '[]'::jsonb)) e), 0)
        > extract(epoch from now()) - 3600 * coalesce(private.rule_int('staff.session_hours'), 12);
$$;

-- Money decisions: a fresh "Confirm it's you" and at most 20 an hour per person.
create or replace function private.staff_money_action() returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_recent_auth();
  if not private.rate_limit('staff_money:' || auth.uid()::text, private.rule_int('staff.money_actions_per_hour')::int, interval '1 hour') then
    perform private.err('RATE_LIMITED');
  end if;
end $$;

-- Two-person rules can't be dodged by making a new admin: granting or raising
-- admin/finance waits for a different admin, and anyone newly raised waits
-- 24 hours before they can approve anything (Gilfoyle, PR 24).
alter table public.staff add column role_changed_at timestamptz;   -- null = set up by Poolr at launch
alter table public.rule_change_requests add column kind text not null default 'rules' check (kind in ('rules', 'staff_role'));

create or replace function private.staff_rank(r public.staff_role) returns int
language sql immutable set search_path = '' as $$
  select case r when 'admin' then 3 when 'finance' then 2 else 1 end;
$$;

create or replace function private.require_seasoned_approver() returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if exists (select 1 from public.staff where user_id = auth.uid() and role_changed_at > now() - interval '24 hours') then
    perform private.err('NOT_ALLOWED', 'New or newly raised staff can approve after 24 hours.');
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Searches: demand with no vendor (A2 category panel, A5)
-- ---------------------------------------------------------------------------
create table public.search_events (
  id bigint generated always as identity primary key,
  user_id uuid references auth.users (id) on delete set null,
  query text not null check (char_length(query) between 1 and 120),
  category_id uuid references public.categories (id),
  country_code char(2) references public.countries (code),
  results int not null check (results >= 0),
  created_at timestamptz not null default now()
);
create index search_events_recent on public.search_events (created_at desc);
alter table public.search_events enable row level security;   -- staff read through admin RPCs only

create or replace function public.record_search(p_query text, p_results int, p_category_id uuid default null,
  p_country_code char(2) default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_q text := lower(btrim(regexp_replace(coalesce(p_query, ''), '\s+', ' ', 'g')));
begin
  perform private.uid();
  if v_q = '' or char_length(v_q) > 120 or coalesce(p_results, -1) < 0 then perform private.err('INVALID_INPUT'); end if;
  if not private.rate_limit('search:' || auth.uid()::text, private.rule_int('search.daily_per_person')::int, interval '1 day') then
    return jsonb_build_object('ok', true);           -- silently stop counting; searching still works
  end if;
  insert into public.search_events (user_id, query, category_id, country_code, results)
  values (auth.uid(), v_q, p_category_id, p_country_code, least(p_results, 10000));
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------------
-- A1 Risk queue: everything waiting, money at risk first, then deadline.
-- ---------------------------------------------------------------------------
create or replace function public.risk_queue(p_country_code char(2) default null, p_filter text default 'all',
  p_limit int default 100)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_high bigint := private.rule_int('risk.high_hold_minor');
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  if coalesce(p_filter, 'all') not in ('all', 'disputes', 'vetting', 'inspections', 'mine') then perform private.err('INVALID_INPUT'); end if;
  return (
    with held as (
      select d.id, coalesce(sum(c.vendor_minor), 0) as minor
        from public.disputes d left join public.charges c on c.id = any (d.held_charge_ids)
       where d.status in ('open', 'vendor_replied', 'escalated') group by d.id),
    items as (
      -- disputes and removal requests
      select case when d.status = 'escalated' and (h.minor >= v_high or d.decide_by < now()) then 'high'
                  when d.status = 'escalated' or d.vendor_reply_due < now() then 'medium' else 'low' end as risk,
             'Case ' || d.case_number || ': ' || b.name || ' and ' || coalesce(v.trading_name, v.business_name) as what,
             case when d.kind = 'vendor_removal' then 'removal_request' else 'dispute' end as type,
             v.country_code,
             case when d.status = 'escalated' then 'Escalated, ' || h.minor || ' held'
                  when d.vendor_reply_due < now() then 'Vendor reply overdue'
                  else 'Waiting for the vendor' end as why,
             coalesce(d.decide_by, d.vendor_reply_due, d.escalate_at) as due,
             h.minor as money_minor, 'dispute' as entity, d.id as entity_id, d.decided_by as assignee
        from public.disputes d join held h on h.id = d.id
        join public.businesses b on b.id = d.business_id join public.vendors v on v.id = d.vendor_id
      union all
      -- vetting
      select case when va.submitted_at < now() - interval '7 days' then 'medium' else 'low' end,
             coalesce(v.trading_name, v.business_name), 'vetting', v.country_code,
             'Stage: ' || replace(va.stage::text, '_', ' ') ||
               case when va.submitted_at < now() - interval '7 days' then ', waiting over 5 working days' else '' end,
             va.submitted_at + interval '7 days', 0, 'vendor', v.id, null
        from public.vetting_applications va join public.vendors v on v.id = va.vendor_id
       where v.status = 'vetting' and va.submitted_at is not null
      union all
      -- inspections not yet published
      select case when i.vendor_reply_due < now() or (i.status in ('drafting', 'in_review') and i.period_to < now() - interval '14 days')
                  then 'medium' else 'low' end,
             coalesce(v.trading_name, v.business_name) || ' ' || i.quarter, 'inspection', v.country_code,
             'Inspection ' || replace(i.status::text, '_', ' '),
             coalesce(i.vendor_reply_due, i.period_to + interval '14 days'), 0, 'inspection', i.id, i.inspector_id
        from public.inspections i join public.vendors v on v.id = i.vendor_id
       where i.status <> 'published'
      union all
      -- payments on hold and second approvals (C4)
      select 'high', 'Payout to ' || coalesce(v.trading_name, v.business_name), 'payout_hold', v.country_code,
             coalesce(p.hold_reason, 'Payout held'), p.scheduled_for::timestamptz, p.amount_minor, 'payout', p.id, null
        from public.payouts p join public.vendors v on v.id = p.vendor_id
       where p.held and p.status = 'scheduled'
      union all
      select 'high', initcap(replace(a.kind, '_', ' ')) || ' needs a second approver', 'approval',
             (select country_code from public.vendors where id = a.vendor_id), coalesce(a.reason, 'Over the approval threshold'),
             a.created_at + interval '1 day', a.amount_minor, 'approval_request', a.id, null
        from public.approval_requests a where a.status = 'pending'
      union all
      -- guarantee farming: a pool where more than one leaver started Poolr's price guarantee in 90 days
      select 'high', 'Pool ' || p.number || ' of ' || pr.name, 'guarantee_pattern', v.country_code,
             count(*) || ' leavers started the price guarantee in 90 days', null::timestamptz, 0::bigint, 'pool', p.id, null
        from private.audit_log a join public.pool_seats ps on ps.id::text = a.entity_id
        join public.pools p on p.id = ps.pool_id join public.products pr on pr.id = p.product_id
        join public.vendors v on v.id = pr.vendor_id
       where a.action = 'seat.left' and a.detail ->> 'replaced' = 'false' and a.at > now() - interval '90 days'
       group by p.id, p.number, pr.name, v.country_code having count(*) > 1
      union all
      -- resources posts to check
      select case when r.kind = 'sponsored' then 'medium' else 'low' end, r.title, 'resources_post', r.country_code,
             coalesce(r.ai_check ->> 'notes', 'Waiting for Claude''s check'), r.created_at + interval '2 days', 0,
             'resource_post', r.id, null
        from public.resource_posts r where r.status = 'pending'
    )
    select jsonb_build_object(
      'totals', jsonb_build_object(
        'overdue', (select count(*) from items where due < now() and (p_country_code is null or country_code = p_country_code)),
        'payments_on_hold', (select count(*) from items where type in ('payout_hold', 'approval')
                              and (p_country_code is null or country_code = p_country_code)),
        'open_disputes', (select count(*) from items where type in ('dispute', 'removal_request')
                           and (p_country_code is null or country_code = p_country_code)),
        'inspections_due_this_month', (select count(*) from public.inspections i join public.vendors v on v.id = i.vendor_id
                                        where i.status <> 'published' and (p_country_code is null or v.country_code = p_country_code)
                                          and coalesce(i.vendor_reply_due, i.period_to) < date_trunc('month', now()) + interval '1 month')),
      'items', coalesce((select jsonb_agg(to_jsonb(x) - 'rank' - 'assignee' order by x.rank, x.money_minor desc, x.due nulls last)
        from (select items.*, case risk when 'high' then 1 when 'medium' then 2 else 3 end as rank from items
               where (p_country_code is null or country_code = p_country_code)
                 and case coalesce(p_filter, 'all')
                       when 'disputes' then type in ('dispute', 'removal_request')
                       when 'vetting' then type = 'vetting'
                       when 'inspections' then type = 'inspection'
                       when 'mine' then assignee = auth.uid()
                       else true end
               order by rank, money_minor desc, due nulls last
               limit least(greatest(coalesce(p_limit, 100), 1), 500)) x), '[]')));
end $$;

-- ---------------------------------------------------------------------------
-- A5 Vendors and categories
-- ---------------------------------------------------------------------------
create or replace function public.admin_vendors(p_country_code char(2) default null, p_status public.vendor_status default 'approved')
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(x order by x.name) from (
    select v.id, coalesce(v.trading_name, v.business_name) as name, v.status, v.country_code,
           (select name from public.categories where id = v.category_id) as category,
           (select coalesce(jsonb_agg(distinct r.country_code), '[]') from public.products p
              join public.product_regions r on r.product_id = p.id where p.vendor_id = v.id) as countries,
           v.grade, v.score,
           (select count(*) from public.strikes s where s.vendor_id = v.id and s.active) as strikes,
           t.fee_bps, v.approved_at
      from public.vendors v left join public.vendor_terms t on t.vendor_id = v.id
     where v.status = coalesce(p_status, v.status) and (p_country_code is null or v.country_code = p_country_code)) x), '[]');
end $$;

create or replace function public.admin_categories(p_country_code char(2) default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(x order by x.sort, x.name) from (
    select c.id, c.name, c.sort, cc.code as country_code,
           s.max_vendors, coalesce(s.waitlist_open, true) as waitlist_open,
           (select count(*) from public.vendors v where v.category_id = c.id and v.country_code = cc.code and v.status = 'approved') as slots_used,
           (select count(*) from public.vendors v where v.category_id = c.id and v.country_code = cc.code
             and v.status in ('applying', 'vetting')) as waitlist,
           (select count(*) from public.search_events e where e.category_id = c.id and e.country_code = cc.code
             and e.created_at > now() - interval '30 days') as searches_30d,
           (select count(*) from public.pool_seats ps join public.pools p on p.id = ps.pool_id
              join public.products pr on pr.id = p.product_id join public.vendors v on v.id = pr.vendor_id
             where pr.category_id = c.id and v.country_code = cc.code and ps.status = 'pledged') as pledges_waiting
      from public.categories c cross join public.countries cc
      left join public.category_slots s on s.category_id = c.id and s.country_code = cc.code
     where p_country_code is null or cc.code = p_country_code) x), '[]');
end $$;

-- Demand with no vendor: searches that found nothing, most asked first.
create or replace function public.unmet_demand(p_country_code char(2) default null, p_days int default 30)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  return jsonb_build_object(
    'searches', coalesce((select jsonb_agg(x order by x.searches desc) from (
      select e.query, count(*) as searches, count(distinct e.user_id) as people, max(e.created_at) as last_at
        from public.search_events e
       where e.results = 0 and e.created_at > now() - make_interval(days => least(greatest(coalesce(p_days, 30), 1), 365))
         and (p_country_code is null or e.country_code = p_country_code)
       group by e.query order by count(*) desc limit 50) x), '[]'),
    'connect_leads', public.connect_demand(p_country_code));
end $$;

-- A6: this month's numbers. Sponsored posts aren't paid for yet (see decisions).
create or replace function public.resources_stats(p_country_code char(2) default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  return jsonb_build_object(
    'posts_published', (select count(*) from public.resource_posts where status = 'published'
                          and published_at >= date_trunc('month', now()) and (p_country_code is null or country_code = p_country_code)),
    'waiting', (select count(*) from public.resource_posts where status = 'pending'
                  and (p_country_code is null or country_code = p_country_code)),
    'sponsored_revenue_minor', null);
end $$;

-- ---------------------------------------------------------------------------
-- A7 Rules and countries: a change waits for a second admin, then applies.
-- ---------------------------------------------------------------------------
create or replace function public.request_rule_change(p_changes jsonb, p_reason text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare c jsonb; v_id uuid; v_old jsonb;
begin
  perform private.uid();
  if not private.is_staff('admin') then perform private.err('NOT_ALLOWED'); end if;
  perform private.require_recent_auth();
  if jsonb_typeof(p_changes) <> 'array' or jsonb_array_length(p_changes) not between 1 and 50 then perform private.err('INVALID_INPUT'); end if;
  if coalesce(btrim(p_reason), '') = '' or char_length(p_reason) > 1000 then perform private.err('INVALID_INPUT', 'Say why.'); end if;
  for c in select * from jsonb_array_elements(p_changes) loop
    select value into v_old from public.rules where key = c ->> 'key' and country_code is null;
    if v_old is null then perform private.err('NOT_FOUND', 'Unknown setting ' || coalesce(c ->> 'key', '')); end if;
    if c ? 'country_code' and c ->> 'country_code' is not null
       and not exists (select 1 from public.countries where code = c ->> 'country_code') then
      perform private.err('INVALID_INPUT', 'Unknown country');
    end if;
    if jsonb_typeof(c -> 'value') is distinct from jsonb_typeof(v_old) then
      perform private.err('INVALID_INPUT', 'Wrong kind of value for ' || (c ->> 'key'));
    end if;
    if jsonb_typeof(c -> 'value') = 'number' and (c ->> 'value')::numeric < 0 then
      perform private.err('INVALID_INPUT', 'Values can''t be negative');
    end if;
  end loop;
  insert into public.rule_change_requests (requested_by, changes, reason) values (auth.uid(), p_changes, btrim(p_reason))
  returning id into v_id;
  perform private.audit('rules.change_requested', 'rule_change_request', v_id::text, jsonb_build_object('changes', p_changes));
  insert into private.outbox (kind, payload) values ('staff.rule_change_requested', jsonb_build_object('request_id', v_id));
  return jsonb_build_object('request_id', v_id, 'status', 'pending');
end $$;

create or replace function public.decide_rule_change(p_request_id uuid, p_approve boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare r public.rule_change_requests; c jsonb; v_old jsonb;
begin
  perform private.uid();
  if not private.is_staff('admin') then perform private.err('NOT_ALLOWED'); end if;
  select * into r from public.rule_change_requests where id = p_request_id for update;
  if r.id is null then perform private.err('NOT_FOUND'); end if;
  if r.status <> 'pending' then perform private.err('WRONG_STATE'); end if;
  if r.requested_by = auth.uid() then perform private.err('NOT_ALLOWED', 'A second admin must approve.'); end if;
  perform private.require_seasoned_approver();
  perform private.require_recent_auth();
  if p_approve and r.kind = 'staff_role' then
    if (r.changes ->> 'user_id')::uuid = auth.uid() then perform private.err('NOT_ALLOWED', 'You can''t approve your own role.'); end if;
    insert into public.staff (user_id, role, display_name, active, role_changed_at)
    values ((r.changes ->> 'user_id')::uuid, (r.changes ->> 'role')::public.staff_role,
            coalesce(r.changes ->> 'display_name', 'Poolr staff'), true, now())
    on conflict (user_id) do update set role = excluded.role, active = true, role_changed_at = now(),
      display_name = coalesce(r.changes ->> 'display_name', public.staff.display_name);
    perform private.audit('staff.set', 'staff', r.changes ->> 'user_id',
                          jsonb_build_object('role', r.changes ->> 'role', 'active', true, 'request_id', r.id));
  elsif p_approve then
    for c in select * from jsonb_array_elements(r.changes) loop
      select value into v_old from public.rules where key = c ->> 'key' and country_code is not distinct from (c ->> 'country_code');
      insert into public.rules (key, country_code, value, description)
      values (c ->> 'key', c ->> 'country_code', c -> 'value',
              (select description from public.rules where key = c ->> 'key' and country_code is null))
      on conflict on constraint rules_unique do update set value = excluded.value, updated_at = now();
      perform private.audit('rules.changed', 'rule', (c ->> 'key') || coalesce(':' || (c ->> 'country_code'), ''),
                            jsonb_build_object('old', v_old, 'new', c -> 'value', 'request_id', r.id, 'requested_by', r.requested_by));
    end loop;
  end if;
  update public.rule_change_requests set status = case when p_approve then 'approved' else 'rejected' end,
         decided_by = auth.uid(), decided_at = now() where id = r.id;
  perform private.audit(case when p_approve then 'rules.change_approved' else 'rules.change_rejected' end,
                        'rule_change_request', r.id::text);
  return jsonb_build_object('status', case when p_approve then 'approved' else 'rejected' end);
end $$;

-- Change log for A7: applied rule changes with who asked and who approved.
create or replace function public.rule_change_log(p_limit int default 100)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff('admin') then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(x order by x.at desc) from (
    select a.at, a.entity_id as setting, a.detail -> 'old' as old_value, a.detail -> 'new' as new_value,
           (select display_name from public.staff where user_id = (a.detail ->> 'requested_by')::uuid) as requested_by,
           (select display_name from public.staff where user_id = a.actor) as approved_by
      from private.audit_log a where a.action = 'rules.changed'
     order by a.at desc limit least(greatest(coalesce(p_limit, 100), 1), 500)) x), '[]');
end $$;

-- ---------------------------------------------------------------------------
-- Staff roles and the audit log
-- ---------------------------------------------------------------------------
create or replace function public.set_staff(p_user_id uuid, p_role public.staff_role, p_active boolean, p_display_name text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare c public.staff; v_id uuid; v_active boolean := coalesce(p_active, true);
begin
  perform private.uid();
  if not private.is_staff('admin') then perform private.err('NOT_ALLOWED'); end if;
  perform private.require_recent_auth();
  if not exists (select 1 from auth.users where id = p_user_id) then perform private.err('NOT_FOUND'); end if;
  select * into c from public.staff where user_id = p_user_id;
  -- Adding anyone as staff, switching someone back on, or raising a role needs a second admin.
  if v_active and (c.user_id is null or not c.active or private.staff_rank(p_role) > private.staff_rank(c.role)) then
    if p_user_id = auth.uid() then perform private.err('NOT_ALLOWED', 'You can''t raise your own role.'); end if;
    insert into public.rule_change_requests (requested_by, kind, changes, reason)
    values (auth.uid(), 'staff_role', jsonb_build_object('user_id', p_user_id, 'role', p_role,
            'display_name', nullif(btrim(p_display_name), '')), 'Staff role: ' || p_role)
    returning id into v_id;
    perform private.audit('staff.role_requested', 'staff', p_user_id::text, jsonb_build_object('role', p_role, 'request_id', v_id));
    insert into private.outbox (kind, payload) values ('staff.rule_change_requested', jsonb_build_object('request_id', v_id));
    return jsonb_build_object('ok', true, 'status', 'pending', 'request_id', v_id);
  end if;
  -- Lowering a role, switching someone off and renaming apply at once.
  insert into public.staff (user_id, role, display_name, active, role_changed_at)
  values (p_user_id, p_role, coalesce(nullif(btrim(p_display_name), ''), 'Poolr staff'), v_active, now())
  on conflict (user_id) do update set role = excluded.role, active = excluded.active,
    role_changed_at = case when excluded.active and not public.staff.active then now() else public.staff.role_changed_at end,
    display_name = coalesce(nullif(btrim(p_display_name), ''), public.staff.display_name);
  if not exists (select 1 from public.staff where role = 'admin' and active) then
    perform private.err('WRONG_STATE', 'Poolr must keep at least one active admin.');
  end if;
  perform private.audit('staff.set', 'staff', p_user_id::text, jsonb_build_object('role', p_role, 'active', v_active));
  return jsonb_build_object('ok', true, 'status', 'applied');
end $$;

create or replace function public.audit_log(p_before timestamptz default null, p_entity text default null, p_limit int default 100)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff('admin') then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(x order by x.at desc) from (
    select a.id, a.at, a.action, a.entity, a.entity_id, a.detail,
           coalesce((select display_name from public.staff where user_id = a.actor),
                    case when a.actor is null then 'System' else 'Member' end) as actor
      from private.audit_log a
     where (p_before is null or a.at < p_before) and (p_entity is null or a.entity = p_entity)
     order by a.at desc limit least(greatest(coalesce(p_limit, 100), 1), 500)) x), '[]');
end $$;

-- Deciding a refund also needs staff who have been in their role 24 hours.
create or replace function public.decide_dispute(p_dispute_id uuid, p_outcome public.dispute_outcome, p_fix public.dispute_fix,
  p_refund_minor bigint, p_give_strike boolean, p_note text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare d public.disputes; v_note text; v_refunded bigint := 0; v_strikes int;
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  if coalesce(p_refund_minor, 0) > 0 then                   -- new staff can't originate money
    perform private.require_seasoned_approver();
    perform private.staff_money_action();
  end if;
  select * into d from public.disputes where id = p_dispute_id for update;
  if d.id is null then perform private.err('NOT_FOUND'); end if;
  if private.is_vendor_member(d.vendor_id) or private.is_business_member(d.business_id) then
    perform private.err('NOT_ALLOWED', 'You are involved in this case.');
  end if;
  if d.status <> 'escalated' then perform private.err('WRONG_STATE'); end if;
  v_note := private.check_dispute_text(p_note, 2000);
  if p_outcome = 'not_upheld' and (coalesce(p_refund_minor, 0) > 0 or p_give_strike or p_fix is not null) then
    perform private.err('INVALID_INPUT', 'Not upheld means no refund, fix or strike.');
  end if;
  if coalesce(p_refund_minor, 0) < 0 or coalesce(p_refund_minor, 0) > private.dispute_refundable(d.id) then
    perform private.err('INVALID_INPUT', 'The refund can''t be more than the money on hold.');
  end if;
  if d.kind = 'vendor_removal' and (coalesce(p_refund_minor, 0) > 0 or p_give_strike) then
    perform private.err('INVALID_INPUT', 'A removal request has no refund or strike.');
  end if;

  if d.kind = 'member_problem' and p_outcome <> 'not_upheld' then
    v_refunded := private.dispute_refund(d.id, coalesce(p_refund_minor, 0), left('Poolr decision: ' || v_note, 300));
    if p_fix = 'leave_free' then perform private.leave_for_cause(d.seat_id); end if;
  elsif d.kind = 'vendor_removal' and p_outcome = 'upheld' then
    -- With cause: the member is treated as a leaver, then marked removed.
    perform private.seat_leaves(d.seat_id, false);
    update public.pool_seats set status = 'removed' where id = d.seat_id;
  end if;
  update public.disputes set status = 'decided', outcome = p_outcome, decided_fix = p_fix, refund_minor = v_refunded,
         strike_given = coalesce(p_give_strike, false) and p_outcome <> 'not_upheld', decision_note = v_note,
         decided_by = auth.uid(), decided_at = now()
   where id = d.id;
  if coalesce(p_give_strike, false) and p_outcome <> 'not_upheld' then v_strikes := private.give_strike(d.id); end if;
  perform private.release_dispute_holds(d.id);
  perform private.dispute_event(d.id, 'staff', v_note);
  perform private.notify('dispute.decided', d.business_id, jsonb_build_object('dispute_id', d.id, 'outcome', p_outcome));
  perform private.notify('dispute.decided', null, jsonb_build_object('dispute_id', d.id, 'outcome', p_outcome), null, d.vendor_id);
  perform private.audit('dispute.decide', 'dispute', d.id::text,
    jsonb_build_object('outcome', p_outcome, 'refund_minor', v_refunded, 'strike', v_strikes));
  return jsonb_build_object('status', 'decided', 'outcome', p_outcome, 'refund_minor', v_refunded, 'strikes', v_strikes);
end $$;

-- Second approvals (C4) also need a seasoned approver.
create or replace function public.decide_approval(p_request_id uuid, p_approve boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare r public.approval_requests; v_dispute uuid;
begin
  perform private.uid();
  if not private.is_staff('finance') then perform private.err('NOT_ALLOWED'); end if;
  select * into r from public.approval_requests where id = p_request_id for update;
  if not found or r.status <> 'pending' then perform private.err('WRONG_STATE'); end if;
  if r.requested_by = auth.uid() then perform private.err('SECOND_ADMIN_REQUIRED', 'Someone else must approve this.'); end if;
  perform private.require_seasoned_approver();
  perform private.staff_money_action();
  if r.vendor_id is not null and private.is_vendor_member(r.vendor_id) then perform private.err('NOT_ALLOWED'); end if;
  update public.approval_requests set status = case when p_approve then 'approved' else 'rejected' end,
         decided_by = auth.uid(), decided_at = now() where id = r.id;
  if r.kind = 'refund' then
    update public.refunds set status = case when p_approve then 'pending' else 'rejected' end
     where id = r.target_id and status = 'awaiting_approval'
     returning dispute_id into v_dispute;
    if p_approve then
      perform private.apply_refund_effects(r.target_id);
    elsif v_dispute is not null then
      perform private.dispute_event(v_dispute, 'system', 'A refund on this case was not approved.');
      perform private.sync_dispute_refund(v_dispute);
    end if;
  elsif p_approve then
    update public.payouts set held = false, hold_reason = null where id = r.target_id and status = 'scheduled';
  end if;
  perform private.audit('approval.decide', r.kind, r.target_id::text, jsonb_build_object('approve', p_approve, 'amount_minor', r.amount_minor));
  return jsonb_build_object('status', case when p_approve then 'approved' else 'rejected' end);
end $$;


-- Releasing a payout is a money decision too.
create or replace function public.release_payout(p_payout_id uuid, p_reason text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_vendor uuid;
begin
  perform private.uid();
  select vendor_id into v_vendor from public.payouts where id = p_payout_id;
  if not private.is_staff('finance') or private.is_vendor_member(v_vendor) then perform private.err('NOT_ALLOWED'); end if;
  perform private.staff_money_action();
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

-- Tell every staff member (email always on) about staff and rule requests,
-- second approvals and staff new-device sign-ins, so a taken-over account
-- shows up in other people's inboxes.
create or replace function private.alert_staff() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_table_name = 'approval_requests' then
    insert into private.outbox (kind, payload)
    values ('staff.approval_requested', jsonb_build_object('request_id', new.id, 'kind', new.kind, 'amount_minor', new.amount_minor,
            'currency', new.currency, 'requested_by', (select display_name from public.staff where user_id = new.requested_by)));
  elsif new.kind = 'security.new_device_sign_in' and new.user_id is not null
        and exists (select 1 from public.staff where user_id = new.user_id and active) then
    insert into private.outbox (kind, payload)
    values ('staff.new_device_sign_in', jsonb_build_object('staff', (select display_name from public.staff where user_id = new.user_id)));
  end if;
  return null;
end $$;
create trigger approval_requests_alert after insert on public.approval_requests
  for each row execute function private.alert_staff();
create trigger outbox_staff_device_alert after insert on private.outbox
  for each row when (new.kind = 'security.new_device_sign_in') execute function private.alert_staff();

-- Staff alerts are always emailed, like money and security messages.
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
         u.category in ('money', 'account', 'staff') or coalesce(p.push, true),
         u.category in ('money', 'account', 'staff') or coalesce(p.email, u.category <> 'pools'),
         (select coalesce(array_agg(t.token), '{}') from private.push_tokens t where t.user_id = u.user_id)
    from u join auth.users au on au.id = u.user_id
    left join public.notification_prefs p on p.user_id = u.user_id and p.kind = u.kind;
$$;

-- Searches keep who searched for 90 days only (scheduled daily).
create or replace function private.forget_search_users() returns int
language sql security definer set search_path = '' as $$
  with u as (update public.search_events set user_id = null where user_id is not null and created_at < now() - interval '90 days' returning 1)
  select count(*)::int from u;
$$;
revoke all on function private.forget_search_users() from public;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array[
    'record_search(text,int,uuid,char)', 'risk_queue(char,text,int)', 'admin_vendors(char,public.vendor_status)',
    'admin_categories(char)', 'unmet_demand(char,int)', 'resources_stats(char)', 'request_rule_change(jsonb,text)',
    'decide_rule_change(uuid,boolean)', 'rule_change_log(int)', 'set_staff(uuid,public.staff_role,boolean,text)',
    'audit_log(timestamptz,text,int)'
  ] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
