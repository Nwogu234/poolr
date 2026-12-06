import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { copyFor, esc, vendorInviteEmail } from "./copy.ts";
import { serviceAccountJwt } from "./senders.ts";

Deno.test("unknown kinds fall back to their category", () => {
  assertEquals(copyFor("charge.failed", "money").title, "Payment didn't go through");
  assertEquals(copyFor("payment.something_new", "money").title, "Payment update");
});

Deno.test("member-typed values are escaped in emails", () => {
  assertEquals(esc(`<a href="x">`), "&lt;a href=&quot;x&quot;&gt;");
  const m = vendorInviteEmail({
    data: { vendor_name: `<a href="https://evil.example">Acme</a>`, member_count: 3 },
    unsubscribeUrl: "https://poolr.co.uk/unsubscribe?t=abc",
    appUrl: "https://poolr.co.uk",
  });
  assertEquals(m.html.includes('evil.example">'), false);
  assertEquals((m.html.match(/href="/g) ?? []).length, 2); // the sign-up button and unsubscribe only
  assertStringIncludes(m.html, "https://poolr.co.uk/vendors");
});

Deno.test("service account JWT is RS256 with the FCM scope", async () => {
  const kp = await crypto.subtle.generateKey(
    {
      name: "RSASSA-PKCS1-v1_5",
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: "SHA-256",
    },
    true,
    ["sign", "verify"],
  );
  const der = new Uint8Array(await crypto.subtle.exportKey("pkcs8", kp.privateKey));
  const pem = `-----BEGIN PRIVATE KEY-----\n${
    btoa(String.fromCharCode(...der))
  }\n-----END PRIVATE KEY-----\n`;
  const jwt = await serviceAccountJwt({ client_email: "x@y.iam", private_key: pem, project_id: "p" }, 1000);
  const [h, c, s] = jwt.split(".");
  const dec = (v: string) => JSON.parse(atob(v.replace(/-/g, "+").replace(/_/g, "/")));
  assertEquals(dec(h).alg, "RS256");
  assertEquals(dec(c).scope, "https://www.googleapis.com/auth/firebase.messaging");
  assertEquals(dec(c).exp, 4600);
  const sig = Uint8Array.from(
    atob(s.replace(/-/g, "+").replace(/_/g, "/") + "==".slice(0, (4 - s.length % 4) % 4)),
    (x) => x.charCodeAt(0),
  );
  const ok = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5",
    kp.publicKey,
    sig,
    new TextEncoder().encode(`${h}.${c}`),
  );
  assertEquals(ok, true);
});
