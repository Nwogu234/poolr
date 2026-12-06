# Data model

Backend owns this file. Field names here are the contract: the apps can rely on them. A change goes through a PR that both UI and Backend review.

Conventions: `id uuid` primary keys, `created_at`/`updated_at timestamptz`, money as `*_minor bigint` + `currency char(3)`, rates as `*_bps int` (1000 = 10%). "Read by" says who can `select` the row under RLS. Nobody but RPCs writes.

Legend for "Read by": **self** = the signed-in user, **biz** = members of that business, **pool** = businesses with a seat in that pool, **vendor** = that vendor's team, **staff** = Poolr staff, **public** = anyone signed in.

## People and businesses

| Table | Key fields | Read by |
| --- | --- | --- |
| `profiles` | `id` (= auth user), `full_name`, `avatar_path`, `job_title`, `phone`, `standing` (member/trusted/long_standing), `is_pro`, `pro_status` (none/active/cancelling/past_due), `pro_renews_at`, `frozen`, `banned`, `deleted_at` | self; first name + avatar visible to pool/vendor via `pool_members_v` |
| `businesses` | `id`, `name`, `country_code`, `company_number`, `sector`, `size_band`, `postcode`, `logo_path`, `verified_at`, `invoice_email` | biz, staff |
| `business_members` | `business_id`, `user_id`, `role` (owner/can_join/invoices_only), `monthly_limit_minor` | biz |
| `team_invites` | `id`, `business_id` or `vendor_id`, `email`, `member_role` / `vendor_role`, `monthly_limit_minor`, `expires_at`, `accepted_at` | the invited email, the team owner, staff |
| `member_interests` | `user_id`, `category_id` | self |
| `categories` | `id`, `slug`, `name`, `icon` | public |
| `category_slots` | `category_id`, `country_code`, `max_vendors`, `waitlist_open` | staff |

## Vendors

| Table | Key fields | Read by |
| --- | --- | --- |
| `vendors` | `id`, `business_name`, `trading_name`, `country_code`, `company_number`, `website`, `logo_path`, `about`, `category_id`, `status` (applying/vetting/approved/declined/suspended/left), `grade` (vetted/outstanding/good/requires_improvement/inadequate), `score`, `approved_at` | anyone (incl. signed out) sees approved vendors; vendor team + staff see their own in any status |
| `vendor_terms` | `vendor_id`, `fee_bps`, `reserve_bps`, `strike_count`, `penalty_until`, `first_delivery_at`, `payouts_enabled` | vendor team, staff |
| `vendor_members` | `vendor_id`, `user_id`, `role` (owner/support/finance), `accepted_at` | vendor |
| `vetting_applications` | `vendor_id`, `stage`, `answers jsonb`, `documents` (storage paths), `submitted_at`, `decided_at`, `decision_note` | vendor team, staff |
| `private.vetting_reviews` | `vendor_id`, `ai_precheck`, `staff_notes`, `decided_by` | staff via admin RPCs only |
| `private.vendor_payment_accounts` | `vendor_id`, `stripe_account_id`, `bank_name_match`, `identity_verified_at` | edge functions only |

## Products and deals

| Table | Key fields | Read by |
| --- | --- | --- |
| `products` | `id`, `vendor_id`, `category_id`, `name`, `summary`, `description`, `kind` (software/local_service), `deal_type` (monthly/one_off/lifetime), `term` (rolling/fixed), `term_months`, `start_at` (2-5, default 3), `normal_price_minor`, `currency`, `includes jsonb`, `lifetime_terms jsonb`, `service_radius_km`, `notice_days`, `ends_after_months`, `price_after_minor`, `status` (draft/in_review/live/paused/retired), `review_note` | anyone sees `live` deals of approved vendors; vendor team + staff see all |
| `product_tiers` | `product_id`, `seats` (2-5), `price_minor` (all-in, per seat per period) | as products |
| `product_regions` | `product_id`, `country_code` (empty = global) | as products |

`deals_v` (Deals tab, onboarding O7; readable signed out): `product_id`, `name`, `summary`, `category_id`, `kind`, `deal_type`, `term`, `term_months`, `start_at`, `normal_price_minor`, `currency`, `vendor_id`, `vendor_name`, `vendor_logo_path`, `grade`, `score`, `best_price_minor`, `best_saving_pct`, `forming_pool_id`, `seats_now`, `seats_to_start`, `forming_pools`.

