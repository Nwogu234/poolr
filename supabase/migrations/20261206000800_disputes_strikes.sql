-- Dispute Lab: problem reports, vendor responses, Poolr decisions, refunds from
-- held money, vendor strikes and penalties, member removal requests, and
-- private member feedback. Boards: Report a problem, Problems and disputes,
-- vendor Disputes, admin Dispute decision.

insert into public.rules (key, value, description) values
  ('dispute.member_daily_reports',  '5',   'Problem reports a person can open per day'),
  ('dispute.report_after_leaving_days', '90', 'Days after leaving that a member can still report a problem'),
  ('dispute.upheld_rate_months',    '12',  'Window for a vendor''s upheld rate')
on conflict on constraint rules_unique do nothing;

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------
create table public.disputes (
  id uuid primary key default gen_random_uuid(),
  case_number bigint generated always as identity (start with 2001) unique,
  kind text not null default 'member_problem' check (kind in ('member_problem', 'vendor_removal')),
  seat_id uuid not null references public.pool_seats (id),
  pool_id uuid not null references public.pools (id),
  vendor_id uuid not null references public.vendors (id),
  business_id uuid not null references public.businesses (id),
  opened_by uuid not null references auth.users (id),
  category public.dispute_category not null,
  details text not null check (char_length(details) between 1 and 4000),
  wanted_fix public.dispute_fix,
  evidence text[] not null default '{}',
  status public.dispute_status not null default 'open',
  vendor_reply_due timestamptz,
  escalate_at timestamptz,
  decide_by timestamptz,
  vendor_replied_at timestamptz,
  vendor_offer text check (char_length(vendor_offer) <= 2000),
  vendor_offer_fix public.dispute_fix,
  vendor_offer_refund_minor bigint check (vendor_offer_refund_minor >= 0),
  held_charge_ids uuid[] not null default '{}',
  resolved_by_vendor boolean not null default false,
  outcome public.dispute_outcome,
  decided_fix public.dispute_fix,
  refund_minor bigint not null default 0 check (refund_minor >= 0),
  strike_given boolean not null default false,
  decision_note text check (char_length(decision_note) <= 2000),
  decided_by uuid references auth.users (id),
  decided_at timestamptz,
  created_at timestamptz not null default now()
);
create index disputes_vendor on public.disputes (vendor_id, created_at desc);
create index disputes_business on public.disputes (business_id, created_at desc);
create unique index disputes_one_open_per_seat on public.disputes (seat_id, kind)
  where status in ('open', 'vendor_replied', 'escalated');

create table public.dispute_events (
  id bigint generated always as identity primary key,
  dispute_id uuid not null references public.disputes (id) on delete cascade,
  actor_role text not null check (actor_role in ('member', 'vendor', 'staff', 'system', 'ai')),
  author_id uuid references auth.users (id),
  body text not null check (char_length(body) between 1 and 4000),
  evidence text[] not null default '{}',
  created_at timestamptz not null default now()
);
create index dispute_events_dispute on public.dispute_events (dispute_id, id);

create table public.strikes (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references public.vendors (id),
  dispute_id uuid not null unique references public.disputes (id),
  given_at timestamptz not null default now(),
  expires_at timestamptz not null,
  active boolean not null default true
);
create index strikes_vendor on public.strikes (vendor_id) where active;

