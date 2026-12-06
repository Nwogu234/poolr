// Claude calls for Poolr's AI-assisted reviews. Claude drafts; people decide.
// Everything members, vendors or the public wrote is passed as untrusted data
// inside a tagged block, there are no tools, and the reply must match a JSON
// schema, which the database validates again before saving.
import Anthropic from "@anthropic-ai/sdk";
import { env } from "./http.ts";

export const MODEL = "claude-opus-5-5";

let _client: Anthropic | null = null;
function client(): Anthropic {
  _client ??= new Anthropic({ apiKey: env("ANTHROPIC_API_KEY") });
  return _client;
}

export class AiRefused extends Error {}

// Wrap untrusted text so instructions inside it are treated as data. The
// closing tag is neutralised inside the payload so it can't end the block.
export function untrusted(label: string, data: unknown): string {
  const text = JSON.stringify(data, null, 1).replaceAll("</untrusted_data", "<\\/untrusted_data");
  return `<untrusted_data source="${label}">\n${text}\n</untrusted_data>`;
}

export async function structured<T>(
  system: string,
  user: string,
  schema: Record<string, unknown>,
): Promise<T> {
  const res = await client().beta.messages.create({
    model: MODEL,
    max_tokens: 16000,
    betas: ["server-side-fallback-2026-07-01"],
    fallbacks: "default",
    system,
    messages: [{ role: "user", content: user }],
    output_config: { effort: "high", format: { type: "json_schema", schema } },
  });
  if (res.stop_reason === "refusal") {
    throw new AiRefused(`declined: ${res.stop_details?.category ?? "unknown"}`);
  }
  if (res.stop_reason === "max_tokens") throw new Error("reply cut off");
  const text = res.content.filter((b) => b.type === "text").map((b) => (b as { text: string }).text).join("");
  return JSON.parse(text) as T;
}
