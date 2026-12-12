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

    const { reference } = await req.json();
    if (typeof reference !== "string" || reference.length > 120) return new Response(JSON.stringify({ error: "A valid payment reference is required." }), { status: 400, headers: corsHeaders });
    const admin = createClient(url, serviceKey);
    const { data: order, error: orderError } = await admin.from("orders").select("id,customer_id,total,delivery_fee,discount_amount,status,payment_status,payment_reference,customer_payment_method").eq("payment_reference", reference).eq("customer_id", userData.user.id).maybeSingle();
    if (orderError || !order) return new Response(JSON.stringify({ error: "No matching order was found for this payment." }), { status: 404, headers: corsHeaders });
    if (order.payment_status === "paid") return new Response(JSON.stringify({ success: true, order_id: order.id }), { status: 200, headers: corsHeaders });
    if (order.customer_payment_method !== "paystack" || order.status !== "awaiting_payment") return new Response(JSON.stringify({ error: "This order is not awaiting payment." }), { status: 409, headers: corsHeaders });

    const verifyResponse = await fetch(`https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`, { headers: { Authorization: `Bearer ${secret}` } });
    const result = await verifyResponse.json();
    const transaction = result.data;
    const expectedAmount = Math.round((Number(order.total) - Number(order.discount_amount || 0) + Number(order.delivery_fee)) * 100);
    if (!verifyResponse.ok || !result.status || transaction?.status !== "success" || transaction?.reference !== reference || transaction?.amount !== expectedAmount || transaction?.currency !== "NGN" || transaction?.metadata?.order_id !== order.id) {
      return new Response(JSON.stringify({ error: "Payment has not been confirmed. If you were charged, contact Zenzora support with your payment reference." }), { status: 402, headers: corsHeaders });
    }

    const { error: updateError } = await admin.from("orders").update({ payment_status: "paid", payment_paid_at: new Date().toISOString(), status: "new" }).eq("id", order.id).eq("customer_id", userData.user.id).eq("payment_reference", reference).eq("payment_status", "pending");
    if (updateError) throw updateError;
    return new Response(JSON.stringify({ success: true, order_id: order.id }), { status: 200, headers: corsHeaders });
  } catch (error) {
    console.error("paystack-verify error", error);
    return new Response(JSON.stringify({ error: error instanceof Error ? error.message : "Unexpected verification error." }), { status: 500, headers: corsHeaders });
  }
});