-- Close EXECUTE on private functions for PUBLIC (and so anon).
-- The foundation's "alter default privileges in schema private revoke execute
-- ... from public" did nothing: PUBLIC's execute on new functions is a global
-- default, which a per-schema default can't take away. Not reachable today
-- (the Data API exposes only public, and pg_graphql is off), but one dashboard
-- setting would open them, so close it here.

-- 1. Existing private functions: nobody but explicit grantees may execute.
revoke execute on all functions in schema private from public, anon;

-- 2. Future functions created by postgres (migrations, extensions installed
--    later): no execute for PUBLIC unless a migration grants it.
alter default privileges for role postgres revoke execute on functions from public;

-- 3. anon executes exactly these: the three it had, plus the two helpers the
--    vendors_read policy calls for signed-out visitors.
grant execute on function private.product_visible(uuid) to anon; -- security-reviewed: returns a boolean only
grant execute on function private.open_seats(uuid) to anon; -- security-reviewed: returns a seat count only
grant execute on function private.can_read_resource_image(text) to anon; -- security-reviewed: anon may read images of published posts only
grant execute on function private.is_vendor_member(uuid, public.vendor_role[]) to anon; -- security-reviewed: called by the vendors_read policy for signed-out visitors; returns false without a user
grant execute on function private.is_staff(public.staff_role) to anon; -- security-reviewed: called by the vendors_read policy for signed-out visitors; returns false without a user

-- 4. Fixed search_path on the invoker helpers the advisor flags.
alter function private.err(text, text) set search_path = '';
alter function private.uid() set search_path = '';
alter function private.set_updated_at() set search_path = '';
alter function private.check_tiers(jsonb, bigint, int) set search_path = '';
alter function private.audit_log_append_only() set search_path = '';

-- 5. Row level security on the audit log too (no policies: only its owner and
--    service roles, which bypass RLS, ever touch it).
alter table private.audit_log enable row level security;
