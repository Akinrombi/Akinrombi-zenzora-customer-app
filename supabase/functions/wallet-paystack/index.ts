import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"https://zenzora-customer.onrender.com","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json"};
const reply=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:cors});
const refundStates=["pending","processing","needs-attention","processed"];
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return reply({error:"Method not allowed"},405);
 try{
  const authHeader=req.headers.get("Authorization");
  if(!authHeader?.startsWith("Bearer "))return reply({error:"Sign in is required."},401);
  const url=Deno.env.get("SUPABASE_URL")!,anon=Deno.env.get("SUPABASE_ANON_KEY")!,service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,secret=Deno.env.get("PAYSTACK_TEST_SECRET_KEY");
  if(!secret)throw new Error("Paystack is not configured on the server.");
  const userClient=createClient(url,anon,{global:{headers:{Authorization:authHeader}}});
  const accessToken=authHeader.slice("Bearer ".length).trim();
  const {data:auth,error:authError}=await userClient.auth.getUser(accessToken);
  if(authError||!auth.user)return reply({error:"Your session is invalid."},401);
  const admin=createClient(url,service),body=await req.json(),action=body.action;

  if(action==="initialize"){
   const amount=Number(body.amount);if(!Number.isSafeInteger(amount)||amount<500||amount>500000)return reply({error:"Enter an amount from ₦500 to ₦500,000."},400);
   const reference="ZW_"+crypto.randomUUID().replaceAll("-","").toUpperCase();
   const {data:topup,error:insertError}=await admin.from("customer_wallet_topups").insert({user_id:auth.user.id,amount,reference,status:"pending"}).select("id").single();
   if(insertError||!topup)throw insertError||new Error("Could not create wallet top-up.");
   const response=await fetch("https://api.paystack.co/transaction/initialize",{method:"POST",headers:{Authorization:"Bearer "+secret,"Content-Type":"application/json"},body:JSON.stringify({
    email:auth.user.email,amount:amount*100,currency:"NGN",reference,callback_url:body.platform==="native"?"zenzora://payment/callback?type=wallet":(Deno.env.get("CUSTOMER_APP_URL")||"https://zenzora-customer.onrender.com")+"/?wallet_reference="+encodeURIComponent(reference),
    metadata:{purpose:"zenzora_wallet_topup",wallet_topup_id:topup.id,customer_id:auth.user.id}
   })});
   const result=await response.json();if(!response.ok||!result.status||!result.data?.authorization_url){await admin.from("customer_wallet_topups").update({status:"failed"}).eq("id",topup.id);return reply({error:result.message||"Could not start Paystack payment."},502);}
   return reply({authorization_url:result.data.authorization_url,reference});
  }

  if(action==="verify"){
   const reference=String(body.reference||"");if(!reference||reference.length>120)return reply({error:"A valid payment reference is required."},400);
   const {data:topup,error}=await admin.from("customer_wallet_topups").select("id,user_id,amount,status,reference").eq("reference",reference).eq("user_id",auth.user.id).maybeSingle();
   if(error||!topup)return reply({error:"Wallet top-up not found."},404);
   if(topup.status==="paid"){const {data:wallet}=await admin.from("customer_wallets").select("balance").eq("user_id",auth.user.id).maybeSingle();return reply({success:true,balance:Number(wallet?.balance||0)});}
   const response=await fetch("https://api.paystack.co/transaction/verify/"+encodeURIComponent(reference),{headers:{Authorization:"Bearer "+secret}});
   const verified=await response.json(),tx=verified?.data;
   if(!response.ok||!verified?.status||tx?.status!=="success"||tx?.reference!==reference||tx?.amount!==Math.round(Number(topup.amount)*100)||tx?.currency!=="NGN"||tx?.metadata?.wallet_topup_id!==topup.id||tx?.metadata?.customer_id!==auth.user.id)return reply({error:"Payment is not confirmed yet. If you were charged, keep the reference and contact support."},402);
   const {data:balance,error:creditError}=await admin.rpc("credit_customer_wallet",{p_user_id:auth.user.id,p_amount:topup.amount,p_reference:"PAYSTACK:"+reference,p_description:"Paystack wallet top-up",p_metadata:{topup_id:topup.id,paystack_reference:reference}});
   if(creditError)throw creditError;
   const {error:updateError}=await admin.from("customer_wallet_topups").update({status:"paid",paid_at:new Date().toISOString(),paystack_transaction_id:String(tx.id||""),payment_channel:String(tx.channel||""),payment_bank:String(tx.authorization?.bank||"")}).eq("id",topup.id).eq("status","pending");
   if(updateError)throw updateError;
   return reply({success:true,balance:Number(balance||0)});
  }

  if(action==="refund_options"){
   const [{data:topups,error:topupError},{data:refunds,error:refundError},{data:wallet,error:walletError},{data:transactions,error:txError}]=await Promise.all([
    admin.from("customer_wallet_topups").select("id,amount,reference,paid_at,payment_channel,payment_bank,paystack_transaction_id").eq("user_id",auth.user.id).eq("status","paid").not("paystack_transaction_id","is",null).order("paid_at",{ascending:true}),
    admin.from("customer_wallet_topup_refunds").select("topup_id,amount,status,refund_reference,provider_refund_reference,created_at").eq("user_id",auth.user.id).order("created_at",{ascending:false}),
    admin.from("customer_wallets").select("balance").eq("user_id",auth.user.id).maybeSingle(),
    admin.from("customer_wallet_transactions").select("transaction_type,amount,reference").eq("user_id",auth.user.id).eq("transaction_type","debit")
   ]);
   if(topupError||refundError||walletError||txError)throw topupError||refundError||walletError||txError;
   for(const pending of (refunds||[]).filter((x:any)=>["pending","processing","needs-attention"].includes(x.status))){
    try{
     const lookup=await fetch("https://api.paystack.co/refund?reference="+encodeURIComponent(pending.refund_reference),{headers:{Authorization:"Bearer "+secret}});
     const lookupBody=await lookup.json();
     const found=Array.isArray(lookupBody?.data)?lookupBody.data.find((x:any)=>x.reference===pending.refund_reference):lookupBody?.data;
     if(lookup.ok&&lookupBody?.status&&found){
      const ps=String(found.status||pending.status);
      const mapped=ps==="processed"?"processed":ps==="failed"?"failed":ps==="needs-attention"?"needs-attention":ps==="processing"?"processing":"pending";
      if(mapped!==pending.status)await admin.rpc("settle_customer_wallet_topup_refund",{p_refund_reference:pending.refund_reference,p_status:mapped,p_provider_refund_id:String(found.id||""),p_provider_refund_reference:String(found.reference||""),p_provider_note:"Paystack status checked from Wallet"});
     }
    }catch(checkError){console.warn("Could not refresh Paystack refund status",pending.refund_reference,checkError);}
   }
   const {data:latestRefunds,error:latestRefundError}=await admin.from("customer_wallet_topup_refunds").select("topup_id,amount,status,refund_reference,provider_refund_reference,created_at").eq("user_id",auth.user.id).order("created_at",{ascending:false});
   if(latestRefundError)throw latestRefundError;
   const currentRefunds=latestRefunds||[];
   const {data:walletAfterRefresh}=await admin.from("customer_wallets").select("balance").eq("user_id",auth.user.id).maybeSingle();
   const balance=Number(walletAfterRefresh?.balance??wallet?.balance??0);
   const spent=(transactions||[]).filter((x:any)=>!String(x.reference||"").startsWith("WALLET-REFUND-RESERVE:")).reduce((sum:number,x:any)=>sum+Number(x.amount||0),0);
   let priorTopups=0;
   const rows=(topups||[]).map((t:any)=>{
    const usedHere=Math.max(0,spent-priorTopups);
    const priorRefunds=currentRefunds.filter((r:any)=>r.topup_id===t.id&&refundStates.includes(r.status)).reduce((s:number,r:any)=>s+Number(r.amount||0),0);
    const available=Math.max(0,Math.min(Number(t.amount)-usedHere-priorRefunds,balance));
    priorTopups+=Number(t.amount||0);
    return {...t,refunded_amount:priorRefunds,available_amount:available};
   }).filter((t:any)=>t.available_amount>0);
   return reply({success:true,balance,topups:rows,refunds:currentRefunds});
  }

  if(action==="request_refund"){
   const topupId=String(body.topup_id||"");
   const amount=Number(body.amount);
   const reason=String(body.reason||"Customer requested refund to original payment method").trim().slice(0,240);
   if(!topupId||!Number.isSafeInteger(amount)||amount<1||amount>500000)return reply({error:"Enter a valid whole-naira refund amount."},400);
   if(reason.length<4)return reply({error:"Please enter a short refund reason."},400);
   const {data:topup,error:topupError}=await admin.from("customer_wallet_topups").select("id,user_id,amount,reference,paystack_transaction_id,status").eq("id",topupId).eq("user_id",auth.user.id).maybeSingle();
   if(topupError||!topup||topup.status!=="paid"||!topup.paystack_transaction_id)return reply({error:"This top-up cannot be refunded to its original payment source."},400);
   const refundReference="ZWR_"+crypto.randomUUID().replaceAll("-","").toUpperCase();
   const {data:reserved,error:reserveError}=await admin.rpc("reserve_customer_wallet_topup_refund",{p_user_id:auth.user.id,p_topup_id:topupId,p_amount:amount,p_reason:reason,p_refund_reference:refundReference});
   if(reserveError)return reply({error:reserveError.message||"Could not reserve the refund amount."},400);
   let response:Response;
   try{
    response=await fetch("https://api.paystack.co/refund",{method:"POST",headers:{Authorization:"Bearer "+secret,"Content-Type":"application/json"},body:JSON.stringify({
     transaction:topup.paystack_transaction_id,amount:amount*100,currency:"NGN",customer_note:reason,
     merchant_note:"ZENZORA customer wallet top-up refund "+refundReference,reference:refundReference
    })});
   }catch(networkError){
    // The request may have reached Paystack. Keep funds reserved and require status reconciliation rather than risking a duplicate refund.
    console.error("Paystack refund request outcome is unknown",refundReference,networkError);
    return reply({success:true,status:"pending",amount,balance:reserved.balance,refund_reference:refundReference,message:"Your refund request was sent for confirmation. The amount is reserved while Paystack confirms its status."});
   }
   const result=await response.json();
   if(!response.ok||!result?.status||!result?.data){
    await admin.rpc("settle_customer_wallet_topup_refund",{p_refund_reference:refundReference,p_status:"failed",p_provider_note:String(result?.message||"Paystack rejected the refund request").slice(0,500)});
    return reply({error:result?.message||"Paystack could not accept this refund. Your wallet balance has been restored."},502);
   }
   const providerStatus=String(result.data.status||"pending");
   const status=providerStatus==="processed"?"processed":providerStatus==="failed"?"failed":providerStatus==="needs-attention"?"needs-attention":providerStatus==="pending"?"pending":"processing";
   const {error:settleError}=await admin.rpc("settle_customer_wallet_topup_refund",{
    p_refund_reference:refundReference,p_status:status,p_provider_refund_id:String(result.data.id||""),
    p_provider_refund_reference:String(result.data.reference||""),p_provider_note:String(result.message||"Refund accepted by Paystack").slice(0,500)
   });
   if(settleError)throw settleError;
   const {data:walletAfter}=await admin.from("customer_wallets").select("balance").eq("user_id",auth.user.id).maybeSingle();
   return reply({success:true,status,amount,balance:Number(walletAfter?.balance??reserved.balance),refund_reference:refundReference,message:status==="processed"?"Paystack has processed your refund. Bank processing may take additional business days.":"Paystack has accepted your refund request. We will update the status when the bank processes it."});
  }
  return reply({error:"Unsupported wallet action."},400);
 }catch(error){console.error("wallet-paystack error",error);return reply({error:error instanceof Error?error.message:"Wallet payment failed."},500);}
});