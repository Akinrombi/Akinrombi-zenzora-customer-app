import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

function hex(bytes: Uint8Array): string {
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}
function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}
async function hmacSha512(secret: string, data: Uint8Array): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-512" }, false, ["sign"]
  );
  return hex(new Uint8Array(await crypto.subtle.sign("HMAC", key, data)));
}
async function validSignature(req: Request, raw: Uint8Array, secretKeys: string[]): Promise<boolean> {
  const modern = req.headers.get("paystack-signature");
  const webhookSecret = Deno.env.get("PAYSTACK_WEBHOOK_SECRET");
  if (modern && webhookSecret) {
    let timestamp = "";
    const signatures: string[] = [];
    for (const part of modern.split(",")) {
      const [key, ...rest] = part.trim().split("=");
      const value = rest.join("=");
      if (key === "t") timestamp = value;
      if (key === "v1" && value.includes(":")) signatures.push(value.slice(value.indexOf(":") + 1));
    }
    const seconds = Number(timestamp);
    if (!Number.isFinite(seconds) || Math.abs(Date.now() / 1000 - seconds) > 300) return false;
    const prefix = new TextEncoder().encode(timestamp + ".");
    const signed = new Uint8Array(prefix.length + raw.length);
    signed.set(prefix, 0);
    signed.set(raw, prefix.length);
    const expected = await hmacSha512(webhookSecret, signed);
    return signatures.some((candidate) => /^[0-9a-f]{128}$/i.test(candidate) && constantTimeEqual(expected, candidate.toLowerCase()));
  }

  const legacy = req.headers.get("x-paystack-signature");
  if (!legacy || !/^[0-9a-f]{128}$/i.test(legacy)) return false;
  for (const secretKey of secretKeys) {
    const expected = await hmacSha512(secretKey, raw);
    if (constantTimeEqual(expected, legacy.toLowerCase())) return true;
  }
  return false;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok");
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });

  try {
    const liveSecret = Deno.env.get("PAYSTACK_SECRET_KEY");
    const testSecret = Deno.env.get("PAYSTACK_TEST_SECRET_KEY");
    const url = Deno.env.get("SUPABASE_URL");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if ((!liveSecret && !testSecret) || !url || !serviceKey) return new Response("Server is not configured", { status: 500 });

    const raw = new Uint8Array(await req.arrayBuffer());
    const signatureSecrets = [testSecret, liveSecret].filter((value): value is string => Boolean(value));
    if (!await validSignature(req, raw, signatureSecrets)) return new Response("Invalid Paystack signature", { status: 401 });

    const event = JSON.parse(new TextDecoder().decode(raw));
    const admin = createClient(url, serviceKey);
    const eventName = String(event?.event || "");
    if (eventName.startsWith("refund.")) {
      const refund = event?.data || {};
      let refundReference = String(refund.reference || refund.refund_reference || "");
      const statusMap = {
        "refund.pending":"pending",
        "refund.processing":"processing",
        "refund.needs-attention":"needs-attention",
        "refund.failed":"failed",
        "refund.processed":"processed"
      };
      const refundStatus = statusMap[eventName];
      if (refundStatus) {
        let settled = false;
        if (refundReference) {
          const { data, error } = await admin.rpc("settle_customer_wallet_topup_refund", {
            p_refund_reference: refundReference, p_status: refundStatus,
            p_provider_refund_id: String(refund.id || ""),
            p_provider_refund_reference: refundReference,
            p_provider_note: "Paystack webhook: " + eventName
          });
          if (error) throw error;
          settled = data === true;
        }
        // Paystack can send refund_reference=null. Match the one active refund on the original top-up transaction.
        if (!settled && refund.transaction_reference) {
          const { data: topup, error: topupError } = await admin.from("customer_wallet_topups")
            .select("id").eq("reference", String(refund.transaction_reference)).maybeSingle();
          if (topupError) throw topupError;
          if (topup) {
            let candidateQuery = admin.from("customer_wallet_topup_refunds").select("refund_reference")
              .eq("topup_id", topup.id).in("status", ["pending","processing","needs-attention"])
              .order("created_at", { ascending: false }).limit(1);
            const amountNaira = Number(refund.amount) / 100;
            if (Number.isFinite(amountNaira) && amountNaira > 0) candidateQuery = candidateQuery.eq("amount", amountNaira);
            const { data: candidate, error: candidateError } = await candidateQuery.maybeSingle();
            if (candidateError) throw candidateError;
            if (candidate?.refund_reference) {
              refundReference = candidate.refund_reference;
              const { error } = await admin.rpc("settle_customer_wallet_topup_refund", {
                p_refund_reference: refundReference, p_status: refundStatus,
                p_provider_refund_id: String(refund.id || ""),
                p_provider_refund_reference: String(refund.refund_reference || ""),
                p_provider_note: "Paystack webhook: " + eventName
              });
              if (error) throw error;
            }
          }
        }
      }
      return new Response("Refund event processed", { status: 200 });
    }
    if (eventName !== "charge.success") return new Response("Event acknowledged", { status: 200 });

    const reference = event?.data?.reference;
    if (typeof reference !== "string" || !reference || reference.length > 120) {
      return new Response("Invalid payment reference", { status: 400 });
    }

    const walletTopupId = event?.data?.metadata?.wallet_topup_id;
    if (event?.data?.metadata?.purpose === "zenzora_wallet_topup" && typeof walletTopupId === "string") {
      const { data: topup, error: topupError } = await admin.from("customer_wallet_topups").select("id,user_id,amount,status,reference").eq("id", walletTopupId).eq("reference", reference).maybeSingle();
      if (topupError) throw topupError;
      if (!topup) return new Response("Wallet top-up not found", { status: 200 });
      if (topup.status === "paid") return new Response("Wallet top-up already processed", { status: 200 });
      if (!liveSecret) return new Response("Live wallet payments are not configured", { status: 503 });
      const verifyResponse = await fetch("https://api.paystack.co/transaction/verify/" + encodeURIComponent(reference), { headers: { Authorization: "Bearer " + liveSecret } });
      const verified = await verifyResponse.json(); const tx = verified?.data;
      if (!verifyResponse.ok || !verified?.status || tx?.status !== "success" || tx?.reference !== reference ||
          tx?.amount !== Math.round(Number(topup.amount) * 100) || tx?.currency !== "NGN" ||
          tx?.metadata?.wallet_topup_id !== topup.id || tx?.metadata?.customer_id !== topup.user_id) {
        return new Response("Wallet payment not verified", { status: 200 });
      }
      const { error: creditError } = await admin.rpc("credit_customer_wallet", {
        p_user_id: topup.user_id, p_amount: topup.amount, p_reference: "PAYSTACK:" + reference,
        p_description: "Paystack wallet top-up", p_metadata: { topup_id: topup.id, paystack_reference: reference }
      });
      if (creditError) throw creditError;
      const { error: updateTopupError } = await admin.from("customer_wallet_topups").update({
        status: "paid", paid_at: new Date().toISOString(), paystack_transaction_id: String(tx.id || ""),
        payment_channel: String(tx.channel || ""), payment_bank: String(tx.authorization?.bank || "")
      }).eq("id", topup.id).eq("status", "pending");
      if (updateTopupError) throw updateTopupError;
      return new Response("Wallet top-up processed", { status: 200 });
    }
    const { data: order, error: orderError } = await admin.from("orders")
      .select("id,customer_id,total,delivery_fee,discount_amount,status,payment_status,payment_reference,customer_payment_method")
      .eq("payment_reference", reference)
      .maybeSingle();
    if (orderError) throw orderError;
    if (!order) return new Response("No matching order", { status: 200 });
    if (order.payment_status === "paid") return new Response("Already processed", { status: 200 });
    if (order.customer_payment_method !== "paystack" || order.status !== "awaiting_payment") {
      return new Response("Order is not awaiting payment", { status: 200 });
    }

    // Customer food orders are intentionally verified only against Paystack Test Mode.
    if (!testSecret) return new Response("Paystack customer test mode is not configured", { status: 503 });
    const response = await fetch("https://api.paystack.co/transaction/verify/" + encodeURIComponent(reference), {
      headers: { Authorization: "Bearer " + testSecret },
    });
    const verified = await response.json();
    const tx = verified?.data;
    const expectedAmount = Math.round((Number(order.total) - Number(order.discount_amount || 0) + Number(order.delivery_fee)) * 100);
    if (!response.ok || !verified?.status || tx?.status !== "success" ||
        tx?.reference !== reference || tx?.amount !== expectedAmount ||
        tx?.currency !== "NGN" || tx?.metadata?.order_id !== order.id) {
      console.warn("Paystack webhook received but transaction verification did not match order", reference);
      return new Response("Payment not verified", { status: 200 });
    }

    const { error: updateError } = await admin.from("orders").update({
      payment_status: "paid",
      payment_paid_at: new Date().toISOString(),
      status: "new",
    }).eq("id", order.id).eq("payment_reference", reference).eq("payment_status", "pending");
    if (updateError) throw updateError;
    return new Response("Payment processed", { status: 200 });
  } catch (error) {
    console.error("paystack-webhook error", error);
    return new Response("Webhook processing failed", { status: 500 });
  }
});