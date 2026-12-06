// One-click unsubscribe for invite emails (List-Unsubscribe-Post). A POST
// unsubscribes; a GET (a person clicking, or a link scanner) only goes to the
// app's confirm page, so opening an email never unsubscribes anyone.
import { db } from "../_shared/db.ts";
import { env } from "../_shared/http.ts";

const TOKEN = /^[A-Za-z0-9]{24}$/;

Deno.serve(async (req) => {
  const t = new URL(req.url).searchParams.get("t") ?? "";
  if (req.method === "GET") {
    const app = env("APP_URL").replace(/\/$/, "");
    return Response.redirect(`${app}/unsubscribe?t=${encodeURIComponent(t)}`, 303);
  }
  if (req.method !== "POST") return new Response(null, { status: 405 });
  const sql = db();
  const ip = (req.headers.get("x-forwarded-for") ?? "").split(",")[0].trim() || "unknown";
  const [{ ok }] = await sql`select private.rate_limit(${"unsubscribe:" + ip}, 30, interval '1 hour') as ok`;
  if (!ok) return new Response(null, { status: 429 });
  if (TOKEN.test(t)) await sql`select public.unsubscribe_vendor_invites(${t})`;
  return new Response(null, { status: 204 }); // same answer either way
});
