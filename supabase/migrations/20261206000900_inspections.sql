-- Poolr Stamp of Trust: quarterly inspections. Claude drafts scores and text
-- from the vendor's data, an inspector checks and signs off, the vendor has a
-- right to reply, then the report is published with a grade that sets the
-- vendor's fee band. Boards: Inspection sign-off, Draft inspection (vendor),
-- vendor inspection report (public).

insert into public.rules (key, value, description) values
  ('inspection.weights', '{"delivery": 25, "renewals": 20, "disputes": 15, "feedback": 15, "responsiveness": 15, "listing": 10}',
   'Area weights (points out of 100)'),
  ('inspection.setup_on_time_days', '5', 'A setup counts as on time within this many working days of joining'),
  ('inspection.every_months', '3', 'Months between inspections')
on conflict on constraint rules_unique do nothing;

create table public.inspections (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references public.vendors (id),
  quarter text not null check (quarter ~ '^[0-9]{4}-Q[1-4]$'),
  status public.inspection_status not null default 'drafting',
  period_from timestamptz not null,
  period_to timestamptz not null,
  metrics jsonb not null default '{}',          -- facts behind the scores (evidence)
  area_scores jsonb not null default '{}',      -- {area: {weight, ai, inspector}}
  score int check (score between 0 and 100),
  grade public.grade,
  summary text check (char_length(summary) <= 2000),
  strengths text[] not null default '{}',
  improvements text[] not null default '{}',
  report_md text check (char_length(report_md) <= 20000),
  inspector_id uuid references auth.users (id),
  signed_off_by uuid references auth.users (id),
  signed_off_at timestamptz,
  vendor_reply_due timestamptz,
  vendor_reply text check (char_length(vendor_reply) <= 4000),
  vendor_reply_kind text check (vendor_reply_kind in ('fact_wrong', 'missing_context', 'general')),
  vendor_reply_evidence text[] not null default '{}',
  vendor_reply_public boolean not null default false,
  vendor_replied_at timestamptz,
  published_at timestamptz,
  next_due date,
  created_at timestamptz not null default now(),
  unique (vendor_id, quarter)
);
create index inspections_status on public.inspections (status, vendor_reply_due);

alter table public.inspections enable row level security;
grant select on public.inspections to authenticated;
-- Vendors see their own once sent to them; staff see all. The public reads
-- published reports through inspection_report().
create policy inspections_read on public.inspections for select to authenticated
  using ((status in ('sent_to_vendor', 'published') and private.is_vendor_member(vendor_id)) or private.is_staff());

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
create or replace function private.inspection_weights() returns jsonb
language sql stable security definer set search_path = '' as $$
  select private.rule('inspection.weights');
$$;

create or replace function private.grade_for_score(p_score int, p_country char(2)) returns public.grade
language sql stable security definer set search_path = '' as $$
  select case
    when p_score >= private.rule_int('grade.outstanding_from', p_country) then 'outstanding'
    when p_score >= private.rule_int('grade.good_from', p_country) then 'good'
    when p_score >= private.rule_int('grade.requires_improvement_from', p_country) then 'requires_improvement'
    else 'inadequate' end::public.grade;
$$;

