import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8"
import { isWithinQuietHours } from "./quiet_hours.ts"
import { createAccessTokenCache, isStaleTokenResponse } from "./fcm.ts"
import { MAX_REQUEST_BYTES, RATE_LIMIT, RATE_WINDOW, resolveNotification } from "./notices.ts"

const FIREBASE_SERVICE_ACCOUNT = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const firebaseCredentials = FIREBASE_SERVICE_ACCOUNT ? JSON.parse(FIREBASE_SERVICE_ACCOUNT) : null;
// One OAuth token per worker, not one per request (audit F-20).
const getAccessToken = createAccessTokenCache(() => fetchAccessToken(firebaseCredentials));

serve(async (req) => {
  // Enable CORS
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: { 'Access-Control-Allow-Origin': '*' } });
  }

  try {
    const authorization = req.headers.get('Authorization');
    const token = authorization?.match(/^Bearer\s+(.+)$/i)?.[1];
    if (!token) {
      return new Response(JSON.stringify({ error: "Authentication required" }), {
        status: 401,
        headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
      });
    }

    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
    // The gateway's JWT check alone does not establish the caller's identity
    // inside this handler. Verify the supplied user token before using the
    // service-role client for any privileged lookup.
    const { data: authData, error: authError } = await supabase.auth.getUser(token);
    if (authError || !authData.user) {
      return new Response(JSON.stringify({ error: "Invalid user token" }), {
        status: 401,
        headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
      });
    }

    const sender_id = authData.user.id;

    // Bounded before parsing (audit F-10): a request only names a notice.
    const raw = await req.text();
    if (new TextEncoder().encode(raw).length > MAX_REQUEST_BYTES) {
      return new Response(JSON.stringify({ error: "Request too large" }), {
        status: 413,
        headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
      });
    }
    let request: any;
    try {
      request = JSON.parse(raw);
    } catch (_) {
      return new Response(JSON.stringify({ error: "Invalid JSON" }), {
        status: 400,
        headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
      });
    }
    const claimedSenderId = request?.sender_id;

    // Older app versions send sender_id. Accept it only when it agrees with
    // the authenticated user; a body field must never select the sender.
    if (claimedSenderId != null && claimedSenderId !== sender_id) {
      return new Response(JSON.stringify({ error: "Sender does not match the authenticated user" }), {
        status: 403,
        headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
      });
    }

    // The text comes from the server's catalog, never from the request
    // (audit F-09): what a client sends as title, body or data is ignored.
    const resolved = resolveNotification(request);
    if (!resolved.ok) {
      return new Response(JSON.stringify({ error: resolved.error }), {
        status: 400,
        headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
      });
    }
    const { title, body, feature } = resolved.notice;
    const item_id = resolved.itemId;

    // At most RATE_LIMIT notifications per user per RATE_WINDOW (audit
    // F-10). Counted per verified sender, before any other work.
    const { error: quotaErr } = await supabase.rpc('consume_write_quota_for', {
      p_user_id: sender_id,
      p_bucket: 'push',
      p_limit: RATE_LIMIT,
      p_window: RATE_WINDOW,
    });
    if (quotaErr) {
      if (quotaErr.code === 'RL429') {
        const retryAfter = /^\d+$/.test(quotaErr.hint ?? '') ? quotaErr.hint! : '60';
        return new Response(JSON.stringify({ error: "Too many notifications" }), {
          status: 429,
          headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*", "Retry-After": retryAfter }
        });
      }
      throw new Error(`rate limit check failed: ${quotaErr.message}`);
    }

    // 1. Get the sender's couple_id
    const { data: sender, error: senderErr } = await supabase
      .from('users')
      .select('couple_id')
      .eq('id', sender_id)
      .single();

    if (senderErr || !sender?.couple_id) {
      return new Response(JSON.stringify({ error: "Sender not found or not paired" }), {
        status: 404,
        headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
      });
    }

    // 2. Find the partner's id
    const { data: partner, error: partnerErr } = await supabase
      .from('users')
      .select('id')
      .eq('couple_id', sender.couple_id)
      .neq('id', sender_id)
      .single();

    if (partnerErr || !partner) {
      return new Response(JSON.stringify({ error: "Partner not found" }), {
        status: 404,
        headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
      });
    }

    // 2b. Only to someone still signed in (audit F-11): a sign-out made
    //     elsewhere (sessions revoked, "sign out everywhere") leaves their
    //     device tokens behind. With no live session they are deleted here
    //     and nothing is sent.
    const { data: partnerSignedIn, error: sessionErr } = await supabase.rpc(
      'prune_push_tokens_if_signed_out',
      { p_user_id: partner.id },
    );
    if (sessionErr) throw new Error(`session check failed: ${sessionErr.message}`);
    if (partnerSignedIn !== true) {
      return new Response(JSON.stringify({ success: true, message: "Partner is signed out, skipped" }), {
        status: 200,
        headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
      });
    }

    // 3. Fetch partner's notification preferences
    const { data: prefs, error: prefsErr } = await supabase
      .from('user_notification_preferences')
      .select('*')
      .eq('user_id', partner.id)
      .single();

    if (!prefsErr && prefs) {
      // Check Mute All
      if (prefs.mute_all) {
        return new Response(JSON.stringify({ success: true, message: "Mute all is enabled, skipped" }), {
          status: 200,
          headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
        });
      }

      // Check Feature Specific Toggle
      {
        const prefKey = `${feature}_enabled`;
        if (Object.prototype.hasOwnProperty.call(prefs, prefKey) && !prefs[prefKey]) {
          return new Response(JSON.stringify({ success: true, message: `Notification for feature ${feature} is disabled, skipped` }), {
            status: 200,
            headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
          });
        }
      }

      // Check Quiet Hours
      if (prefs.quiet_hours_enabled) {
        if (isWithinQuietHours(prefs)) {
          return new Response(JSON.stringify({ success: true, message: "Quiet hours active, skipped" }), {
            status: 200,
            headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
          });
        }
      }
    }

    // 4. Get partner device tokens
    const { data: tokenRows, error: tokenErr } = await supabase
      .from('user_fcm_tokens')
      .select('token')
      .eq('user_id', partner.id);

    if (tokenErr || !tokenRows || tokenRows.length === 0) {
      return new Response(JSON.stringify({ message: "No registered tokens found for partner" }), {
        status: 200,
        headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
      });
    }

    const tokens = tokenRows.map((r) => r.token);

    // 5. Generate FCM OAuth2 Access Token
    if (!firebaseCredentials) {
      throw new Error("Missing FIREBASE_SERVICE_ACCOUNT_JSON secret in Supabase dashboard");
    }
    const credentials = firebaseCredentials;
    const accessToken = await getAccessToken();

    // 6. Standardize Payload Data
    const fcmData: Record<string, string> = {
      click_action: "FLUTTER_NOTIFICATION_CLICK",
      notification_type: feature,
      sender_id: sender_id,
      couple_id: sender.couple_id,
      feature: feature,
      item_id: item_id || "",
      timestamp: new Date().toISOString(),
      deep_link: `app://days_together/${feature}`,
    };

    // 7. Send FCM alerts, to every device at once.
    const outcomes = await Promise.all(tokens.map(async (token) => {
      try {
        const response = await fetch(
          `https://fcm.googleapis.com/v1/projects/${credentials.project_id}/messages:send`,
          {
            method: "POST",
            headers: {
              "Authorization": `Bearer ${accessToken}`,
              "Content-Type": "application/json",
            },
            body: JSON.stringify({
              message: {
                token: token,
                notification: { title, body },
                data: fcmData,
              },
            }),
          }
        );
        const responseBody = response.ok ? null : await response.json().catch(() => null);
        return { token, ok: response.ok, stale: isStaleTokenResponse(response.status, responseBody) };
      } catch (_) {
        return { token, ok: false, stale: false };
      }
    }));

    // 8. Forget devices FCM says are gone (uninstalled, token rotated), so
    //    they are not retried on every future notification.
    const staleTokens = outcomes.filter((o) => o.stale).map((o) => o.token);
    if (staleTokens.length > 0) {
      const { error: pruneErr } = await supabase
        .from('user_fcm_tokens')
        .delete()
        .eq('user_id', partner.id)
        .in('token', staleTokens);
      if (pruneErr) console.error("Failed to prune stale FCM tokens:", pruneErr.message);
    }

    // Counts only: the partner's device tokens never go back to the sender.
    return new Response(JSON.stringify({
      success: true,
      sent: outcomes.filter((o) => o.ok).length,
      failed: outcomes.filter((o) => !o.ok).length,
      pruned: staleTokens.length,
    }), {
      status: 200,
      headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
    });
  } catch (error: any) {
    // Details go to the function log, not to the caller.
    console.error("send-push-notification failed:", error?.message ?? error);
    return new Response(JSON.stringify({ error: "Failed to send notification" }), {
      status: 500,
      headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" }
    });
  }
});

