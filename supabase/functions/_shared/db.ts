// Direct Postgres connection for server-side work. Functions in the
// "private" schema are not exposed through the Data API, so edge functions
// call them over SQL with the database URL Supabase provides to functions.
import postgres from "postgres";
import { env } from "./http.ts";

let _sql: ReturnType<typeof postgres> | null = null;

export function db() {
  _sql ??= postgres(env("SUPABASE_DB_URL"), { prepare: false, max: 3, idle_timeout: 20 });
  return _sql;
}