-- The facts behind each area for a period. Claude scores from these and the
-- inspector checks them; each number is shown as evidence.
create or replace function private.inspection_metrics(p_vendor uuid, p_from timestamptz, p_to timestamptz) returns jsonb
language sql stable security definer set search_path = '' as $$
  with seats as (
    select s.* from public.pool_seats s join public.pools p on p.id = s.pool_id join public.products pr on pr.id = p.product_id
     where pr.vendor_id = p_vendor),
  setups as (
    select s.id, coalesce(s.setup_confirmed_at, s.received_at) as done_at, s.activated_at from seats s
     where s.activated_at between p_from and p_to),
  renew as (
    select count(*) filter (where s.activated_at < p_from and (s.left_at is null or s.left_at > p_to)) as kept,
           count(*) filter (where s.activated_at < p_from and (s.left_at is null or s.left_at > p_from)) as at_start
      from seats s where s.status <> 'cancelled'),
  disp as (
    select count(*) as total,
           count(*) filter (where outcome in ('upheld', 'partly_upheld')) as upheld,
           count(*) filter (where resolved_by_vendor) as resolved_by_vendor
      from public.disputes where vendor_id = p_vendor and kind = 'member_problem' and created_at between p_from and p_to),
  fb as (
    select count(*) as ratings, round(avg(v.value::numeric), 2) as avg_rating
      from public.member_feedback f, jsonb_each_text(f.ratings) v
     where f.vendor_id = p_vendor and f.updated_at between p_from and p_to),
  replies as (
    select extract(epoch from c.answered_at - c.created_at) / 3600 as hrs
      from public.pool_comments c join public.pools p on p.id = c.pool_id join public.products pr on pr.id = p.product_id
     where pr.vendor_id = p_vendor and c.is_question and c.created_at between p_from and p_to
    union all
    select extract(epoch from d.vendor_replied_at - d.created_at) / 3600
      from public.disputes d where d.vendor_id = p_vendor and d.created_at between p_from and p_to and d.vendor_replied_at is not null)
  select jsonb_build_object(
    'setups', (select count(*) from setups),
    'setups_on_time', (select count(*) from setups
                        where done_at is not null and done_at <= private.add_working_days(activated_at, private.rule_int('inspection.setup_on_time_days')::int)),
    'setups_not_done', (select count(*) from setups where done_at is null),
    'members_at_start', (select at_start from renew),
    'members_kept', (select kept from renew),
    'renewal_pct', (select case when at_start > 0 then round(100.0 * kept / at_start) end from renew),
    'disputes', (select total from disp), 'disputes_upheld', (select upheld from disp),
    'disputes_resolved_by_vendor', (select resolved_by_vendor from disp),
    'feedback_ratings', (select ratings from fb), 'feedback_avg', (select avg_rating from fb),
    'questions_and_cases', (select count(*) from replies),
    'median_first_reply_hours', (select round(percentile_cont(0.5) within group (order by hrs)::numeric, 1) from replies),
    'unanswered_questions', (select count(*) from public.pool_comments c join public.pools p on p.id = c.pool_id
                               join public.products pr on pr.id = p.product_id
                              where pr.vendor_id = p_vendor and c.is_question and c.answered_at is null and c.deleted_at is null
                                and c.created_at between p_from and p_to));
$$;

-- Area scores must name every weighted area, each between 0 and its weight.
create or replace function private.check_area_scores(p_scores jsonb) returns int
language plpgsql stable set search_path = '' as $$
declare w jsonb := private.inspection_weights(); k text; v jsonb; total int := 0;
begin
  if jsonb_typeof(p_scores) <> 'object' then perform private.err('INVALID_INPUT', 'Scores are missing.'); end if;
  for k, v in select * from jsonb_each(w) loop
    if not (p_scores ? k) or jsonb_typeof(p_scores -> k) <> 'number'
       or (p_scores ->> k)::numeric <> floor((p_scores ->> k)::numeric)
       or (p_scores ->> k)::int < 0 or (p_scores ->> k)::int > (v::text)::int then
      perform private.err('INVALID_INPUT', 'Each area needs a whole-number score up to its weight.');
    end if;
    total := total + (p_scores ->> k)::int;
  end loop;
  if exists (select 1 from jsonb_object_keys(p_scores) x where not (w ? x)) then perform private.err('INVALID_INPUT', 'Unknown area.'); end if;
  return total;
end $$;

create or replace function private.check_lines(p_lines text[], p_max int) returns text[]
language plpgsql set search_path = '' as $$
declare l text;
begin
  if p_lines is null then return '{}'; end if;
  if cardinality(p_lines) > p_max then perform private.err('INVALID_INPUT', 'Too many lines.'); end if;
  foreach l in array p_lines loop
    if char_length(btrim(l)) not between 1 and 300 then perform private.err('INVALID_INPUT', 'Each line is 1 to 300 characters.'); end if;
  end loop;
  return p_lines;
end $$;

