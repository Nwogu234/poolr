-- A pool starting tells its members and the vendor's team (one place for both
-- ways a pool starts: the joiner that reaches the start number, and the
-- kickoff job). Vendor disputes show the refund the member asked for.

create or replace function private.pool_kicked_off_notice() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_price bigint; v_vendor uuid;
begin
  select p.current_price_minor, pr.vendor_id into v_price, v_vendor
    from public.pools p join public.products pr on pr.id = p.product_id where p.id = new.pool_id;
  perform private.notify_pool(new.pool_id, 'pool.kicked_off', jsonb_build_object('price_minor', v_price));
  perform private.notify('pool.kicked_off', null, jsonb_build_object('pool_id', new.pool_id, 'members', new.seats_now,
                         'pool_label', private.pool_label(new.pool_id)), null, v_vendor);
  return null;
end $$;
revoke all on function private.pool_kicked_off_notice() from public, anon, authenticated;
create trigger pool_kicked_off_notice after insert on public.pool_events
  for each row when (new.kind = 'kicked_off') execute function private.pool_kicked_off_notice();

-- The kickoff job no longer sends its own notice (the trigger does).
create or replace function private.kickoff_pool(p_pool uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare p public.pools; pr public.products; v_price bigint; r record;
begin
  select * into p from public.pools where id = p_pool for update;
  select * into pr from public.products where id = p.product_id;
  if p.status <> 'forming' or private.open_seats(p.id) < pr.start_at then return; end if;
  v_price := private.tier_price(pr.id, private.open_seats(p.id));
  update public.pools set status = 'live', started_at = now(), current_price_minor = v_price,
         ends_at = case when pr.ends_after_months is not null then now() + make_interval(months => pr.ends_after_months) end
   where id = p.id;
  for r in select id from public.pool_seats where pool_id = p.id and status = 'pledged' loop
    perform private.activate_seat(r.id, v_price);
  end loop;
  insert into public.pool_events (pool_id, kind, seats_now) values (p.id, 'kicked_off', private.open_seats(p.id));
end $$;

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
      'refundable_minor', private.dispute_refundable(d.id),
      -- What the member asked for: "refund this month" = the latest held payment, capped at what can be refunded.
      'refund_asked_minor', case when d.wanted_fix = 'refund_this_month' then
          least((select c.amount_minor from public.charges c where c.id = any (d.held_charge_ids) order by c.created_at desc limit 1),
                private.dispute_refundable(d.id)) end)
      order by d.created_at desc)
    from public.disputes d join public.businesses b on b.id = d.business_id
    left join public.pools p on p.id = d.pool_id left join public.products pr on pr.id = p.product_id
   where d.vendor_id = p_vendor_id), '[]'::jsonb);
end $$;