## Pools

| Table | Key fields | Read by |
| --- | --- | --- |
| `pools` | `id`, `product_id`, `number` (Pool #n per product), `status` (forming/live/ended/closed/merged), `share_slug`, `started_at`, `ends_at`, `current_price_minor`, `protected_price_minor`, `protected_until`, `merged_into`, `created_by` | public for forming pools of live products (to join); pool, vendor, staff for the rest |
| `pool_seats` | `id`, `pool_id`, `business_id`, `joined_by`, `status` (pledged/active/notice/left/removed/cancelled), `payment_method_id`, `pledged_at`, `activated_at`, `notice_at`, `leaves_at`, `left_at`, `setup_confirmed_at`, `committed_until` | biz for own seats; pool sees other seats via `pool_members_v` (business name, first name, joined date, status only) |
| `seat_waitlist` | `product_id`, `business_id`, `is_pro`, `created_at` | biz |
| `pool_comments` | `id`, `pool_id`, `parent_id`, `author_id`, `business_id`, `as_vendor`, `as_poolr`, `body`, `is_question`, `answered_at`, `pinned`, `edited_at`, `deleted_at` | no direct reads; `pool_comments()` RPC (pool, vendor, staff) |
| `pool_comment_likes` | `comment_id`, `user_id` | via `pool_comments()` |

Cross-business reads are RPCs, not views: `my_pools(p_business_id)`, `pool_members(p_pool_id)` (business name, logo, first name, standing, status, joined date, `is_mine`). Members read their own `charges` directly (column grant hides `fee_minor` and `vendor_minor`). Realtime: subscribe to `pool_events` for a pool (kind + seats_now only) and re-fetch.

## Connect pools (vendor not on Poolr)

| Table | Key fields | Read by |
| --- | --- | --- |
| `connect_pools` | `id`, `vendor_name`, `vendor_key` (normalised name), `vendor_website`, `product_name`, `country_code`, `business_id` (starter), `share_slug`, `status` (open/closed/vendor_joined), `vendor_id` | through `connect_pool` RPC |
| `connect_pool_members` | `connect_pool_id`, `business_id`, `user_id` | through `connect_pool` RPC |
| `connect_pool_comments` | `parent_id`, `author_id`, `business_id`, `body`, `deleted_at` | through `connect_pool` RPC |
| `private.vendor_invites` | `connect_pool_id`, `business_id`, `email`, `invited_by` | staff via `connect_demand` |

## Money

| Table | Key fields | Read by |
| --- | --- | --- |
| `payment_methods` | `id`, `business_id`, `brand`, `last4`, `exp_month`, `exp_year`, `is_default` (Stripe id kept in `private.payment_method_refs`) | biz |
| `charges` | `id`, `seat_id`, `business_id`, `pool_id`, `kind` (pool_period/one_off/leaver_month), `period_start`, `period_end`, `amount_minor`, `vendor_minor`, `fee_minor`, `tax_minor`, `currency`, `status`, `attempts`, `next_attempt_at`, `release_at`, `held` (frozen by a dispute), `invoice_number` | biz (no `fee_minor`, `vendor_minor` via `pool_payments_v`); vendor sees own sales via `vendor_sales_v`; staff |
| `refunds` | `charge_id`, `business_id`, `amount_minor`, `source` (poolr/vendor_payout/vendor_reserve/poolr_reserve), `reason`, `status` | biz owner/invoices, finance |
| `payouts` | `id`, `vendor_id`, `amount_minor`, `currency`, `period_from`, `period_to`, `status`, `scheduled_for`, `paid_at` | vendor, staff |
| `ledger_entries` | `account` (leaver_fund/guarantee/vendor_reserve/poolr_reserve), `vendor_id`, `pool_id`, `amount_minor` (+in/-out), `currency`, `reason`, `charge_id` | vendor (own reserve), finance |
| `pro_subscriptions` | `user_id`, `status`, `current_period_end` | self |

## Trust

| Table | Key fields | Read by |
| --- | --- | --- |
| `disputes` | `id`, `case_number`, `seat_id`, `pool_id`, `vendor_id`, `opened_by`, `category`, `details`, `wanted_fix`, `evidence` (storage paths), `status`, `vendor_reply_due`, `escalate_at`, `decide_by`, `outcome`, `decided_fix`, `refund_minor`, `strike_given`, `decided_by`, `decided_at`, `kind` (member_problem/vendor_removal), `business_id`, `vendor_offer`, `vendor_offer_fix`, `vendor_offer_refund_minor`, `held_charge_ids`, `resolved_by_vendor`, `decision_note`, `escalated_at` | opener's biz, vendor, staff |
| `approval_requests` | `id`, `kind` (refund/payout_release), `target_id` (refund or payout), `vendor_id`, `amount_minor`, `currency`, `reason`, `requested_by`, `status` (pending/approved/rejected), `decided_by` (never the requester), `decided_at`, `created_at` | finance, admin (read the card through `approval_queue`) |
| `dispute_events` | `dispute_id`, `actor_role` (member/vendor/staff/system/ai), `body`, `created_at` | as disputes, except `ai` events: staff only |
| `strikes` | `vendor_id`, `dispute_id`, `given_at`, `expires_at`, `active` | vendor, staff |
| `inspections` | `id`, `vendor_id`, `quarter`, `status` (drafting/in_review/sent_to_vendor/published), `area_scores jsonb` ({area: {ai, inspector}}), `score`, `grade`, `report_md`, `vendor_reply`, `vendor_reply_due`, `signed_off_by`, `published_at` | vendor (from sent_to_vendor), public sees published via `inspections_public_v`, staff |
| `member_feedback` | `seat_id`, `vendor_id`, `ratings jsonb`, `comment`, `created_at` | author only; staff; vendors never see individual rows |

## Community

| Table | Key fields | Read by |
| --- | --- | --- |
| `resource_posts` | `id`, `kind` (freebie/guide/member_guide/event/sponsored), `title`, `body`, `link`, `image_path`, `author_id`, `business_id`, `vendor_id`, `category_id`, `country_code` (null = all), `town`, `event_at`, `read_minutes`, `status` (pending/question/published/rejected/withdrawn), `ai_check jsonb`, `review_note`, `published_at` | signed in see published; author sees own; staff. "New on Poolr" cards come from `vendors` in the feed |
| `event_rsvps` | `post_id`, `user_id` | self |
| `search_events` | `user_id`, `query`, `category_id`, `results`, `created_at` | staff (demand) |

## Notifications

| Table | Key fields | Read by |
| --- | --- | --- |
| `notifications` | `id`, `user_id`, `kind`, `category`, `business_id`, `vendor_id`, `payload jsonb`, `needs_action`, `read_at`, `created_at` (copy is built in the app from kind + payload) | self (realtime) |
| `private.push_tokens` | `user_id`, `token`, `platform` | nobody (RPCs only) |
| `notification_prefs` | `user_id`, `kind`, `push`, `email` | self |

## Platform

| Table | Key fields | Read by |
| --- | --- | --- |
| `countries` | `code`, `name`, `currency`, `tax_label`, `vat_rate_bps`, `business_check`, `status` | public |
| `rules` | `key`, `country_code`, `value`, `description` | public (numbers shown in the apps, e.g. notice days) |
| `rule_change_requests` | `requested_by`, `changes`, `reason`, `status`, `decided_by` | staff (admin) |
| `staff` | `user_id`, `role` (inspector/admin/finance), `display_name`, `active` | staff |
| `private.audit_log` | `actor`, `action`, `entity`, `entity_id`, `detail` | admin via `audit_log_v` |

## Storage buckets

| Bucket | Path pattern | Access |
| --- | --- | --- |
| `avatars` | `{user_id}/…` | public read, owner write |
| `logos` | `business/{id}/…`, `vendor/{id}/…` (png/jpeg/webp, 2 MB) | public read; the business or vendor owner writes |
| `resource-images` | `{uid}/…` (png/jpeg/webp, 5 MB) | uploader and staff; everyone once the post is published |
| `vetting` | `{vendor_id}/…` | vendor team + staff |
| `evidence` | `<user id>/<file>` (each person uploads only into their own folder) | the uploader, the dispute's parties once the path is on a dispute, staff |
| `exports` | `<user id>/poolr-data-<time>.json` (written by `export-data` only) | nobody directly; a 15-minute signed link |
| `resources` | `{post_id}/…` | public read, author write |
