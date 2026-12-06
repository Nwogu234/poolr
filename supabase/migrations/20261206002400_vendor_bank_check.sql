-- Vendor bank check (Confirmation of Payee), launch version. During vetting a
-- finance or admin staff member adds the vendor's sort code, account number
-- and Companies House name as a payee in Poolr's own banking app (no money
-- sent) and records the bank's answer. No money goes to a vendor's bank until
-- the vendor's current bank account (Stripe fingerprint) has a recorded match.
-- A bank change starts over. An automatic provider can later write the same
-- rows (method 'provider'). Design agreed with Gilfoyle, 6 Dec 2026.
--
-- The full account number is the only new data. It arrives once, from the
-- vendor-bank-account function, after the server has proved it is the same
-- account Stripe pays; it lives only in Vault, is shown to staff at most three
-- times per bank account, never logged, and is deleted when the check is
-- recorded, on a bank change, when the vendor is declined or deleted, and
-- after 30 days.

insert into public.rules (key, value, description) values
  ('vendor.bank_check_reveals_per_hour', '10', 'Bank-check number views one staff member can make per hour'),
  ('vendor.bank_check_reveals_per_account', '3', 'Times staff can view one bank account''s number for the check'),
  ('vendor.bank_check_keep_days', '30', 'Days an unchecked bank account number is kept for the check')
on conflict on constraint rules_unique do nothing;

create table private.vendor_bank_checks (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references public.vendors (id) on delete cascade,
  fingerprint text not null check (char_length(fingerprint) <= 64),
  status text not null default 'pending' check (status in ('pending', 'recorded')),
  result text check (result in ('match', 'close_match', 'no_match', 'unavailable')),
  name_returned text check (char_length(name_returned) <= 140),
  note text check (char_length(note) <= 1000),
  method text not null default 'manual' check (method in ('manual', 'provider')),
  provider text check (char_length(provider) <= 40),
  reveal_count int not null default 0,
  revealed_by uuid references auth.users (id),
  revealed_at timestamptz,
  checked_by uuid references auth.users (id),
  checked_at timestamptz,
  created_at timestamptz not null default now(),
  check ((status = 'recorded') = (result is not null))
);
create unique index vendor_bank_checks_one_open on private.vendor_bank_checks (vendor_id, fingerprint) where status = 'pending';
create index vendor_bank_checks_vendor on private.vendor_bank_checks (vendor_id, fingerprint, checked_at desc);

-- The number for the check: Vault id only, tied to the bank it belongs to.
create table private.vendor_bank_check_numbers (
  vendor_id uuid primary key references public.vendors (id) on delete cascade,
  fingerprint text not null,
  vault_secret_id uuid not null,
  created_at timestamptz not null default now()
);

create or replace function private.drop_bank_check_number(p_vendor_id uuid) returns boolean
language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  delete from private.vendor_bank_check_numbers where vendor_id = p_vendor_id returning vault_secret_id into v_id;
  if v_id is null then return false; end if;
  delete from vault.secrets where id = v_id;
  return true;
end $$;

-- Vault rows are not removed by the cascade when a vendor is deleted, so do it here.
create or replace function private.bank_check_number_gone() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from vault.secrets where id = old.vault_secret_id;
  return old;
end $$;
create trigger bank_check_number_gone after delete on private.vendor_bank_check_numbers
  for each row execute function private.bank_check_number_gone();

-- Called by vendor-bank-account once it has proved the number belongs to the
-- account's current default bank. Sort code and number are digits only.
create or replace function private.store_bank_check_number(p_vendor_id uuid, p_fingerprint text, p_sort_code text,
  p_account_number text) returns void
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
  perform private.audit_as('vendor', 'vendor.bank_check_number_saved', 'vendor', p_vendor_id::text);
end $$;