-- ---------------------------------------------------------------------------
-- Inspector and admin
-- ---------------------------------------------------------------------------
create or replace function public.schedule_inspection(p_vendor_id uuid, p_quarter text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_from timestamptz; v_to timestamptz; v_id uuid; y int; q int;
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  if private.is_vendor_member(p_vendor_id) then perform private.err('NOT_ALLOWED', 'You have a link to this vendor.'); end if;
  if p_quarter !~ '^[0-9]{4}-Q[1-4]$' then perform private.err('INVALID_INPUT', 'Quarter like 2026-Q4.'); end if;
  if not exists (select 1 from public.vendors where id = p_vendor_id and status in ('approved', 'suspended')) then
    perform private.err('NOT_FOUND');
  end if;
  y := split_part(p_quarter, '-Q', 1)::int; q := split_part(p_quarter, '-Q', 2)::int;
  v_from := make_timestamptz(y, (q - 1) * 3 + 1, 1, 0, 0, 0, 'UTC');
  v_to := least(v_from + interval '3 months', now());
  insert into public.inspections (vendor_id, quarter, period_from, period_to, inspector_id, metrics, area_scores)
  values (p_vendor_id, p_quarter, v_from, v_to, auth.uid(), private.inspection_metrics(p_vendor_id, v_from, v_to),
          (select jsonb_object_agg(k, jsonb_build_object('weight', (w::text)::int)) from jsonb_each(private.inspection_weights()) as x (k, w)))
  on conflict (vendor_id, quarter) do nothing
  returning id into v_id;
  if v_id is null then perform private.err('WRONG_STATE', 'That quarter is already scheduled.'); end if;
  insert into private.outbox (kind, vendor_id, payload) values ('inspection.draft', p_vendor_id, jsonb_build_object('inspection_id', v_id));
  perform private.audit('inspection.schedule', 'inspection', v_id::text);
  return jsonb_build_object('inspection_id', v_id);
end $$;

-- Called by the inspection-draft edge function (service role) with Claude's draft.
create or replace function private.save_inspection_draft(p_inspection uuid, p_draft jsonb) returns void
language plpgsql security definer set search_path = '' as $$
declare i public.inspections; v_total int;
begin
  select * into i from public.inspections where id = p_inspection for update;
  if i.id is null or i.status not in ('drafting', 'in_review') then perform private.err('WRONG_STATE'); end if;
  v_total := private.check_area_scores(p_draft -> 'area_scores');
  update public.inspections set
    area_scores = (select jsonb_object_agg(k, jsonb_build_object('weight', (w::text)::int,
                     'ai', (p_draft -> 'area_scores' ->> k)::int,
                     'inspector', coalesce((i.area_scores -> k ->> 'inspector')::int, (p_draft -> 'area_scores' ->> k)::int),
                     'evidence', left(coalesce(p_draft -> 'evidence' ->> k, ''), 300)))
                   from jsonb_each(private.inspection_weights()) as x (k, w)),
    summary = left(p_draft ->> 'summary', 2000),
    strengths = private.check_lines(array(select left(jsonb_array_elements_text(coalesce(p_draft -> 'strengths', '[]')), 300)), 8),
    improvements = private.check_lines(array(select left(jsonb_array_elements_text(coalesce(p_draft -> 'improvements', '[]')), 300)), 8),
    report_md = left(p_draft ->> 'report_md', 20000),
    status = 'in_review'
  where id = i.id;
  update public.inspections set score = (select sum((v ->> 'inspector')::int) from jsonb_each(area_scores) as x (k, v)) where id = i.id;
  update public.inspections set grade = private.grade_for_score(score, (select country_code from public.vendors where id = i.vendor_id))
   where id = i.id;
end $$;

-- The inspector's own scores and wording (any of them can differ from Claude's).
create or replace function public.save_inspection(p_inspection_id uuid, p_area_scores jsonb, p_summary text,
  p_strengths text[], p_improvements text[], p_report_md text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare i public.inspections; v_total int; v_grade public.grade;
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  select * into i from public.inspections where id = p_inspection_id for update;
  if i.id is null then perform private.err('NOT_FOUND'); end if;
  if private.is_vendor_member(i.vendor_id) then perform private.err('NOT_ALLOWED', 'You have a link to this vendor.'); end if;
  if i.status not in ('drafting', 'in_review', 'sent_to_vendor') then perform private.err('WRONG_STATE'); end if;
  v_total := private.check_area_scores(p_area_scores);
  v_grade := private.grade_for_score(v_total, (select country_code from public.vendors where id = i.vendor_id));
  update public.inspections set
    area_scores = (select jsonb_object_agg(k, coalesce(i.area_scores -> k, '{}') || jsonb_build_object('weight', (w::text)::int,
                     'inspector', (p_area_scores ->> k)::int))
                   from jsonb_each(private.inspection_weights()) as x (k, w)),
    score = v_total, grade = v_grade,
    summary = nullif(btrim(left(p_summary, 2000)), ''),
    strengths = private.check_lines(p_strengths, 8), improvements = private.check_lines(p_improvements, 8),
    report_md = coalesce(left(p_report_md, 20000), report_md),
    status = case when status = 'drafting' then 'in_review' else status end
  where id = i.id;
  perform private.audit('inspection.save', 'inspection', i.id::text, jsonb_build_object('score', v_total));
  return jsonb_build_object('score', v_total, 'grade', v_grade);
end $$;

-- "Sign off and send to vendor": the inspector confirms the checklist; the
-- vendor gets the reply window before it is published.
create or replace function public.sign_off_inspection(p_inspection_id uuid, p_opened_evidence boolean,
  p_both_sides_shown boolean, p_no_link boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare i public.inspections; v_due timestamptz; v_country char(2);
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  select * into i from public.inspections where id = p_inspection_id for update;
  if i.id is null then perform private.err('NOT_FOUND'); end if;
  if private.is_vendor_member(i.vendor_id) then perform private.err('NOT_ALLOWED', 'You have a link to this vendor.'); end if;
  if not (coalesce(p_opened_evidence, false) and coalesce(p_both_sides_shown, false) and coalesce(p_no_link, false)) then
    perform private.err('INVALID_INPUT', 'Please confirm each check before signing.');
  end if;
  if i.status <> 'in_review' or i.score is null or i.summary is null then perform private.err('WRONG_STATE', 'Finish the scores and summary first.'); end if;
  if cardinality(i.strengths) = 0 or cardinality(i.improvements) = 0 then
    perform private.err('INVALID_INPUT', 'Show strengths and weaknesses.');
  end if;
  select country_code into v_country from public.vendors where id = i.vendor_id;
  v_due := private.add_working_days(now(), private.rule_int('inspection.vendor_reply_working_days', v_country)::int);
  update public.inspections set status = 'sent_to_vendor', signed_off_by = auth.uid(), signed_off_at = now(), vendor_reply_due = v_due
   where id = i.id;
  perform private.notify('inspection.draft_ready', null, jsonb_build_object('inspection_id', i.id, 'reply_by', v_due), null, i.vendor_id);
  perform private.audit('inspection.sign_off', 'inspection', i.id::text, jsonb_build_object('score', i.score, 'grade', i.grade));
  return jsonb_build_object('status', 'sent_to_vendor', 'vendor_reply_due', v_due);
end $$;

create or replace function private.publish_inspection(p_inspection uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare i public.inspections;
begin
  select * into i from public.inspections where id = p_inspection for update;
  if i.status <> 'sent_to_vendor' then return; end if;
  update public.inspections set status = 'published', published_at = now(),
         next_due = (now() + make_interval(months => private.rule_int('inspection.every_months')::int))::date
   where id = i.id;
  update public.vendors set grade = i.grade, score = i.score where id = i.vendor_id;
  perform private.apply_vendor_fee(i.vendor_id);              -- grade sets the fee band
  if i.grade = 'inadequate' then
    -- Inadequate pauses new pools until the next inspection.
    update public.products set status = 'paused' where vendor_id = i.vendor_id and status = 'live';
  end if;
  perform private.notify('inspection.published', null, jsonb_build_object('inspection_id', i.id, 'grade', i.grade), null, i.vendor_id);
  perform private.audit_as('system', 'inspection.publish', 'inspection', i.id::text, jsonb_build_object('grade', i.grade, 'score', i.score));
end $$;

-- After reading a vendor reply (and changing the report if it was right).
create or replace function public.publish_inspection(p_inspection_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare i public.inspections;
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  select * into i from public.inspections where id = p_inspection_id;
  if i.id is null then perform private.err('NOT_FOUND'); end if;
  if private.is_vendor_member(i.vendor_id) then perform private.err('NOT_ALLOWED'); end if;
  if i.status <> 'sent_to_vendor' or (i.vendor_replied_at is null and now() < i.vendor_reply_due) then
    perform private.err('WRONG_STATE', 'The vendor''s reply window is still open.');
  end if;
  perform private.publish_inspection(i.id);
  return jsonb_build_object('status', 'published');
end $$;

-- ---------------------------------------------------------------------------
-- Vendor
-- ---------------------------------------------------------------------------
create or replace function public.reply_inspection(p_inspection_id uuid, p_kind text, p_reply text,
  p_evidence_paths text[] default '{}', p_show_public boolean default false)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare i public.inspections;
begin
  perform private.uid();
  select * into i from public.inspections where id = p_inspection_id for update;
  if i.id is null or not private.is_vendor_member(i.vendor_id, '{owner}') then perform private.err('NOT_FOUND'); end if;
  if i.status <> 'sent_to_vendor' or now() > i.vendor_reply_due then perform private.err('WRONG_STATE', 'The reply window has closed.'); end if;
  if p_kind not in ('fact_wrong', 'missing_context', 'general') then perform private.err('INVALID_INPUT'); end if;
  update public.inspections set vendor_reply = private.check_dispute_text(p_reply), vendor_reply_kind = p_kind,
         vendor_reply_evidence = private.check_evidence(p_evidence_paths), vendor_reply_public = coalesce(p_show_public, false),
         vendor_replied_at = now()
   where id = i.id;
  perform private.notify('inspection.vendor_replied', null, jsonb_build_object('inspection_id', i.id), i.inspector_id);
  return jsonb_build_object('ok', true);
end $$;

-- "No changes, publish as it is."
create or replace function public.accept_inspection(p_inspection_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare i public.inspections;
begin
  perform private.uid();
  select * into i from public.inspections where id = p_inspection_id;
  if i.id is null or not private.is_vendor_member(i.vendor_id, '{owner}') then perform private.err('NOT_FOUND'); end if;
  if i.status <> 'sent_to_vendor' or i.vendor_replied_at is not null then perform private.err('WRONG_STATE'); end if;
  perform private.publish_inspection(i.id);
  return jsonb_build_object('status', 'published');
end $$;

-- ---------------------------------------------------------------------------
-- Public report (works signed out)
-- ---------------------------------------------------------------------------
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
    'score', i.score, 'grade', i.grade, 'summary', i.summary, 'strengths', to_jsonb(i.strengths),
    'improvements', to_jsonb(i.improvements), 'report_md', i.report_md,
    'areas', (select jsonb_object_agg(k, jsonb_build_object('weight', v -> 'weight', 'score', v -> 'inspector', 'evidence', v -> 'evidence'))
                from jsonb_each(i.area_scores) as x (k, v)),
    'vendor_reply', case when i.vendor_reply_public then i.vendor_reply end,
    'past', coalesce((select jsonb_agg(jsonb_build_object('quarter', quarter, 'grade', grade, 'score', score) order by published_at desc)
                        from public.inspections where vendor_id = p_vendor_id and status = 'published' and id <> i.id), '[]'));
end $$;

-- ---------------------------------------------------------------------------
-- Job: publish when the reply window ends without a reply
-- ---------------------------------------------------------------------------
create or replace function private.publish_due_inspections() returns int
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  if not pg_try_advisory_xact_lock(hashtextextended('job:publish_inspections', 0)) then return 0; end if;
  for r in select id from public.inspections
            where status = 'sent_to_vendor' and vendor_replied_at is null and vendor_reply_due <= now()
            for update skip locked loop
    perform private.publish_inspection(r.id);
    n := n + 1;
  end loop;
  return n;
end $$;

do $$
declare f text;
begin
  foreach f in array array[
    'schedule_inspection(uuid,text)', 'save_inspection(uuid,jsonb,text,text[],text[],text)',
    'sign_off_inspection(uuid,boolean,boolean,boolean)', 'publish_inspection(uuid)',
    'reply_inspection(uuid,text,text,text[],boolean)', 'accept_inspection(uuid)'
  ] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
revoke all on function public.inspection_report(uuid, text) from public;
grant execute on function public.inspection_report(uuid, text) to anon, authenticated; -- security-reviewed: published reports are public by design
grant execute on function private.save_inspection_draft(uuid, jsonb) to service_role;
grant execute on function private.inspection_metrics(uuid, timestamptz, timestamptz) to service_role;
grant execute on function private.publish_due_inspections() to service_role;

-- Evidence attached to a vendor's inspection reply is readable by its team and staff.
create or replace function private.can_read_evidence(p_path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select (storage.foldername(p_path))[1] = auth.uid()::text
      or private.is_staff()
      or exists (select 1 from public.disputes d where p_path = any (d.evidence) and private.can_see_dispute(d.id))
      or exists (select 1 from public.dispute_events e where p_path = any (e.evidence) and e.actor_role <> 'ai'
                 and private.can_see_dispute(e.dispute_id))
      or exists (select 1 from public.inspections i where p_path = any (i.vendor_reply_evidence)
                 and private.is_vendor_member(i.vendor_id));
$$;

-- ---------------------------------------------------------------------------
-- Claude jobs (ai-runner edge function, service role). Claude never decides:
-- it drafts inspection scores for an inspector to check, and writes a
-- staff-only summary and recommendation on escalated disputes. Member and
-- vendor text is passed to Claude as untrusted data.
-- ---------------------------------------------------------------------------
alter table private.outbox add column attempts int not null default 0;
alter table private.outbox add column next_attempt_at timestamptz;
alter table private.outbox add column failed_at timestamptz;
alter table private.outbox add column last_error text;

create or replace function private.claim_ai_jobs(p_limit int default 5)
returns table (job_id bigint, kind text, target_id uuid)
language sql security definer set search_path = '' as $$
  with j as (
    select o.id from private.outbox o
     where o.kind in ('inspection.draft', 'dispute.ai_review') and o.sent_at is null and o.failed_at is null
       and (o.next_attempt_at is null or o.next_attempt_at <= now())
     order by o.id limit greatest(least(p_limit, 20), 1) for update skip locked)
  update private.outbox o set sent_at = now(), attempts = o.attempts + 1 from j where o.id = j.id
  returning o.id, o.kind, coalesce(o.payload ->> 'inspection_id', o.payload ->> 'dispute_id')::uuid;
$$;

-- Give up on a job: staff are told to do it by hand. Claude never retries a refusal.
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
  else
    perform private.notify('staff.ai_failed', null, jsonb_build_object('dispute_id', o.payload ->> 'dispute_id',
      'message', 'Claude couldn''t review this dispute; decide it from the evidence.'));
  end if;
  perform private.audit_as('system', 'ai.job_failed', 'outbox', p_job::text, jsonb_build_object('kind', o.kind));
end $$;

-- Retry with backoff (5, 10, 20 minutes...), giving up after 3 attempts.
create or replace function private.retry_ai_job(p_job bigint, p_error text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_attempts int;
begin
  select attempts into v_attempts from private.outbox where id = p_job;
  if v_attempts >= 3 then
    perform private.fail_ai_job(p_job, p_error);
  else
    update private.outbox set sent_at = null, last_error = left(p_error, 500),
           next_attempt_at = now() + make_interval(mins => 5 * power(2, greatest(v_attempts - 1, 0))::int)
     where id = p_job;
  end if;
end $$;

create or replace function private.inspection_context(p_inspection uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'quarter', i.quarter, 'weights', private.inspection_weights(), 'facts', i.metrics,
    'vendor', jsonb_build_object('name', coalesce(v.trading_name, v.business_name), 'about', v.about),
    'listings', coalesce((select jsonb_agg(jsonb_build_object('name', pr.name, 'summary', pr.summary,
                            'description', left(pr.description, 3000), 'includes', pr.includes, 'lifetime_terms', pr.lifetime_terms,
                            'normal_price_minor', pr.normal_price_minor, 'currency', pr.currency))
                          from public.products pr where pr.vendor_id = v.id and pr.status in ('live', 'paused')), '[]'),
    -- The vendor's actual answers, so the inspector judges quality, not just speed.
    'vendor_answers', coalesce((select jsonb_agg(jsonb_build_object('question', left(q.body, 500), 'answer', left(a.body, 500),
                                   'hours', round((extract(epoch from q.answered_at - q.created_at) / 3600)::numeric, 1)))
                                 from public.pool_comments q join public.pool_comments a on a.parent_id = q.id and a.as_vendor
                                 join public.pools p on p.id = q.pool_id join public.products pr on pr.id = p.product_id
                                where pr.vendor_id = v.id and q.is_question and q.deleted_at is null and a.deleted_at is null
                                  and q.created_at between i.period_from and i.period_to), '[]'),
    'feedback_comments', coalesce((select jsonb_agg(left(f.comment, 500)) from public.member_feedback f
                                    where f.vendor_id = v.id and f.comment is not null
                                      and f.updated_at between i.period_from and i.period_to), '[]'))
  from public.inspections i join public.vendors v on v.id = i.vendor_id where i.id = p_inspection;
$$;

create or replace function private.dispute_context(p_dispute uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'category', d.category, 'wanted_fix', d.wanted_fix, 'held_minor', private.dispute_refundable(d.id),
    'currency', (select currency from public.products pr join public.pools p on p.product_id = pr.id where p.id = d.pool_id),
    'listing', (select jsonb_build_object('name', pr.name, 'includes', pr.includes, 'description', left(pr.description, 3000))
                  from public.products pr join public.pools p on p.product_id = pr.id where p.id = d.pool_id),
    'events', coalesce((select jsonb_agg(jsonb_build_object('at', e.created_at, 'who', e.actor_role, 'text', left(e.body, 2000),
                          'files', cardinality(e.evidence)) order by e.id)
                        from public.dispute_events e where e.dispute_id = d.id and e.actor_role <> 'ai'), '[]'),
    'vendor_offer', d.vendor_offer, 'vendor_offer_fix', d.vendor_offer_fix,
    'similar_past_outcomes', coalesce((select jsonb_object_agg(outcome, n) from (
        select outcome::text, count(*) as n from public.disputes
         where category = d.category and status = 'decided' and outcome is not null and id <> d.id group by outcome) x), '{}'))
  from public.disputes d where d.id = p_dispute;
$$;

create or replace function private.save_dispute_ai(p_dispute uuid, p_result jsonb) returns void
language plpgsql security definer set search_path = '' as $$
declare v_body text;
begin
  if (p_result ->> 'recommendation') not in ('upheld', 'partly_upheld', 'not_upheld') then
    perform private.err('INVALID_INPUT', 'Bad recommendation.');
  end if;
  v_body := left(coalesce(p_result ->> 'summary', ''), 2500) || E'\n\nClaude recommends: '
         || replace(p_result ->> 'recommendation', '_', ' ')
         || case when (p_result ->> 'refund_minor') ~ '^[0-9]{1,9}$' and (p_result ->> 'refund_minor')::bigint > 0
                 then ', refund ' || (p_result ->> 'refund_minor') || ' (minor units)' else '' end
         || E'.\n' || left(coalesce(p_result ->> 'reasons', ''), 1000)
         || E'\nA Poolr reviewer approves or changes this; Claude never decides.';
  insert into public.dispute_events (dispute_id, actor_role, body) values (p_dispute, 'ai', left(v_body, 4000));
end $$;

grant execute on function private.claim_ai_jobs(int) to service_role;
grant execute on function private.retry_ai_job(bigint, text) to service_role;
grant execute on function private.fail_ai_job(bigint, text) to service_role;
grant execute on function private.inspection_context(uuid) to service_role;
grant execute on function private.dispute_context(uuid) to service_role;
grant execute on function private.save_dispute_ai(uuid, jsonb) to service_role;
