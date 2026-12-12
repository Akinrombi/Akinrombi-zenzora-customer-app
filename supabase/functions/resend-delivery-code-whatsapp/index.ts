import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function reply(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

function toWhatsAppNumber(raw: string): string {
  let digits = String(raw || "").replace(/\D/g, "");
  if (digits.startsWith("0")) digits = "234" + digits.slice(1);
  return digits;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return reply(405, { success: false, message: "Use POST." });

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const waToken = Deno.env.get("WHATSAPP_ACCESS_TOKEN");
  const waPhoneNumberId = Deno.env.get("WHATSAPP_PHONE_NUMBER_ID");
  const templateName = Deno.env.get("WHATSAPP_TEMPLATE_NAME");
  const templateLanguage = Deno.env.get("WHATSAPP_TEMPLATE_LANGUAGE") || "en";
  const graphVersion = Deno.env.get("WHATSAPP_GRAPH_API_VERSION") || "v23.0";

  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return reply(500, { success: false, message: "Server authentication is not configured." });
  }
  if (!waToken || !waPhoneNumberId || !templateName) {
    return reply(503, {
      success: false,
      message: "WhatsApp Business is not configured yet. Add the WhatsApp credentials and approved message template in Supabase Edge Function secrets.",
    });
  }

  const authHeader = req.headers.get("Authorization") || "";
  const jwt = authHeader.replace(/^Bearer\s+/i, "").trim();
  if (!jwt) return reply(401, { success: false, message: "Please sign in again." });

  let body: { order_id?: string };
  try {
    body = await req.json();
  } catch {
    return reply(400, { success: false, message: "Invalid request." });
  }
  const orderId = String(body.order_id || "").trim();
  if (!/^[0-9a-f-]{36}$/i.test(orderId)) {
    return reply(400, { success: false, message: "A valid order is required." });
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: "Bearer " + jwt } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await userClient.auth.getUser(jwt);
  if (userError || !userData.user) return reply(401, { success: false, message: "Your session is invalid. Please sign in again." });

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: rider, error: riderError } = await admin
    .from("riders").select("id").eq("user_id", userData.user.id).maybeSingle();
  if (riderError || !rider) return reply(403, { success: false, message: "Only an assigned rider can resend this code." });

  const { data: order, error: orderError } = await admin
    .from("orders")
    .select("id,order_number,rider_id,status,customer_phone,delivery_code")
    .eq("id", orderId).maybeSingle();
  if (orderError || !order) return reply(404, { success: false, message: "Order not found." });
  if (order.rider_id !== rider.id) return reply(403, { success: false, message: "This order is not assigned to you." });
  if (!["picked_up", "arrived_at_customer", "on_the_way"].includes(String(order.status || "").toLowerCase())) {
    return reply(409, { success: false, message: "The code can only be resent while delivering to the customer." });
  }
  if (!order.customer_phone || !order.delivery_code) {
    return reply(409, { success: false, message: "The customer phone number or delivery code is missing. Contact support." });
  }

  const recipient = toWhatsAppNumber(order.customer_phone);
  if (!/^\d{8,15}$/.test(recipient)) {
    return reply(422, { success: false, message: "The customer's phone number is not valid for WhatsApp." });
  }

  const { data: lastLog, error: logReadError } = await admin
    .from("delivery_code_resend_logs").select("created_at")
    .eq("order_id", order.id).eq("rider_id", rider.id)
    .order("created_at", { ascending: false }).limit(1).maybeSingle();
  if (logReadError) return reply(500, { success: false, message: "Could not check resend limit. Please try again later." });
  if (lastLog && Date.now() - new Date(lastLog.created_at).getTime() < 60_000) {
    return reply(429, { success: false, message: "Please wait 60 seconds before resending the code." });
  }

  const { error: logError } = await admin.from("delivery_code_resend_logs").insert({
    order_id: order.id,
    rider_id: rider.id,
  });
  if (logError) return reply(500, { success: false, message: "Could not prepare the resend request. Please try again." });

  const waResponse = await fetch("https://graph.facebook.com/" + graphVersion + "/" + waPhoneNumberId + "/messages", {
    method: "POST",
    headers: {
      "Authorization": "Bearer " + waToken,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      messaging_product: "whatsapp",
      recipient_type: "individual",
      to: recipient,
      type: "template",
      template: {
        name: templateName,
        language: { code: templateLanguage },
        components: [{
          type: "body",
          parameters: [{ type: "text", text: String(order.delivery_code) }],
        }],
      },
    }),
  });

  if (!waResponse.ok) {
    const providerError = await waResponse.text();
    console.error("WhatsApp provider send failed:", waResponse.status, providerError.slice(0, 1000));
    return reply(502, {
      success: false,
      message: "WhatsApp could not send the code. Check the WhatsApp Business number, template, and credentials, then try again in 60 seconds.",
    });
  }

  // Never return the verification code or WhatsApp provider response to the rider.
  return reply(200, { success: true, message: "Delivery code message sent to the customer." });
});
