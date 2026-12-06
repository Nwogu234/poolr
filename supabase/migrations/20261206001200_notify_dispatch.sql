-- Email and push delivery (notify-dispatch). Emails to people outside Poolr
-- (pool invites and vendor invites) are claimed here with what the email
-- needs, plain text only; unsubscribed addresses are skipped.

insert into public.rules (key, value, description) values
  ('invite.recipient_weekly', '3', 'Pool invite emails one address can get in 7 days')
on conflict on constraint rules_unique do nothing;

-- Mail apps turn anything that looks like a web or email address into a
-- link, so names that go into emails can't contain one (Gilfoyle, PR 16).
create or replace function private.looks_like_link(p text) returns boolean
language sql immutable set search_path = '' as $$
  select coalesce(p, '') ~* '(://|www\.|@|\m[a-z0-9-]+\.[a-z]{2,}\M)';
$$;

create or replace function private.check_names() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_table_name = 'businesses' then
    if private.looks_like_link(new.name) then
      perform private.err('INVALID_INPUT', 'Names can''t contain web or email addresses.');
    end if;
  else
    -- Many software vendors are named after their domain (monday.com), so a
    -- bare domain is allowed in a vendor's name and defanged in emails; links,
    -- "www." and email addresses are not. Product names allow none.
    if new.vendor_name ~* '(://|www\.|@)' or private.looks_like_link(new.product_name) then
      perform private.err('INVALID_INPUT', 'Names can''t contain web or email addresses.');
    end if;
  end if;
  return new;
end $$;
create trigger businesses_check_names before insert or update of name on public.businesses
  for each row execute function private.check_names();
create trigger connect_pools_check_names before insert or update of vendor_name, product_name on public.connect_pools
  for each row execute function private.check_names();

-- Gilfoyle follow-up: the invite result no longer says whether an email went out.
create or replace function public.invite_vendor_to_poolr(p_connect_pool_id uuid, p_business_id uuid, p_email text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_email text := lower(btrim(p_email)); r private.invite_recipients; v_sent boolean := false;
begin
  perform private.uid();
  if not private.is_business_member(p_business_id, '{owner,can_join}')
     or not exists (select 1 from public.connect_pool_members where connect_pool_id = p_connect_pool_id and business_id = p_business_id) then
    perform private.err('NOT_ALLOWED');
  end if;
  if v_email is not null and (v_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' or char_length(v_email) > 254) then
    perform private.err('INVALID_INPUT', 'Please check the email address.');
  end if;
  if not exists (select 1 from public.connect_pools where id = p_connect_pool_id and status = 'open') then
    perform private.err('WRONG_STATE');
  end if;
  insert into private.vendor_invites (connect_pool_id, business_id, email, invited_by)
  values (p_connect_pool_id, p_business_id, v_email, auth.uid())
  on conflict (connect_pool_id, business_id) do update set email = coalesce(private.vendor_invites.email, excluded.email);
  if v_email is not null
     and not exists (select 1 from private.vendor_invites where connect_pool_id = p_connect_pool_id and email is not null
                       and business_id <> p_business_id) then
    insert into private.invite_recipients (email) values (v_email) on conflict (email) do nothing;
    select * into r from private.invite_recipients where email = v_email for update;
    if r.unsubscribed_at is null
       and (r.last_sent_at is null or r.last_sent_at < now() - make_interval(days => private.rule_int('connect.invite_resend_days')::int)) then
      if not private.rate_limit('vendor_invite:' || auth.uid()::text, private.rule_int('connect.daily_invites')::int, interval '1 day') then
        perform private.err('RATE_LIMITED');
      end if;
      update private.invite_recipients set last_sent_at = now() where email = v_email;
      insert into private.outbox (kind, payload) values ('connect.vendor_invite',
        jsonb_build_object('to', v_email, 'connect_pool_id', p_connect_pool_id, 'unsubscribe_token', r.unsubscribe_token));
      v_sent := true;
    end if;
  end if;
  -- Whether an email went out is not returned: it would show who unsubscribed.
  return jsonb_build_object('ok', true,
                            'asks', (select count(*) from private.vendor_invites where connect_pool_id = p_connect_pool_id));
end $$;

-- Pool invites get the same unsubscribe and suppression as vendor invites.
create or replace function private.claim_external_emails(p_limit int default 50)
returns table (job_id bigint, kind text, to_email text, data jsonb, unsubscribe_token text)
language plpgsql security definer set search_path = '' as $$
declare o record; r private.invite_recipients;
begin
  for o in
    select * from private.outbox
     where sent_at is null and outbox.kind in ('pool.invite_email', 'connect.vendor_invite')
     order by id limit least(greatest(coalesce(p_limit, 50), 1), 200) for update skip locked
  loop
    update private.outbox set sent_at = now() where id = o.id;
    insert into private.invite_recipients (email) values (o.payload ->> 'to') on conflict (email) do nothing;
    select * into r from private.invite_recipients where email = (o.payload ->> 'to');
    -- Unsubscribed, or already sent enough pool invites this week: not sent
    -- (the inviter was told the same either way).
    if r.unsubscribed_at is not null
       or (o.kind = 'pool.invite_email'
           and (select count(*) from private.outbox x
                 where x.kind = 'pool.invite_email' and x.payload ->> 'to' = o.payload ->> 'to' and x.id <> o.id
                   and x.sent_at > now() - interval '7 days' and x.failed_at is null) >= private.rule_int('invite.recipient_weekly')) then
      update private.outbox set failed_at = now(), last_error = 'suppressed' where id = o.id;
      continue;
    end if;
    job_id := o.id; kind := o.kind; to_email := r.email::text; unsubscribe_token := r.unsubscribe_token;
    if o.kind = 'pool.invite_email' then
      data := (select jsonb_build_object(
                 'inviter_first_name', nullif(split_part(coalesce(pf.full_name, ''), ' ', 1), ''),
                 'business_name', b.name,
                 'product_name', pr.name,
                 'vendor_name', coalesce(v.trading_name, v.business_name),
                 'share_slug', p.share_slug)
                from public.pools p join public.products pr on pr.id = p.product_id join public.vendors v on v.id = pr.vendor_id
                left join public.businesses b on b.id = o.business_id
                left join public.profiles pf on pf.id = o.user_id
               where p.id = (o.payload ->> 'pool_id')::uuid);
    else
      data := (select jsonb_build_object('vendor_name', c.vendor_name,
                 'member_count', (select count(*) from public.connect_pool_members m where m.connect_pool_id = c.id))
                from public.connect_pools c where c.id = (o.payload ->> 'connect_pool_id')::uuid);
    end if;
    continue when data is null;
    return next;
  end loop;
end $$;
revoke all on function private.claim_external_emails(int) from public;
grant execute on function private.claim_external_emails(int) to service_role;
