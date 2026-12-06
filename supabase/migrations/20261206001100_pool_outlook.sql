-- The "seat open" view on a pool page (board SeatOpen): who is leaving, the
-- price now, how long it is protected (leaver's month, then the Poolr price
-- guarantee) and the price after that if the seat stays empty. Members only.
create or replace function public.pool_outlook(p_pool_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare p public.pools; v_leaver record; v_on_notice int; v_after bigint; v_protected timestamptz; v_guarantee timestamptz;
        v_leaver_months int := private.rule_int('leave.leaver_months')::int;
        v_guarantee_months int := private.rule_int('leave.guarantee_months')::int;
begin
  perform private.uid();
  if not private.can_see_pool(p_pool_id) then perform private.err('NOT_ALLOWED'); end if;
  select * into p from public.pools where id = p_pool_id;
  select s.leaves_at, b.name as business_name into v_leaver
    from public.pool_seats s join public.businesses b on b.id = s.business_id
   where s.pool_id = p.id and s.status = 'notice' order by s.notice_at limit 1;
  select count(*)::int into v_on_notice from public.pool_seats where pool_id = p.id and status = 'notice';
  v_after := coalesce(private.tier_price(p.product_id, private.open_seats(p.id) - v_on_notice),
                      (select normal_price_minor from public.products where id = p.product_id));
  if v_leaver.leaves_at is not null then
    -- protection starts when the leaver goes
    v_protected := v_leaver.leaves_at + make_interval(months => v_leaver_months);
    v_guarantee := case when v_guarantee_months > 0 then v_protected + make_interval(months => v_guarantee_months) end;
  elsif p.protected_until > now() then
    v_guarantee := case when v_guarantee_months > 0 then p.protected_until end;
    v_protected := p.protected_until - make_interval(months => v_guarantee_months);
  end if;
  return jsonb_build_object(
    'leaver', case when v_leaver.leaves_at is not null
                   then jsonb_build_object('business_name', v_leaver.business_name, 'leaves_at', v_leaver.leaves_at) end,
    'price_now_minor', p.current_price_minor,
    'protected_until', v_protected,
    'guarantee_until', v_guarantee,           -- Poolr covers the old price up to this date, within its cap
    'price_after_minor', v_after,
    'waiting_count', (select count(*) from public.seat_waitlist w where w.product_id = p.product_id),
    'currency', (select currency from public.products where id = p.product_id));
end $$;
revoke all on function public.pool_outlook(uuid) from public, anon;
grant execute on function public.pool_outlook(uuid) to authenticated;
