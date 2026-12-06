-- Member account safety (C5 gaps from the app screens): default card, team
-- roles, data export and account deletion, each behind "Confirm it's you".

insert into public.rules (key, value, description) values
  ('export.daily_per_person', '3', 'Data exports a person can make per day'),
  ('export.link_minutes', '15', 'How long a data export download link works (minutes)')
on conflict on constraint rules_unique do nothing;

alter table public.profiles add column deleted_at timestamptz;

-- ---------------------------------------------------------------------------
-- Default card
-- ---------------------------------------------------------------------------
create or replace function public.set_default_payment_method(p_payment_method_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_business uuid;
begin
  perform private.uid();
  perform private.require_recent_auth();                     -- C5
  select business_id into v_business from public.payment_methods
   where id = p_payment_method_id and removed_at is null;
  if v_business is null or not private.is_business_member(v_business, '{owner}') then
    perform private.err('NOT_FOUND');
  end if;
  update public.payment_methods set is_default = (id = p_payment_method_id)
   where business_id = v_business and removed_at is null;
  perform private.audit('card.default', 'payment_method', p_payment_method_id::text);
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------------
-- Team roles
-- ---------------------------------------------------------------------------
create or replace function public.set_teammate_role(
  p_business_id uuid, p_user_id uuid, p_role public.member_role, p_monthly_limit_minor bigint default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_old public.member_role;
begin
  perform private.uid();
  perform private.require_recent_auth();                     -- C5
  if not private.is_business_member(p_business_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  if p_role = 'owner' then perform private.err('INVALID_INPUT', 'A business has one owner.'); end if;
  if p_monthly_limit_minor is not null and p_monthly_limit_minor < 0 then
    perform private.err('INVALID_INPUT', 'The monthly limit can''t be negative.');
  end if;
  select role into v_old from public.business_members where business_id = p_business_id and user_id = p_user_id;
  if v_old is null then perform private.err('NOT_FOUND'); end if;
  if v_old = 'owner' then perform private.err('WRONG_STATE', 'The owner''s role can''t be changed.'); end if;
  update public.business_members set role = p_role, monthly_limit_minor = p_monthly_limit_minor
   where business_id = p_business_id and user_id = p_user_id;
  perform private.audit('business.member_role', 'business', p_business_id::text,
    jsonb_build_object('user_id', p_user_id, 'from', v_old, 'to', p_role));
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------------
-- Data export: the export-data edge function checks the sign-in, counts the
-- export, builds this payload, stores it privately and returns a short link.
-- Card numbers are never held by Poolr; only brand, last 4 and expiry.
-- ---------------------------------------------------------------------------
create or replace function private.export_payload(p_uid uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  with my_businesses as (
    select business_id, role from public.business_members where user_id = p_uid
  )
  select jsonb_build_object(
    'exported_at', now(),
    'profile', (select jsonb_build_object('full_name', p.full_name, 'job_title', p.job_title, 'phone', p.phone,
                  'standing', p.standing, 'pro', p.is_pro, 'created_at', p.created_at, 'email', u.email)
                  from public.profiles p join auth.users u on u.id = p.id where p.id = p_uid),
    'interests', coalesce((select jsonb_agg(c.name order by c.name) from public.member_interests i
                  join public.categories c on c.id = i.category_id where i.user_id = p_uid), '[]'),
    'businesses', coalesce((select jsonb_agg(jsonb_build_object(
                  'name', b.name, 'role', mb.role, 'country_code', b.country_code, 'company_number', b.company_number,
                  'sector', b.sector, 'size_band', b.size_band, 'postcode', b.postcode, 'town', b.town,
                  'invoice_email', b.invoice_email,
                  'team', (select coalesce(jsonb_agg(jsonb_build_object('full_name', tp.full_name, 'role', tm.role)), '[]')
                             from public.business_members tm join public.profiles tp on tp.id = tm.user_id
                            where tm.business_id = b.id),
                  'cards', case when mb.role = 'owner' then
                             (select coalesce(jsonb_agg(jsonb_build_object('brand', pm.brand, 'last4', pm.last4,
                                'exp_month', pm.exp_month, 'exp_year', pm.exp_year, 'default', pm.is_default,
                                'removed_at', pm.removed_at)), '[]')
                                from public.payment_methods pm where pm.business_id = b.id)
                           else '[]'::jsonb end,
                  'seats', (select coalesce(jsonb_agg(jsonb_build_object('product', pr.name, 'pool_number', po.number,
                              'status', s.status, 'joined_at', s.pledged_at, 'started_at', s.activated_at,
                              'leaves_at', s.leaves_at, 'left_at', s.left_at) order by s.pledged_at), '[]')
                              from public.pool_seats s join public.pools po on po.id = s.pool_id
                              join public.products pr on pr.id = s.product_id
                             where s.business_id = b.id),
                  'charges', case when mb.role in ('owner', 'invoices_only') then
                             (select coalesce(jsonb_agg(jsonb_build_object('invoice_number', ch.invoice_number,
                                'kind', ch.kind, 'amount_minor', ch.amount_minor, 'tax_minor', ch.tax_minor,
                                'currency', ch.currency, 'status', ch.status, 'paid_at', ch.paid_at,
                                'period_start', ch.period_start, 'period_end', ch.period_end) order by ch.created_at), '[]')
                                from public.charges ch where ch.business_id = b.id)
                           else '[]'::jsonb end
                  ) order by b.name)
                  from my_businesses mb join public.businesses b on b.id = mb.business_id), '[]'),
    'comments', coalesce((select jsonb_agg(jsonb_build_object('pool_id', c.pool_id, 'body', c.body,
                  'created_at', c.created_at, 'edited_at', c.edited_at, 'deleted_at', c.deleted_at) order by c.created_at)
                  from public.pool_comments c where c.author_id = p_uid), '[]'),
    'problems_reported', coalesce((select jsonb_agg(jsonb_build_object('case_number', d.case_number,
                  'category', d.category, 'details', d.details, 'status', d.status, 'created_at', d.created_at)
                  order by d.created_at)
                  from public.disputes d where d.opened_by = p_uid), '[]'),
    'notification_settings', coalesce((select jsonb_agg(jsonb_build_object('kind', n.kind, 'push', n.push, 'email', n.email))
                  from public.notification_prefs n where n.user_id = p_uid), '[]'),
    'notifications', coalesce((select jsonb_agg(jsonb_build_object('kind', n.kind, 'created_at', n.created_at,
                  'read_at', n.read_at, 'payload', n.payload) order by n.created_at)
                  from public.notifications n where n.user_id = p_uid), '[]')
  )
$$;

-- Counts an export against the daily limit; false when over it.
create or replace function private.count_export(p_uid uuid) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  return private.rate_limit('export:' || p_uid, private.rule_int('export.daily_per_person')::int, interval '1 day');
end $$;

-- ---------------------------------------------------------------------------
-- Delete account. Called through the delete-account edge function, which then
-- removes the sign-in. Businesses the person owns close with them, so it is
-- refused while any of them is still in a pool (pledged, active or on notice).
-- Comments stay in pool history without a name (leavers keep comment history).
-- ---------------------------------------------------------------------------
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

-- Export files older than an hour, for the housekeeping job to delete through
-- the storage API (deleting storage rows in SQL would leave the files behind).
create or replace function private.stale_exports(p_limit int default 500) returns setof text
language sql stable security definer set search_path = '' as $$
  select name from storage.objects
   where bucket_id = 'exports' and created_at < now() - interval '1 hour'
   order by created_at limit least(greatest(p_limit, 1), 1000)
$$;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
revoke all on function public.set_default_payment_method(uuid) from public, anon;
grant execute on function public.set_default_payment_method(uuid) to authenticated;
revoke all on function public.set_teammate_role(uuid, uuid, public.member_role, bigint) from public, anon;
grant execute on function public.set_teammate_role(uuid, uuid, public.member_role, bigint) to authenticated;
revoke all on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
revoke all on function private.export_payload(uuid) from public, anon, authenticated;
grant execute on function private.export_payload(uuid) to service_role;
revoke all on function private.count_export(uuid) from public, anon, authenticated;
grant execute on function private.count_export(uuid) to service_role;
revoke all on function private.stale_exports(int) from public, anon, authenticated;
grant execute on function private.stale_exports(int) to service_role;

-- Exports live in a private bucket with no member policies: only the edge
-- function (service role) writes them and hands out a short signed link.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('exports', 'exports', false, 52428800, array['application/json'])
on conflict (id) do nothing;
