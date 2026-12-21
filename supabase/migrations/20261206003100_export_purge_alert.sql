-- 1. Housekeeping tells admins when export files could not be deleted (they
--    would otherwise outlive their hour unseen). One alert per 6 hours.
create or replace function private.export_purge_failed(p_count int, p_reason text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from private.audit_log where action = 'ops.export_purge_failed'
              and at > now() - interval '6 hours') then
    return;
  end if;
  perform private.alert_admins('staff.export_purge_failed', jsonb_build_object('files', p_count));
  perform private.audit_as('housekeeping', 'ops.export_purge_failed', 'storage', 'exports',
                           jsonb_build_object('files', p_count, 'reason', left(coalesce(p_reason, ''), 200)));
end $$;
revoke all on function private.export_purge_failed(int, text) from public, anon, authenticated;

-- 2. service_role never reads or writes tables directly: drop its default
--    privileges on new tables and sequences in public (the live dashboard
--    switch "Automatically expose new tables" is already off).
alter default privileges for role postgres in schema public revoke all on tables from service_role;
alter default privileges for role postgres in schema public revoke all on sequences from service_role;
