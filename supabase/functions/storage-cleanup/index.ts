// Drains public.storage_cleanup_queue (audit F-21, migration
// 20261003060000): removes, through the Storage API, every object under a
// queued prefix -- a deleted couple's photos, a deleted user's avatars --
// then settles the queue. Postgres cannot do this itself: direct DML on
// storage.objects is blocked so rows and backing files never diverge.
//
// Runs for the service-role key or pg_cron's token (see auth.ts). pg_cron
// calls it hourly (migration 20261206090000); it is idempotent, so
// overlapping or repeated runs are harmless and a failed run is simply
// retried next time. Deployed with verify_jwt off: the cron token is not a
// JWT, and this function checks its caller itself.
import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8"
import { bearerToken, isAuthorized } from "./auth.ts"

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

// Bounds one invocation; anything left is picked up by the next run.
const MAX_ROUNDS = 20;
const REMOVE_CHUNK = 100;

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "POST only" });

  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
    auth: { persistSession: false },
  });

  const authorized = await isAuthorized(
    bearerToken(req.headers.get("Authorization")),
    SUPABASE_SERVICE_ROLE_KEY,
    async (token) => {
      const { data, error } = await supabase.rpc("storage_cleanup_token_valid", { p_token: token });
      if (error) throw error;
      return data === true;
    },
  );
  if (!authorized) return json(401, { error: "Not authorized" });

  let removed = 0;
  const failures: string[] = [];
  try {
    for (let round = 0; round < MAX_ROUNDS; round++) {
      const { data: pending, error } = await supabase.rpc("storage_cleanup_pending", { p_limit: 1000 });
      if (error) throw error;
      if (!pending || pending.length === 0) break;

      const byBucket = new Map<string, string[]>();
      for (const row of pending as { bucket_name: string; object_name: string }[]) {
        const names = byBucket.get(row.bucket_name) ?? [];
        names.push(row.object_name);
        byBucket.set(row.bucket_name, names);
      }

      let removedThisRound = 0;
      for (const [bucket, names] of byBucket) {
        for (let i = 0; i < names.length; i += REMOVE_CHUNK) {
          const chunk = names.slice(i, i + REMOVE_CHUNK);
          const { data, error: removeError } = await supabase.storage.from(bucket).remove(chunk);
          if (removeError) {
            failures.push(`${bucket}: ${removeError.message}`);
            continue;
          }
          removedThisRound += data?.length ?? 0;
        }
      }
      removed += removedThisRound;
      // Nothing could be removed: stop rather than spin on the same rows.
      if (removedThisRound === 0) break;
    }

    const { data: remaining, error: settleError } = await supabase.rpc("storage_cleanup_settle");
    if (settleError) throw settleError;

    if (failures.length > 0) console.error("storage-cleanup remove failures:", failures);
    return json(200, { removed, remaining_prefixes: remaining, failed_batches: failures.length });
  } catch (e) {
    console.error("storage-cleanup failed:", e);
    return json(500, { error: "Cleanup failed" });
  }
});
