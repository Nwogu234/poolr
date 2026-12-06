-- Admin portal contract gaps (from the admin portal thread).

-- Deciding your own rule change answers SECOND_ADMIN_REQUIRED, as the contract says.
create or replace function public.decide_rule_change(p_request_id uuid, p_approve boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare r public.rule_change_requests; c jsonb; v_old jsonb;
begin
  perform private.uid();
  if not private.is_staff('admin') then perform private.err('NOT_ALLOWED'); end if;
  select * into r from public.rule_change_requests where id = p_request_id for update;
  if r.id is null then perform private.err('NOT_FOUND'); end if;
  if r.status <> 'pending' then perform private.err('WRONG_STATE'); end if;
  if r.requested_by = auth.uid() then perform private.err('SECOND_ADMIN_REQUIRED', 'A second admin must approve.'); end if;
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


-- A7 change log with a readable label and the country.
create or replace function public.rule_change_log(p_limit int default 100)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff('admin') then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(x order by x.at desc) from (
    select a.at, split_part(a.entity_id, ':', 1) as setting, nullif(split_part(a.entity_id, ':', 2), '') as country_code,
           (select r.description from public.rules r where r.key = split_part(a.entity_id, ':', 1) and r.country_code is null) as label,
           a.detail -> 'old' as old_value, a.detail -> 'new' as new_value,
           (select display_name from public.staff where user_id = (a.detail ->> 'requested_by')::uuid) as requested_by,
           (select display_name from public.staff where user_id = a.actor) as approved_by
      from private.audit_log a where a.action = 'rules.changed'
     order by a.at desc limit least(greatest(coalesce(p_limit, 100), 1), 500)) x), '[]');
end $$;

-- Pending rule changes for the approve card.
create or replace function public.rule_change_requests_pending()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff('admin') then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(jsonb_build_object('request_id', q.id, 'kind', q.kind, 'reason', q.reason,
      'created_at', q.created_at, 'is_mine', q.requested_by = auth.uid(),
      'requested_by', (select display_name from public.staff where user_id = q.requested_by),
      -- Staff role rows: who is really being promoted comes from the server, never from what the requester typed.
      'target', case when q.kind = 'staff_role' then (select jsonb_build_object('user_id', u.id, 'email', u.email,
                        'current_role', s.role, 'currently_active', coalesce(s.active, false))
                      from auth.users u left join public.staff s on s.user_id = u.id
                     where u.id = (q.changes ->> 'user_id')::uuid) end,
      'changes', case when q.kind = 'rules' then (select jsonb_agg(c || jsonb_build_object('label',
                        (select r.description from public.rules r where r.key = c ->> 'key' and r.country_code is null),
                        'old_value', (select r.value from public.rules r where r.key = c ->> 'key'
                                        and r.country_code is not distinct from (c ->> 'country_code'))))
                      from jsonb_array_elements(q.changes) c)
                 else jsonb_build_object('role', q.changes ->> 'role',
                        'requested_display_name', q.changes ->> 'display_name') end) order by q.created_at)
    from public.rule_change_requests q where q.status = 'pending'), '[]');
end $$;

-- Second-approval card: who asked, who gets paid, and why.
create or replace function public.approval_queue()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff('finance') then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'request_id', q.id, 'kind', q.kind, 'amount_minor', q.amount_minor, 'currency', q.currency, 'reason', q.reason,
      'created_at', q.created_at, 'is_mine', q.requested_by = auth.uid(),
      'requested_by', (select display_name from public.staff where user_id = q.requested_by),
      'vendor_name', coalesce(v.trading_name, v.business_name),
      'payee', case q.kind when 'refund' then (select b.name from public.refunds f join public.businesses b on b.id = f.business_id
                                                where f.id = q.target_id)
                           else coalesce(v.trading_name, v.business_name) end,
      'context', case q.kind
        when 'refund' then (select jsonb_build_object('charge_id', f.charge_id, 'source', f.source,
                              'case_number', (select d.case_number from public.disputes d where d.id = f.dispute_id))
                              from public.refunds f where f.id = q.target_id)
        else (select jsonb_build_object('payout_id', p.id, 'scheduled_for', p.scheduled_for, 'hold_reason', p.hold_reason)
                from public.payouts p where p.id = q.target_id) end,
      'on_vendor_team', q.vendor_id is not null and private.is_vendor_member(q.vendor_id))
      order by q.created_at)
    from public.approval_requests q left join public.vendors v on v.id = q.vendor_id
   where q.status = 'pending'), '[]');
