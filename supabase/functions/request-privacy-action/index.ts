import { createClient } from "https://esm.sh/@supabase/supabase-js@2.57.4";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: corsHeaders });

async function sha256(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json(405, { error: "Method not allowed" });

  try {
    const raw = await req.text();
    if (raw.length > 8000) return json(413, { error: "Request too large" });
    const body = JSON.parse(raw);

    // Honeypot field: bots receive the same generic success response as real users.
    if (String(body.website || "").trim()) {
      return json(202, { accepted: true, message: "Your request has been received." });
    }

    const email = String(body.email || "").trim().toLowerCase();
    const requestType = String(body.request_type || "");
    const service = String(body.service || "");
    const message = String(body.message || "").trim().slice(0, 1200);

    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254) {
      return json(400, { error: "Enter a valid email address." });
    }
    if (!["account_deletion", "privacy_question"].includes(requestType)) {
      return json(400, { error: "Choose a valid request type." });
    }
    if (!["customer", "rider_driver", "vendor", "other"].includes(service)) {
      return json(400, { error: "Choose which ZENZORA service this concerns." });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceKey) {
      return json(500, { error: "Privacy request service is not configured." });
    }

    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const now = Date.now();
    const sixHoursAgo = new Date(now - 6 * 60 * 60 * 1000).toISOString();
    const { data: recentByEmail, error: emailCheckError } = await admin
      .from("account_privacy_requests")
      .select("id")
      .eq("email", email)
      .gte("created_at", sixHoursAgo)
      .limit(1);
    if (emailCheckError) throw emailCheckError;
    if (recentByEmail?.length) {
      return json(202, { accepted: true, message: "Your request has been received." });
    }

    const forwarded = req.headers.get("cf-connecting-ip")
      || req.headers.get("x-forwarded-for")?.split(",")[0]?.trim()
      || "";
    const ipHash = forwarded ? await sha256(forwarded) : null;
    if (ipHash) {
      const oneHourAgo = new Date(now - 60 * 60 * 1000).toISOString();
      const { data: recentByIp, error: ipCheckError } = await admin
        .from("account_privacy_requests")
        .select("id")
        .eq("ip_hash", ipHash)
        .gte("created_at", oneHourAgo)
        .limit(5);
      if (ipCheckError) throw ipCheckError;
      if ((recentByIp || []).length >= 5) {
        return json(202, { accepted: true, message: "Your request has been received." });
      }
    }

    const { data, error } = await admin
      .from("account_privacy_requests")
      .insert({
        request_type: requestType,
        service,
        email,
        message: message || null,
        ip_hash: ipHash,
      })
      .select("id")
      .single();
    if (error) throw error;

    return json(202, {
      accepted: true,
      reference: data.id,
      message: "Your request has been received. Keep the reference number for follow-up.",
    });
  } catch (error) {
    console.error("Privacy request failed:", error);
    return json(500, { error: "We could not submit your request. Please try again later." });
  }
});
