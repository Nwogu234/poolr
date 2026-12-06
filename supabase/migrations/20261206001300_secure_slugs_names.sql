-- Gilfoyle follow-ups from PR 19.

-- Share codes and unsubscribe tokens come from a cryptographic random source,
-- with rejection sampling so the 31-character alphabet is unbiased (bytes of
-- 248 and above are dropped). Same signature: existing defaults pick it up.
create or replace function private.random_slug(len int default 10) returns text
language plpgsql volatile set search_path = '' as $$
declare
  alphabet constant text := 'abcdefghjkmnpqrstuvwxyz23456789';
  out text := '';
  b bytea;
  i int;
  v int;
begin
  while char_length(out) < len loop
    b := extensions.gen_random_bytes(32);
    for i in 0 .. 31 loop
      v := get_byte(b, i);
      if v < 248 then
        out := out || substr(alphabet, 1 + (v % 31), 1);
        exit when char_length(out) >= len;
      end if;
    end loop;
  end loop;
  return out;
end $$;

-- Real company names can contain a domain ("Monday.com Ltd"), so business
-- names follow the vendor-name rule: no links, "www." or email addresses;
-- bare domains are defanged in emails.
create or replace function private.check_names() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_table_name = 'businesses' then
    if new.name ~* '(://|www\.|@)' then
      perform private.err('INVALID_INPUT', 'Names can''t contain web or email addresses.');
    end if;
  else
    if new.vendor_name ~* '(://|www\.|@)' or private.looks_like_link(new.product_name) then
      perform private.err('INVALID_INPUT', 'Names can''t contain web or email addresses.');
    end if;
  end if;
  return new;
end $$;
