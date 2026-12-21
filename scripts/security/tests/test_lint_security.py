import sys
import tempfile
import textwrap
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import lint_security as L  # noqa: E402


class Repo:
    def __init__(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)

    def write(self, rel: str, text: str) -> None:
        p = self.root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(textwrap.dedent(text), encoding="utf-8")

    def rules(self):
        return sorted(f.rule for f in L.run(self.root))

    def close(self):
        self._tmp.cleanup()


class SqlRules(unittest.TestCase):
    def setUp(self):
        self.repo = Repo()
        # These tests are about other rules: start from the global execute revoke.
        self.repo.write("supabase/migrations/0_defaults.sql",
                        "alter default privileges for role postgres revoke execute on functions from public;\n")

    def tearDown(self):
        self.repo.close()

    def mig(self, sql, name="20261206000000_x.sql"):
        self.repo.write(f"supabase/migrations/{name}", sql)

    def test_table_without_rls_is_flagged(self):
        self.mig("create table public.pools (id uuid primary key);")
        self.assertEqual(self.repo.rules(), ["RLS001"])

    def test_table_with_rls_passes(self):
        self.mig("""
            create table if not exists pools (id uuid primary key);
            alter table public.pools enable row level security;
        """)
        self.assertEqual(self.repo.rules(), [])

    def test_rls_in_a_later_migration_counts(self):
        self.mig("create table public.seats (id int);", "1_a.sql")
        self.mig("alter table only public.seats enable row level security;", "2_b.sql")
        self.assertEqual(self.repo.rules(), [])

    def test_private_schema_tables_are_ignored(self):
        self.mig("create table private.secrets (id int);")
        self.assertEqual(self.repo.rules(), [])

    def test_commented_out_rls_does_not_count(self):
        self.mig("""
            create table public.payouts (id int);
            -- alter table public.payouts enable row level security;
        """)
        self.assertEqual(self.repo.rules(), ["RLS001"])

    def test_security_definer_needs_search_path(self):
        self.mig("""
            create function public.f() returns int language sql security definer as $$ select 1 $$;
        """)
        self.assertEqual(self.repo.rules(), ["SEC001"])

    def test_security_definer_with_search_path_passes(self):
        self.mig("""
            create or replace function public.f() returns int
            language sql security definer set search_path = '' as $fn$ select 1 $fn$;
        """)
        self.assertEqual(self.repo.rules(), [])

    def test_search_path_after_body_passes(self):
        self.mig("""
            create function public.f() returns int language sql as $$ select 1 $$
            security definer set search_path = '';
        """)
        self.assertEqual(self.repo.rules(), [])

    def test_policy_trusting_user_metadata_is_flagged(self):
        self.mig("""
            create table public.rules (id int);
            alter table public.rules enable row level security;
            create policy admins on public.rules for update to authenticated
              using ((auth.jwt() -> 'user_metadata' ->> 'role') = 'admin');
        """)
        self.assertEqual(self.repo.rules(), ["META001"])

    def test_open_policy_is_flagged(self):
        self.mig("""
            create table public.pools (id int);
            alter table public.pools enable row level security;
            create policy p on public.pools for select to authenticated using (true);
        """)
        self.assertEqual(self.repo.rules(), ["POL001"])

    def test_grant_to_anon_is_flagged(self):
        self.mig("grant select on public.deals to anon;")
        self.assertEqual(self.repo.rules(), ["GRANT001"])

    def test_reviewed_marker_accepts_a_finding(self):
        self.mig("""
            -- security-reviewed: waitlist is insert-only for the public site
            grant insert on public.waitlist to anon;
            create policy "Public can join" on public.waitlist
              for insert to anon with check (true); -- security-reviewed: insert only, no read
        """)
        self.assertEqual(self.repo.rules(), [])

    def test_existing_waitlist_sql_needs_only_reviewed_markers(self):
        # The landing page's waitlist SQL is safe by design (insert-only, no read);
        # the lint asks for it to be marked as reviewed rather than silently passing.
        self.mig("""
            create table if not exists public.waitlist (id uuid primary key);
            alter table public.waitlist enable row level security;
            revoke all on public.waitlist from anon, authenticated;
            grant insert on public.waitlist to anon;
            create policy "Public can join the waitlist" on public.waitlist
              for insert to anon with check (true);
            create or replace function public.waitlist_count() returns bigint
            language sql security definer set search_path = '' stable
            as $$ select count(*) from public.waitlist $$;
        """)
        self.assertEqual(self.repo.rules(), ["GRANT001", "POL001"])


