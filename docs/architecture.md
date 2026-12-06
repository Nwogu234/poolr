# Architecture

Spec: https://claude.ai/artifact/Nk1jxQmHt1eDYBUb3sczkE · UI: https://claude.ai/artifact/2JNHDYSMVJA1FSyf6Ydxmv

## Pieces

| Piece | Tech | Who uses it |
| --- | --- | --- |
| Member app | Flutter (iOS, Android) + Flutter Web for invite pages | Member businesses |
| Vendor portal | Flutter Web, installable PWA | Vendors and their team |
| Admin portal | Flutter Web | Poolr staff (inspector, admin, finance) |
| Backend | Supabase project `poolr` (Postgres 15+, RLS, Auth, Storage, Realtime, Edge Functions, pg_cron) | All apps |
| Payments | Stripe Connect (separate charges and transfers), SetupIntents, Stripe Tax, Stripe identity checks | Edge functions only |
| AI | Claude API (model from `ANTHROPIC_MODEL`, default `claude-opus-5-5`) | Edge functions only |
| Email / push | Resend, Firebase Cloud Messaging | Edge functions only |
| Company checks | Companies House API (GB); Stripe KYC + EIN/state registry (US) | Edge functions only |

## How the apps talk to the backend

1. **Read** through tables and views. Row-level security decides what each person sees. Apps never see Stripe ids, bank details, other members' card data or private feedback.
2. **Write** only through RPCs: `supabase.rpc('join_pool', {...})`. RPCs are `security definer` SQL functions that check who is calling, check the rules, change the data and write the audit log in one transaction. Tables have no insert/update/delete grants for `anon` or `authenticated`.
3. **Edge functions** handle anything that talks to the outside world (Stripe, Claude, Resend, FCM, Companies House). Apps call them with the user's JWT. Webhooks (Stripe) are verified by signature.
4. **Realtime** pushes changes to pool pages, comments and the notification inbox.
5. **Scheduled jobs** (pg_cron calling SQL functions or edge functions) run billing, payouts, escalations, strike expiry and pool merging.

The database is the source of truth. Money movements are first written as rows (`charges`, `payouts`, ledger entries) with a status, then a runner sends them to Stripe and the webhook confirms them. Every runner is idempotent (Stripe idempotency key = our row id).

## Schemas

- `public`: tables and views the apps can read under RLS, and the RPCs they call.
- `private`: helpers, audit log, Stripe references, AI drafts and anything apps must never read directly. Not exposed through the Data API.
- `auth`, `storage`: Supabase's own.

## Money

- All amounts are integers in minor units (pence, cents) with a `currency` code next to them.
- The price a member sees is all-in: vendor price + Poolr fee + tax shown as one number. The fee is never a separate line for members.
- Poolr fee rates, minimums, thresholds, holds and every other number come from `public.rules` (admin page A7), per country where needed.

## Countries

`public.countries` lists where Poolr runs (GB live, US setting up). Businesses, vendors, products and prices carry a country or currency. Business checks are pluggable per country.

## Environments

- Local and CI: plain Postgres 16 with a small Supabase shim (`supabase/tests/shim.sql`) so migrations and tests run without Docker.
- Live: the existing Supabase project. It also holds the landing page's `public.waitlist` table, which no migration touches. Migrations are applied only after review.

## Repo ownership

- `apps/`, `packages/`: UI/UX (`docs/frontend/` too).
- `supabase/`, `docs/contract/`: Backend.
- `docs/security/`: Security.
