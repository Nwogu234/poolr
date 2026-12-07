-- No function in public or private is executable by PUBLIC; anon executes
-- exactly the reviewed list; a new private function is closed by default.
begin;
create extension if not exists pgtap with schema extensions;
-- (No test-only default grant here: this file checks the real default.)
grant execute on all functions in schema extensions to public;
select plan(3);

select is_empty($$
  select p.oid::regprocedure::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname in ('public', 'private')
     and exists (select 1 from aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
                  where a.grantee = 0 and a.privilege_type = 'EXECUTE') $$,
  'no function in public or private is executable by PUBLIC');

select set_eq($$
  select p.oid::regprocedure::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname in ('public', 'private') and has_function_privilege('anon', p.oid, 'EXECUTE') $$,
  array['private.open_seats(uuid)', 'private.product_visible(uuid)', 'private.can_read_resource_image(text)',
        'private.is_staff(staff_role)', 'private.is_vendor_member(uuid,vendor_role[])',
        'pool_preview(text)', 'inspection_report(uuid,text)', 'unsubscribe_vendor_invites(text)',
        'join_waitlist(jsonb)', 'waitlist_count()'],
  'anon executes exactly the reviewed functions');

create function private.zz_new_helper() returns int language sql as $$ select 1 $$;
select ok(not has_function_privilege('anon', 'private.zz_new_helper()', 'EXECUTE')
          and not has_function_privilege('authenticated', 'private.zz_new_helper()', 'EXECUTE'),
  'a function newly created in private is not executable by anon or authenticated');

select * from finish();
rollback;
