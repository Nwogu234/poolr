// Words for push and email. The app writes its own (localised) copy from
// kind + payload; these are the short English versions sent outside the app.
// Nothing a member typed goes into a push; emails escape every value.

export type Copy = { title: string; body: string };

const KINDS: Record<string, Copy> = {
  "charge.succeeded": {
    title: "Payment taken",
    body: "Your pool payment went through. Your invoice is in Poolr.",
  },
  "charge.failed": {
    title: "Payment didn't go through",
    body: "Update your card in Poolr to keep your seat.",
  },
  "charge.needs_action": {
    title: "Confirm your payment",
    body: "Your bank needs you to confirm a pool payment.",
  },
  "card.expiring": { title: "Your card expires soon", body: "Add a new card so your pools carry on." },
  "pool.kicked_off": {
    title: "A pool has started",
    body: "Enough businesses joined, so the pool is now live. See it in Poolr.",
  },
  "pool.member_joined": {
    title: "Someone joined your pool",
    body: "Your pool is growing. See the new price in Poolr.",
  },
  "pool.member_leaving": {
    title: "A member is leaving your pool",
    body: "Your price is protected for now. See what happens next.",
  },
  "pool.comment": { title: "New comment in your pool", body: "Open Poolr to read it." },
  "seat.offered": {
    title: "A seat is free",
    body: "A seat opened in a pool you were waiting for. Take it before it goes.",
  },
  "seat.left": { title: "You've left the pool", body: "Your seat has ended. Your data is yours to take." },
  "seat.left_free": {
    title: "You've left the pool, free",
    body: "Another business took your seat, so there's nothing more to pay.",
  },
  "seat.removed_non_payment": {
    title: "Your seat was removed",
    body: "We couldn't take payment. Open Poolr to see what to do.",
  },
  "dispute.opened": { title: "A member reported a problem", body: "Reply within the time shown in Poolr." },
  "dispute.vendor_replied": {
    title: "The vendor replied",
    body: "Open your case in Poolr to see their answer.",
  },
  "dispute.escalated": {
    title: "Poolr is looking at your case",
    body: "A reviewer will decide. We'll tell you when.",
  },
  "dispute.decided": { title: "Your case has been decided", body: "Open Poolr to see the decision." },
  "dispute.settled": { title: "Your case is settled", body: "Open Poolr to see the details." },
  "dispute.withdrawn": { title: "A case was withdrawn", body: "The member withdrew their report." },
  "pool.question": {
    title: "A member asked a question",
    body: "Answer it on the pool page in your Poolr vendor portal.",
  },
  "payout.sent": {
    title: "Payout sent",
    body:
      "Your payout has been sent to your Poolr balance. It goes to your bank once your bank account is checked.",
  },
  "payout.paid": {
    title: "Payout in your bank",
    body: "Your payout has been paid to your bank. See the details in Poolr.",
  },
  "payout.bank_failed": {
    title: "Your bank payout didn't go through",
    body: "Please check your bank details in Poolr. The money is safe in your Poolr balance.",
  },
  "vendor.bank_check_viewed": {
    title: "Poolr is checking your bank details",
    body: "A Poolr staff member viewed your account number once to run the bank name check.",
  },
  "vendor.bank_check_done": {
    title: "Your bank check is done",
    body: "Open Poolr to see the result.",
  },
  "staff.bank_check_recorded": {
    title: "A bank check was recorded",
    body: "A vendor bank check result was recorded. Review it in the admin portal.",
  },
  "staff.payout_schedule_reset": {
    title: "A vendor payout schedule was changed",
    body: "It has been set back to manual. Check the vendor in the admin portal.",
  },
  "staff.unexpected_payout": {
    title: "A payout Poolr didn't send",
    body: "A vendor payout was made outside Poolr and has been stopped if possible. Check it in Stripe now.",
  },
  "staff.bank_payout_failed": {
    title: "A vendor bank payout failed",
    body: "Check the vendor's bank payout in the admin portal.",
  },
  "payout.scheduled": {
    title: "Payout on its way",
    body: "Your next payout is scheduled. See the details in Poolr.",
  },
  "staff.password_changed": {
    title: "A staff password was changed",
    body: "Their staff access is paused for 24 hours. If this wasn't expected, check it in the admin portal.",
  },
  "vendor.vetting_request": {
    title: "Poolr needs one more thing",
    body: "Open your application in Poolr to see what the vetting team asked for.",
  },
  "staff.export_purge_failed": {
    title: "Old data exports could not be deleted",
    body:
      "Some data-export files are past their hour and are still stored. Check storage access in Supabase.",
  },
  "staff.job_failing": {
    title: "A scheduled job keeps failing",
    body: "It has failed 3 times in a row. See the health panel in the admin portal.",
  },
  "account.pro_started": { title: "Welcome to Poolr Pro", body: "Your Pro perks are on." },
  "account.pro_cancelling": {
    title: "Pro is cancelled",
    body: "You keep Pro until the end of the month you've paid for.",
  },
  "account.pro_payment_failed": {
    title: "Your Pro payment didn't go through",
    body: "Please check your card in Poolr. We'll try again.",
  },
  "account.pro_ended": { title: "Your Pro has ended", body: "You can start Pro again any time." },
  "vendor.strike": { title: "You've received a strike", body: "Open Poolr to see why and what it means." },
  "vendor.bank_changed": {
    title: "Your bank details changed",
    body: "If this wasn't you, contact Poolr straight away.",
  },
  "inspection.draft_ready": {
    title: "Your inspection report is ready",
    body: "Read it and reply before it's published.",
  },
  "inspection.published": {
    title: "Your inspection is published",
    body: "See your grade and report in Poolr.",
  },
  "resource.publish": { title: "Your post is live", body: "Your post is now in the Resources feed." },
  "resource.question": {
    title: "A question about your post",
    body: "Poolr has a question before publishing it.",
  },
  "resource.reject": { title: "Your post wasn't published", body: "Open Poolr to see why." },
  "connect.vendor_joined": {
    title: "The vendor joined Poolr",
    body: "You can now start a real pool with them.",
  },
  "security.new_device_sign_in": {
    title: "New sign-in to Poolr",
    body: "If this wasn't you, change your password now.",
  },
};

