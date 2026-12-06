-- Vendor portal gaps found while wiring (contract-gaps-wiring.md): payouts
-- screen details, dashboard counts, pool leave dates, inspector name.

-- 6. Payouts: bank check state and holder, strike count, hold reasons,
-- a real description, setup confirmed date, and money sent on to the bank.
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
    'bank', jsonb_build_object('bank_name', a.bank_name, 'last4', a.bank_last4, 'holder_name', a.bank_holder_name,
              'name_matches', a.bank_name_matches, 'id_verified', a.identity_verified_at is not null,
              'cop_status', coalesce(private.bank_check_state(p_vendor_id) ->> 'status', 'no_bank')),
    'strike_count', coalesce(t.strike_count, 0),
    -- Money moving from the vendor's Poolr (Stripe) balance to their bank.
    'bank_payouts', coalesce((select jsonb_agg(jsonb_build_object('date', bp.created_at, 'amount_minor', bp.amount_minor,
                       'currency', bp.currency, 'status', bp.status) order by bp.created_at desc)
                     from (select * from private.bank_payouts where vendor_id = p_vendor_id and stripe_payout_id is not null
                            order by created_at desc limit 20) bp), '[]'),
    'held_until_delivery', (select jsonb_build_object('amount_minor', coalesce(sum(c.vendor_minor), 0),
        'items', coalesce(jsonb_agg(jsonb_build_object('seat_id', s.id, 'pool_id', s.pool_id, 'pool_label', private.pool_label(s.pool_id),
                   'business_name', b.name, 'joined_at', s.pledged_at,
                   'setup_due_at', case when s.activated_at is not null then private.setup_due_at(s.activated_at) end,
                   'setup_confirmed_at', s.setup_confirmed_at,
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
        select jsonb_build_object('payout_id', po.id, 'date', po.scheduled_for, 'description', case when count(distinct c.pool_id) = 0 then 'Payout'
                                                    else 'Payout · ' || count(distinct c.pool_id) || case when count(distinct c.pool_id) = 1
                                                         then ' pool' else ' pools' end end,
                 'members_paid_minor', coalesce(sum(c.amount_minor), 0), 'fee_minor', coalesce(sum(c.fee_minor), 0),
                 'fee_pct', round(100.0 * sum(c.fee_minor) / nullif(sum(c.amount_minor), 0), 1),
                 'reserve_minor', po.reserve_minor, 'you_receive_minor', po.amount_minor,
                 'currency', po.currency, 'status', po.status, 'held', po.held,
                 'hold_reason', case when po.held then coalesce(po.hold_reason, 'Held by Poolr') end) as r
          from public.payouts po left join public.payout_items i on i.payout_id = po.id
          left join public.charges c on c.id = i.charge_id
         where po.vendor_id = p_vendor_id
         group by po.id order by po.scheduled_for desc limit 100) y), '[]'));
end $$;

-- 3. Dashboard: pool and business counts; to-dos name the business, pool and when it was asked.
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
   order by w.value::int - coalesce((i.area_scores -> w.key ->> 'inspector')::int, (i.area_scores -> w.key ->> 'ai')::int, 0) desc limit 1;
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
                 'title', 'Question in ' || private.pool_label(c.pool_id), 'due_at', c.created_at + interval '1 day',
                 'business_name', (select b2.name from public.businesses b2 where b2.id = c.business_id),
                 'pool_label', private.pool_label(c.pool_id), 'asked_at', c.created_at) as x
          from public.pool_comments c join public.pools p on p.id = c.pool_id join public.products pr on pr.id = p.product_id
         where pr.vendor_id = p_vendor_id and c.is_question and c.answered_at is null and c.deleted_at is null
        union all
        select jsonb_build_object('kind', 'confirm_setup', 'seat_id', s.id, 'pool_id', s.pool_id,
                 'title', 'Set up ' || b.name || ' (' || private.pool_label(s.pool_id) || ')',
                 'due_at', private.setup_due_at(s.activated_at), 'business_name', b.name,
                 'pool_label', private.pool_label(s.pool_id), 'asked_at', s.activated_at,
                 'amount_minor', case when v_money then (select sum(ch.vendor_minor) from public.charges ch where ch.seat_id = s.id and ch.status = 'succeeded') end)
          from public.pool_seats s join public.products pr on pr.id = s.product_id join public.businesses b on b.id = s.business_id
         where pr.vendor_id = p_vendor_id and s.status in ('active', 'notice') and s.setup_confirmed_at is null and s.received_at is null
        union all
        select jsonb_build_object('kind', 'dispute', 'dispute_id', d.id, 'pool_id', d.pool_id,
                 'title', 'Problem report #' || d.case_number, 'due_at', d.vendor_reply_due,
                 'amount_minor', case when v_money then (select sum(ch.vendor_minor) from public.charges ch where ch.id = any (d.held_charge_ids)) end)
          from public.disputes d where d.vendor_id = p_vendor_id and d.status = 'open'
        limit 50) y), '[]'),
    'member_quotes', private.member_quotes(p_vendor_id),
    'pool_count', (select count(*) from public.pools p join public.products pr on pr.id = p.product_id
                    where pr.vendor_id = p_vendor_id and p.status in ('forming', 'live')),
    'business_count', (select count(distinct s.business_id) from public.pool_seats s join public.products pr on pr.id = s.product_id
                        where pr.vendor_id = p_vendor_id and s.status in ('pledged', 'active', 'notice')));
