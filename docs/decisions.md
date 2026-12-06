# Decisions

## Where the UI and the chat differ (UI followed; the product owner can overrule)

| Topic | Chat said | UI shows (built) |
| --- | --- | --- |
| Strike expiry | Expire after about 6 clean months | Expire after 12 clean months (`strike.expire_clean_months` = 12) |
| Grade cut-offs | Outstanding bracket "high" (90/70/50 suggested) | Outstanding from 85, Good from 60, Requires improvement from 40 |
| Inadequate grade | Not discussed | Pauses new pools and holds payouts until re-inspection |
| Lifetime pools | Unlock at e.g. 5 | Unlock at the product's `start_at` (default 3) |
| Poolr fee | 7% built in, later 10% working standard | 10% standard, £2 minimum per seat/month, 6% above £500, 7% at Outstanding, 12% under penalty |

All of these are rows in `public.rules`, so changing one is an admin setting, not code.

## Technical choices

- Writes only through RPCs; tables carry no write grants for app roles. Keeps rules in one place and makes RLS reviews simpler.
- Stripe "separate charges and transfers": Poolr charges members, holds funds, pays vendors weekly. Needed for payout holds, reserve and refunds from held funds.
- Money rows first, Stripe second: runners are idempotent and retryable; webhooks confirm.
- Tests run on plain Postgres 16 with a Supabase shim (no Docker in CI/agents).
- Internal data in schema `private`, not exposed by the Data API.
- Prices: in GB the all-in price includes VAT; in the US it excludes sales tax, which Stripe Tax adds at checkout (US norm). Poolr fee is worked out on the price before tax.
- Vendor commercial terms (fee, strikes, reserve) sit in `vendor_terms`, apart from the public vendor profile, so RLS can hide them without views.

## Open questions (spec 7.5)

- Who issues VAT invoices (Poolr as marketplace vs vendor).
- Confirmation of Payee / bank-name check provider.
- Pro price (UI example £9/month).
- Keys needed before go-live: Stripe, Resend, Anthropic, Firebase, Companies House, Apple/Google sign-in.

## Backlog from security review

- Risk queue must flag pools with more than one Poolr-guarantee top-up in 90 days (guarantee farming by vendor-controlled businesses joining and leaving).
- Vetting queue shows the identity checks (director matches ID, bank name matches company) first, so applications using another company's number are declined fast.
- Inspection draft (Claude): quote the vendor's actual replies behind `answered_at` so the inspector judges answer quality, not just speed; pass comment text as untrusted data blocks in the prompt.
- Pool access: since #10, members whose seat left or was removed lose live pool access (member list, events, comments); leavers keep comment history up to `left_at`. Pinning (product owner, 2026-12-06): vendors pin/unpin their own comments; staff pin/unpin anything, and only staff touch Poolr notices.

## Disputes (backend choices to check)

- Who bears a refund: the vendor, up to its share of the charge (from the pending payout, or from its reserve if the money already left; a negative reserve comes off the next payout). Poolr bears any part above the vendor's share (its fee and tax).
- Strikes: Poolr's reviewer ticks "give strike" on upheld or partly upheld cases; the board shows the upheld rate beside it. A new strike restarts the 12 clean months for all active strikes.
- Leaving free for an upheld problem (rule 6): the others keep their price for `leave.leaver_months`, paid by the vendor through the leaver fund.
- Working days skip weekends only; bank holidays are not counted yet.
- Decisions can be made by inspectors (the Dispute decision board shows an inspector signed in) or admins.

## Inspections (backend choices to check)

- Six areas and weights from the sign-off board (delivery 25, renewals 20, disputes 15, feedback 15, responsiveness 15, listing 10), stored as the admin setting `inspection.weights`.
- A setup counts as on time within 5 working days of joining (`inspection.setup_on_time_days`), since listings don't yet carry a promised setup time.
- Inspectors (not only admins) sign off and publish, as the board shows an inspector signing; they must tick "I have no link to this vendor", and anyone on the vendor's team is refused.
- An Inadequate grade pauses the vendor's live products until the next inspection.

## Connect pools, Resources and notifications (backend choices to check)

- Connect pools hold up to 20 businesses (`connect.max_members`); a person can start 3 a day.
- Visitors to a Connect pool link see the vendor, who started it (business name) and how many joined; names of other members and the thread are for members only.
- "Invite this vendor to Poolr": Poolr sends one email per Connect pool, from Poolr, to the first address a member gives; later asks only add to the count admins see. The email links only to Poolr's vendor sign-up, an address gets at most one invite per 30 days, and it has an unsubscribe link.
- Visitors to a Connect pool link see the starter's initials only; members see business names.
- Linking a Connect pool to a newly approved vendor needs the names to match and, where both gave a website, the same domain; same name with a different website goes to staff.
- When that vendor is approved, its Connect pools close to new members, are marked "vendor joined" and members are told, so they can start a normal pool.
- Who can post in Resources: members post guides and events; vetted vendors post freebies, events and sponsored posts; Poolr staff post guides. Every post gets a Claude check (staff-only notes), then staff publish, ask a question or reject.
- Sponsored posts: always labelled, at most 1 in 6 cards (`resources.sponsored_every`) and only in "For you". Charging vendors for sponsored posts is not built: to add / to go over.
- "Your community" card counts businesses in the same town and sector, and savings against the normal price this calendar year. Group totals stay hidden until 5 businesses in the group pool, so no one's spending can be worked out.
- Notifications: money and security messages can't be turned off. Push is on for everything by default; email is on except for pool chatter (comments and similar).

