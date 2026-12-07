-- Security baseline, run by `supabase test db` against a local database built
-- from supabase/migrations. Owned by the security agent (Gilfoyle); feature
-- policy tests (member A cannot read member B, and so on) live beside it.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;

select plan(7);

-- 1. Every table the apps can reach has row level security switched on.
select is_empty(
  $$ select c.relname::text
       from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public' and c.relkind in ('r', 'p')
        and not c.relrowsecurity $$,
  'every table in public has row level security enabled'
);

-- 2. SECURITY DEFINER functions in public pin search_path, so a caller cannot
--    shadow a table or function and run code with the owner's rights.
select is_empty(
  $$ select p.proname::text
       from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public' and p.prosecdef
        and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) cfg
                         where cfg like 'search_path=%') $$,
  'every SECURITY DEFINER function in public sets search_path'
);

-- 3. No policy decides access from user_metadata, which users can edit.
select is_empty(
  $$ select schemaname || '.' || tablename || ': ' || policyname
       from pg_policies
      where coalesce(qual, '') ~* 'user_meta_?data'
         or coalesce(with_check, '') ~* 'user_meta_?data' $$,
  'no policy trusts user_metadata'
);

-- 4. Signed-out visitors (anon) can write only to tables on this list.
--    Add a table here only after a security review.
select is_empty(
  $$ select distinct table_name::text
       from information_schema.role_table_grants
      where grantee = 'anon' and table_schema = 'public'
        and privilege_type in ('INSERT', 'UPDATE', 'DELETE', 'TRUNCATE')
        and table_name not in ('waitlist') $$,
  'anon can write only to reviewed tables'
);

-- 5. Signed-out visitors cannot read the waitlist (it holds personal data).
select is_empty(
  $$ select 1 from information_schema.role_table_grants
      where grantee = 'anon' and table_schema = 'public'
        and table_name = 'waitlist' and privilege_type = 'SELECT' $$,
  'anon cannot read the waitlist'
);

-- 6. Views run with the owner's rights (skipping RLS) unless security_invoker
--    is set. A view without it must filter on auth.uid() itself and be listed
--    here after a security review.
select is_empty(
  $$ select c.relname::text
       from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public' and c.relkind in ('v', 'm')
        and not coalesce(c.reloptions, '{}') && array['security_invoker=true', 'security_invoker=on']
        and c.relname not in ('waitlist_by_sector', 'waitlist_by_deal') $$,
  'every view in public is security_invoker or security-reviewed'
);

-- 7. Realtime sends whole rows (RLS picks rows, not columns), so only tables
--    whose every column is safe for every reader are published.
select is_empty(
  $$ select schemaname || '.' || tablename
       from pg_publication_tables
      where pubname = 'supabase_realtime'
        and (schemaname, tablename) not in (
          ('public', 'pool_comments'), ('public', 'notifications'),
          ('public', 'dispute_events'), ('public', 'pool_events'),
          ('public', 'connect_pool_comments')) $$,
  'only reviewed tables are published to Realtime'
);

select * from finish();
rollback;
