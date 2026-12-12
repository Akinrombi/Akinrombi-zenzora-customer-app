import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "content-type, x-zenzora-push-secret",
};

function base64Url(input: Uint8Array | string): string {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : input;
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const body = pem.replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "").replace(/\s/g, "");
  const binary = atob(body);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes.buffer;
}

async function getGoogleAccessToken(serviceAccount: Record<string, string>) {
  const now = Math.floor(Date.now() / 1000);
  const header = base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = base64Url(JSON.stringify({
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const unsigned = header + "." + claims;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(serviceAccount.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  ));
  const assertion = unsigned + "." + base64Url(signature);
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const data = await response.json();
  if (!response.ok || !data.access_token) {
    throw new Error("Could not obtain Firebase access token: " + JSON.stringify(data));
  }
  return data.access_token as string;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    return new Response("Push service is not configured", { status: 500, headers: corsHeaders });
  }

  const suppliedSecret = req.headers.get("x-zenzora-push-secret");
  if (!suppliedSecret) {
    return new Response("Unauthorized", { status: 401, headers: corsHeaders });
  }
  const secretCheck = await fetch(supabaseUrl + "/rest/v1/rpc/is_valid_zenzora_push_secret", {
    method: "POST",
    headers: {
      apikey: serviceRoleKey,
      Authorization: "Bearer " + serviceRoleKey,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ p_secret: suppliedSecret }),
  });
  const secretIsValid = await secretCheck.json().catch(() => false);
  if (!secretCheck.ok || secretIsValid !== true) {
    return new Response("Unauthorized", { status: 401, headers: corsHeaders });
  }

  try {
    const payload = await req.json();
    const notification = payload.record ?? payload;
    const customerId = notification.customer_id;
    if (!customerId || !notification.title || !notification.message) {
      return new Response(JSON.stringify({ skipped: true, reason: "Missing customer or notification fields" }), {
        status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const serviceAccountJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
    if (!serviceAccountJson) throw new Error("FIREBASE_SERVICE_ACCOUNT_JSON secret is not configured");

    const tokenResponse = await fetch(
      supabaseUrl + "/rest/v1/customer_fcm_tokens?user_id=eq." + encodeURIComponent(customerId) + "&select=token",
      { headers: { apikey: serviceRoleKey, Authorization: "Bearer " + serviceRoleKey } },
    );
    const tokenRows = await tokenResponse.json();
    if (!tokenResponse.ok) throw new Error("Could not load customer device tokens: " + JSON.stringify(tokenRows));
    if (!Array.isArray(tokenRows) || tokenRows.length === 0) {
      return new Response(JSON.stringify({ sent: 0, reason: "Customer has no registered phone token yet" }), {
        status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const serviceAccount = JSON.parse(serviceAccountJson);
    if (serviceAccount.project_id !== "zenzora-9b10c") {
      throw new Error("Firebase service account belongs to a different project");
    }
    const accessToken = await getGoogleAccessToken(serviceAccount);
    const results = await Promise.all(tokenRows.map(async (row: { token: string }) => {
      const response = await fetch(
        "https://fcm.googleapis.com/v1/projects/zenzora-9b10c/messages:send",
        {
          method: "POST",
          headers: {
            Authorization: "Bearer " + accessToken,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            message: {
              token: row.token,
              notification: {
                title: String(notification.title),
                body: String(notification.message),
              },
              data: {
                order_id: notification.related_order_id ? String(notification.related_order_id) : "",
                notification_type: String(notification.notification_type ?? "order_update"),
              },
              android: { priority: "HIGH", notification: { channel_id: "com.zenzora.customer.orders" } },
            },
          }),
        },
      );
      const result = await response.json().catch(() => ({}));
      return { ok: response.ok, result };
    }));
    const sent = results.filter((result) => result.ok).length;
    return new Response(JSON.stringify({ sent, attempted: results.length, results }), {
      status: sent > 0 || results.length === 0 ? 200 : 502,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error) {
    return new Response(JSON.stringify({ error: error instanceof Error ? error.message : String(error) }), {
      status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});