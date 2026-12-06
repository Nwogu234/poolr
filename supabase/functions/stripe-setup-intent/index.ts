// Save a card for a business without charging it (a pledge needs a saved card).
// Body: { business_id }. Returns what Stripe's payment sheet needs.
import { db } from "../_shared/db.ts";
import { requireUser } from "../_shared/auth.ts";
import { handler, HttpError, json, requireUuid } from "../_shared/http.ts";
import { idem, stripe, STRIPE_API_VERSION } from "../_shared/stripe.ts";

Deno.serve(handler(async (req) => {
  const user = await requireUser(req);
  const body = await req.json().catch(() => ({}));
  const businessId = requireUuid(body.business_id, "business_id");
  const sql = db();

  const [member] = await sql`
    select m.role, b.name, p.frozen, p.banned
      from public.business_members m
      join public.businesses b on b.id = m.business_id
      join public.profiles p on p.id = m.user_id
     where m.business_id = ${businessId} and m.user_id = ${user.id}`;
  if (!member || !["owner", "can_join"].includes(member.role)) throw new HttpError(403, "NOT_ALLOWED");
  if (member.frozen || member.banned) throw new HttpError(403, "ACCOUNT_FROZEN");

  // Card-testing defence: a few saved-card attempts per person and per business.
  for (
    const [key, max, window] of [
      [`setup:user:${user.id}`, 5, "1 hour"],
      [`setup:user:${user.id}:day`, 10, "1 day"],
      [`setup:business:${businessId}`, 5, "1 hour"],
      [`setup:business:${businessId}:day`, 10, "1 day"],
    ] as const
  ) {
    const [{ ok }] = await sql`select private.rate_limit(${key}, ${max}, ${window}::interval) as ok`;
    if (!ok) throw new HttpError(429, "RATE_LIMITED", "Too many card attempts. Please try again later.");
  }

  let [{ customer }] = await sql`select private.stripe_customer_for(${businessId}) as customer`;
  if (!customer) {
    const created = await stripe().customers.create(
      { name: member.name, metadata: { business_id: businessId } },
      { idempotencyKey: idem.customer(businessId) },
    );
    await sql`select private.set_stripe_customer(${businessId}, ${created.id})`;
    [{ customer }] = await sql`select private.stripe_customer_for(${businessId}) as customer`;
  }

  const setupIntent = await stripe().setupIntents.create({
    customer,
    usage: "off_session",
    payment_method_types: ["card"],
    // Ask the bank to authenticate the card holder when the card is saved.
    payment_method_options: { card: { request_three_d_secure: "any" } },
    metadata: { business_id: businessId },
  });
  const ephemeralKey = await stripe().ephemeralKeys.create({ customer }, { apiVersion: STRIPE_API_VERSION });

  return json({
    client_secret: setupIntent.client_secret,
    customer_id: customer,
    ephemeral_key: ephemeralKey.secret,
  });
}));