end $$;

-- 5. Pool members show when a leaver's notice ends.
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
      'status', s.status, 'joined_at', s.pledged_at, 'leaves_at', s.leaves_at, 'is_mine', private.is_business_member(s.business_id),
      'started_at', case when v_vendor_view then s.activated_at end,
      'setup_due_at', case when v_vendor_view and s.activated_at is not null then private.setup_due_at(s.activated_at) end,
      'setup_confirmed_at', case when v_vendor_view then s.setup_confirmed_at end,
      'received_at', case when v_vendor_view then s.received_at end)
      order by s.pledged_at)
    from public.pool_seats s join public.businesses b on b.id = s.business_id
    left join public.profiles pf on pf.id = s.joined_by
    where s.pool_id = p_pool_id and s.status in ('pledged', 'active', 'notice')), '[]'::jsonb);
end $$;

-- 2. Published reports name the inspector (staff display name), as the report board shows.
create or replace function public.inspection_report(p_vendor_id uuid, p_quarter text default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare i public.inspections;
begin
  select * into i from public.inspections
   where vendor_id = p_vendor_id and status = 'published' and (p_quarter is null or quarter = p_quarter)
   order by published_at desc limit 1;
  if i.id is null then perform private.err('NOT_FOUND'); end if;
  return jsonb_build_object(
    'vendor_id', i.vendor_id, 'quarter', i.quarter, 'published_at', i.published_at, 'next_due', i.next_due,
    'inspector_name', (select s.display_name from public.staff s where s.user_id = i.inspector_id),  -- as on the report board
    'score', i.score, 'grade', i.grade, 'summary', i.summary, 'strengths', to_jsonb(i.strengths),
    'improvements', to_jsonb(i.improvements), 'report_md', i.report_md,
    'areas', (select jsonb_object_agg(k, jsonb_build_object('weight', v -> 'weight', 'score', v -> 'inspector', 'evidence', v -> 'evidence'))
                from jsonb_each(i.area_scores) as x (k, v)),
    'vendor_reply', case when i.vendor_reply_public then i.vendor_reply end,
    'past', coalesce((select jsonb_agg(jsonb_build_object('quarter', quarter, 'grade', grade, 'score', score) order by published_at desc)
                        from public.inspections where vendor_id = p_vendor_id and status = 'published' and id <> i.id), '[]'));
end $$;

-- Audit rows written by edge functions on behalf of a signed-in person carry
-- that person as the actor (Gilfoyle): searches by actor find them.
create or replace function private.audit_for(p_actor uuid, p_action text, p_entity text, p_entity_id text, p_detail jsonb default '{}')
returns void language sql security definer set search_path = '' as $$
  insert into private.audit_log (actor, action, entity, entity_id, detail)
  values (p_actor, p_action, p_entity, p_entity_id, coalesce(p_detail, '{}') || jsonb_build_object('via', 'edge_function'));
$$;
revoke all on function private.audit_for(uuid,text,text,text,jsonb) from public, anon, authenticated;
grant execute on function private.audit_for(uuid,text,text,text,jsonb) to service_role;

-- The bank-check number audit names the vendor owner who saved it.
drop function private.store_bank_check_number(uuid, text, text, text);
create or replace function private.store_bank_check_number(p_vendor_id uuid, p_fingerprint text, p_sort_code text,
  p_account_number text, p_actor uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v_current text;
begin
  if p_sort_code !~ '^[0-9]{6}$' or p_account_number !~ '^[0-9]{8}$' then perform private.err('INVALID_INPUT'); end if;
  select bank_fingerprint into v_current from private.vendor_payment_accounts where vendor_id = p_vendor_id for update;
  if v_current is distinct from p_fingerprint then perform private.err('BANK_CHANGED'); end if;
  perform private.drop_bank_check_number(p_vendor_id);
  insert into private.vendor_bank_check_numbers (vendor_id, fingerprint, vault_secret_id)
  values (p_vendor_id, p_fingerprint,
          vault.create_secret(p_sort_code || ' ' || p_account_number, 'vendor_bank_check_' || p_vendor_id || '_' || gen_random_uuid(),
                              'Vendor bank number for Confirmation of Payee'));
  perform private.audit_for(p_actor, 'vendor.bank_check_number_saved', 'vendor', p_vendor_id::text);
end $$;
revoke all on function private.store_bank_check_number(uuid,text,text,text,uuid) from public, anon, authenticated;
grant execute on function private.store_bank_check_number(uuid,text,text,text,uuid) to service_role;

-- One schedule-reset alert per vendor per 10 minutes (a reset can fire account.updated again).
create or replace function private.payout_schedule_reset(p_stripe_account text, p_was text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_vendor uuid;
begin
  select vendor_id into v_vendor from private.vendor_payment_accounts where stripe_account_id = p_stripe_account;
  if exists (select 1 from private.audit_log where action = 'vendor.payout_schedule_reset' and entity_id = v_vendor::text
              and at > now() - interval '10 minutes') then
    return;
  end if;
  perform private.alert_admins('staff.payout_schedule_reset', jsonb_build_object('vendor_id', v_vendor, 'was', left(p_was, 20)));
  perform private.audit_as('stripe', 'vendor.payout_schedule_reset', 'vendor', v_vendor::text, jsonb_build_object('was', left(p_was, 20)));
end $$;
