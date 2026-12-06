-- Scheduled jobs (pg_cron). Database jobs run here through private.run_job,
-- which records each run; edge-function jobs are called over pg_net with the
-- CRON_SECRET. The project URL and the secret are read from Supabase Vault
-- (names 'project_url' and 'cron_secret'), set once at go-live.

create table private.job_runs (
  job text primary key,
  last_started_at timestamptz,
  last_finished_at timestamptz,
  last_result jsonb,
  last_error text,
  failures_in_a_row int not null default 0
);

-- Runs one known database job and records the outcome. A failing job is
-- recorded and, after 3 failures in a row, staff are alerted; it never stops
-- the other jobs.
create or replace function private.run_job(p_job text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_result jsonb; v_fails int;
begin
  if p_job not in ('billing_cycle', 'leavers', 'pool_merge', 'one_off_close', 'disputes_clock', 'strikes_expire',
                   'inspections_publish', 'applications_expire', 'forget_searches', 'purge_vendor_secrets') then
    perform private.err('INVALID_INPUT', 'Unknown job.');
  end if;
  insert into private.job_runs (job, last_started_at) values (p_job, now())
  on conflict (job) do update set last_started_at = now();
  begin
    v_result := to_jsonb(case p_job
      when 'billing_cycle' then private.run_billing_cycle()
      when 'leavers' then private.process_leavers()
      when 'pool_merge' then private.merge_pools()
      when 'one_off_close' then private.close_stale_one_off_pools()
      when 'disputes_clock' then (select private.escalate_due_disputes())
      when 'strikes_expire' then (select private.strike_upkeep())
      when 'inspections_publish' then (select private.publish_due_inspections())
      when 'applications_expire' then (select private.expire_stale_applications())
      when 'forget_searches' then (select private.forget_search_users())
      when 'purge_vendor_secrets' then private.purge_vendor_secrets()
    end);
    update private.job_runs set last_finished_at = now(), last_result = v_result, last_error = null, failures_in_a_row = 0
     where job = p_job;
    return jsonb_build_object('job', p_job, 'ok', true, 'result', v_result);
  exception when others then
    update private.job_runs set last_finished_at = now(), last_error = left(sqlerrm, 500),
           failures_in_a_row = failures_in_a_row + 1
     where job = p_job returning failures_in_a_row into v_fails;
    if v_fails = 3 then
      insert into private.outbox (kind, payload) values ('staff.job_failing', jsonb_build_object('job', p_job));
    end if;
    return jsonb_build_object('job', p_job, 'ok', false);
  end;
end $$;

-- Calls one of our edge functions with the cron secret (pg_net, async).
create or replace function private.call_function(p_name text) returns bigint
language plpgsql security definer set search_path = '' as $$
declare v_url text; v_secret text;
begin
  if p_name not in ('charge-runner', 'payout-runner', 'ai-runner', 'notify-dispatch', 'housekeeping') then
    perform private.err('INVALID_INPUT', 'Unknown function.');
  end if;
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'project_url';
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'cron_secret';
  if v_url is null or v_secret is null then
    raise warning 'scheduled call to % skipped: project_url or cron_secret missing from Vault', p_name;
    return null;
  end if;
  return net.http_post(
    url := rtrim(v_url, '/') || '/functions/v1/' || p_name,
    headers := jsonb_build_object('Authorization', 'Bearer ' || v_secret, 'Content-Type', 'application/json'),
    body := '{}'::jsonb,
    timeout_milliseconds := 55000);
end $$;

-- What staff see on a health panel: each job's last run.
create or replace function public.job_health() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.uid();
  if not private.is_staff('admin') then perform private.err('NOT_ALLOWED'); end if;
  return coalesce((select jsonb_agg(jsonb_build_object('job', job, 'last_started_at', last_started_at,
      'last_finished_at', last_finished_at, 'ok', last_error is null, 'failures_in_a_row', failures_in_a_row) order by job)
    from private.job_runs), '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------------------
-- Housekeeping helpers (the housekeeping edge function, hourly)
-- ---------------------------------------------------------------------------
alter table private.payment_method_refs add column detached_at timestamptz;

-- Cards removed in Poolr (by the member or an account deletion) still to be
-- detached at Stripe.
create or replace function private.cards_to_detach(p_limit int default 50)
returns table (payment_method_id uuid, stripe_payment_method_id text)
language sql stable security definer set search_path = '' as $$
  select r.payment_method_id, r.stripe_payment_method_id
    from private.payment_method_refs r join public.payment_methods m on m.id = r.payment_method_id
   where m.removed_at is not null and r.detached_at is null
     and not exists (select 1 from public.pool_seats s where s.payment_method_id = m.id and s.status in ('pledged', 'active', 'notice'))
   order by m.removed_at limit least(greatest(p_limit, 1), 200)
$$;

create or replace function private.card_detached(p_payment_method_id uuid) returns void
language sql security definer set search_path = '' as $$
  update private.payment_method_refs set detached_at = now() where payment_method_id = p_payment_method_id
$$;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
revoke all on function private.run_job(text) from public, anon, authenticated;
grant execute on function private.run_job(text) to service_role;
revoke all on function private.call_function(text) from public, anon, authenticated;
grant execute on function private.call_function(text) to service_role;
revoke all on function private.cards_to_detach(int) from public, anon, authenticated;
grant execute on function private.cards_to_detach(int) to service_role;
revoke all on function private.card_detached(uuid) from public, anon, authenticated;
grant execute on function private.card_detached(uuid) to service_role;
revoke all on function public.job_health() from public, anon;
grant execute on function public.job_health() to authenticated;

-- ---------------------------------------------------------------------------
-- Schedules (UTC). Only where pg_cron and pg_net exist (Supabase); plain
-- Postgres test runs skip this block.
-- ---------------------------------------------------------------------------
do $do$
declare j record;
begin
  if not exists (select 1 from pg_available_extensions where name = 'pg_cron')
     or not exists (select 1 from pg_available_extensions where name = 'pg_net') then
    raise notice 'pg_cron/pg_net not available: schedules not created';
    return;
  end if;
  create extension if not exists pg_cron;
  create extension if not exists pg_net with schema extensions;
  for j in select * from (values
      ('poolr-charge-runner',        '* * * * *',   $$select private.call_function('charge-runner')$$),
      ('poolr-notify-dispatch',      '* * * * *',   $$select private.call_function('notify-dispatch')$$),
      ('poolr-ai-runner',            '*/2 * * * *', $$select private.call_function('ai-runner')$$),
      ('poolr-payout-runner',        '0 9 * * *',   $$select private.call_function('payout-runner')$$),
      ('poolr-housekeeping',         '17 * * * *',  $$select private.call_function('housekeeping')$$),
      ('poolr-billing-cycle',        '5 * * * *',   $$select private.run_job('billing_cycle')$$),
      ('poolr-leavers',              '10 * * * *',  $$select private.run_job('leavers')$$),
      ('poolr-pool-merge',           '15 * * * *',  $$select private.run_job('pool_merge')$$),
      ('poolr-disputes-clock',       '20 * * * *',  $$select private.run_job('disputes_clock')$$),
      ('poolr-one-off-close',        '30 2 * * *',  $$select private.run_job('one_off_close')$$),
      ('poolr-strikes-expire',       '40 2 * * *',  $$select private.run_job('strikes_expire')$$),
      ('poolr-inspections-publish',  '50 2 * * *',  $$select private.run_job('inspections_publish')$$),
      ('poolr-applications-expire',  '0 3 * * *',   $$select private.run_job('applications_expire')$$),
      ('poolr-forget-searches',      '10 3 * * *',  $$select private.run_job('forget_searches')$$),
      ('poolr-purge-vendor-secrets', '20 3 * * *',  $$select private.run_job('purge_vendor_secrets')$$)
    ) as t(name, sched, cmd) loop
    perform cron.schedule(j.name, j.sched, j.cmd);
  end loop;
end $do$;