## Emails (backend choices to check)

- Business names and Connect vendor names can't contain links, "www." or email addresses. A bare domain is allowed, since real names contain them ("Monday.com Ltd"); emails show it as "monday[.]com" so it is never a live link.
- An address gets at most 3 pool invite emails a week, plus one vendor invite per 30 days; every invite email has "Don't email me again".

## Admin portal (backend choices to check)

- Staff sign in with password and email code (the product owner's choice); staff sessions end 12 hours after sign-in; money decisions need a fresh "Confirm it's you" and are capped at 20 an hour per person.
- Every staff member is emailed (always on) when someone asks to add or raise staff, asks to change a rule, a refund or payout needs a second approver, or a staff account signs in on a new device.
- The Risk queue's "why it's here" line is written by rules from the data (e.g. "Escalated, £120 held", "Vendor reply overdue"), not by Claude, so it is instant and never wrong about the facts. Claude's notes stay on the case, vetting and post pages.
- High risk: escalated disputes holding £500 or more or past their decision date, payouts on hold, refunds or releases waiting for a second approver, and pools where more than one leaver started Poolr's price guarantee in 90 days.
- Searches are counted as demand (top searches with no results per country); the app reports each search.
- Adding anyone as staff, switching someone back on, or raising a role waits for a different admin's approval, and anyone newly raised waits 24 hours before approving refunds, payouts or rule changes. Poolr's first admins are set up directly at launch. Staff and rule changes need a sign-in within the last few minutes.
- Searches forget who searched after 90 days.

## Companies House and bank checks (backend choices to check)

- Company lookups use Companies House (UK) and are reused for 24 hours. Members see the public company details; only staff see the directors (for "director matches ID").
- "Company name matches" ignores case, punctuation and endings like Ltd/Limited.
- The V0 bank check (account name matches the company, Confirmation of Payee) needs a CoP provider; Stripe's onboarding collects and verifies the bank account but doesn't return a name match. To add / to go over: pick a CoP provider (or rely on Stripe's checks for launch).

## Account safety (backend choices to check)

- Deleting an account closes the businesses that person owns (cards and team removed), so it waits until those businesses have left every pool and any open problem report is settled. A vendor owner contacts Poolr to close the vendor account first. To add / to go over: handing a business over to a teammate before deleting.
- Download my data is a JSON file, 3 a day, with a link that works for 15 minutes. Teammates' exports leave out the business's cards; invoices appear for owners and invoice viewers.
- Changing a teammate's role, setting the default card, downloading data and deleting the account all need "Confirm it's you" (email code in the last 5 minutes).
- Staff sign-in is checked on the server, not just in the portal screen: the password step gives the portal a one-time key, the email code must follow within 15 minutes, and only that signed-in session becomes staff. Either step alone opens nothing. A staff password change (including "forgot password") signs staff out, pauses staff sign-in for 24 hours and emails every admin. Poolr's first admins get their password when their account is created, so the pause doesn't apply at launch.

## Vendor portal (backend choices to check)

- Dashboard figures (renewals, set-ups on time, first reply) cover the last 90 days; the renewal comparison is against all of Poolr over the same 90 days.
- Member comments reach the vendor dashboard only when the member leaves "Show my comment to the vendor" on (on by default, the product owner); at most 3 from this month, with business type and town but no names. Members can switch it off any time.
- "Next grade" tip names the inspection area with the most points left to win in the latest report.
- Vendor bank accounts are added through Stripe (a token from the browser), and "name matches" compares the bank account holder with the company name. This is our own check, not bank-side Confirmation of Payee (still on the to-go-over list). Any change of payout bank, including the first, starts the 3-day payout pause; Poolr always re-reads the current default bank from Stripe, so a status update on the same bank doesn't count as a change.
- Vendors' Stripe accounts are set up so Poolr pays Stripe's fees and carries losses, and Stripe collects ID and business details on its own hosted pages.
- A reviewer test login is kept in Supabase Vault, never shown back to the vendor, revealed only to staff with a fresh sign-in (every reveal recorded), and deleted 30 days after vetting ends.

## Scheduled jobs (backend choices to check)

- Payouts are built and sent once a day at 09:00 UK winter time (UTC); billing and leaver jobs run hourly.
- A job that fails 3 times in a row emails staff, and admins get a small health list (`job_health`) for the portal.
- To add / to go over: the daily "member standing" update listed in the plan has no rules written yet (what moves a member between Member, Trusted and Long-standing), so it isn't scheduled.

## Poolr Pro (backend choices to check)

- Pro is a monthly Stripe subscription per person, at the price set in Stripe (the UI's £9 is an example). Pro switches on when the first payment is confirmed.
- If a renewal payment fails, Pro stays on while Stripe retries, and the member is told; when Stripe stops retrying, Pro ends. Cancelling keeps Pro to the end of the paid month. Deleting the account stops Pro at once.

- **Vendor bank check (6 Dec, the product owner + Gilfoyle):** payouts to a bank need a staff-recorded Confirmation of Payee "match" for the current bank account; close match, no match and "unavailable" all block until staff sort it out (what staff do next for those is the product owner's call). Applies to every vendor, including non-UK ones, until an automatic provider is added.