-- The bank account money may go to: the current fingerprint has a recorded match.
create or replace function private.bank_check_ok(p_vendor_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((select c.result = 'match'
     from private.vendor_bank_checks c join private.vendor_payment_accounts a
       on a.vendor_id = c.vendor_id and a.bank_fingerprint = c.fingerprint
    where c.vendor_id = p_vendor_id and c.status = 'recorded'
    order by c.checked_at desc limit 1), false)
$$;

create or replace function private.bank_check_state(p_vendor_id uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'status', case when a.bank_fingerprint is null then 'no_bank'
                   else coalesce((select c.result from private.vendor_bank_checks c
                                   where c.vendor_id = a.vendor_id and c.fingerprint = a.bank_fingerprint and c.status = 'recorded'
                                   order by c.checked_at desc limit 1), 'needed') end,
    'checked_at', (select c.checked_at from private.vendor_bank_checks c
                    where c.vendor_id = a.vendor_id and c.fingerprint = a.bank_fingerprint and c.status = 'recorded'
                    order by c.checked_at desc limit 1),
    'number_on_file', exists (select 1 from private.vendor_bank_check_numbers n
                               where n.vendor_id = a.vendor_id and n.fingerprint = a.bank_fingerprint),
    'bank_name', a.bank_name, 'last4', a.bank_last4, 'holder_name', a.bank_holder_name,
    'payouts_paused_until', private.payouts_paused_until(a.vendor_id))
  from private.vendor_payment_accounts a where a.vendor_id = p_vendor_id
$$;

-- Vendor owner/finance and staff: where the check stands (no numbers).
create or replace function public.vendor_bank_check_status(p_vendor_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not (private.is_vendor_member(p_vendor_id, '{owner,finance}') or private.is_staff()) then perform private.err('NOT_ALLOWED'); end if;
  return coalesce(private.bank_check_state(p_vendor_id), jsonb_build_object('status', 'no_bank', 'number_on_file', false));
end $$;

-- Staff list: vendors whose current bank account still needs the check.
create or replace function public.bank_checks_needed() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff('finance') then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(jsonb_build_object('vendor_id', v.id, 'business_name', v.business_name,
      'company_number', v.company_number, 'vendor_status', v.status, 'bank_changed_at', a.bank_changed_at,
      'check', private.bank_check_state(v.id)) order by a.bank_changed_at nulls first)
    from private.vendor_payment_accounts a join public.vendors v on v.id = a.vendor_id
   where a.bank_fingerprint is not null and not private.bank_check_ok(v.id)
     and v.status not in ('declined', 'left')), '[]');
end $$;

