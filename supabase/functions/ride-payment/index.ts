import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"https://zenzora-customer.onrender.com","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json"};
const reply=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:cors});
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return reply({error:"Method not allowed."},405);
 try{
  const authHeader=req.headers.get("Authorization");
  if(!authHeader?.startsWith("Bearer "))return reply({error:"Sign in is required."},401);
  const url=Deno.env.get("SUPABASE_URL")!,anon=Deno.env.get("SUPABASE_ANON_KEY")!,service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,secret=Deno.env.get("PAYSTACK_TEST_SECRET_KEY");
  if(!secret)throw new Error("Paystack is not configured on the server.");
  const userDb=createClient(url,anon,{global:{headers:{Authorization:authHeader}},auth:{persistSession:false,autoRefreshToken:false}});
  const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:auth,error:authError}=await userDb.auth.getUser();
  if(authError||!auth.user)return reply({error:"Your session is invalid. Please sign in again."},401);
  const body=await req.json(),action=String(body.action||""),rideId=String(body.ride_request_id||"");
  if(!rideId)return reply({error:"Ride request ID is required."},400);
  const {data:ride,error:rideError}=await admin.from("ride_requests").select("id,customer_user_id,estimated_fare,status,driver_user_id,payment_method,payment_status,payment_reference").eq("id",rideId).eq("customer_user_id",auth.user.id).maybeSingle();
  if(rideError||!ride)return reply({error:"Ride request not found."},404);
  if(action==="initialize"){
   if(ride.payment_status==="paid")return reply({success:true,already_paid:true});
   if(ride.payment_status!=="pending"||ride.payment_method!=="paystack"||ride.driver_user_id)return reply({error:"This ride is not awaiting Paystack payment."},409);
   const reference="ZR_"+crypto.randomUUID().replaceAll("-","").toUpperCase();
   const {error:updateError}=await admin.from("ride_requests").update({payment_reference:reference}).eq("id",ride.id).eq("payment_status","pending");
   if(updateError)throw updateError;
   const amount=Math.round(Number(ride.estimated_fare)*100);
   if(!Number.isSafeInteger(amount)||amount<100)throw new Error("Invalid ride amount.");
   const callback=body.platform==="native"?"zenzora://payment/callback?type=ride&ride_id="+encodeURIComponent(ride.id):(Deno.env.get("CUSTOMER_APP_URL")||"https://zenzora-customer.onrender.com")+"/?ride_reference="+encodeURIComponent(reference)+"&ride_id="+encodeURIComponent(ride.id);
   const response=await fetch("https://api.paystack.co/transaction/initialize",{method:"POST",headers:{Authorization:"Bearer "+secret,"Content-Type":"application/json"},body:JSON.stringify({email:auth.user.email,amount,currency:"NGN",reference,callback_url:callback,metadata:{purpose:"zenzora_ride_payment",ride_request_id:ride.id,customer_id:auth.user.id}})});
   const result=await response.json();
   if(!response.ok||!result.status||!result.data?.authorization_url){await admin.from("ride_requests").update({payment_status:"failed"}).eq("id",ride.id).eq("payment_reference",reference);return reply({error:result.message||"Could not start Paystack payment."},502);}
   return reply({success:true,authorization_url:result.data.authorization_url,reference});
  }
  if(action==="verify"){
   const reference=String(body.reference||"");
   if(!reference||reference.length>120||reference!==ride.payment_reference)return reply({error:"Payment reference does not match this ride."},400);
   if(ride.payment_status==="paid")return reply({success:true,ride_request_id:ride.id});
   if(ride.payment_status!=="pending"||ride.payment_method!=="paystack")return reply({error:"This ride is not awaiting payment."},409);
   const response=await fetch("https://api.paystack.co/transaction/verify/"+encodeURIComponent(reference),{headers:{Authorization:"Bearer "+secret}});
   const verified=await response.json(),tx=verified?.data;
   if(!response.ok||!verified?.status||tx?.status!=="success"||tx?.reference!==reference||tx?.amount!==Math.round(Number(ride.estimated_fare)*100)||tx?.currency!=="NGN"||tx?.metadata?.purpose!=="zenzora_ride_payment"||tx?.metadata?.ride_request_id!==ride.id||tx?.metadata?.customer_id!==auth.user.id)
    return reply({error:"Payment has not been confirmed. If you were charged, keep your payment reference and contact Zenzora support."},402);
   const {data:updated,error:updateError}=await admin.from("ride_requests").update({payment_status:"paid",payment_paid_at:new Date().toISOString()}).eq("id",ride.id).eq("customer_user_id",auth.user.id).eq("payment_status","pending").eq("payment_reference",reference).select("id").maybeSingle();
   if(updateError)throw updateError;
   if(!updated)return reply({error:"We could not confirm this payment update. Refresh your ride activity."},409);
   return reply({success:true,ride_request_id:ride.id});
  }
  return reply({error:"Unsupported ride payment action."},400);
 }catch(error){console.error("ride-payment error",error);return reply({error:error instanceof Error?error.message:"Ride payment failed."},500);}
});