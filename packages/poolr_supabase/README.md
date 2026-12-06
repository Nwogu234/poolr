# poolr_supabase

The one place the Poolr apps touch the Supabase SDK.

- `initPoolrSupabase(PoolrSupabaseConfig.fromEnvironment(), authStorage: ...)` at app start. Only `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` come in, via `--dart-define`; a secret or service key is refused. When they are absent the apps keep their sample data.
- `PoolrApi`: `rpc`, `invoke`, `select` (named columns only), `stream`, `upload`, `signedUrl`. Errors are `PoolrRpcException(code, hint)` with the contract's codes, or `ReauthRequiredException` for `REAUTH_REQUIRED`.
- `AuthRepository`: email code sign-in, password step (admin), sign-out, session stream with `signedInAt`, and the C5 "Confirm it's you" pair.
- `FakePoolrApi` and `FakeAuthRepository` for tests and sample-data runs.
