// Email through Resend and push through Firebase Cloud Messaging (HTTP v1).

export type Email = {
  to: string;
  subject: string;
  html: string;
  text: string;
  idempotencyKey: string;
  listUnsubscribeUrl?: string;
};

export async function sendEmail(apiKey: string, from: string, m: Email): Promise<void> {
  const headers: Record<string, string> = {};
  if (m.listUnsubscribeUrl) {
    headers["List-Unsubscribe"] = `<${m.listUnsubscribeUrl}>`;
    headers["List-Unsubscribe-Post"] = "List-Unsubscribe=One-Click";
  }
  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${apiKey}`,
      "Content-Type": "application/json",
      "Idempotency-Key": m.idempotencyKey,
    },
    body: JSON.stringify({ from, to: [m.to], subject: m.subject, html: m.html, text: m.text, headers }),
  });
  if (!res.ok) throw new Error(`resend ${res.status}`);
}

type ServiceAccount = { client_email: string; private_key: string; project_id: string };

function b64url(data: Uint8Array | string): string {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : data;
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** Signed JWT a Google service account trades for an access token. */
export async function serviceAccountJwt(
  sa: ServiceAccount,
  nowSec = Math.floor(Date.now() / 1000),
): Promise<string> {
  const header = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: nowSec,
    exp: nowSec + 3600,
  }));
  const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(`${header}.${claims}`)),
  );
  return `${header}.${claims}.${b64url(sig)}`;
}

export class Push {
  private token: string | null = null;
  private sa: ServiceAccount;
  constructor(serviceAccountJson: string) {
    this.sa = JSON.parse(serviceAccountJson);
  }

  private async accessToken(): Promise<string> {
    if (this.token) return this.token;
    const res = await fetch("https://oauth2.googleapis.com/token", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
        assertion: await serviceAccountJwt(this.sa),
      }),
    });
    if (!res.ok) throw new Error(`fcm auth ${res.status}`);
    this.token = (await res.json()).access_token;
    return this.token!;
  }

  /** Returns "gone" when the device token is no longer valid (it should be dropped). */
  async send(
    deviceToken: string,
    title: string,
    body: string,
    data: Record<string, string>,
  ): Promise<"ok" | "gone"> {
    const res = await fetch(`https://fcm.googleapis.com/v1/projects/${this.sa.project_id}/messages:send`, {
      method: "POST",
      headers: { Authorization: `Bearer ${await this.accessToken()}`, "Content-Type": "application/json" },
      body: JSON.stringify({ message: { token: deviceToken, notification: { title, body }, data } }),
    });
    if (res.ok) return "ok";
    const text = await res.text();
    if (res.status === 404 || text.includes("UNREGISTERED")) return "gone";
    throw new Error(`fcm ${res.status}`);
  }
}
