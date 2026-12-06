# Security review: foundation migration and API contract

Reviewed 6 Dec 2026 by the security agent. Scope: `supabase/migrations/20261206000100_foundation.sql`,
`docs/contract/api-contract.md`, `docs/contract/data-model.md` on `main` at d1b97db.

Overall: a solid base. Default grants are revoked, RLS is on every table, definer functions
pin `search_path`, and the two-admin rule has a database constraint.

| # | Severity | Finding | Fix |
| --- | --- | --- | --- |
| 1 | High | `set_staff` lets one admin create a second admin account they control, which defeats the two-admin rule for rule changes. | Granting or raising `admin` goes through `rule_change_requests` (or its own two-admin approval). Same for deactivating the only other admin. |
| 2 | High | Views run with the owner's rights and skip RLS unless `security_invoker = true`. A `*_v` view written like a plain select exposes every row. | Every view in `public` is `security_invoker`, or filters on `auth.uid()` inside (e.g. `pool_members_v`: only pools where the caller's business holds a seat, or the caller's vendor). A pgTAP check will list non-invoker views not on a reviewed allow-list. |
| 3 | High | Storage paths passed to RPCs are trusted: `report_problem` / `add_dispute_message` `p_evidence_paths`, `update_application` `p_document_paths`, `update_vendor_profile` `p_logo_path`, `submit_resource_post` `p_image_path`. A caller can attach someone else's file and then get a signed URL to it. | Check bucket, that the object exists and `storage.objects.owner = auth.uid()`, then move or copy it under the case path (`dispute/{id}/…`). |
| 4 | High | Realtime `postgres_changes` sends whole rows: RLS picks the rows, not the columns. Publishing `pool_seats`, `charges`, `profiles` or `disputes` would send `payment_method_id`, phone and similar to other members. | Publish only narrow tables, or broadcast from triggers with the fields the screen needs. |
| 5 | Medium | `private.random_slug` uses `random()`, which is predictable. Share slugs work like invite secrets. `pools.created_by` (a user id) is readable by any signed-in user for forming pools. | Use `extensions.gen_random_bytes`. Expose forming pools through a view without `created_by`. Link visibility is also choice C1 in the threat model. |
| 6 | Medium | `confirm_setup` (vendor) could release a member's held payment on its own. Spec 5.8: released when the member confirms, or 7 days after the setup date. | The vendor's mark starts the 7-day clock; only the member's confirmation (or the clock) releases. |
| 7 | Medium | `decide_dispute` `p_refund_minor` is uncapped; `release_payout` could release money frozen by an open dispute. | Cap refunds at what was charged for that seat. `release_payout` refuses while any included charge has `held = true`. |
| 8 | Medium | `private.audit` records `auth.uid()`, which is null when edge functions call with the service role, so staff actions done server-side lose their actor. Nothing stops the table owner editing the log. | Add `p_actor uuid` for server calls. Add a trigger that raises on `update`/`delete`/`truncate` of `audit_log`. |
| 9 | Medium | Edge functions take `business_id`, `vendor_id`, `charge_id` in the body (`stripe-setup-intent`, `invoice-pdf`, `stripe-connect-onboarding`). | Keep `verify_jwt` on, take the user from the JWT, check the caller's role for that business or vendor. `stripe-webhook` runs with `verify_jwt` off and verifies the Stripe signature instead. |
| 10 | Low | `citext` and `pgcrypto` are created in `public` (Supabase advisor warns). `db-tests.yml` uses `actions/checkout@v4` unpinned. `export_my_data` has no role limit. `delete_account` behaviour under UK GDPR is unspecified. | `with schema extensions`. Pin checkout to `3d3c42e5aac5ba805825da76410c181273ba90b1` (v7.0.1). Export is owner-only. Delete anonymises the person and keeps charges and invoices for 6 years. |

Planned follow-up from security: pgTAP checks for finding 2 (views) and finding 4
(tables in the `supabase_realtime` publication), as a PR once the next migration lands.
