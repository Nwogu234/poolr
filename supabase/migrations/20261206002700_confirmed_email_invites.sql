-- Invites trust only an email address the person has proven (Gilfoyle): the
-- confirmed address on auth.users, never the token's email claim alone.

create or replace function private.confirmed_email() returns extensions.citext
language sql stable security definer set search_path = '' as $$
  select u.email::extensions.citext from auth.users u where u.id = auth.uid() and u.email_confirmed_at is not null
$$;
revoke all on function private.confirmed_email() from public, anon;
grant execute on function private.confirmed_email() to authenticated;

drop policy invites_read on public.team_invites;
create policy invites_read on public.team_invites for select to authenticated
  using (email = private.confirmed_email()
         or (business_id is not null and private.is_business_member(business_id, '{owner}'))
         or (vendor_id is not null and private.is_vendor_member(vendor_id, '{owner}'))
         or private.is_staff());

create or replace function public.accept_invite(p_invite_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.uid(); i public.team_invites;
begin
  select * into i from public.team_invites where id = p_invite_id for update;
  if not found or i.email is distinct from private.confirmed_email() then perform private.err('NOT_FOUND'); end if;
  if i.accepted_at is not null or i.expires_at < now() then perform private.err('WRONG_STATE', 'This invite has expired or was used.'); end if;
  if i.business_id is not null then
    insert into public.business_members (business_id, user_id, role, monthly_limit_minor)
    values (i.business_id, v_uid, i.member_role, i.monthly_limit_minor)
    on conflict (business_id, user_id) do nothing;
  else
    insert into public.vendor_members (vendor_id, user_id, role)
    values (i.vendor_id, v_uid, i.vendor_role)
    on conflict (vendor_id, user_id) do nothing;
  end if;
  update public.team_invites set accepted_at = now(), accepted_by = v_uid where id = i.id;
  perform private.audit('invite.accept', 'invite', i.id::text);
  return jsonb_build_object('business_id', i.business_id, 'vendor_id', i.vendor_id);
end $$;
