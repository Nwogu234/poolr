-- Vendor portal follow-ups found while wiring the portal (contract-gaps-wiring.md items 1, 4 and 7).

-- 1. The dashboard tip reads the inspector's points for each area (area_scores holds objects).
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

-- 4. Disputes list: a short title, what the member asked for, currency, and the most that can be refunded.
create or replace function public.vendor_disputes(p_vendor_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.require_vendor_member(p_vendor_id);
  return coalesce((select jsonb_agg(jsonb_build_object(
      'dispute_id', d.id, 'case_number', d.case_number, 'kind', d.kind, 'status', d.status, 'category', d.category,
      'business_name', b.name, 'pool_id', d.pool_id, 'pool_label', private.pool_label(d.pool_id), 'product_name', pr.name,
      'created_at', d.created_at, 'vendor_reply_due', d.vendor_reply_due, 'decide_by', d.decide_by, 'outcome', d.outcome,
      'held_minor', (select coalesce(sum(c.vendor_minor), 0) from public.charges c where c.id = any (d.held_charge_ids)),
      'title', left(d.details, 80), 'wanted_fix', d.wanted_fix,
      'currency', (select c.currency from public.charges c where c.id = any (d.held_charge_ids) limit 1),
      'refundable_minor', private.dispute_refundable(d.id))
      order by d.created_at desc)
    from public.disputes d join public.businesses b on b.id = d.business_id
    left join public.pools p on p.id = d.pool_id left join public.products pr on pr.id = p.product_id
   where d.vendor_id = p_vendor_id), '[]'::jsonb);
end $$;

-- 7. Vendors hear about member questions (pool.question) and paid payouts (payout.paid).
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
  -- A member's question goes to the vendor's team.
  if coalesce(p_question, false) and p_parent is null and not p_vendor and not p_poolr then
    perform private.notify('pool.question', null, jsonb_build_object('pool_id', p_pool, 'comment_id', v_id), null,
                           (select pr.vendor_id from public.pools p join public.products pr on pr.id = p.product_id where p.id = p_pool));
  end if;
  return jsonb_build_object('comment_id', v_id);
end $$;

create or replace function private.payout_result(p_payout uuid, p_ok boolean, p_transfer text, p_error text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare v public.payouts;
begin
  insert into private.payout_refs (payout_id, stripe_transfer_id, last_error) values (p_payout, p_transfer, p_error)
  on conflict (payout_id) do update set stripe_transfer_id = coalesce(excluded.stripe_transfer_id, private.payout_refs.stripe_transfer_id),
                                        last_error = excluded.last_error;
  update public.payouts set status = case when p_ok then 'paid'::public.payout_status else 'failed'::public.payout_status end,
         paid_at = case when p_ok then now() end
   where id = p_payout and status = 'sent'
  returning * into v;
  if p_ok and v.id is not null then
    perform private.notify('payout.paid', null, jsonb_build_object('payout_id', v.id, 'amount_minor', v.amount_minor,
                           'currency', v.currency), null, v.vendor_id);
  end if;
end $$;

-- Payout notices (amounts) reach only the vendor's owner and finance people, like the payout screens.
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
           and (o.kind !~ '^payout' or vm.role in ('owner', 'finance'))  -- payout figures: owner and finance only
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
