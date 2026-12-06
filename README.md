# Poolr

Pooled buying for small businesses: members team up to buy tools and services from vetted vendors at a lower, all-in price.

**Product specification (source of truth):** https://claude.ai/artifact/Nk1jxQmHt1eDYBUb3sczkE
**Approved UI mock-ups:** https://claude.ai/artifact/2JNHDYSMVJA1FSyf6Ydxmv

## Repository layout

| Path | What lives there | Owner |
| --- | --- | --- |
| `apps/` | Flutter member app, vendor portal and admin portal | UI/UX |
| `supabase/migrations/` | Database schema, row-level security and SQL functions, in order | Backend |
| `supabase/functions/` | Supabase Edge Functions (Deno): Stripe, Claude, email, push, scheduled jobs | Backend |
| `supabase/tests/` | Database tests (plain SQL, run against Postgres 16) | Backend |
| `packages/` | Shared Dart packages (`poolr_ui`, `poolr_core`) | UI/UX |
| `docs/` | Architecture, decisions; `docs/contract/` (Backend), `docs/frontend/` (UI/UX), `docs/security/` (Security) | All |

## Docs

- [Architecture](docs/architecture.md)
- [Data model](docs/contract/data-model.md)
- [API contract](docs/contract/api-contract.md): what the apps call, and what they get back
- [Decisions](docs/decisions.md): choices made where the spec left room, and where the UI and chat differ

## Ground rules

- No secrets in the repo. Keys live in Supabase secrets and CI secrets; see `.env.example`.
- Every schema change is a new migration file. Never edit a migration that has been applied.
- Small, reviewable pull requests against `main`. CI must pass.
- The live Supabase project also holds the landing page's `public.waitlist` table. No migration touches it.

## Running the database tests

Needs Postgres 16 and pgTAP (`apt install postgresql-16 postgresql-16-pgtap`).

```sh
PGHOST=/tmp/pg PGPORT=54329 PGUSER=postgres ./scripts/test-db.sh
```

It builds a fresh database from `supabase/tests/shim.sql` (a stand-in for what Supabase provides) plus every migration, then runs each `supabase/tests/NN_*.sql` file.