class ExecRules(unittest.TestCase):
    def setUp(self):
        self.repo = Repo()

    def tearDown(self):
        self.repo.close()

    def mig(self, sql, name):
        self.repo.write(f"supabase/migrations/{name}", sql)

    def test_function_left_executable_by_public_is_flagged(self):
        self.mig("create function private.f() returns int language sql as $$ select 1 $$;", "1_a.sql")
        self.assertEqual(self.repo.rules(), ["EXEC001"])

    def test_schema_scoped_default_does_not_count(self):
        self.mig("""
            alter default privileges in schema private revoke execute on functions from public;
            create function private.f() returns int language sql as $$ select 1 $$;
        """, "1_a.sql")
        self.assertEqual(self.repo.rules(), ["EXEC001"])

    def test_global_default_before_counts(self):
        self.mig("alter default privileges for role postgres revoke execute on functions from public;", "1_a.sql")
        self.mig("create function private.f() returns int language sql as $$ select 1 $$;", "2_b.sql")
        self.assertEqual(self.repo.rules(), [])

    def test_global_default_after_does_not_count(self):
        self.mig("create function private.f() returns int language sql as $$ select 1 $$;", "1_a.sql")
        self.mig("alter default privileges for role postgres revoke execute on functions from public;", "2_b.sql")
        self.assertEqual(self.repo.rules(), ["EXEC001"])

    def test_explicit_revoke_counts(self):
        self.mig("""
            create function public.f(a int) returns int language sql as $$ select a $$;
            revoke all on function public.f(int) from public, anon;
        """, "1_a.sql")
        self.assertEqual(self.repo.rules(), [])

    def test_revoke_from_anon_only_does_not_count(self):
        self.mig("""
            create function public.f(a int) returns int language sql as $$ select a $$;
            revoke all on function public.f(int) from anon;
        """, "1_a.sql")
        self.assertEqual(self.repo.rules(), ["EXEC001"])

    def test_schema_wide_revoke_after_counts(self):
        self.mig("create function private.f() returns int language sql as $$ select 1 $$;", "1_a.sql")
        self.mig("revoke execute on all functions in schema private from public, anon;", "2_b.sql")
        self.assertEqual(self.repo.rules(), [])

    def test_format_loop_revoke_counts(self):
        self.mig("""
            create function public.f(a int) returns int language sql as $$ select a $$;
            do $$ declare f text; begin
              foreach f in array array['f(int)'] loop
                execute format('revoke all on function public.%s from public, anon', f);
              end loop;
            end $$;
        """, "1_a.sql")
        self.assertEqual(self.repo.rules(), [])