-- Staff see the number to run the check. Finance or admin, not on the
-- vendor's team, fresh sign-in, rate-limited, at most 3 views per bank
-- account, audited, and the vendor's owner is told.
create or replace function public.reveal_vendor_bank_for_check(p_vendor_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare a private.vendor_payment_accounts; v public.vendors; v_value text; v_check private.vendor_bank_checks;
begin
  perform private.uid();
  if not private.is_staff('finance') or private.is_vendor_member(p_vendor_id) then perform private.err('NOT_ALLOWED'); end if;
  perform private.require_recent_auth();
  if not private.rate_limit('bank_check_reveal:' || auth.uid(), private.rule_int('vendor.bank_check_reveals_per_hour')::int,
                            interval '1 hour') then
    perform private.err('RATE_LIMITED');
  end if;
  select * into a from private.vendor_payment_accounts where vendor_id = p_vendor_id for update;
  if a.bank_fingerprint is null then perform private.err('NOT_FOUND', 'This vendor has no bank account yet.'); end if;
  if private.bank_check_ok(p_vendor_id) then perform private.err('WRONG_STATE', 'This bank account is already checked.'); end if;
  select d.decrypted_secret into v_value
    from private.vendor_bank_check_numbers n join vault.decrypted_secrets d on d.id = n.vault_secret_id
   where n.vendor_id = p_vendor_id and n.fingerprint = a.bank_fingerprint;
  if v_value is null then perform private.err('NOT_FOUND', 'Ask the vendor to enter their bank details again.'); end if;
  insert into private.vendor_bank_checks (vendor_id, fingerprint) values (p_vendor_id, a.bank_fingerprint)
  on conflict (vendor_id, fingerprint) where status = 'pending' do nothing;
  select * into v_check from private.vendor_bank_checks
   where vendor_id = p_vendor_id and fingerprint = a.bank_fingerprint and status = 'pending' for update;
  if v_check.reveal_count >= private.rule_int('vendor.bank_check_reveals_per_account')::int then
    perform private.err('RATE_LIMITED', 'This number has been viewed the most times allowed. Ask another admin.');
  end if;
  update private.vendor_bank_checks set reveal_count = reveal_count + 1, revealed_by = auth.uid(), revealed_at = now()
   where id = v_check.id;
  select * into v from public.vendors where id = p_vendor_id;
  perform private.audit('vendor.bank_check_number_viewed', 'vendor', p_vendor_id::text,
                        jsonb_build_object('check_id', v_check.id, 'view', v_check.reveal_count + 1));
  insert into private.outbox (kind, user_id, payload)  -- owner only (no vendor_id, so not the whole team)
  select 'vendor.bank_check_viewed', m.user_id, jsonb_build_object('vendor_id', p_vendor_id)
    from public.vendor_members m where m.vendor_id = p_vendor_id and m.role = 'owner';
  return jsonb_build_object('check_id', v_check.id, 'sort_code', split_part(v_value, ' ', 1),
    'account_number', split_part(v_value, ' ', 2), 'payee_name', v.business_name, 'company_number', v.company_number,
    'bank_name', a.bank_name, 'last4', a.bank_last4);
end $$;

-- Records the bank's answer. A money action (one person's "match" unlocks
-- payouts): fresh sign-in, rate-limited, never the vendor's own team, tied to
-- the bank the number was shown for, audited, and every admin is told.
create or replace function public.record_vendor_bank_check(p_check_id uuid, p_result text, p_name_returned text default null,
  p_note text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare c private.vendor_bank_checks; a private.vendor_payment_accounts;
begin
  perform private.uid();
  if p_result is null or p_result not in ('match', 'close_match', 'no_match', 'unavailable') then
    perform private.err('INVALID_INPUT', 'Pick the answer your bank gave.');
  end if;
  if char_length(p_name_returned) > 140 or char_length(p_note) > 1000 then perform private.err('INVALID_INPUT'); end if;
  select * into c from private.vendor_bank_checks where id = p_check_id;
  if c.id is null or not private.is_staff('finance') or private.is_vendor_member(c.vendor_id) then
    perform private.err('NOT_ALLOWED');
  end if;
  perform private.staff_money_action();
  select * into a from private.vendor_payment_accounts where vendor_id = c.vendor_id for update;  -- same lock as vendor_bank_seen
  select * into c from private.vendor_bank_checks where id = p_check_id for update;
  if c.status <> 'pending' then perform private.err('WRONG_STATE', 'This check is already recorded.'); end if;
  if a.bank_fingerprint is distinct from c.fingerprint then
    perform private.err('BANK_CHANGED', 'The vendor changed their bank account. Start a new check.');
  end if;
  update private.vendor_bank_checks
     set status = 'recorded', result = p_result, name_returned = nullif(btrim(p_name_returned), ''),
         note = nullif(btrim(p_note), ''), checked_by = auth.uid(), checked_at = now()
   where id = c.id;
  perform private.drop_bank_check_number(c.vendor_id);
  perform private.audit('vendor.bank_check_recorded', 'vendor', c.vendor_id::text,
                        jsonb_build_object('check_id', c.id, 'result', p_result));
  insert into private.outbox (kind, user_id, payload)
  select 'staff.bank_check_recorded', s.user_id,
         jsonb_build_object('vendor_id', c.vendor_id, 'result', p_result, 'by', auth.uid())
    from public.staff s where s.role = 'admin' and s.active;
  insert into private.outbox (kind, user_id, payload)
  select 'vendor.bank_check_done', m.user_id, jsonb_build_object('vendor_id', c.vendor_id, 'result', p_result)
    from public.vendor_members m where m.vendor_id = c.vendor_id and m.role in ('owner', 'finance');
  return jsonb_build_object('ok', true, 'result', p_result, 'payouts_allowed', p_result = 'match');
end $$;

-- For a provider later (service role): same row, method 'provider'.
create or replace function private.record_provider_bank_check(p_vendor_id uuid, p_fingerprint text, p_result text,
  p_provider text, p_name_returned text default null) returns boolean
language plpgsql security definer set search_path = '' as $$
declare a private.vendor_payment_accounts;
begin
  if p_result not in ('match', 'close_match', 'no_match', 'unavailable') then perform private.err('INVALID_INPUT'); end if;
  select * into a from private.vendor_payment_accounts where vendor_id = p_vendor_id for update;
  if a.bank_fingerprint is distinct from p_fingerprint then return false; end if;
  insert into private.vendor_bank_checks (vendor_id, fingerprint, status, result, name_returned, method, provider, checked_at)
  values (p_vendor_id, p_fingerprint, 'recorded', p_result, left(p_name_returned, 140), 'provider', left(p_provider, 40), now());
  perform private.drop_bank_check_number(p_vendor_id);
  perform private.audit_as('provider', 'vendor.bank_check_recorded', 'vendor', p_vendor_id::text,
                           jsonb_build_object('result', p_result, 'provider', p_provider));
  return true;
end $$;

-- A bank change drops the stored number for the old account; the new
-- account has no check, so money stops until it is checked.
create or replace function private.bank_check_on_change() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.bank_fingerprint is distinct from old.bank_fingerprint then
    delete from private.vendor_bank_check_numbers where vendor_id = new.vendor_id and fingerprint is distinct from new.bank_fingerprint;
  end if;
  return new;
end $$;
create trigger bank_check_on_change after update of bank_fingerprint on private.vendor_payment_accounts
  for each row execute function private.bank_check_on_change();

-- Daily (with purge_vendor_secrets): numbers older than 30 days, or for
-- declined, left or suspended vendors.
create or replace function private.purge_bank_check_numbers() returns int
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  for r in select n2.vendor_id from private.vendor_bank_check_numbers n2 join public.vendors v on v.id = n2.vendor_id
            where n2.created_at < now() - make_interval(days => private.rule_int('vendor.bank_check_keep_days')::int)
               or v.status in ('declined', 'left', 'suspended') loop
    if private.drop_bank_check_number(r.vendor_id) then
      perform private.audit_as('cron', 'vendor.bank_check_number_purged', 'vendor', r.vendor_id::text);
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;

-- ---------------------------------------------------------------------------
-- Money to the bank. Connected accounts are on manual payouts: our transfer
-- puts the vendor's share in their Stripe balance, and only payout-runner
-- moves it to the bank, to the external account whose fingerprint was
-- checked, and only with a match and no bank-change pause.
-- ---------------------------------------------------------------------------
create table private.bank_payouts (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references public.vendors (id),
  stripe_payout_id text unique,
  external_account_id text not null,
  fingerprint text not null,
  amount_minor bigint not null check (amount_minor > 0),
  currency char(3) not null,
  status text not null default 'pending' check (status in ('pending', 'in_transit', 'paid', 'failed', 'canceled')),
  failure_code text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function private.bank_payouts_due() returns table (vendor_id uuid, stripe_account_id text, fingerprint text)
language sql stable security definer set search_path = '' as $$
  select a.vendor_id, a.stripe_account_id, a.bank_fingerprint
    from private.vendor_payment_accounts a join public.vendors v on v.id = a.vendor_id
   where a.stripe_account_id is not null and a.bank_fingerprint is not null
     and v.status not in ('suspended', 'declined')
     and private.bank_check_ok(a.vendor_id) and private.payouts_paused_until(a.vendor_id) is null
$$;

-- Re-checked under the account lock right before the payout is created.
create or replace function private.start_bank_payout(p_vendor_id uuid, p_fingerprint text, p_external_account text,
  p_amount bigint, p_currency text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare a private.vendor_payment_accounts; v_id uuid;
begin
  select * into a from private.vendor_payment_accounts where vendor_id = p_vendor_id for update;
  if a.bank_fingerprint is distinct from p_fingerprint or not private.bank_check_ok(p_vendor_id)
     or private.payouts_paused_until(p_vendor_id) is not null then
    return null;
  end if;
  insert into private.bank_payouts (vendor_id, external_account_id, fingerprint, amount_minor, currency)
  values (p_vendor_id, p_external_account, p_fingerprint, p_amount, upper(p_currency)) returning id into v_id;
  return v_id;
end $$;

create or replace function private.bank_payout_created(p_id uuid, p_stripe_payout text) returns void
language sql security definer set search_path = '' as $$
  update private.bank_payouts set stripe_payout_id = p_stripe_payout, status = 'in_transit', updated_at = now() where id = p_id;
$$;

-- Webhook (payout.paid / payout.failed / payout.canceled on a connected account).
create or replace function private.bank_payout_status(p_stripe_payout text, p_status text, p_failure text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare b private.bank_payouts;
begin
  update private.bank_payouts set status = p_status, failure_code = left(p_failure, 80), updated_at = now()
   where stripe_payout_id = p_stripe_payout and status not in ('paid', 'failed', 'canceled') and p_status in ('paid', 'failed', 'canceled')
  returning * into b;
  if b.id is null then return; end if;
  if p_status = 'paid' then
    perform private.notify('payout.paid', null, jsonb_build_object('amount_minor', b.amount_minor, 'currency', b.currency),
                           null, b.vendor_id);
  else
    perform private.notify('payout.bank_failed', null, jsonb_build_object('amount_minor', b.amount_minor, 'currency', b.currency),
                           null, b.vendor_id);
    insert into private.outbox (kind, payload) values ('staff.bank_payout_failed', jsonb_build_object('vendor_id', b.vendor_id,
                                                         'failure', left(p_failure, 80)));
  end if;
end $$;

-- Our transfer reaching the vendor's Stripe balance is "sent", not "paid";
-- payout.paid now means the money reached their bank (webhook above).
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
    perform private.notify('payout.sent', null, jsonb_build_object('payout_id', v.id, 'amount_minor', v.amount_minor,
                           'currency', v.currency, 'bank_check_ok', private.bank_check_ok(v.vendor_id)), null, v.vendor_id);
  end if;
end $$;

-- The daily secrets purge also clears bank-check numbers.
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
  return n + private.purge_bank_check_numbers();
end $$;

alter table private.vendor_bank_checks enable row level security;
alter table private.vendor_bank_check_numbers enable row level security;
alter table private.bank_payouts enable row level security;

do $$
declare f text;
begin
  foreach f in array array['vendor_bank_check_status(uuid)', 'bank_checks_needed()', 'reveal_vendor_bank_for_check(uuid)',
                           'record_vendor_bank_check(uuid,text,text,text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
  foreach f in array array['drop_bank_check_number(uuid)', 'store_bank_check_number(uuid,text,text,text)', 'bank_check_ok(uuid)',
                           'bank_check_state(uuid)', 'record_provider_bank_check(uuid,text,text,text,text)',
                           'purge_bank_check_numbers()', 'bank_payouts_due()', 'start_bank_payout(uuid,text,text,bigint,text)',
                           'bank_payout_created(uuid,text)', 'bank_payout_status(text,text,text)'] loop
    execute format('revoke all on function private.%s from public, anon, authenticated', f);
    execute format('grant execute on function private.%s to service_role', f);
  end loop;
  revoke all on function private.bank_check_number_gone() from public, anon, authenticated;
  revoke all on function private.bank_check_on_change() from public, anon, authenticated;
end $$;

-- ---------------------------------------------------------------------------
-- Keeping payouts manual (Express users could otherwise change the schedule
-- or pay themselves out) and spotting payouts we did not create (Gilfoyle).
-- ---------------------------------------------------------------------------
create or replace function private.alert_admins(p_kind text, p_payload jsonb) returns void
language sql security definer set search_path = '' as $$
  insert into private.outbox (kind, user_id, payload)
  select p_kind, s.user_id, p_payload from public.staff s where s.role = 'admin' and s.active;
$$;

create or replace function private.vendor_stripe_accounts() returns table (vendor_id uuid, stripe_account_id text)
language sql stable security definer set search_path = '' as $$
  select vendor_id, stripe_account_id from private.vendor_payment_accounts where stripe_account_id is not null
$$;

create or replace function private.payout_schedule_reset(p_stripe_account text, p_was text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_vendor uuid;
begin
  select vendor_id into v_vendor from private.vendor_payment_accounts where stripe_account_id = p_stripe_account;
  perform private.alert_admins('staff.payout_schedule_reset', jsonb_build_object('vendor_id', v_vendor, 'was', left(p_was, 20)));
  perform private.audit_as('stripe', 'vendor.payout_schedule_reset', 'vendor', v_vendor::text, jsonb_build_object('was', left(p_was, 20)));
end $$;

-- payout.created on a vendor account: ours (save the Stripe id, which also
-- heals a timed-out create) or not (the caller cancels it; admins alerted).
create or replace function private.bank_payout_seen(p_stripe_account text, p_stripe_payout text, p_bank_payout_id text)
returns boolean language plpgsql security definer set search_path = '' as $$
declare v_vendor uuid; v_id uuid;
begin
  select vendor_id into v_vendor from private.vendor_payment_accounts where stripe_account_id = p_stripe_account;
  if exists (select 1 from private.bank_payouts where stripe_payout_id = p_stripe_payout and vendor_id = v_vendor) then return true; end if;
  if p_bank_payout_id ~ '^[0-9a-f-]{36}$' then
    update private.bank_payouts set stripe_payout_id = p_stripe_payout, status = 'in_transit', updated_at = now()
     where id = p_bank_payout_id::uuid and vendor_id = v_vendor and stripe_payout_id is null
    returning id into v_id;
    if v_id is not null then return true; end if;
  end if;
  perform private.alert_admins('staff.unexpected_payout', jsonb_build_object('vendor_id', v_vendor, 'stripe_payout_id', p_stripe_payout));
  perform private.audit_as('stripe', 'vendor.unexpected_payout', 'vendor', v_vendor::text, jsonb_build_object('payout', p_stripe_payout));
  return false;
end $$;

-- A final payout status for a payout we have no row for is an alert too.
create or replace function private.bank_payout_status(p_stripe_payout text, p_status text, p_failure text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare b private.bank_payouts;
begin
  if not exists (select 1 from private.bank_payouts where stripe_payout_id = p_stripe_payout) then
    perform private.alert_admins('staff.unexpected_payout', jsonb_build_object('stripe_payout_id', p_stripe_payout, 'status', p_status));
    return;
  end if;
  update private.bank_payouts set status = p_status, failure_code = left(p_failure, 80), updated_at = now()
   where stripe_payout_id = p_stripe_payout and status not in ('paid', 'failed', 'canceled') and p_status in ('paid', 'failed', 'canceled')
  returning * into b;
  if b.id is null then return; end if;
  if p_status = 'paid' then
    perform private.notify('payout.paid', null, jsonb_build_object('amount_minor', b.amount_minor, 'currency', b.currency),
                           null, b.vendor_id);
  else
    perform private.notify('payout.bank_failed', null, jsonb_build_object('amount_minor', b.amount_minor, 'currency', b.currency),
                           null, b.vendor_id);
    insert into private.outbox (kind, payload) values ('staff.bank_payout_failed', jsonb_build_object('vendor_id', b.vendor_id,
                                                         'failure', left(p_failure, 80)));
  end if;
end $$;

-- Staff list with the open check, so three views never strand a vendor.
create or replace function public.bank_checks_needed() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff('finance') then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(jsonb_build_object('vendor_id', v.id, 'business_name', v.business_name,
      'company_number', v.company_number, 'vendor_status', v.status, 'bank_changed_at', a.bank_changed_at,
      'check', private.bank_check_state(v.id),
      'open_check_id', c.id, 'reveal_count', coalesce(c.reveal_count, 0), 'revealed_by',
      (select display_name from public.staff where user_id = c.revealed_by)) order by a.bank_changed_at nulls first)
    from private.vendor_payment_accounts a join public.vendors v on v.id = a.vendor_id
    left join private.vendor_bank_checks c on c.vendor_id = a.vendor_id and c.fingerprint = a.bank_fingerprint and c.status = 'pending'
   where a.bank_fingerprint is not null and not private.bank_check_ok(v.id)
     and v.status not in ('declined', 'left')), '[]');
end $$;

-- Staff below finance see the status only.
create or replace function public.vendor_bank_check_status(p_vendor_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v jsonb;
begin
  perform private.uid();
  if not (private.is_vendor_member(p_vendor_id, '{owner,finance}') or private.is_staff()) then perform private.err('NOT_ALLOWED'); end if;
  v := coalesce(private.bank_check_state(p_vendor_id), jsonb_build_object('status', 'no_bank', 'number_on_file', false));
  if not private.is_vendor_member(p_vendor_id, '{owner,finance}') and not private.is_staff('finance') then
    return jsonb_build_object('status', v ->> 'status', 'checked_at', v -> 'checked_at');
  end if;
  return v;
end $$;

do $$
declare f text;
begin
  foreach f in array array['alert_admins(text,jsonb)', 'vendor_stripe_accounts()', 'payout_schedule_reset(text,text)',
                           'bank_payout_seen(text,text,text)'] loop
    execute format('revoke all on function private.%s from public, anon, authenticated', f);
    execute format('grant execute on function private.%s to service_role', f);
  end loop;
end $$;

-- ---------------------------------------------------------------------------
-- Express accounts (Stripe collects requirements): Poolr may set the bank only
-- until the first Account Link exists. After that the vendor changes their
-- bank inside Stripe and re-enters the number in Poolr for the check.
-- ---------------------------------------------------------------------------
alter table private.vendor_payment_accounts add column stripe_link_at timestamptz;

create or replace function private.mark_connect_link(p_vendor_id uuid) returns void
language sql security definer set search_path = '' as $$
  update private.vendor_payment_accounts set stripe_link_at = coalesce(stripe_link_at, now()) where vendor_id = p_vendor_id;
$$;

create or replace function private.connect_link_made(p_vendor_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((select stripe_link_at is not null from private.vendor_payment_accounts where vendor_id = p_vendor_id), false)
$$;

revoke all on function private.mark_connect_link(uuid) from public, anon, authenticated;
revoke all on function private.connect_link_made(uuid) from public, anon, authenticated;
grant execute on function private.mark_connect_link(uuid) to service_role;
grant execute on function private.connect_link_made(uuid) to service_role;