-- Private feedback: vendors never see individual rows (double-blind).
create table public.member_feedback (
  seat_id uuid primary key references public.pool_seats (id),
  vendor_id uuid not null references public.vendors (id),
  user_id uuid not null references auth.users (id),
  ratings jsonb not null,
  comment text check (char_length(comment) <= 2000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Refunds remember their case, and the vendor-side effects are applied only
-- once a refund is cleared to go (pending), never while awaiting approval.
alter table public.refunds add column dispute_id uuid references public.disputes (id);
alter table public.refunds add column vendor_part_minor bigint;
alter table public.refunds add column effects_applied_at timestamptz;

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
-- Add working days (Monday to Friday). Bank holidays are not counted yet.
create or replace function private.add_working_days(p_from timestamptz, p_days int) returns timestamptz
language plpgsql immutable set search_path = '' as $$
declare v timestamptz := p_from; n int := 0;
begin
  while n < p_days loop
    v := v + interval '1 day';
    if extract(isodow from v) < 6 then n := n + 1; end if;
  end loop;
  return v;
end $$;

create or replace function private.can_see_dispute(p_dispute uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.disputes d where d.id = p_dispute and (
    private.is_business_member(d.business_id, '{owner,can_join}') or private.is_vendor_member(d.vendor_id) or private.is_staff()));
$$;
grant execute on function private.can_see_dispute(uuid) to authenticated, service_role;

-- Evidence lives in the private "evidence" storage bucket under the uploader's
-- user id; only paths the caller uploaded are accepted.
create or replace function private.check_evidence(p_paths text[]) returns text[]
language plpgsql stable set search_path = '' as $$
declare p text;
begin
  if p_paths is null then return '{}'; end if;
  if cardinality(p_paths) > 10 then perform private.err('INVALID_INPUT', 'Up to 10 files.'); end if;
  foreach p in array p_paths loop
    if p !~ ('^' || auth.uid()::text || '/[A-Za-z0-9._-]{1,120}$') or p ~ '\.\.' then
      perform private.err('INVALID_INPUT', 'That file was not uploaded by you.');
    end if;
  end loop;
  return p_paths;
end $$;

create or replace function private.check_dispute_text(p_body text, p_max int default 4000) returns text
language plpgsql set search_path = '' as $$
declare v text := btrim(coalesce(p_body, ''));
begin
  if v = '' or char_length(v) > p_max then perform private.err('INVALID_INPUT', 'Please add some detail.'); end if;
  if private.has_payment_details(v) then
    perform private.err('COMMENT_HAS_PAYMENT_DETAILS', 'Please don''t share card or bank details here.');
  end if;
  return v;
end $$;

create or replace function private.dispute_event(p_dispute uuid, p_role text, p_body text, p_evidence text[] default '{}')
returns void language sql security definer set search_path = '' as $$
  insert into public.dispute_events (dispute_id, actor_role, author_id, body, evidence)
  values (p_dispute, p_role, case when p_role in ('member', 'vendor', 'staff') then auth.uid() end, p_body, coalesce(p_evidence, '{}'));
$$;

-- Money still held for this dispute that could go back to the member.
create or replace function private.dispute_refundable(p_dispute uuid) returns bigint
language sql stable security definer set search_path = '' as $$
  select coalesce(sum(c.amount_minor - coalesce((select sum(f.amount_minor) from public.refunds f
                                                  where f.charge_id = c.id and f.status not in ('rejected', 'failed')), 0)), 0)
    from public.disputes d join public.charges c on c.id = any (d.held_charge_ids)
   where d.id = p_dispute;
$$;

-- Vendor-side effects of a dispute refund, applied once it is pending: the
-- vendor bears it up to its share of the charge, from the scheduled payout if
-- the money has not left, otherwise from its reserve (a negative reserve comes
-- off the next payout). Poolr bears any part above the vendor's share.
create or replace function private.apply_refund_effects(p_refund uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare f public.refunds; c public.charges; v_paid_out boolean; v_part bigint; v_total bigint;
begin
  select * into f from public.refunds where id = p_refund for update;
  if f.id is null or f.status <> 'pending' or f.effects_applied_at is not null or f.dispute_id is null then return; end if;
  select * into c from public.charges where id = f.charge_id for update;
  v_paid_out := exists (select 1 from public.payout_items i join public.payouts p on p.id = i.payout_id
                        where i.charge_id = c.id and p.status <> 'scheduled');
  v_part := least(f.amount_minor, greatest(c.vendor_minor - coalesce((select sum(vendor_part_minor) from public.refunds
                                                  where charge_id = c.id and effects_applied_at is not null), 0), 0));
  if v_paid_out then
    insert into public.ledger_entries (account, vendor_id, pool_id, amount_minor, currency, reason, charge_id)
    values ('vendor_reserve', c.vendor_id, c.pool_id, -v_part, c.currency, 'dispute refund', c.id);
  else
    update public.payout_items set vendor_minor = greatest(vendor_minor - v_part, 0) where charge_id = c.id;
    update public.payouts p set gross_minor = greatest(p.gross_minor - v_part, 0), amount_minor = greatest(p.amount_minor - v_part, 0)
     where p.id = (select payout_id from public.payout_items where charge_id = c.id) and p.status = 'scheduled';
  end if;
  update public.refunds set source = case when v_paid_out then 'vendor_reserve' else 'vendor_payout' end,
         vendor_part_minor = v_part, effects_applied_at = now() where id = f.id;
  select coalesce(sum(amount_minor), 0) into v_total from public.refunds where charge_id = c.id and status in ('pending', 'sent');
  update public.charges set status = case when v_total >= c.amount_minor then 'refunded' else 'partially_refunded' end::public.charge_status
   where id = c.id;
  perform private.sync_dispute_refund(f.dispute_id);
end $$;

-- disputes.refund_minor counts only refunds cleared to go.
create or replace function private.sync_dispute_refund(p_dispute uuid) returns void
language sql security definer set search_path = '' as $$
  update public.disputes set refund_minor = coalesce((select sum(amount_minor) from public.refunds
                                                       where dispute_id = p_dispute and status in ('pending', 'sent')), 0)
   where id = p_dispute;
$$;

-- Refund up to p_amount from the held charges (newest first). Returns the
-- amount cleared now; any part over the C4 threshold waits for a second person.
create or replace function private.dispute_refund(p_dispute uuid, p_amount bigint, p_reason text) returns bigint
language plpgsql security definer set search_path = '' as $$
declare c record; v_left bigint := p_amount; v_take bigint; v_id uuid; v_awaiting boolean := false;
begin
  if p_amount <= 0 then return 0; end if;
  for c in
    select ch.id, ch.business_id, ch.amount_minor - coalesce((select sum(f.amount_minor) from public.refunds f
                                              where f.charge_id = ch.id and f.status not in ('rejected', 'failed')), 0) as refundable
      from public.disputes d join public.charges ch on ch.id = any (d.held_charge_ids)
     where d.id = p_dispute order by ch.created_at desc for update of ch
  loop
    exit when v_left <= 0;
    v_take := least(v_left, c.refundable);
    continue when v_take <= 0;
    insert into public.refunds (charge_id, business_id, amount_minor, source, reason, requested_by, dispute_id)
    values (c.id, c.business_id, v_take, 'vendor_payout', left(p_reason, 300), auth.uid(), p_dispute)
    returning id into v_id;
    if (select status from public.refunds where id = v_id) = 'pending' then
      perform private.apply_refund_effects(v_id);
    else
      v_awaiting := true;
    end if;
    v_left := v_left - v_take;
  end loop;
  if v_awaiting then
    perform private.dispute_event(p_dispute, 'system', 'The refund is waiting for a second Poolr approver.');
  end if;
  perform private.sync_dispute_refund(p_dispute);
  return (select refund_minor from public.disputes where id = p_dispute);
end $$;

create or replace function private.release_dispute_holds(p_dispute uuid) returns void
language sql security definer set search_path = '' as $$
  update public.charges c set held = false
   where c.id = any (coalesce((select d.held_charge_ids from public.disputes d where d.id = p_dispute), '{}'::uuid[]))
     and not exists (select 1 from public.disputes o where o.id <> p_dispute and c.id = any (o.held_charge_ids)
                     and o.status in ('open', 'vendor_replied', 'escalated'));
$$;

-- Fee for a vendor now: the grade's rate, or the strike penalty rate while a
-- penalty runs, whichever is higher.
create or replace function private.apply_vendor_fee(p_vendor uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v record; v_fee int;
begin
  select ve.country_code, ve.grade, t.penalty_until into v
    from public.vendors ve join public.vendor_terms t on t.vendor_id = ve.id where ve.id = p_vendor;
  v_fee := case v.grade
    when 'outstanding' then private.rule_int('grade.outstanding_fee_bps', v.country_code)
    when 'good' then private.rule_int('grade.good_fee_bps', v.country_code)
    when 'requires_improvement' then private.rule_int('grade.requires_improvement_fee_bps', v.country_code)
    else private.rule_int('fee.standard_bps', v.country_code) end;
  if v.penalty_until > now() then v_fee := greatest(v_fee, private.rule_int('strike.penalty_fee_bps', v.country_code)::int); end if;
  update public.vendor_terms set fee_bps = v_fee, updated_at = now() where vendor_id = p_vendor and fee_bps <> v_fee;
end $$;

-- A strike: 1-2 are warnings; from the next, a penalty fee and Protection
-- Reserve for the penalty window; suspension at the admin-set count.
create or replace function private.give_strike(p_dispute uuid) returns int
language plpgsql security definer set search_path = '' as $$
declare d public.disputes; v_country char(2); v_count int;
begin
  select * into d from public.disputes where id = p_dispute;
  select country_code into v_country from public.vendors where id = d.vendor_id;
  insert into public.strikes (vendor_id, dispute_id, expires_at)
  values (d.vendor_id, d.id, now() + make_interval(months => private.rule_int('strike.expire_clean_months', v_country)::int));
  -- A new strike restarts the clean period for every active strike.
  update public.strikes set expires_at = now() + make_interval(months => private.rule_int('strike.expire_clean_months', v_country)::int)
   where vendor_id = d.vendor_id and active;
  select count(*) into v_count from public.strikes where vendor_id = d.vendor_id and active;
  update public.vendor_terms set strike_count = v_count where vendor_id = d.vendor_id;
  if v_count > private.rule_int('strike.warnings', v_country) then
    update public.vendor_terms
       set penalty_until = now() + make_interval(months => private.rule_int('strike.penalty_months', v_country)::int),
           reserve_bps = private.rule_int('strike.reserve_bps', v_country)
     where vendor_id = d.vendor_id;
  end if;
  perform private.apply_vendor_fee(d.vendor_id);
  if v_count >= private.rule_int('strike.suspend_at', v_country) then
    update public.vendors set status = 'suspended' where id = d.vendor_id and status = 'approved';
    perform private.audit_as('system', 'vendor.suspended_strikes', 'vendor', d.vendor_id::text, jsonb_build_object('strikes', v_count));
  end if;
  perform private.notify('vendor.strike', null, jsonb_build_object('dispute_id', d.id, 'strikes', v_count), null, d.vendor_id);
  return v_count;
end $$;

-- Leaving for an upheld reason: no extra charge; the others keep their price
-- for the protected months, paid for by the vendor (rule 6).
create or replace function private.leave_for_cause(p_seat uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare s public.pool_seats; p public.pools; v_old bigint; v_gap bigint; v_country char(2); v_currency char(3);
        v_vendor uuid; v_months int; v_seats int;
begin
  select * into s from public.pool_seats where id = p_seat for update;
  if s.status not in ('pledged', 'active', 'notice') then return; end if;
  select * into p from public.pools where id = s.pool_id for update;
  v_old := p.current_price_minor;
  perform private.seat_leaves(s.id, true);              -- leaves free; any leaver extra goes back
  v_seats := private.open_seats(p.id);
  if v_seats = 0 or v_old is null then return; end if;
  select pr.currency, pr.vendor_id into v_currency, v_vendor from public.products pr where pr.id = p.product_id;
  select b.country_code into v_country from public.businesses b where b.id = s.business_id;
  v_months := private.rule_int('leave.leaver_months')::int;
  v_gap := (private.real_price(p.id) - private.tax_inside_minor(private.real_price(p.id), v_country))
         - (v_old - private.tax_inside_minor(v_old, v_country));
  if v_gap <= 0 then return; end if;
  update public.pools set protected_price_minor = coalesce(protected_price_minor, v_old),
         protected_until = greatest(coalesce(protected_until, now()), now() + make_interval(months => v_months))
   where id = p.id;
  insert into public.ledger_entries (account, vendor_id, pool_id, amount_minor, currency, reason)
  values ('leaver_fund', v_vendor, p.id, v_gap * v_seats * v_months, v_currency, 'upheld problem: vendor keeps the price'),
         ('vendor_reserve', v_vendor, p.id, -(v_gap * v_seats * v_months), v_currency, 'upheld problem: vendor keeps the price');
end $$;

-- ---------------------------------------------------------------------------
-- Member actions
-- ---------------------------------------------------------------------------
create or replace function public.report_problem(p_seat_id uuid, p_category public.dispute_category, p_details text,
  p_wanted_fix public.dispute_fix, p_evidence_paths text[] default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare s record; v_details text; v_evidence text[]; v_held uuid[]; v_id uuid; v_case bigint; v_due timestamptz; v_held_minor bigint;
begin
  perform private.uid();
  select ps.*, pr.vendor_id, b.country_code into s from public.pool_seats ps
    join public.pools p on p.id = ps.pool_id join public.products pr on pr.id = p.product_id
    join public.businesses b on b.id = ps.business_id where ps.id = p_seat_id;
  if s.id is null or not private.is_business_member(s.business_id, '{owner,can_join}') then perform private.err('NOT_FOUND'); end if;
  if not (s.status in ('active', 'notice')
          or (s.status = 'left' and s.left_at > now() - make_interval(days => private.rule_int('dispute.report_after_leaving_days')::int))) then
    perform private.err('WRONG_STATE', 'You can report a problem on a pool you are in, or left recently.');
  end if;
  v_details := private.check_dispute_text(p_details);
  v_evidence := private.check_evidence(p_evidence_paths);
  if not private.rate_limit('dispute:' || auth.uid()::text, private.rule_int('dispute.member_daily_reports')::int, interval '1 day') then
    perform private.err('RATE_LIMITED');
  end if;
  if exists (select 1 from public.disputes where seat_id = s.id and kind = 'member_problem' and status in ('open', 'vendor_replied', 'escalated')) then
    perform private.err('WRONG_STATE', 'There is already an open problem for this pool.');
  end if;
  -- Hold this seat's paid charges whose money has not gone to the vendor.
  select coalesce(array_agg(c.id), '{}'), coalesce(sum(c.amount_minor), 0) into v_held, v_held_minor from public.charges c
   where c.seat_id = s.id and c.status in ('succeeded', 'partially_refunded')
     and not exists (select 1 from public.payout_items i join public.payouts p on p.id = i.payout_id
                     where i.charge_id = c.id and p.status <> 'scheduled');
  update public.charges set held = true where id = any (v_held);
  v_due := private.add_working_days(now(), private.rule_int('dispute.vendor_reply_working_days', s.country_code)::int);
  insert into public.disputes (seat_id, pool_id, vendor_id, business_id, opened_by, category, details, wanted_fix, evidence,
                               vendor_reply_due, escalate_at, held_charge_ids)
  values (s.id, s.pool_id, s.vendor_id, s.business_id, auth.uid(), p_category, v_details, p_wanted_fix, v_evidence, v_due,
          now() + make_interval(days => private.rule_int('dispute.escalate_after_days', s.country_code)::int), v_held)
  returning id, case_number into v_id, v_case;
  perform private.dispute_event(v_id, 'member', v_details, v_evidence);
  perform private.dispute_event(v_id, 'system', case when v_held_minor > 0
    then 'Only this seat''s payment is paused while this is open. Everything else pays as normal.'
    else 'Nothing is on hold for this seat; a refund would come from the vendor''s reserve.' end);
  perform private.notify('dispute.opened', null, jsonb_build_object('dispute_id', v_id, 'reply_by', v_due), null, s.vendor_id);
  return jsonb_build_object('dispute_id', v_id, 'case_number', v_case, 'vendor_reply_due', v_due, 'held_minor', v_held_minor);
end $$;

create or replace function public.add_dispute_message(p_dispute_id uuid, p_body text, p_evidence_paths text[] default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare d public.disputes; v_role text;
begin
  perform private.uid();
  select * into d from public.disputes where id = p_dispute_id;
  if d.id is null or not private.can_see_dispute(d.id) then perform private.err('NOT_FOUND'); end if;
  if d.status not in ('open', 'vendor_replied', 'escalated') then perform private.err('WRONG_STATE'); end if;
  v_role := case when private.is_business_member(d.business_id, '{owner,can_join}') then 'member'
                 when private.is_vendor_member(d.vendor_id) then 'vendor' else 'staff' end;
  if v_role = 'staff' and not private.is_staff() then perform private.err('NOT_FOUND'); end if;
  if not private.rate_limit('dispute_msg:' || auth.uid()::text, 30, interval '1 hour') then perform private.err('RATE_LIMITED'); end if;
  perform private.dispute_event(d.id, v_role, private.check_dispute_text(p_body), private.check_evidence(p_evidence_paths));
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.escalate_dispute(p_dispute_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare d public.disputes;
begin
  perform private.uid();
  select * into d from public.disputes where id = p_dispute_id for update;
  if d.id is null or not private.is_business_member(d.business_id, '{owner,can_join}') then perform private.err('NOT_FOUND'); end if;
  if not (d.status = 'vendor_replied' or (d.status = 'open' and now() >= least(d.escalate_at, d.vendor_reply_due))) then
    perform private.err('WRONG_STATE', 'The vendor still has time to reply.');
  end if;
  perform private.escalate(d.id, 'Asked Poolr to decide.');
  return jsonb_build_object('status', 'escalated');
end $$;

create or replace function private.escalate(p_dispute uuid, p_note text) returns void
language plpgsql security definer set search_path = '' as $$
declare d public.disputes; v_country char(2);
begin
  select * into d from public.disputes where id = p_dispute;
  select country_code into v_country from public.businesses where id = d.business_id;
  update public.disputes set status = 'escalated',
         decide_by = private.add_working_days(now(), private.rule_int('dispute.decide_working_days', v_country)::int)
   where id = d.id and status in ('open', 'vendor_replied');
  if not found then return; end if;
  perform private.dispute_event(d.id, 'system', p_note);
  insert into private.outbox (kind, vendor_id, payload) values ('dispute.ai_review', d.vendor_id, jsonb_build_object('dispute_id', d.id));
  perform private.notify('dispute.escalated', d.business_id, jsonb_build_object('dispute_id', d.id));
  perform private.notify('dispute.escalated', null, jsonb_build_object('dispute_id', d.id), null, d.vendor_id);
end $$;

create or replace function public.withdraw_dispute(p_dispute_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare d public.disputes;
begin
  perform private.uid();
  select * into d from public.disputes where id = p_dispute_id for update;
  if d.id is null or d.kind <> 'member_problem' or not private.is_business_member(d.business_id, '{owner,can_join}') then
    perform private.err('NOT_FOUND');
  end if;
  if d.status not in ('open', 'vendor_replied', 'escalated') then perform private.err('WRONG_STATE'); end if;
  update public.disputes set status = 'withdrawn', decided_at = now() where id = d.id;
  perform private.release_dispute_holds(d.id);
  perform private.dispute_event(d.id, 'member', 'Withdrawn.');
  perform private.notify('dispute.withdrawn', null, jsonb_build_object('dispute_id', d.id), null, d.vendor_id);
  return jsonb_build_object('status', 'withdrawn');
end $$;

-- Settle by the vendor's own fix: counts as resolved by the vendor, never a strike.
create or replace function private.settle_by_vendor(p_dispute uuid, p_fix public.dispute_fix, p_refund bigint, p_note text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_refunded bigint;
begin
  v_refunded := private.dispute_refund(p_dispute, p_refund, 'Problem resolved by the vendor');
  update public.disputes set status = 'decided', resolved_by_vendor = true, decided_fix = p_fix, refund_minor = v_refunded,
         decided_at = now() where id = p_dispute;
  if p_fix = 'leave_free' then
    perform private.leave_for_cause((select seat_id from public.disputes where id = p_dispute));
  end if;
  perform private.release_dispute_holds(p_dispute);
  perform private.dispute_event(p_dispute, 'system', p_note);
end $$;

create or replace function public.accept_vendor_offer(p_dispute_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare d public.disputes;
begin
  perform private.uid();
  select * into d from public.disputes where id = p_dispute_id for update;
  if d.id is null or not private.is_business_member(d.business_id, '{owner,can_join}') then perform private.err('NOT_FOUND'); end if;
  if d.status <> 'vendor_replied' then perform private.err('WRONG_STATE'); end if;
  perform private.settle_by_vendor(d.id, d.vendor_offer_fix, coalesce(d.vendor_offer_refund_minor, 0), 'The member accepted the vendor''s offer.');
  perform private.notify('dispute.settled', null, jsonb_build_object('dispute_id', d.id), null, d.vendor_id);
  return jsonb_build_object('status', 'decided');
end $$;

-- Private, double-blind feedback on a vendor, one per seat (can be updated).
create or replace function public.give_feedback(p_seat_id uuid, p_ratings jsonb, p_comment text default null)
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
  insert into public.member_feedback (seat_id, vendor_id, user_id, ratings, comment)
  values (s.id, s.vendor_id, auth.uid(), p_ratings, p_comment)
  on conflict (seat_id) do update set ratings = excluded.ratings, comment = excluded.comment, user_id = excluded.user_id, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------------
-- Vendor actions
-- ---------------------------------------------------------------------------
-- p_action: 'refund_and_close' (fastest; resolved by you, never a strike),
-- 'offer' (explain and offer something else; the member accepts or escalates),
-- 'ask_poolr' (a reviewer decides).
create or replace function public.respond_dispute(p_dispute_id uuid, p_action text, p_body text,
  p_refund_minor bigint default null, p_offer_fix public.dispute_fix default null, p_evidence_paths text[] default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare d public.disputes; v_body text; v_evidence text[];
begin
  perform private.uid();
  select * into d from public.disputes where id = p_dispute_id for update;
  if d.id is null or not private.is_vendor_member(d.vendor_id, '{owner,support}') then perform private.err('NOT_FOUND'); end if;
  if d.kind <> 'member_problem' or d.status not in ('open', 'vendor_replied') then perform private.err('WRONG_STATE'); end if;
  v_body := private.check_dispute_text(p_body, 2000);
  v_evidence := private.check_evidence(p_evidence_paths);
  if p_refund_minor is not null and (p_refund_minor < 0 or p_refund_minor > private.dispute_refundable(d.id)) then
    perform private.err('INVALID_INPUT', 'The refund can''t be more than the payment on hold.');
  end if;
  perform private.dispute_event(d.id, 'vendor', v_body, v_evidence);
  update public.disputes set vendor_replied_at = coalesce(vendor_replied_at, now()) where id = d.id;
  if p_action = 'refund_and_close' then
    if coalesce(p_refund_minor, 0) <= 0 then perform private.err('INVALID_INPUT', 'Enter the refund.'); end if;
    perform private.settle_by_vendor(d.id, 'refund_this_month', p_refund_minor, 'Refunded by the vendor and closed.');
    perform private.notify('dispute.settled', d.business_id, jsonb_build_object('dispute_id', d.id, 'refund_minor', p_refund_minor));
    return jsonb_build_object('status', 'decided');
  elsif p_action = 'offer' then
    if p_offer_fix is null then perform private.err('INVALID_INPUT', 'Choose what you offer.'); end if;
    update public.disputes set status = 'vendor_replied', vendor_offer = v_body, vendor_offer_fix = p_offer_fix,
           vendor_offer_refund_minor = case when p_offer_fix = 'refund_this_month' then coalesce(p_refund_minor, 0) else 0 end
     where id = d.id;
    perform private.notify('dispute.vendor_replied', d.business_id, jsonb_build_object('dispute_id', d.id));
    return jsonb_build_object('status', 'vendor_replied');
  elsif p_action = 'ask_poolr' then
    perform private.escalate(d.id, 'The vendor asked Poolr to decide.');
    return jsonb_build_object('status', 'escalated');
  end if;
  perform private.err('INVALID_INPUT');
end $$;

-- The only way a vendor removes a member: Poolr decides (rule 7).
create or replace function public.request_member_removal(p_seat_id uuid, p_reason text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare s record; v_id uuid; v_reason text;
begin
  perform private.uid();
  select ps.*, pr.vendor_id into s from public.pool_seats ps join public.pools p on p.id = ps.pool_id
    join public.products pr on pr.id = p.product_id where ps.id = p_seat_id;
  if s.id is null or not private.is_vendor_member(s.vendor_id, '{owner}') then perform private.err('NOT_FOUND'); end if;
  if s.status not in ('active', 'notice') then perform private.err('WRONG_STATE'); end if;
  v_reason := private.check_dispute_text(p_reason, 2000);
  if exists (select 1 from public.disputes where seat_id = s.id and kind = 'vendor_removal' and status in ('open', 'vendor_replied', 'escalated')) then
    perform private.err('WRONG_STATE', 'A removal request is already open.');
  end if;
  insert into public.disputes (kind, seat_id, pool_id, vendor_id, business_id, opened_by, category, details)
  values ('vendor_removal', s.id, s.pool_id, s.vendor_id, s.business_id, auth.uid(), 'something_else', v_reason)
  returning id into v_id;
  perform private.dispute_event(v_id, 'vendor', v_reason);
  perform private.escalate(v_id, 'The vendor asked Poolr to remove this member.');
  return jsonb_build_object('dispute_id', v_id);
end $$;

-- "Your record" on the vendor Disputes board.
create or replace function public.vendor_dispute_record(p_vendor_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_months int; v_pools bigint; v_upheld bigint;
begin
  perform private.uid();
  if not (private.is_vendor_member(p_vendor_id) or private.is_staff()) then perform private.err('NOT_ALLOWED'); end if;
  v_months := private.rule_int('dispute.upheld_rate_months')::int;
  select count(distinct c.pool_id) into v_pools from public.charges c
   where c.vendor_id = p_vendor_id and c.status in ('succeeded', 'partially_refunded', 'refunded')
     and c.created_at > now() - make_interval(months => v_months);
  select count(*) into v_upheld from public.disputes
   where vendor_id = p_vendor_id and kind = 'member_problem' and outcome in ('upheld', 'partly_upheld')
     and decided_at > now() - make_interval(months => v_months);
  return jsonb_build_object(
    'strikes', (select count(*) from public.strikes where vendor_id = p_vendor_id and active),
    'upheld', v_upheld, 'pools', v_pools,
    'upheld_rate_pct', case when v_pools > 0 then round(100.0 * v_upheld / v_pools) else 0 end,
    'resolved_by_you', (select count(*) from public.disputes where vendor_id = p_vendor_id and resolved_by_vendor),
    'median_days_to_fix', (select round(percentile_cont(0.5) within group (order by extract(epoch from decided_at - created_at) / 86400)::numeric, 1)
                             from public.disputes where vendor_id = p_vendor_id and resolved_by_vendor),
    'penalty_until', (select penalty_until from public.vendor_terms where vendor_id = p_vendor_id and penalty_until > now()));
end $$;

-- ---------------------------------------------------------------------------
-- Poolr decision (inspector or admin; never someone on the vendor's team)
-- ---------------------------------------------------------------------------
create or replace function public.dispute_decision_preview(p_dispute_id uuid, p_outcome public.dispute_outcome,
  p_refund_minor bigint default 0, p_give_strike boolean default false)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare d public.disputes; v_held bigint; v_strikes int; v_country char(2); v_record jsonb;
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  select * into d from public.disputes where id = p_dispute_id;
  if d.id is null then perform private.err('NOT_FOUND'); end if;
  select country_code into v_country from public.vendors where id = d.vendor_id;
  v_held := private.dispute_refundable(d.id);
  v_strikes := (select count(*) from public.strikes where vendor_id = d.vendor_id and active)::int
             + case when p_give_strike and p_outcome <> 'not_upheld' then 1 else 0 end;
  v_record := public.vendor_dispute_record(d.vendor_id);
  return jsonb_build_object(
    'held_minor', v_held,
    'refund_minor', case when p_outcome = 'not_upheld' then 0 else least(coalesce(p_refund_minor, 0), v_held) end,
    'released_minor', v_held - case when p_outcome = 'not_upheld' then 0 else least(coalesce(p_refund_minor, 0), v_held) end,
    'upheld', (v_record ->> 'upheld')::int + case when p_outcome <> 'not_upheld' then 1 else 0 end,
    'pools', v_record -> 'pools',
    'strike_number', case when p_give_strike and p_outcome <> 'not_upheld' then v_strikes end,
    'is_warning', v_strikes <= private.rule_int('strike.warnings', v_country),
    'penalty_fee_bps', case when v_strikes > private.rule_int('strike.warnings', v_country) then private.rule_int('strike.penalty_fee_bps', v_country) end,
    'suspends', v_strikes >= private.rule_int('strike.suspend_at', v_country));
end $$;

create or replace function public.decide_dispute(p_dispute_id uuid, p_outcome public.dispute_outcome, p_fix public.dispute_fix,
  p_refund_minor bigint, p_give_strike boolean, p_note text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare d public.disputes; v_note text; v_refunded bigint := 0; v_strikes int;
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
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

-- ---------------------------------------------------------------------------
-- Jobs
-- ---------------------------------------------------------------------------
-- Escalate cases with no agreement by escalate_at (or no vendor reply by the due date).
create or replace function private.escalate_due_disputes() returns int
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  if not pg_try_advisory_xact_lock(hashtextextended('job:escalate_disputes', 0)) then return 0; end if;
  for r in select id from public.disputes
            where (status = 'vendor_replied' and escalate_at <= now())
               or (status = 'open' and least(escalate_at, vendor_reply_due) <= now())
            for update skip locked loop
    perform private.escalate(r.id, 'Escalated: no agreement in time.');
    n := n + 1;
  end loop;
  return n;
end $$;

-- Strikes expire after the clean period; penalties end on time.
create or replace function private.strike_upkeep() returns int
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  if not pg_try_advisory_xact_lock(hashtextextended('job:strike_upkeep', 0)) then return 0; end if;
  update public.strikes set active = false where active and expires_at <= now();
  for r in select t.vendor_id from public.vendor_terms t
            where t.strike_count <> (select count(*) from public.strikes s where s.vendor_id = t.vendor_id and s.active)
               or (t.penalty_until is not null and t.penalty_until <= now()) loop
    update public.vendor_terms set strike_count = (select count(*) from public.strikes s where s.vendor_id = r.vendor_id and s.active),
           penalty_until = case when penalty_until <= now() then null else penalty_until end,
           reserve_bps = case when penalty_until <= now() then 0 else reserve_bps end
     where vendor_id = r.vendor_id;
    perform private.apply_vendor_fee(r.vendor_id);
    n := n + 1;
  end loop;
  return n;
end $$;

-- Payouts now pay what is left of a partly refunded charge, and take a
-- negative reserve (refunds after the money left) back from the next payout.
create or replace function private.build_payouts() returns int
language plpgsql security definer set search_path = '' as $$
declare v record; v_ids uuid[]; v_amts bigint[]; v_gross bigint; v_reserve_bps int; v_reserve bigint; v_owed bigint; v_payout uuid; n int := 0;
begin
  if not pg_try_advisory_xact_lock(hashtextextended('job:build_payouts', 0)) then return 0; end if;
  for v in
    select ve.id, ve.grade, ve.approved_at, t.first_delivery_at, t.reserve_bps, t.penalty_until, a.bank_changed_at,
           (select c.currency from public.countries c where c.code = ve.country_code) as currency
      from public.vendors ve join public.vendor_terms t on t.vendor_id = ve.id
      join private.vendor_payment_accounts a on a.vendor_id = ve.id
     where ve.status = 'approved' and ve.grade <> 'inadequate'      -- Inadequate holds payouts
       and t.payouts_enabled and a.stripe_account_id is not null
       and (a.bank_changed_at is null
            or a.bank_changed_at < now() - make_interval(days => private.rule_int('payout.bank_change_hold_days')::int))
       and t.first_delivery_at is not null
       and t.first_delivery_at < now() - make_interval(days => private.rule_int('payout.new_vendor_first_hold_days')::int)
  loop
    continue when not private.is_payout_day(v.id);
    perform pg_advisory_xact_lock(hashtextextended('payout:' || v.id::text, 0));
    select coalesce(array_agg(x.id), '{}'), coalesce(array_agg(x.amt), '{}'), coalesce(sum(x.amt), 0) into v_ids, v_amts, v_gross
      from (select c.id, greatest(c.vendor_minor - coalesce((select sum(f.amount_minor) from public.refunds f
                                                              where f.charge_id = c.id and f.status in ('pending', 'sent')), 0), 0) as amt
              from public.charges c
             where c.vendor_id = v.id and c.status in ('succeeded', 'partially_refunded') and not c.held and c.vendor_minor > 0
               and c.paid_at < now() - make_interval(days => private.rule_int('payout.setup_hold_days')::int)
               and private.delivered_at(c.seat_id) <= now()
               and not exists (select 1 from public.payout_items i where i.charge_id = c.id)
               and not exists (select 1 from public.refunds f where f.charge_id = c.id and f.status = 'awaiting_approval')) x;
    continue when cardinality(v_ids) = 0;
    -- Reserve: new vendors (C2) and vendors under a strike penalty; the larger applies.
    v_reserve_bps := greatest(
      case when v.first_delivery_at > now() - make_interval(days => private.rule_int('payout.new_vendor_reserve_days')::int)
           then private.rule_int('payout.new_vendor_reserve_bps')::int else 0 end,
      case when v.penalty_until > now() then v.reserve_bps else 0 end);
    v_reserve := v_gross * v_reserve_bps / 10000;
    -- Refunds made after the money left make the reserve negative: take that back first.
    v_owed := greatest(-coalesce((select sum(amount_minor) from public.ledger_entries
                                   where account = 'vendor_reserve' and vendor_id = v.id), 0), 0);
    v_reserve := least(v_reserve + v_owed, v_gross);
    insert into public.payouts (vendor_id, gross_minor, reserve_minor, amount_minor, currency, scheduled_for)
    values (v.id, v_gross, v_reserve, v_gross - v_reserve, v.currency, current_date) returning id into v_payout;
    insert into public.payout_items (charge_id, payout_id, vendor_minor)
      select u.id, v_payout, u.amt from unnest(v_ids, v_amts) as u (id, amt);
    if v_reserve > 0 then
      insert into public.ledger_entries (account, vendor_id, amount_minor, currency, reason)
      values ('vendor_reserve', v.id, v_reserve, v.currency, 'held from payout ' || v_payout);
    end if;
    perform private.notify('payout.scheduled', null, jsonb_build_object('payout_id', v_payout, 'amount_minor', v_gross - v_reserve),
                           null, v.id);
    n := n + 1;
  end loop;
  return n;
end $$;


-- ---------------------------------------------------------------------------
-- Second approvals (C4): apply a dispute refund's effects only on approval
-- ---------------------------------------------------------------------------
create or replace function public.decide_approval(p_request_id uuid, p_approve boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare r public.approval_requests; v_dispute uuid;
begin
  perform private.uid();
  if not private.is_staff('finance') then perform private.err('NOT_ALLOWED'); end if;
  select * into r from public.approval_requests where id = p_request_id for update;
  if not found or r.status <> 'pending' then perform private.err('WRONG_STATE'); end if;
  if r.requested_by = auth.uid() then perform private.err('SECOND_ADMIN_REQUIRED', 'Someone else must approve this.'); end if;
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

-- ---------------------------------------------------------------------------
-- Evidence bucket: private; upload only under your own user id; read by the
-- uploader or by anyone who can see a case (or inspection reply) that cites
-- the file. Files cited only in Claude's notes are staff-only.
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('evidence', 'evidence', false, 10485760,
        array['image/png', 'image/jpeg', 'image/webp', 'image/heic', 'application/pdf', 'text/csv', 'text/plain'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create or replace function private.can_read_evidence(p_path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select (storage.foldername(p_path))[1] = auth.uid()::text
      or private.is_staff()
      or exists (select 1 from public.disputes d where p_path = any (d.evidence) and private.can_see_dispute(d.id))
      or exists (select 1 from public.dispute_events e where p_path = any (e.evidence) and e.actor_role <> 'ai'
                 and private.can_see_dispute(e.dispute_id));
$$;
grant execute on function private.can_read_evidence(text) to authenticated;

create policy evidence_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'evidence' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy evidence_read on storage.objects for select to authenticated
  using (bucket_id = 'evidence' and private.can_read_evidence(name));

-- ---------------------------------------------------------------------------
-- Row level security and grants
-- ---------------------------------------------------------------------------
alter table public.disputes enable row level security;
alter table public.dispute_events enable row level security;
alter table public.strikes enable row level security;
alter table public.member_feedback enable row level security;

grant select on public.disputes to authenticated;
create policy disputes_read on public.disputes for select to authenticated
  using (private.is_business_member(business_id, '{owner,can_join}') or private.is_vendor_member(vendor_id) or private.is_staff());
grant select on public.dispute_events to authenticated;
create policy dispute_events_read on public.dispute_events for select to authenticated
  using (private.can_see_dispute(dispute_id) and (actor_role <> 'ai' or private.is_staff()));
grant select on public.strikes to authenticated;
create policy strikes_read on public.strikes for select to authenticated
  using (private.is_vendor_member(vendor_id) or private.is_staff());
grant select on public.member_feedback to authenticated;
create policy member_feedback_read on public.member_feedback for select to authenticated
  using (user_id = (select auth.uid()) or private.is_staff());

do $$
declare f text;
begin
  foreach f in array array[
    'report_problem(uuid,public.dispute_category,text,public.dispute_fix,text[])', 'add_dispute_message(uuid,text,text[])',
    'escalate_dispute(uuid)', 'withdraw_dispute(uuid)', 'accept_vendor_offer(uuid)', 'give_feedback(uuid,jsonb,text)',
    'respond_dispute(uuid,text,text,bigint,public.dispute_fix,text[])', 'request_member_removal(uuid,text)',
    'vendor_dispute_record(uuid)', 'dispute_decision_preview(uuid,public.dispute_outcome,bigint,boolean)',
    'decide_dispute(uuid,public.dispute_outcome,public.dispute_fix,bigint,boolean,text)'
  ] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
grant execute on function private.escalate_due_disputes() to service_role;
grant execute on function private.strike_upkeep() to service_role;