class FunctionRules(unittest.TestCase):
    def setUp(self):
        self.repo = Repo()

    def tearDown(self):
        self.repo.close()

    def fn(self, name, source="Deno.serve(() => new Response());\n"):
        self.repo.write(f"supabase/functions/{name}/index.ts", source)

    def config(self, text):
        self.repo.write("supabase/config.toml", text)

    def test_function_without_a_setting_is_flagged(self):
        self.fn("pay")
        self.config("""
            [functions.other]
            verify_jwt = true
        """)
        self.assertEqual(self.repo.rules(), ["FN001"])

    def test_function_without_a_config_file_is_flagged(self):
        self.fn("pay")
        self.assertEqual(self.repo.rules(), ["FN001"])

    def test_signed_in_function_that_checks_the_user_passes(self):
        self.fn("pay", "const user = await requireUser(req);\n")
        self.config("""
            [functions.pay]
            verify_jwt = true
        """)
        self.assertEqual(self.repo.rules(), [])

    def test_signed_in_function_without_its_own_user_check_is_flagged(self):
        self.fn("pay")
        self.config("""
            [functions.pay]
            verify_jwt = true
        """)
        self.assertEqual(self.repo.rules(), ["FN003"])

    def test_user_check_only_imported_or_in_a_comment_does_not_count(self):
        self.fn("pay", 'import { requireUser } from "../_shared/auth.ts";\n// const user = await requireUser(req);\n')
        self.config("""
            [functions.pay]
            verify_jwt = true
        """)
        self.assertEqual(self.repo.rules(), ["FN003"])

    def test_cron_guard_is_not_a_user_check(self):
        self.fn("pay", 'requireCron(req, env("CRON_SECRET"));\n')
        self.config("""
            [functions.pay]
            verify_jwt = true
        """)
        self.assertEqual(self.repo.rules(), ["FN003"])

    def test_reviewed_marker_accepts_a_signed_in_function_without_user_check(self):
        self.fn("pay")
        self.config("""
            [functions.pay]
            verify_jwt = true # security-reviewed: answers the same to everyone and reads nothing
        """)
        self.assertEqual(self.repo.rules(), [])

    def test_open_function_with_cron_guard_passes(self):
        self.fn("runner", 'requireCron(req, env("CRON_SECRET"));\n')
        self.config("""
            [functions.runner]
            verify_jwt = false
        """)
        self.assertEqual(self.repo.rules(), [])

    def test_open_function_with_stripe_signature_passes(self):
        self.fn("hook", "event = await stripe().webhooks.constructEventAsync(body, sig, secret);\n")
        self.config("""
            [functions.hook]
            verify_jwt = false
        """)
        self.assertEqual(self.repo.rules(), [])

    def test_open_function_without_guard_is_flagged(self):
        self.fn("open")
        self.config("""
            [functions.open]
            verify_jwt = false
        """)
        self.assertEqual(self.repo.rules(), ["FN002"])

    def test_guard_named_only_in_a_comment_does_not_count(self):
        self.fn("open", "// requireCron(req, secret) was here\n/* constructEvent( */\nDeno.serve(() => new Response());\n")
        self.config("""
            [functions.open]
            verify_jwt = false
        """)
        self.assertEqual(self.repo.rules(), ["FN002"])

    def test_reviewed_marker_accepts_an_open_function(self):
        self.fn("open")
        self.config("""
            [functions.open]
            # security-reviewed: the token in the link is the proof
            verify_jwt = false
        """)
        self.assertEqual(self.repo.rules(), [])

    def test_setting_under_another_block_does_not_count(self):
        self.fn("pay")
        self.config("""
            [functions.pay]
            [edge_runtime]
            verify_jwt = true
        """)
        self.assertEqual(self.repo.rules(), ["FN001"])

    def test_shared_folder_is_not_a_function(self):
        self.repo.write("supabase/functions/_shared/http.ts", "export const x = 1;\n")
        self.assertEqual(self.repo.rules(), [])


class ClientRules(unittest.TestCase):
    def setUp(self):
        self.repo = Repo()

    def tearDown(self):
        self.repo.close()

    def test_service_role_in_app_is_flagged(self):
        self.repo.write("apps/member/lib/env.dart", "const k = String.fromEnvironment('SUPABASE_SERVICE_ROLE');\n")
        self.assertEqual(self.repo.rules(), ["KEY001"])

    def test_stripe_secret_in_app_is_flagged(self):
        self.repo.write("packages/poolr_core/lib/stripe.dart", "const s = 'sk_live_abcdefgh12345678';\n")
        self.assertEqual(self.repo.rules(), ["KEY001"])

    def test_publishable_keys_are_fine(self):
        self.repo.write("apps/member/lib/env.dart", "const pk = 'pk_live_abcdefgh12345678';\nconst a = 'sb_publishable_xyz';\n")
        self.assertEqual(self.repo.rules(), [])

    def test_build_output_is_ignored(self):
        self.repo.write("apps/member/build/web/main.dart.js", "var x='sk_test_abcdefgh12345678';\n")
        self.assertEqual(self.repo.rules(), [])

    def test_server_code_is_not_client_code(self):
        self.repo.write(
            "supabase/functions/stripe-webhook/index.ts",
            "await requireUser(req);\nDeno.env.get('SUPABASE_SERVICE_ROLE_KEY')\n",
        )
        self.repo.write("supabase/config.toml", "[functions.stripe-webhook]\nverify_jwt = true\n")
        self.assertEqual(self.repo.rules(), [])


class EmptyRepo(unittest.TestCase):
    def test_empty_repo_passes(self):
        repo = Repo()
        try:
            self.assertEqual(L.main([str(repo.root)]), 0)
        finally:
            repo.close()


if __name__ == "__main__":
    unittest.main()
