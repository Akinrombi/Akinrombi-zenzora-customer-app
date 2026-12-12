import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "https://zenzora-customer.onrender.com",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return new Response(JSON.stringify({ error: "Method not allowed" }), { status: 405, headers: corsHeaders });

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader?.startsWith("Bearer ")) return new Response(JSON.stringify({ error: "Sign in is required" }), { status: 401, headers: corsHeaders });
    const url = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const secret = Deno.env.get("PAYSTACK_TEST_SECRET_KEY");
    if (!secret) throw new Error("Paystack is not configured on the server yet.");

    const userClient = createClient(url, anonKey, { global: { headers: { Authorization: authHeader } } });
    const { data: userData, error: userError } = await userClient.auth.getUser();
    if (userError || !userData.user) return new Response(JSON.stringify({ error: "Your session is invalid. Please sign in again." }), { status: 401, headers: corsHeaders });

    const { order_id, platform } = await req.json();
    if (typeof order_id !== "string") return new Response(JSON.stringify({ error: "A valid order ID is required." }), { status: 400, headers: corsHeaders });

    const admin = createClient(url, serviceKey);
    const { data: order, error: orderError } = await admin.from("orders").select("id,customer_id,total,delivery_fee,discount_amount,status,payment_status,payment_reference,customer_payment_method").eq("id", order_id).eq("customer_id", userData.user.id).maybeSingle();
    if (orderError || !order) return new Response(JSON.stringify({ error: "Order not found." }), { status: 404, headers: corsHeaders });
    if (order.customer_payment_method !== "paystack" || order.status !== "awaiting_payment") return new Response(JSON.stringify({ error: "This order is not awaiting Paystack payment." }), { status: 409, headers: corsHeaders });
    if (order.payment_status === "paid") return new Response(JSON.stringify({ error: "This order has already been paid." }), { status: 409, headers: corsHeaders });

    const amount = Math.round((Number(order.total) - Number(order.discount_amount || 0) + Number(order.delivery_fee)) * 100);
    if (!Number.isSafeInteger(amount) || amount < 100) return new Response(JSON.stringify({ error: "The order amount is invalid." }), { status: 400, headers: corsHeaders });
    const reference = `ZEN_${order.id.replaceAll("-", "")}_${crypto.randomUUID().replaceAll("-", "").slice(0, 12)}`;
    const callbackUrl = platform === "native" ? "zenzora://payment/callback?type=order" : (Deno.env.get("CUSTOMER_APP_URL") || "https://zenzora-customer.onrender.com") + "/?payment=success";

    const paystackResponse = await fetch("https://api.paystack.co/transaction/initialize", {
      method: "POST",
      headers: { Authorization: `Bearer ${secret}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        email: userData.user.email,
        amount,
        currency: "NGN",
        reference,
        callback_url: callbackUrl,
        metadata: { order_id: order.id, customer_id: userData.user.id },
      }),
    });
    const payload = await paystackResponse.json();
    if (!paystackResponse.ok || !payload.status || !payload.data?.authorization_url) {
      console.error("Paystack initialization failed", payload);
      return new Response(JSON.stringify({ error: payload.message || "Could not start payment. Please try again." }), { status: 502, headers: corsHeaders });
    }

    const { error: updateError } = await admin.from("orders").update({ payment_reference: reference, payment_status: "pending" }).eq("id", order.id).eq("customer_id", userData.user.id);
    if (updateError) throw updateError;
    return new Response(JSON.stringify({ authorization_url: payload.data.authorization_url, reference }), { status: 200, headers: corsHeaders });
  } catch (error) {
    console.error("paystack-initialize error", error);
    return new Response(JSON.stringify({ error: error instanceof Error ? error.message : "Unexpected payment error." }), { status: 500, headers: corsHeaders });
  }
});