const CATEGORY: Record<string, Copy> = {
  money: { title: "Payment update", body: "Open Poolr to see the details." },
  vendor: { title: "Update for your business", body: "Open the Poolr vendor portal to see it." },
  staff: { title: "Poolr staff task", body: "Something needs a look in the admin portal." },
  account: { title: "Account update", body: "Open Poolr to see the details." },
  resources: { title: "Resources update", body: "Open Poolr to see it." },
  pools: { title: "Pool update", body: "Open Poolr to see what's new in your pools." },
};

export function copyFor(kind: string, category: string): Copy {
  return KINDS[kind] ?? CATEGORY[category] ?? CATEGORY.pools;
}

/** Breaks anything a mail app would turn into a link: "poolr-pay.com" becomes "poolr-pay[.]com". */
export function defang(v: unknown): string {
  let s = String(v ?? "").replace(/:\/\//g, "[://]").replace(/@/g, "[at]").replace(/www\./gi, "www[.]");
  for (let prev = ""; prev !== s;) {
    prev = s;
    s = s.replace(/([a-z0-9-])\.([a-z])/gi, "$1[.]$2");
  }
  return s;
}

export function esc(v: unknown): string {
  return String(v ?? "").replace(
    /[&<>"']/g,
    (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!,
  );
}

/** Plain, branded email: blue and white, one button, an optional footer line. */
export function emailHtml(
  heading: string,
  lines: string[],
  button: { label: string; url: string },
  footer = "",
): string {
  const p = lines.map((l) => `<p style="margin:0 0 12px">${esc(l)}</p>`).join("");
  return `<!doctype html><html><body style="margin:0;background:#f4f7fb;font-family:Helvetica,Arial,sans-serif;color:#0b1f3a">` +
    `<div style="max-width:520px;margin:0 auto;padding:24px"><div style="background:#fff;border-radius:12px;padding:24px">` +
    `<div style="color:#1d4ed8;font-weight:700;font-size:20px;margin-bottom:16px">Poolr</div>` +
    `<h1 style="font-size:20px;margin:0 0 12px">${esc(heading)}</h1>${p}` +
    `<a href="${
      esc(button.url)
    }" style="display:inline-block;background:#1d4ed8;color:#fff;text-decoration:none;padding:12px 20px;border-radius:8px">${
      esc(button.label)
    }</a></div>` +
    (footer ? `<p style="font-size:12px;color:#5b6b82;margin:16px 0 0">${footer}</p>` : "") +
    `</div></body></html>`;
}

type Invite = { data: Record<string, unknown>; unsubscribeUrl: string; appUrl: string };

/** A member invited another business to their pool (C1: first name + business only). */
export function poolInviteEmail({ data: raw, unsubscribeUrl, appUrl }: Invite) {
  const data = defangAll(raw, ["inviter_first_name", "business_name", "product_name", "vendor_name"]);
  const who = data.inviter_first_name && data.business_name
    ? `${data.inviter_first_name} from ${data.business_name}`
    : String(data.business_name ?? "A business");
  const subject = `${who} has invited you to a pool on Poolr`;
  const lines = [
    `${who} has invited you to join their pool for ${data.product_name} by ${data.vendor_name}.`,
    "Businesses on Poolr buy together to get a better price. Joining is free until the pool starts.",
  ];
  const url = `${appUrl}/p/${encodeURIComponent(String(data.share_slug))}`;
  return mail(
    subject,
    "You've been invited to a pool",
    lines,
    { label: "See the pool", url },
    unsubscribeUrl,
  );
}

/** Members asked Poolr to invite a vendor. Plain text name; the only link is Poolr's own sign-up. */
export function vendorInviteEmail({ data: raw, unsubscribeUrl, appUrl }: Invite) {
  const data = defangAll(raw, ["vendor_name"]);
  const n = Number(data.member_count ?? 0);
  const subject = `Businesses want to buy ${data.vendor_name} together on Poolr`;
  const lines = [
    `${n} ${
      n === 1 ? "business wants" : "businesses want"
    } to buy from ${data.vendor_name} as a group on Poolr.`,
    "Poolr brings small businesses together so vendors win several customers at once. Listing is free; Poolr handles payments.",
  ];
  return mail(subject, "Businesses want to buy from you", lines, {
    label: "Learn about selling on Poolr",
    url: `${appUrl}/vendors`,
  }, unsubscribeUrl);
}

function defangAll(data: Record<string, unknown>, keys: string[]): Record<string, unknown> {
  const out = { ...data };
  for (const k of keys) if (out[k] != null) out[k] = defang(out[k]);
  return out;
}

function mail(
  subject: string,
  heading: string,
  lines: string[],
  button: { label: string; url: string },
  unsub: string,
) {
  const footer = `You got this because a Poolr member gave us your address. ` +
    `<a href="${esc(unsub)}" style="color:#5b6b82">Don't email me again</a>.`;
  return {
    subject,
    html: emailHtml(heading, lines, button, footer),
    text: `${lines.join("\n\n")}\n\n${button.label}: ${button.url}\n\nDon't email me again: ${unsub}`,
  };
}