end $$;

-- A2 vetting review for staff: the application, Claude's pre-check and notes.
create or replace function public.vetting_review(p_vendor_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v public.vendors; a public.vetting_applications; r private.vetting_reviews;
begin
  perform private.uid();
  if not private.is_staff() or private.is_vendor_member(p_vendor_id) then perform private.err('NOT_ALLOWED'); end if;
  select * into v from public.vendors where id = p_vendor_id;
  if v.id is null then perform private.err('NOT_FOUND'); end if;
  select * into a from public.vetting_applications where vendor_id = p_vendor_id;
  select * into r from private.vetting_reviews where vendor_id = p_vendor_id;
  return jsonb_build_object(
    'vendor', jsonb_build_object('vendor_id', v.id, 'business_name', v.business_name, 'trading_name', v.trading_name,
                'company_number', v.company_number, 'country_code', v.country_code, 'website', v.website, 'status', v.status,
                'category', (select c.name from public.categories c where c.id = v.category_id)),
    'stage', a.stage, 'submitted_at', a.submitted_at, 'updated_at', a.updated_at, 'decided_at', a.decided_at,
    'answers', a.answers, 'documents', a.documents,
    'ai_precheck', r.ai_precheck, 'staff_notes', r.staff_notes,
    'requests', coalesce((select jsonb_agg(jsonb_build_object('request_id', q.id, 'kind', q.kind, 'title', q.title,
                    'created_at', q.created_at, 'resolved_at', q.resolved_at) order by q.created_at)
                  from private.vetting_requests q where q.vendor_id = p_vendor_id), '[]'),
    'waiting_on_vendor', exists (select 1 from private.vetting_requests q where q.vendor_id = p_vendor_id and q.resolved_at is null),
    'test_login_saved', exists (select 1 from private.vendor_secrets s where s.vendor_id = p_vendor_id),
    'bank', (select jsonb_build_object('name_matches', bank_name_matches, 'id_verified', identity_verified_at is not null)
               from private.vendor_payment_accounts where vendor_id = p_vendor_id));
end $$;

-- Risk queue counts for the filter tabs.
create or replace function public.risk_queue_counts(p_country_code char(2) default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare f text; v jsonb := '{}';
begin
  perform private.uid();
  if not private.is_staff() then perform private.err('NOT_ALLOWED'); end if;
  foreach f in array array['all', 'disputes', 'vetting', 'inspections', 'mine'] loop
    v := v || jsonb_build_object(f, jsonb_array_length(coalesce(public.risk_queue(p_country_code, f, 500) -> 'items', '[]')));
  end loop;
  return v;
end $$;

-- Disputes: when a case was escalated.
alter table public.disputes add column escalated_at timestamptz;
update public.disputes set escalated_at = coalesce(escalate_at, created_at) where status = 'escalated' and escalated_at is null;
create or replace function private.set_escalated_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.status = 'escalated' and old.status is distinct from 'escalated' then new.escalated_at := now(); end if;
  return new;
end $$;
create trigger disputes_escalated_at before update of status on public.disputes
  for each row execute function private.set_escalated_at();

do $$
declare f text;
begin
  foreach f in array array['rule_change_log(int)', 'rule_change_requests_pending()', 'approval_queue()', 'vetting_review(uuid)',
                           'risk_queue_counts(char)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
revoke all on function private.set_escalated_at() from public, anon, authenticated;
