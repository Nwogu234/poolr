# API contract

What the apps call and what comes back. Backend owns this file; changes go through a PR both UI and Backend review. Tables and views to read are in [data-model.md](data-model.md).

## Calling conventions

- **RPC:** `supabase.rpc('name', params: {...})`. Parameters are named `p_*`. Every RPC returns `jsonb` (shapes below) unless noted.
- **Edge function:** `supabase.functions.invoke('name', body: {...})` with the user's session. Returns JSON.
- **Errors:** RPCs raise with `message` = an error code from the table at the end (e.g. `POOL_FULL`) and `hint` = a short human sentence the app may show. Apps switch on the code, not the text.
- **Money:** `*_minor` integers + `currency`. Format in the app.
- **Times:** ISO 8601 UTC. Show in the device time zone.
- **Ids:** uuid strings.
- **Select named columns.** Some tables use column grants (e.g. `vendors` hides `created_by`), so `select('*')` fails there. Always list the columns you need.

## Member app

### Account and business

| RPC | Params | Returns |
| --- | --- | --- |
| `complete_profile` | `p_full_name`, `p_job_title?`, `p_phone?` | `{profile}` |
| `create_business` | `p_name`, `p_country_code`, `p_company_number?`, `p_sector?`, `p_size_band?`, `p_postcode?`, `p_town?` | `{business_id}` (caller becomes owner) |
| `update_business` | `p_business_id`, fields as above | `{business}` |
| `set_interests` | `p_category_ids uuid[]` | `{count}` |
| `invite_teammate` | `p_business_id`, `p_email`, `p_role` (can_join/invoices_only), `p_monthly_limit_minor?` | `{invite_id}`; email sent |
| `accept_invite` | `p_invite_id` | `{business_id}`; only for a signed-in user whose confirmed email is the invited one, else `NOT_FOUND` (invites are listed in `team_invites` on the same rule) |
| `remove_teammate` | `p_business_id`, `p_user_id` | `{ok}` |
| `set_teammate_role` | `p_business_id`, `p_user_id`, `p_role` (can_join/invoices_only), `p_monthly_limit_minor?` | `{ok}`; owner only; the owner's own role can't change (`WRONG_STATE`) |
| `set_default_payment_method` | `p_payment_method_id` | `{ok}`; owner only; the other cards stop being default |

Download my data and Delete account are edge functions (`export-data`, `delete-account`, below).

**"Confirm it's you" (C5).** Every call listed under `REAUTH_REQUIRED` needs a sign-in in the last 5 minutes (`auth.reauth_minutes`). The app gets one by sending an email code (`signInWithOtp` for the signed-in email) and verifying it (`verifyOtp`): the new session's JWT carries a fresh `amr` timestamp, and the call succeeds for 5 minutes after that. Then retry the call that failed.

### Deals and pools

