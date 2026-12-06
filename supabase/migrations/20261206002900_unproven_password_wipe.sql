-- A password set before the email address is proven never survives the proof.
-- Someone could sign up with a password for an address they don't own; when
-- the real owner later confirms it (by code), that password would still work.
-- So: no password while the address is unproven, and the confirming update
-- clears whatever was set before it. Passwords set after confirmation (staff),
-- or on a row created already confirmed (admin-created staff), are kept.
-- No Poolr screen signs up with a password, so members see no change.
create or replace function private.wipe_unproven_password() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.email_confirmed_at is null
     or (tg_op = 'UPDATE' and old.email_confirmed_at is null) then
    new.encrypted_password := null;
  end if;
  return new;
end $$;
revoke all on function private.wipe_unproven_password() from public, anon, authenticated;

create trigger wipe_unproven_password before insert or update on auth.users
  for each row execute function private.wipe_unproven_password();
