-- Vendor bank account (V0 step 2 and Settings), Stripe Connect onboarding
-- bookkeeping, and the reviewer test login kept in Supabase Vault.

insert into public.rules (key, value, description) values
  ('vendor.secret_reveals_per_hour', '20', 'Test-login reveals one staff member can make per hour'),
  ('vendor.secret_keep_days', '30', 'Days a vendor''s test login is kept after vetting ends'),
  ('vendor.bank_changes_per_day', '3', 'Bank account changes a vendor can make per day')
on conflict on constraint rules_unique do nothing;

alter table private.vendor_payment_accounts add column bank_holder_name text check (char_length(bank_holder_name) <= 120);

-- ---------------------------------------------------------------------------
-- Stripe Connect account and bank details (edge functions and webhook only)
-- ---------------------------------------------------------------------------
create or replace function private.vendor_stripe_account(p_vendor_id uuid) returns text
language sql stable security definer set search_path = '' as $$
  select stripe_account_id from private.vendor_payment_accounts where vendor_id = p_vendor_id
$$;

create or replace function private.set_vendor_stripe_account(p_vendor_id uuid, p_account text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  insert into private.vendor_payment_accounts (vendor_id, stripe_account_id) values (p_vendor_id, p_account)
  on conflict (vendor_id) do update set stripe_account_id = coalesce(private.vendor_payment_accounts.stripe_account_id, excluded.stripe_account_id);
  perform private.audit_as('stripe', 'vendor.connect_account', 'vendor', p_vendor_id::text);
end $$;

alter table private.vendor_payment_accounts add column bank_fingerprint text check (char_length(bank_fingerprint) <= 64);

-- The account's current default bank, as fetched from Stripe (never taken
-- from whichever bank object an event carries). Stores the details; only a
-- different bank (fingerprint) counts as a change: C3 pause, owner, finance
-- and staff told, audited. The name check compares the account holder with
-- the company name (Ltd/Limited, case and punctuation ignored).
create or replace function private.vendor_bank_seen(p_stripe_account text, p_fingerprint text, p_bank_name text,
  p_last4 text, p_holder text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare a private.vendor_payment_accounts; v_matches boolean; v_changed boolean;
begin
  select * into a from private.vendor_payment_accounts where stripe_account_id = p_stripe_account for update;
  if a.vendor_id is null or p_fingerprint is null then return null; end if;
  select private.same_company_name(coalesce(p_holder, ''), business_name) into v_matches from public.vendors where id = a.vendor_id;
  v_changed := a.bank_fingerprint is distinct from p_fingerprint;
  update private.vendor_payment_accounts
     set bank_fingerprint = p_fingerprint, bank_name = left(p_bank_name, 80),
         bank_last4 = case when p_last4 ~ '^[0-9]{4}$' then p_last4 end,
         bank_holder_name = left(p_holder, 120), bank_name_matches = v_matches,
         bank_changed_at = case when v_changed then now() else bank_changed_at end
   where vendor_id = a.vendor_id;
  if v_changed then
    insert into private.outbox (kind, user_id, vendor_id, payload)
    select 'vendor.bank_changed', m.user_id, a.vendor_id, jsonb_build_object('payouts_paused_days', private.rule_int('payout.bank_change_hold_days'))
      from public.vendor_members m where m.vendor_id = a.vendor_id and m.role in ('owner', 'finance');
    insert into private.outbox (kind, payload) values ('staff.vendor_bank_changed', jsonb_build_object('vendor_id', a.vendor_id));
    perform private.audit_as('stripe', 'vendor.bank_changed', 'vendor', a.vendor_id::text, jsonb_build_object('last4', p_last4));
  end if;
  return jsonb_build_object('vendor_id', a.vendor_id, 'name_matches', v_matches, 'changed', v_changed);
end $$;

-- Payouts paused until (C3), for the bank-account answer.
create or replace function private.payouts_paused_until(p_vendor_id uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select bank_changed_at + make_interval(days => private.rule_int('payout.bank_change_hold_days')::int)
    from private.vendor_payment_accounts
   where vendor_id = p_vendor_id
     and bank_changed_at > now() - make_interval(days => private.rule_int('payout.bank_change_hold_days')::int)
$$;

-- ---------------------------------------------------------------------------
-- Reviewer test login (Gilfoyle): the value lives in Vault; we keep its id.
-- Vendors set, replace or delete it but never read it back. Staff reveal it
-- through one audited, rate-limited call that needs a recent sign-in. It never
-- goes into Claude's context, logs, notifications, exports or realtime.
-- ---------------------------------------------------------------------------
create table private.vendor_secrets (
  vendor_id uuid not null references public.vendors (id) on delete cascade,
  kind text not null check (kind in ('test_login')),
  vault_secret_id uuid not null,
  updated_at timestamptz not null default now(),
  primary key (vendor_id, kind)
);

create or replace function private.drop_vendor_secret(p_vendor_id uuid) returns boolean
language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  delete from private.vendor_secrets where vendor_id = p_vendor_id and kind = 'test_login' returning vault_secret_id into v_id;
  if v_id is null then return false; end if;
  delete from vault.secrets where id = v_id;
  return true;
end $$;

create or replace function public.set_vendor_test_login(p_vendor_id uuid, p_value text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  perform private.uid();
  if not private.is_vendor_member(p_vendor_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  if p_value is null or char_length(btrim(p_value)) not between 1 and 500 then
    perform private.err('INVALID_INPUT', 'Please keep the test login under 500 characters.');
  end if;
  if private.has_payment_details(p_value) then
    perform private.err('INVALID_INPUT', 'Please don''t include card or bank details.');
  end if;
  select vault_secret_id into v_id from private.vendor_secrets where vendor_id = p_vendor_id and kind = 'test_login';
  if v_id is null then
    v_id := vault.create_secret(btrim(p_value), 'vendor_test_login_' || p_vendor_id, 'Reviewer test login');
    insert into private.vendor_secrets (vendor_id, kind, vault_secret_id) values (p_vendor_id, 'test_login', v_id);
  else
    perform vault.update_secret(v_id, btrim(p_value));
    update private.vendor_secrets set updated_at = now() where vendor_id = p_vendor_id and kind = 'test_login';
  end if;
  update private.vetting_requests set resolved_at = now()
   where vendor_id = p_vendor_id and kind = 'test_login' and resolved_at is null;
  perform private.audit('vendor.test_login_set', 'vendor', p_vendor_id::text);
  return jsonb_build_object('ok', true, 'saved_at', now());
end $$;

create or replace function public.delete_vendor_test_login(p_vendor_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_vendor_member(p_vendor_id, '{owner}') then perform private.err('NOT_ALLOWED'); end if;
  if private.drop_vendor_secret(p_vendor_id) then
    perform private.audit('vendor.test_login_deleted', 'vendor', p_vendor_id::text);
  end if;
  return jsonb_build_object('ok', true);
end $$;

-- What a vendor (or staff) may know without the value itself.
create or replace function public.vendor_test_login_status(p_vendor_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.require_vendor_member(p_vendor_id);
  return jsonb_build_object('saved', exists (select 1 from private.vendor_secrets where vendor_id = p_vendor_id and kind = 'test_login'),
    'saved_at', (select updated_at from private.vendor_secrets where vendor_id = p_vendor_id and kind = 'test_login'));
end $$;

create or replace function public.reveal_vendor_test_login(p_vendor_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_value text;
begin
  perform private.uid();
  if not private.is_staff() or private.is_vendor_member(p_vendor_id) then perform private.err('NOT_ALLOWED'); end if;
  perform private.require_recent_auth();
  if not private.rate_limit('secret_reveal:' || auth.uid(), private.rule_int('vendor.secret_reveals_per_hour')::int, interval '1 hour') then
    perform private.err('RATE_LIMITED');
  end if;
  select d.decrypted_secret into v_value
    from private.vendor_secrets s join vault.decrypted_secrets d on d.id = s.vault_secret_id
   where s.vendor_id = p_vendor_id and s.kind = 'test_login';
  if v_value is null then perform private.err('NOT_FOUND'); end if;
  perform private.audit('vendor.test_login_revealed', 'vendor', p_vendor_id::text);
  return jsonb_build_object('value', v_value);
end $$;

-- Daily: delete test logins 30 days after vetting ended (approved or declined).
create or replace function private.purge_vendor_secrets() returns int
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  for r in select s.vendor_id from private.vendor_secrets s join public.vetting_applications a on a.vendor_id = s.vendor_id
            where a.decided_at < now() - make_interval(days => private.rule_int('vendor.secret_keep_days')::int) loop
    if private.drop_vendor_secret(r.vendor_id) then
      perform private.audit_as('cron', 'vendor.test_login_purged', 'vendor', r.vendor_id::text);
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array['set_vendor_test_login(uuid,text)', 'delete_vendor_test_login(uuid)',
                           'vendor_test_login_status(uuid)', 'reveal_vendor_test_login(uuid)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
  foreach f in array array['vendor_stripe_account(uuid)', 'set_vendor_stripe_account(uuid,text)',
                           'vendor_bank_seen(text,text,text,text,text)', 'payouts_paused_until(uuid)',
                           'drop_vendor_secret(uuid)', 'purge_vendor_secrets()'] loop
    execute format('revoke all on function private.%s from public, anon, authenticated', f);
    execute format('grant execute on function private.%s to service_role', f);
  end loop;
end $$;