| RPC | Params | Returns |
| --- | --- | --- |
| `log_search` | `p_query`, `p_category_id?`, `p_results int` | `{ok}` |
| `join_pool` | `p_product_id`, `p_business_id`, `p_payment_method_id`, `p_pool_id?` (join a specific pool, e.g. from an invite), `p_accept_terms bool` | `{seat_id, pool_id, pool_number, status: 'pledged'\|'active', seats_now, start_at, seats_to_start, price_now_minor, kicked_off bool}` |
| `join_by_link` | `p_share_slug`, `p_business_id`, `p_payment_method_id`, `p_accept_terms` | same as `join_pool` |
| `pool_preview` | `p_share_slug` | `{pool_id, pool_number, status, seats_now, start_at, max_seats, member_count, price_now_minor, product{…}, tiers[], inviter{first_name, full_name (signed in only), initials, business_name, town}, members[{business_name (signed in only), business_initials, joined_at}], vendor{id, name, logo_path, about, grade, score}}` (works signed out; decision C1; the inviter's first name shows signed out on this page only, the product owner 2026-12-06) |
| `my_pools` | `p_business_id` | `[{seat_id, seat_status, pool_id, pool_number, pool_status, share_slug, product_id, product_name, deal_type, vendor_name, vendor_logo_path, grade, seats_now, start_at, price_now_minor, next_tier{seats, price_minor}, normal_price_minor, currency, next_bill_at, leaves_at, committed_until}]` |
| `pool_members` | `p_pool_id` | `[{seat_id, business_name, business_logo_path, first_name, standing, status, joined_at, is_mine}]` Also `leaves_at` (when a leaver's notice ends; vendor's team and staff only). |
| `cancel_pledge` | `p_seat_id` | `{ok}` (only while pledged) |
| `leave_quote` | `p_seat_id` | `{type: 'notice'\|'replacement_likely'\|'committed', notice_days, leaves_at, last_month_minor, extra_minor, currency, committed_until?, replacement_waiting?, explanation}` (read-only, shown before the button) |
| `give_notice` | `p_seat_id`, `p_reason?` | `{seat_id, status: 'notice', leaves_at, charged_minor}` |
| `withdraw_notice` | `p_seat_id` | `{seat_id, status: 'active'}` (refunds the extra if not yet used) |
| `join_waitlist` | `p_product_id`, `p_business_id` | `{position}` |
| `confirm_received` | `p_seat_id` | `{ok}` (member says setup is done; starts payout clock) |
| `remove_payment_method` | `p_payment_method_id` | `{ok}`; `CARD_IN_USE` if a seat depends on it (owner only) |
| `change_seat_card` | `p_seat_id`, `p_payment_method_id` | `{ok}`; a failed payment on that seat is retried at once |

Kickstart: when the seat that reaches `start_at` joins, `join_pool` marks the pool live, activates every pledged seat, creates the first `charges` rows and returns `kicked_off: true`. The charge runner bills cards within a minute; members get a notification either way.

### Pool page

`pool_outlook(p_pool_id)` (members): `{leaver: {business_name, leaves_at}|null, price_now_minor, protected_until, guarantee_until|null, price_after_minor, waiting_count, currency}` for the Seat open board. `protected_until` = end of the leaver-funded month; `guarantee_until` = end of Poolr's guarantee (it can stop earlier if its cap runs out); `price_after_minor` = tier price if the seat stays empty; `waiting_count` = businesses on the deal's waitlist.

| RPC | Params | Returns |
| --- | --- | --- |
| `pool_comments` | `p_pool_id`, `p_before? timestamptz` (page back), `p_limit?` (default 50, max 100) | `{vendor_reply_hours (median, last 90 days, null if none), comments[{id, parent_id, body, created_at, edited_at, is_question, answered_at, pinned, is_vendor, is_poolr, deleted, author_first_name, author_business_name, author_standing, likes, liked_by_me, is_mine}]}` newest first; `NOT_FOUND` unless an open seat (pledged/active/notice), vendor team or staff; a business that left sees comments up to its `left_at`, a removed one sees nothing |
| `post_comment` | `p_pool_id`, `p_body`, `p_parent_id?`, `p_is_question bool` | `{comment_id}`; pool members only; 30 an hour; `COMMENT_HAS_PAYMENT_DETAILS` (C5) |
| `vendor_post_comment` | `p_pool_id`, `p_body`, `p_parent_id?` | `{comment_id}`; vendor owner/support; a reply marks the question answered |
| `post_poolr_notice` | `p_pool_id`, `p_body` | `{comment_id}`; admin; pinned |
| `edit_comment` | `p_comment_id`, `p_body` | `{ok}` (author only) |
| `delete_comment` | `p_comment_id` | `{ok}` (author or admin; body becomes `[deleted]`) |
| `like_comment` | `p_comment_id`, `p_like bool` (false = unlike) | `{likes}` |
| `pin_comment` | `p_comment_id`, `p_pinned bool` | `{ok}`; vendor team on its own comments; admin on any (only admin can pin/unpin Poolr notices) |
| `invite_to_pool` | `p_pool_id`, `p_email` | `{ok}`; emails the share link; pool members only; 10 a day |
| `pool_payments` | `p_seat_id` | `[{charge_id, kind, period_start, period_end, amount_minor, currency, status, invoice_number, paid_at, created_at}]` newest first; no card details |
| `my_pools_summary` | `p_business_id` | `{currency, monthly_total_minor, saved_this_year_minor, next_payment{amount_minor, due_at, product_name, vendor_name}\|null}` |
| `set_invoice_email` | `p_business_id`, `p_email` | `{ok}`; owner; needs a recent sign-in (C5) |

New comments add a `pool_events` row with kind `comment`; re-fetch `pool_comments` on it.

### Problems and feedback

| RPC | Params | Returns |
| --- | --- | --- |
| `report_problem` | `p_seat_id`, `p_category` (not_as_described/not_delivered/charged_wrongly/poor_support/something_else), `p_details`, `p_wanted_fix` (give_what_promised/refund_this_month/leave_free), `p_evidence_paths text[]` (own uploads in the `evidence` bucket: `<user id>/<file>`) | `{dispute_id, case_number, vendor_reply_due, held_minor}`; holds that seat's paid charges not yet paid out; active/notice seats or left in the last 90 days; one open case per seat; 5 a day; `COMMENT_HAS_PAYMENT_DETAILS` |
| `add_dispute_message` | `p_dispute_id`, `p_body`, `p_evidence_paths?` | `{ok}` (member, vendor or staff on the case) |
| `escalate_dispute` | `p_dispute_id` | `{status: 'escalated'}` after the vendor replies, or once the reply due date / `escalate_at` passes; a job also escalates on time |
| `withdraw_dispute` | `p_dispute_id` | `{status: 'withdrawn'}`; releases the hold |
| `accept_vendor_offer` | `p_dispute_id` | `{status: 'decided'}`; applies the vendor's offer (refund or leave free); resolved by the vendor |
| `give_feedback` | `p_seat_id`, `p_ratings jsonb` (1-8 keys, values 1-5), `p_comment?`, `p_visible_to_vendor bool?` ("Show my comment to the vendor" switch: on for new feedback; leaving it out on an edit keeps the current setting) | `{ok}`; vendors never read feedback rows; a shown comment can appear on the vendor dashboard with only business type and town |
| `set_feedback_visibility` | `p_seat_id`, `p_visible bool` | `{ok}`; the author only, any time (`NOT_FOUND` otherwise) |

Members read `disputes` (own business) and `dispute_events` directly (Claude's `ai` events are staff only). Case statuses: open, vendor_replied, escalated, decided, withdrawn.

### Connect pools (vendor not on Poolr)

Matchmaking only: no money, Stamp or disputes, and the page says it is arranged outside Poolr. Tables are read only through these RPCs.

| RPC | Params | Returns |
| --- | --- | --- |
| `start_connect_pool` | `p_vendor_name`, `p_vendor_website?` (https), `p_product_name?`, `p_business_id` | `{connect_pool_id, share_slug}`; `PRO_REQUIRED` if not Pro; `WRONG_STATE` if the vendor is already on Poolr; 3 a day |
| `connect_pool` | `p_connect_pool_id?` or `p_share_slug?` | `{vendor_name, vendor_website, product_name, status, vendor_id, is_member, started_by (initials for non-members), member_count, invite_asks, asked_by_me, members[]?, comments[]?}`; `members` (business name, is_starter, joined_at) and `comments` only for members |
| `join_connect_pool` | `p_connect_pool_id`, `p_business_id` | `{ok}` (free; up to `connect.max_members`); `WRONG_STATE` once closed or the vendor joined |
| `leave_connect_pool` | `p_connect_pool_id`, `p_business_id` | `{ok}` |
| `post_connect_comment` | `p_connect_pool_id`, `p_body`, `p_parent_id?` | `{comment_id}` (members; card and bank details blocked) |
| `delete_connect_comment` | `p_comment_id` | `{ok}` (author or admin) |
| `invite_vendor_to_poolr` | `p_connect_pool_id`, `p_business_id`, `p_email?` | `{ok, asks}` (never says whether an email went out). Business names and Connect product names with a web or email address get `INVALID_INPUT` "Names can't contain web or email addresses."; Poolr emails once per pool, once per address per 30 days, never to unsubscribed addresses; the email names the vendor as plain text and links only to Poolr's vendor sign-up; 3 emails per person a day |
| `unsubscribe_vendor_invites` | `p_token` (from the email's link; no sign-in) | `{ok}` |

When the vendor is approved on Poolr, its open Connect pools become `vendor_joined` (with `vendor_id`) and members get `connect.vendor_joined`, so the app can offer "Start a pool with them".

### Resources

| RPC | Params | Returns |
| --- | --- | --- |
| `resources_feed` | `p_business_id`, `p_filter` (for_you/freebies/new/guides/events), `p_before?`, `p_limit?` (max 50) | array of cards `{id, kind, title, body, link, image_path, event_at, town, read_minutes, at, is_sponsored, author_name, vendor_id, category_id, going, i_am_going}`; `kind = 'new_vendor'` cards are vendors approved in the last 30 days (`id` = vendor id). Sponsored cards are labelled and at most 1 in `resources.sponsored_every`. Next page: `p_before` = `at` of the last card that is not sponsored |
| `submit_resource_post` | `p_kind` (member_guide/event for members with `p_business_id`; freebie/event/sponsored for vetted vendors with `p_vendor_id`; guide for staff), `p_title`, `p_body`, `p_link?`, `p_image_path?` (`<uid>/<file>`), `p_event_at?`, `p_town?`, `p_business_id?`, `p_vendor_id?`, `p_category_id?` | `{post_id, status: 'pending'}` (Claude check, then staff); 3 a day |
| `withdraw_resource_post` | `p_post_id` | `{ok}` (author) |
| `rsvp_event` | `p_post_id`, `p_going` (false cancels) | `{going}` |
| `community_stats` | `p_business_id` | `{town, sector, currency, saved_this_year_minor, businesses_pooling, you_saved_minor, top_category: {name, forming_pools}}`; the two group totals are null until 5 businesses in the group pool (`community.min_group`) |

Authors see their own posts in `resource_posts` with `status` and `review_note` (question/rejected). Select named columns: `ai_check` and `reviewed_by` are staff-only. Images go in the `resource-images` bucket under `<uid>/`.

### Notifications

Read `notifications` (own rows; realtime). The app writes the copy from `kind` + `payload`; `category` is money/pools/resources/account/vendor/staff and `needs_action` marks the Inbox "Needs you" items.

| RPC | Params | Returns |
| --- | --- | --- |
| `mark_notifications_read` | `p_ids uuid[]?` (null = all) | `{count}` |
| `set_notification_pref` | `p_kind`, `p_push bool`, `p_email bool` | `{ok}`; `WRONG_STATE` for money and security kinds (always on) |
| `register_push_token` | `p_token`, `p_platform` (ios/android/web) | `{ok}` (10 newest kept) |
| `remove_push_token` | `p_token` | `{ok}` (call on sign-out) |
| `register_device` | `p_device_id` (stable per install), `p_label?` | `{new_device}`; call after every sign-in; a new device emails the member (C5) |

Defaults: push on for everything; email on except pool chatter (category pools).

### Edge functions (member)

| Function | Body | Returns |
| --- | --- | --- |
| `stripe-setup-intent` | `{business_id}` | `{client_secret, customer_id, ephemeral_key}` for Stripe's payment sheet; the card appears in `payment_methods` once Stripe's webhook confirms it (watch the table or re-fetch); needs a recent sign-in (`REAUTH_REQUIRED`). To make the new card the default, call `set_default_payment_method` once it appears |
| `export-data` | `{}` | `{download_url, expires_at}`: a JSON file of the person's profile, businesses (team, cards as brand/last 4 only, seats, invoices for owners and invoice viewers), comments, problems reported and notifications; the link works for 15 minutes; 3 a day (`RATE_LIMITED`); needs a recent sign-in |
| `delete-account` | `{}` | `{ok}`; needs a recent sign-in; refused with `HAS_ACTIVE_SEATS` while a business they own is in a pool (pledged, active or on notice), `WRONG_STATE` while they own a vendor account or have a problem report open. Businesses they own close with them (cards removed, team removed); comments stay in pool history without a name. Sign the app out after `ok` |
| `pro-checkout` | `{}` | `{client_secret, ephemeral_key, customer_id}` for Stripe's payment sheet (subscription's first payment); needs a recent sign-in; `WRONG_STATE` if already Pro. Pro switches on when Stripe confirms: watch `profiles.pro_status` |
| `pro-cancel` | `{}` | `{pro_renews_at}`: Pro stays until then, then ends (`pro_status` = `cancelling` meanwhile) |
| `company-lookup` | `{country_code: 'GB', company_number}` | `{supported, found, company_number, active, name, status, type, incorporated_on, town, postcode, sic_codes}` (UK, Companies House; other countries `{supported: false}`); 20 an hour; use it to fill business and vendor sign-up (name, town) |
| `start-pool-search` | `{query}` | `{vendors_on_poolr[], suggestion: 'connect_pool'\|null}` (Claude-assisted) |
| `invoice-pdf` | `{charge_id}` | `{signed_url}` |

## Vendor portal

| RPC | Params | Returns |
| --- | --- | --- |
| `vendor_apply` | `p_business_name`, `p_country_code`, `p_company_number`, `p_website`, `p_category_id`, `p_answers jsonb` | `{vendor_id, stage}` (caller becomes owner) |
| `update_application` | `p_vendor_id`, `p_answers jsonb`, `p_document_paths text[]` | `{stage}` |
| `submit_application` | `p_vendor_id` | `{stage}`; triggers `vetting-precheck` |
| `update_vendor_profile` | `p_vendor_id`, `p_trading_name?`, `p_about?`, `p_logo_path?`, `p_website?` | `{vendor}` |
| `invite_vendor_teammate` | `p_vendor_id`, `p_email`, `p_role` | `{invite_id}` |
| `save_product` | `p_vendor_id`, `p_product jsonb` (all product fields; include `id` to update a draft), `p_tiers jsonb` (`[{seats, price_minor}]`), `p_regions text[]` | `{product_id, status: 'draft'}`; checks tiers only go down, max 5 seats |
| `submit_product` | `p_product_id` | `{status: 'in_review'}` |
| `pause_product` / `resume_product` | `p_product_id` | `{status}` (pausing stops new pools; live pools continue) |
| `price_calculator` | `p_vendor_id`, `p_normal_price_minor`, `p_tiers jsonb` | `{rows: [{seats, member_price_minor, you_get_minor, poolr_fee_minor, saving_pct}]}` (read-only) |
| `confirm_setup` | `p_seat_id` | `{ok}` (vendor says this business is set up) |
| `vendor_post_comment` | `p_pool_id`, `p_body`, `p_parent_id?` | `{comment_id}` (badged as vendor; answering a question sets `answered_at`) |
| `pin_comment` | `p_comment_id`, `p_pinned bool` | `{ok}` |
| `respond_dispute` | `p_dispute_id`, `p_action` (refund_and_close/offer/ask_poolr), `p_body`, `p_refund_minor?`, `p_offer_fix?`, `p_evidence_paths?` | `{status}`: refund_and_close settles at once (resolved by you, never a strike); offer → vendor_replied; ask_poolr → escalated |
| `vendor_dispute_record` | `p_vendor_id` | `{strikes, upheld, pools, upheld_rate_pct, resolved_by_you, median_days_to_fix, penalty_until}` |
| `request_member_removal` | `p_seat_id`, `p_reason` | `{dispute_id}` (owner only; goes straight to Poolr; upheld = member treated as a leaver and removed) |
| `reply_inspection` | `p_inspection_id`, `p_kind` (fact_wrong/missing_context/general), `p_reply`, `p_evidence_paths?`, `p_show_public bool` | `{ok}` (owner, within the window) |
| `accept_inspection` | `p_inspection_id` | `{status: 'published'}` ("No changes, publish as it is") |

| Edge function | Body | Returns |
| --- | --- | --- |
| `vendor-bank-account` | `{vendor_id, bank_token?, account_number}`. Before Stripe onboarding (first `stripe-connect-onboarding` link): send `bank_token` (Stripe.js `bank_account` token) plus `account_number` (8 digits, required for GB). After onboarding has started, Stripe holds the bank (Express): the vendor changes it on their Stripe payouts page, then sends `account_number` only to confirm it for the bank check | `{bank_name, last4, name_matches, payouts_paused_until, bank_check}`; owner only; needs a recent sign-in (`REAUTH_REQUIRED`); 3 changes a day. Errors: `BANK_IN_STRIPE` (409: a token sent after onboarding started; show "Change your bank in Stripe"), `NO_BANK_YET` (409), `INVALID_INPUT` (number doesn't match the account Stripe pays). The number is kept (Vault only) only when a Stripe token made from it has the same fingerprint. Any bank change pauses payouts for 3 days (C3), clears the bank check and tells the owner, finance and Poolr |
| `stripe-dashboard-link` | `{vendor_id}` | `{url}`: a single-use Stripe Express login link (connect.stripe.com) where the vendor changes their bank; open it at once, never store it. Owner only (`NOT_ALLOWED`), recent sign-in (`REAUTH_REQUIRED`), 10 an hour (`RATE_LIMITED`), audited. `NO_STRIPE_ACCOUNT` (409) until the Stripe ID check has been started and its details submitted |
| `stripe-connect-onboarding` | `{vendor_id}` | `{url, expires_at}`: Stripe-hosted onboarding (ID + selfie, business checks), owner only, recent sign-in; Stripe returns to `{APP_URL}/vendor/payouts/onboarding?done=1` (or `?retry=1` if the link expired: call again) |
| `company-lookup` | `{country_code, company_number}` | see member edge functions |

Reviewer test login (V1 "Add test login"; stored in Supabase Vault): `set_vendor_test_login(p_vendor_id, p_value)` → `{ok, saved_at}` (owner; up to 500 characters; no card or bank details; replaces any earlier one; closes Poolr's test-login request); `delete_vendor_test_login(p_vendor_id)` → `{ok}`; `vendor_test_login_status(p_vendor_id)` → `{saved, saved_at}`. The value is never shown back to the vendor. Staff: `reveal_vendor_test_login(p_vendor_id)` → `{value}` (recent sign-in, 20 an hour, audited; never put it in notes, AI prompts or messages). It is deleted 30 days after vetting ends.

Public: `inspection_report(p_vendor_id, p_quarter?)` → `{quarter, published_at, next_due, score, grade, summary, strengths, improvements, report_md, areas{area: {weight, score, evidence}}, vendor_reply (if shown), past[{quarter, grade, score}]}` (works signed out).

### Vendor reads

All take `p_vendor_id` and answer `NOT_ALLOWED` unless the caller is on that vendor's team (or staff). Money in minor units with `currency`.

| RPC | Returns |
| --- | --- |
| `my_vendors()` (no params) | `[{vendor_id, business_name, trading_name, country_code, currency, status, role}]`; empty = "not a vendor" |
| `vendor_vetting_status` | `{business_name, status, stage, decided_at, decision_note (declined only), stages[{key, label, status: done\|in_progress\|next\|later, done_at, due_at}], requests[{request_id, kind: document\|test_login\|question\|other, title, body, created_at}], answers{company, country, category, bank_verified}, contact{name, reply_hours}}` |
| `vendor_dashboard` | `{grade, score, next_grade{grade, at_score, points_needed, tip, perks[]}\|null, fee_bps, renewals{renewed, total, pct, platform_pct}, first_reply_hours{value}, on_time{delivered, total, unit_label}, strikes{count, clean_since}, pools_needing_you[{pool_id, label, seats_now, max_seats, start_at, status: forming\|question_waiting\|renewing, asked_at, renews_at}], next_payouts[{scheduled_for, amount_minor, currency}], todos[{kind: reply\|confirm_setup\|dispute, pool_id, comment_id?, seat_id?, dispute_id?, title, due_at, amount_minor?}], member_quotes[{text, business_type, town, tone: good\|mixed\|bad}]}`. Figures cover the last 90 days. `next_payouts` and every `amount_minor` are for owner and finance only (empty or null for support). `member_quotes`: up to 3 (text capped at 300 characters) of this month's comments that members chose to show, newest first, no names or ids Also `pool_count` (forming and live pools), `business_count`; each `todos[]` item has `business_name`, `pool_label`, `asked_at`. |
| `vendor_pools(p_vendor_id, p_product_id?)` | `{products[{product_id, name, status, start_at, normal_price_minor, currency, tiers[{seats, price_minor}], pools, businesses}], pools[{pool_id, product_id, number, label, status, seats_now, max_seats, start_at, seats_to_start, price_now_minor, currency, started_at, needs_reply, renews_at, next_tier{seats, price_minor}\|null, seat_opening_at}]}` (forming and live pools) |
| `pool_members(p_pool_id)` | as for members, plus for the vendor's team and staff: `started_at, setup_due_at, setup_confirmed_at, received_at` (null for members) |
| `vendor_payouts` (owner, finance) | `{next{payout_id, scheduled_for, amount_minor, currency, held}\|null, after{…}\|null, bank{bank_name, last4}, held_until_delivery{amount_minor, items[{seat_id, pool_id, pool_label, business_name, joined_at, setup_due_at, release_at, amount_minor}]}, held_by_problem_reports_minor, protection_reserve_minor, new_vendor_reserve{pct, release_at}\|null, payouts_paused_until, rows[{payout_id, date, description, members_paid_minor, fee_minor, fee_pct, reserve_minor, you_receive_minor, currency, status, held}]}` Also `bank{holder_name, name_matches, id_verified, cop_status}`, `strike_count`, `bank_payouts[{date, amount_minor, currency, status: in_transit|paid|failed|canceled}]` (money moved on to the bank), rows have `hold_reason` (fixed wording "Held by Poolr", never staff notes) and a description like "Payout · 2 pools", held items have `setup_confirmed_at`. |
| `vendor_disputes` | `[{dispute_id, case_number, kind, status, category, business_name, pool_id, pool_label, product_name, created_at, vendor_reply_due, decide_by, outcome, held_minor (vendor share on hold), title, wanted_fix, currency, refundable_minor (most that can be refunded: what the member paid on the held charges), refund_asked_minor (for wanted_fix refund_this_month: the latest held payment, capped at refundable_minor; else null)}]`. New vendor notices: `pool.kicked_off` (a pool reached its start number; members get it too), `pool.question` (a member asked a question), `payout.paid`. |
| `vendor_settings` | `{business{name, trading_name, company_number, country_code, address, vat_number, website, companies_house_checked, id_verified}, products[{product_id, name, kind, deal_type, regions[], currencies[], radius_km, base_postcode}], team[{user_id, full_name, role, can[]}], invites[{invite_id, email, role, created_at, expires_at}] (owner only), bank{bank_name, last4} (owner and finance; null for support)}` |
| `update_vendor_business(p_vendor_id, p_address?, p_vat_number?)` | `{ok}` (owner) |
| `vendor_dispute_record` | see above |

Inspector name (vendor's team only, from `sent_to_vendor` on): `vendor_inspection_inspector(p_inspection_id)` → `{inspector_name}`. The public report never names staff.

Inspections: the vendor's team can read their own `inspections` rows from `sent_to_vendor` on (RLS). `metrics` holds the evidence numbers: `{setups, setups_on_time, setups_not_done, members_at_start, members_kept, renewal_pct, disputes, disputes_upheld, disputes_resolved_by_vendor, feedback_ratings, feedback_avg, questions_and_cases, median_first_reply_hours, unanswered_questions}`; `area_scores` is `{area: {weight, ai, inspector, evidence}}` against the weights in `inspection_report().areas`.

Staff, for vetting requests (admin portal): `request_vetting_info(p_vendor_id, p_kind, p_title, p_body?)` → `{request_id}` (the vendor is notified); `resolve_vetting_request(p_request_id)` → `{ok}`.

### Bank check (Confirmation of Payee)
No money reaches a vendor's bank until a finance or admin staff member has recorded a **match** for the vendor's current bank account. Staff run the check by adding the sort code, account number and Companies House name as a payee in Poolr's own banking app (no money sent). Every bank change clears the check. Payouts are manual on Stripe; our transfer only fills the vendor's Stripe balance.

| RPC | Who | Args | Returns |
| --- | --- | --- | --- |
| `vendor_bank_check_status` | vendor owner, finance; staff | `p_vendor_id` | `{status: no_bank\|needed\|match\|close_match\|no_match\|unavailable, checked_at, number_on_file, bank_name, last4, holder_name, payouts_paused_until}`. Vendor wording: needed = "Waiting for Poolr's bank check", match = "Bank confirmed", close_match/no_match = "The bank name didn't match: please check your details", unavailable = "Your bank can't run the check: Poolr will contact you" |
| `bank_checks_needed` | finance, admin | none | `[{vendor_id, business_name, company_number, vendor_status, bank_changed_at, check{...as above}}]` |
| `reveal_vendor_bank_for_check` | finance, admin; not the vendor's team | `p_vendor_id` | `{check_id, sort_code, account_number, payee_name, company_number, bank_name, last4}`; recent sign-in; 10 an hour per staff member; at most 3 views per bank account (`RATE_LIMITED`); audited; the vendor owner is told. Show the number once, never store it in the browser |
| `record_vendor_bank_check` | finance, admin; not the vendor's team | `p_check_id, p_result (match\|close_match\|no_match\|unavailable), p_name_returned?, p_note?` | `{ok, result, payouts_allowed}`; money action (recent sign-in, rate limit); `BANK_CHANGED` if the vendor changed bank since the reveal; deletes the stored number; every admin and the vendor's owner and finance are told |

Notices: `vendor.bank_check_viewed` (owner), `vendor.bank_check_done` (owner, finance), `staff.bank_check_recorded` (admins), `payout.sent` (transfer to the Poolr balance), `payout.paid` (money reached the bank), `payout.bank_failed`, `staff.bank_payout_failed`.

## Admin portal

All admin RPCs check `staff.role`. Every call is audited.

| RPC | Role | Params | Returns |
| --- | --- | --- | --- |
| `vetting_advance` | admin | `p_vendor_id`, `p_to_stage`, `p_note?` | `{stage}` |
| `vetting_decide` | admin | `p_vendor_id`, `p_approve bool`, `p_note` | `{status}` |
| `review_product` | admin | `p_product_id`, `p_approve bool`, `p_note?` | `{status}` |
| `set_category_slots` | admin | `p_category_id`, `p_country_code`, `p_max_vendors`, `p_waitlist_open` | `{ok}` |
| `dispute_decision_preview` | staff | `p_dispute_id`, `p_outcome`, `p_refund_minor`, `p_give_strike` | `{held_minor, refund_minor, released_minor, upheld, pools, strike_number, is_warning, penalty_fee_bps, suspends}` (the Money and Vendor record lines) |
| `decide_dispute` | inspector or admin, not involved in the case | `p_dispute_id`, `p_outcome`, `p_fix`, `p_refund_minor`, `p_give_strike bool`, `p_note` | `{status, outcome, refund_minor, strikes}`; refunds from the hold (over £500 waits for a second approver, C4), releases the rest, strikes, leave free, removal |
| `schedule_inspection` | staff, no link to the vendor | `p_vendor_id`, `p_quarter` ('2026-Q4') | `{inspection_id}`; computes the facts (`metrics`) and queues Claude's draft |
| `save_inspection` | staff | `p_inspection_id`, `p_area_scores` ({area: score}), `p_summary`, `p_strengths text[]`, `p_improvements text[]`, `p_report_md?` | `{score, grade}` |
| `sign_off_inspection` | staff | `p_inspection_id`, `p_opened_evidence`, `p_both_sides_shown`, `p_no_link` (the three checks) | `{status: 'sent_to_vendor', vendor_reply_due}` (10 working days) |
| `publish_inspection` | staff | `p_inspection_id` | `{status: 'published'}` after the vendor replied or the window ended (a job publishes unreplied ones); sets grade, score and fee band; Inadequate pauses live products |
| `vetting_company_check` | staff | `p_vendor_id` | `{checked, found, active, name_matches, registered_name, status, incorporated_on, officers: [{name, role}]}` for the A2 checklist (call `company-lookup` first if `checked` is false) |
| `resource_review_queue` | staff | `p_status?` (pending), `p_limit?` | posts with `ai_check {notes, suggestion}` and author name |
| `review_resource_post` | staff | `p_post_id`, `p_action` (publish/question/reject), `p_note` (needed for question/reject) | `{status}`; the post's `ai_check` holds Claude's `{notes, suggestion}` |
| `connect_demand` | staff | `p_country_code?` | `[{vendor_name, vendor_key, pools, businesses, invite_asks, website}]` (recruiting signal) |
| `request_rule_change` | admin, fresh sign-in | `p_changes` = `[{key, country_code (null = all countries), value}]` (1-50), `p_reason` | `{request_id, status: 'pending'}` |
| `decide_rule_change` | admin (not the requester: `SECOND_ADMIN_REQUIRED`), fresh sign-in | `p_request_id`, `p_approve bool` | `{status}` |
| `rule_change_requests_pending` | admin | none | `[{request_id, kind: rules\|staff_role, reason, created_at, is_mine, requested_by, changes[{key, country_code, value, label, old_value}] (rules) \| changes{role, requested_display_name} (staff_role, typed by the requester), target{user_id, email, current_role, currently_active} (staff_role only, from the server)}]` |
| `approval_queue` (second approvals) | finance, admin | none | `[{request_id, kind: refund\|payout_release, amount_minor, currency, reason, created_at, is_mine, requested_by, vendor_name, payee, context{charge_id, source, case_number}\|{payout_id, scheduled_for, hold_reason}, on_vendor_team (true when you are on that vendor's team)}]` (approve with `decide_approval`) |
| `vetting_review` (A2) | staff, not on that vendor's team | `p_vendor_id` | `{vendor{…}, stage, submitted_at, updated_at, decided_at, answers, documents, ai_precheck, staff_notes, requests[], waiting_on_vendor, test_login_saved, bank{name_matches, id_verified}}`; ask the vendor for more with `request_vetting_info` |
| `risk_queue_counts` | staff | `p_country_code?` | `{all, disputes, vetting, inspections, mine}` |
| `job_health` | admin | none | see Scheduled jobs |
| `set_staff` | admin, fresh sign-in | `p_user_id`, `p_role`, `p_active`, `p_display_name?` | `{ok, status: 'applied'}` for lowering, switching off, inspector and names; `{ok, status: 'pending', request_id}` when granting or raising admin/finance (a different admin approves it with `decide_rule_change`); `WRONG_STATE` if no active admin would be left |
| `freeze_member` / `unfreeze_member` | admin | `p_user_id`, `p_reason` | `{ok}` |
| `hold_payout` / `release_payout` | finance | `p_payout_id`, `p_reason` | `{status, held, approval_needed}` (releases over £500 need a second person, C4) |
| `decide_approval` | admin or finance, not the requester | `p_request_id`, `p_approve` | `{status}` (refunds and payout releases over the threshold) |

| Edge function | Body | Returns |
| --- | --- | --- |
| `vetting-precheck` | `{vendor_id}` | `{findings[], risk, summary}` (Claude; stored in `vetting_applications.ai_precheck`) |
| `ai-runner` | cron (CRON_SECRET) | runs queued Claude jobs: inspection drafts (scores per area, evidence lines, summary, strengths, improvements) and staff-only `ai` events on escalated disputes. Untrusted text goes in tagged data blocks; JSON schema output; the database validates again |
| `notify-dispatch` | cron (CRON_SECRET) | fans out the outbox, then sends push (FCM) and email (Resend) for new inbox rows per preferences, and pool/vendor invite emails with unsubscribe. Secrets: `RESEND_API_KEY`, `EMAIL_FROM`, `APP_URL`, `FCM_SERVICE_ACCOUNT` (JSON; push is skipped until set). App routes it links to: `/inbox`, `/p/{share_slug}`, `/vendors`, `/unsubscribe?t={token}` (calls `unsubscribe_vendor_invites`) |
| `unsubscribe` | `?t={token}`; POST = one-click unsubscribe (List-Unsubscribe-Post), GET redirects to the app's `/unsubscribe?t=` confirm page | 204 either way |

Staff sign in with password and email code, enforced on the server: (1) `signInWithPassword`; (2) `rpc('staff_password_ok')` returns `{ok, token, code_within_minutes}` (active staff, password session from the last 10 minutes, 10 an hour; refused for 24 hours after a staff password change). Keep `token` in memory or sessionStorage only, never localStorage or logs; (3) `signInWithOtp` + `verifyOtp` (email code, not a magic link) within 15 minutes; (4) `rpc('staff_session_start', {p_token})`. Only that session is staff; other sessions answer `NOT_ALLOWED`. After every later email code ("Confirm it's you" starts a new session) call `staff_session_start(token)` again; it works until 12 hours after step 1, then start again from the password. A staff session works for 12 hours from sign-in (`staff.session_hours`), then they sign in again. Money decisions (`decide_dispute` with a refund, `decide_approval`, `release_payout`) and `decide_rule_change`, `request_rule_change`, `set_staff` need a fresh "Confirm it's you" (`REAUTH_REQUIRED` otherwise) and are capped at 20 money decisions an hour. Staff newly added or raised can't approve or refund for 24 hours.

| Admin read | Role | Params | Returns |
| --- | --- | --- | --- |
| `risk_queue` (A1) | staff | `p_country_code?`, `p_filter` (all/disputes/vetting/inspections/mine), `p_limit?` | `{totals: {overdue, payments_on_hold, open_disputes, inspections_due_this_month}, items: [{risk (high/medium/low), what, type (dispute/removal_request/vetting/inspection/payout_hold/approval/guarantee_pattern/resources_post), country_code, why, due, money_minor, entity, entity_id}]}` sorted by risk, money, deadline |
| `admin_vendors` (A5) | staff | `p_country_code?`, `p_status?` (approved) | `[{id, name, status, country_code, category, countries[], grade, score, strikes, fee_bps, approved_at}]` |
| `admin_categories` (A2/A5) | staff | `p_country_code?` | `[{id, name, country_code, max_vendors, waitlist_open, slots_used, waitlist, searches_30d, pledges_waiting}]` |
| `unmet_demand` (A5) | staff | `p_country_code?`, `p_days?` (30) | `{searches: [{query, searches, people, last_at}] (no results), connect_leads}` |
| `resources_stats` (A6) | staff | `p_country_code?` | `{posts_published, waiting, sponsored_revenue_minor: null}` |
| `rule_change_log` (A7) | admin | `p_limit?` | `[{at, setting, country_code, label, old_value, new_value, requested_by, approved_by}]` |
| `audit_log` | admin | `p_before?`, `p_entity?`, `p_limit?` | `[{id, at, action, entity, entity_id, detail, actor}]` |

Members: `record_search(p_query, p_results, p_category_id?, p_country_code?)` after each search (feeds demand; quietly stops counting past 200 a day).

`request_rule_change` validates every key exists, the value is the same kind as now and not negative; `decide_rule_change` applies it per country (`country_code` null = all) and logs old and new values. Countries use ISO codes (`GB`, `US`). Dates are ISO 8601. Also readable: `disputes` (incl. `escalated_at`), `inspections`, `vendors`, `rules`, `rule_change_requests`.

## Realtime channels

| Channel | Source | Who |
| --- | --- | --- |
| `pool:{pool_id}` | `pool_events` inserts (kind, seats_now) and `pool_comments` for that pool; re-fetch on event | pool members, vendor |
| (none for Connect pools) | poll `connect_pool` while the page is open | the tables have no read policy |
| `inbox:{user_id}` | `notifications` inserts | self |
| `dispute:{id}` | `dispute_events` | dispute parties, staff |

Realtime respects RLS, so subscribe with `postgres_changes` filtered by the id.

## Scheduled jobs (no app calls)

pg_cron, times in UTC. Database jobs run through `private.run_job` (each run recorded; 3 failures in a row email staff). Edge-function jobs are called over pg_net with `CRON_SECRET`; the project URL and secret are read from Vault (`project_url`, `cron_secret`). Admin health panel: `job_health()` → `[{job, last_started_at, last_finished_at, ok, failures_in_a_row}]` (admins).

| Job | When | Does |
| --- | --- | --- |
| `charge-runner` | every minute | bills due `charges`, retries failed ones (3 over 7 days), then removes + freezes; sends pending refunds |
| `notify-dispatch` | every minute | turns queued events into inbox rows (`fanout_outbox`), sends push and email per preferences, and invite emails |
| `ai-runner` | every 2 minutes | Claude jobs (inspection drafts, dispute notes, post checks), 2 per run; a run that dies is retried after 15 minutes, 3 tries then staff |
| `payout-runner` | daily 09:00 | builds today's payouts (payout day, every N days at Outstanding) and transfers vendor shares |
| `housekeeping` | hourly :17 | deletes data-export files older than an hour; detaches cards at Stripe that were removed in Poolr |
| `billing_cycle` | hourly :05 | next-period charges for live pools at the price for the pool size |
| `leavers` | hourly :10 | ends notice periods, leaver month, guarantee months, tier step-down |
| `pool_merge` | hourly :15 | merges pools of the same product when combined ≤ 5 and the price goes down |
| `disputes_clock` | hourly :20 | auto-escalation and overdue flags |
| `one_off_close` | daily 02:30 | closes one-off pools that did not start in time, releases pledges |
| `strikes_expire` | daily 02:40 | expires strikes after clean months, ends penalty windows |
| `inspections_publish` | daily 02:50 | publishes reports whose vendor reply window has ended |
| `applications_expire` | daily 03:00 | closes vendor applications left unfinished |
| `forget_searches` | daily 03:10 | removes who searched from searches older than 90 days |
| `purge_vendor_secrets` | daily 03:20 | deletes reviewer test logins 30 days after vetting ends |

## Error codes

| Code | Meaning |
| --- | --- |
| `NOT_SIGNED_IN` | No session |
| `NOT_ALLOWED` | Caller lacks the role for this business, vendor or staff action |
| `NOT_FOUND` | Row missing or not visible |
| `INVALID_INPUT` | A parameter failed validation (hint says which) |
| `TERMS_NOT_ACCEPTED` | `p_accept_terms` was false |
| `NO_PAYMENT_METHOD` | Card missing or not this business's |
| `POOL_FULL` | Pool reached max seats |
| `ALREADY_IN_POOL` | Business already has a seat in a forming/live pool of this product |
| `POOL_LIMIT_REACHED` | Free 5 / Pro 15 pools reached |
| `PRODUCT_NOT_LIVE` | Product paused, retired or not approved |
| `NOT_IN_REGION` | Product not offered in the business's country or radius |
| `SPEND_LIMIT` | Teammate's monthly limit would be exceeded |
| `ACCOUNT_FROZEN` | Missed payments or admin freeze |
| `WRONG_STATE` | Action not possible in the current status (e.g. cancel an active seat) |
| `COMMITTED` | Fixed-term seat cannot give notice before `committed_until` |
| `PRO_REQUIRED` | Pro-only action |
| `HAS_ACTIVE_SEATS` | Account deletion while a business they own is still in a pool |
| `CARD_IN_USE` | Card linked to an active seat |
| `VENDOR_NOT_APPROVED` | Vendor action before approval |
| `TIERS_INVALID` | Tiers not decreasing, outside 2-5, or above normal price |
| `SECOND_ADMIN_REQUIRED` | Rule change decided by the requester |
| `RATE_LIMITED` | Too many calls |
| `REAUTH_REQUIRED` | Confirm it's you (email code) and retry: card add/remove/default, team invites/role changes/removals, payout bank, invoice email, data export, account deletion (C5) |
| `COMMENT_HAS_PAYMENT_DETAILS` | A comment contains a card number or bank details (C5) |
