-- A password given before the address is proven is gone once it is proven.
begin;
create extension if not exists pgtap with schema extensions;
-- Test-only, rolled back: pgTAP and pg_temp helpers are created after the
-- global "no execute for PUBLIC" default (migration 0030), so open them here.
grant execute on all functions in schema extensions to public;
alter default privileges for role postgres grant execute on functions to public;
select plan(5);

insert into auth.users (id, email, encrypted_password) values
  ('00000000-0000-0000-0000-000000000c01', 'squatter@test.local', 'attacker-hash');
select is((select encrypted_password from auth.users where id = '00000000-0000-0000-0000-000000000c01'), null,
  'an unconfirmed sign-up keeps no password');

update auth.users set encrypted_password = 'attacker-hash-2' where id = '00000000-0000-0000-0000-000000000c01';
select is((select encrypted_password from auth.users where id = '00000000-0000-0000-0000-000000000c01'), null,
  'a password set while unconfirmed is dropped');

update auth.users set email_confirmed_at = now(), encrypted_password = 'attacker-hash-3'
  where id = '00000000-0000-0000-0000-000000000c01';
select is((select encrypted_password from auth.users where id = '00000000-0000-0000-0000-000000000c01'), null,
  'the confirming update wipes any password');

update auth.users set encrypted_password = 'owner-hash' where id = '00000000-0000-0000-0000-000000000c01';
select is((select encrypted_password from auth.users where id = '00000000-0000-0000-0000-000000000c01'), 'owner-hash',
  'a password change after confirmation stays');

insert into auth.users (id, email, encrypted_password, email_confirmed_at) values
  ('00000000-0000-0000-0000-000000000c02', 'admin@test.local', 'admin-hash', now());
select is((select encrypted_password from auth.users where id = '00000000-0000-0000-0000-000000000c02'), 'admin-hash',
  'a row created already confirmed keeps its password');

select * from finish();
rollback;