async function fetchAccessToken(credentials: any): Promise<{ token: string; expiresInSeconds: number }> {
  const header = { alg: "RS256", typ: "JWT" };
  const now = Math.floor(Date.now() / 1000);
  const claim = {
    iss: credentials.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    exp: now + 3600,
    iat: now,
  };

  const jwt = await generateJWT(header, claim, credentials.private_key);

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: `grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=${jwt}`,
  });
  const data = await res.json();
  if (!res.ok || typeof data.access_token !== "string") {
    throw new Error(`OAuth token request failed (${res.status})`);
  }
  return { token: data.access_token, expiresInSeconds: Number(data.expires_in) || 3600 };
}

async function generateJWT(header: any, claim: any, privateKeyPem: string): Promise<string> {
  const textEncoder = new TextEncoder();
  const base64UrlEncode = (str: string) => btoa(str).replace(/\+/g, "-").replace(/\//g, "_").replace(/=/g, "");

  const encodedHeader = base64UrlEncode(JSON.stringify(header));
  const encodedClaim = base64UrlEncode(JSON.stringify(claim));
  const signingInput = `${encodedHeader}.${encodedClaim}`;

  const pemHeader = "-----BEGIN PRIVATE KEY-----";
  const pemFooter = "-----END PRIVATE KEY-----";
  const pemContents = privateKeyPem
    .substring(privateKeyPem.indexOf(pemHeader) + pemHeader.length, privateKeyPem.indexOf(pemFooter))
    .replace(/\s/g, "");
  const binaryDerString = atob(pemContents);
  const binaryDer = new Uint8Array(binaryDerString.length);
  for (let i = 0; i < binaryDerString.length; i++) {
    binaryDer[i] = binaryDerString.charCodeAt(i);
  }

  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    binaryDer.buffer,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"]
  );

  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    cryptoKey,
    textEncoder.encode(signingInput)
  );

  const encodedSignature = base64UrlEncode(String.fromCharCode(...new Uint8Array(signature)));
  return `${signingInput}.${encodedSignature}`;
}
