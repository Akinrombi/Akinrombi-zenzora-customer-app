import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const corsHeaders={"Access-Control-Allow-Origin":"https://zenzora-customer.onrender.com","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json"};
const reply=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:corsHeaders});
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:corsHeaders});
 if(req.method!=="POST")return reply({error:"Method not allowed"},405);
 try{
  const authHeader=req.headers.get("Authorization");if(!authHeader?.startsWith("Bearer "))return reply({error:"Sign in is required."},401);
  const url=Deno.env.get("SUPABASE_URL")!,anonKey=Deno.env.get("SUPABASE_ANON_KEY")!,serviceKey=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const userClient=createClient(url,anonKey,{global:{headers:{Authorization:authHeader}}});
  const {data:auth,error:authError}=await userClient.auth.getUser();if(authError||!auth.user)return reply({error:"Your session is invalid. Please sign in again."},401);
  const body=await req.json();const {action="create",vendor_id,items,delivery_address,customer_name,customer_phone,notes,payment_method,delivery_lat,delivery_lng,promo_code}=body;
  if(typeof vendor_id!=="string"||!Number.isFinite(delivery_lat)||!Number.isFinite(delivery_lng)||Math.abs(delivery_lat)>90||Math.abs(delivery_lng)>180)return reply({error:"Choose a valid delivery point on the map."},400);
  const admin=createClient(url,serviceKey);
  const {data:vendor,error:vendorError}=await admin.from("customer_vendors").select("id,lat,lng,latitude,longitude,is_open,accepting_orders").eq("id",vendor_id).maybeSingle();
  if(vendorError||!vendor||vendor.is_open!==true||vendor.accepting_orders!==true)return reply({error:"This vendor is unavailable or has not enabled orders."},409);
  const vendorLat=Number(vendor.lat??vendor.latitude),vendorLng=Number(vendor.lng??vendor.longitude);
  if(!Number.isFinite(vendorLat)||!Number.isFinite(vendorLng)||Math.abs(vendorLat)>90||Math.abs(vendorLng)>180||(vendorLat===0&&vendorLng===0))return reply({error:"This store has no verified map location yet. Please contact the vendor."},422);
  const routeUrl=`https://router.project-osrm.org/route/v1/driving/${vendorLng},${vendorLat};${delivery_lng},${delivery_lat}?overview=false&alternatives=false&steps=false`;
  const routeResponse=await fetch(routeUrl,{headers:{"User-Agent":"ZenzoraCustomerApp/1.0"}});if(!routeResponse.ok)throw new Error("The route service is temporarily unavailable. Please try again.");
  const route=await routeResponse.json();const meters=Number(route?.routes?.[0]?.distance);
  if(route.code!=="Ok"||!Number.isFinite(meters)||meters<0)return reply({error:"We could not find a driving route to that pin. Move the pin or choose a nearby delivery point."},422);
  const distanceKm=meters/1000;if(distanceKm>250)return reply({error:"This delivery location is outside the current delivery range."},422);
  let deliveryFee=1000+Math.max(0,Math.ceil(distanceKm)-1)*200;
  const {data:plusMember}=await admin.from('customer_plus_subscriptions').select('id').eq('user_id',auth.user.id).eq('status','active').gt('ends_at',new Date().toISOString()).limit(1).maybeSingle();
  if(plusMember)deliveryFee=Math.round(deliveryFee*0.80);
  const {data:loyaltyRows}=await admin.from('customer_loyalty_ledger').select('spend_amount').eq('customer_id',auth.user.id);
  const lifetimeSpend=(loyaltyRows||[]).reduce((sum:any,row:any)=>sum+Number(row.spend_amount||0),0);
  if(lifetimeSpend>=500000){
   const monthStart=new Date();monthStart.setDate(1);monthStart.setHours(0,0,0,0);
   const {data:deliveryUses}=await admin.from('customer_prime_delivery_uses').select('order_id').eq('customer_id',auth.user.id).gte('created_at',monthStart.toISOString());
   const orderIds=(deliveryUses||[]).map((row:any)=>row.order_id);
   let activeUses:any[]=[];
   if(orderIds.length){const {data:usedOrders}=await admin.from('orders').select('id,status').in('id',orderIds);activeUses=(usedOrders||[]).filter((row:any)=>String(row.status).toLowerCase()!=='cancelled');}
   if(activeUses.length===0)deliveryFee=0;
  }
  if(action==="quote")return reply({distance_km:Number(distanceKm.toFixed(2)),delivery_fee:deliveryFee});
  if(action!=="create")return reply({error:"Unsupported request."},400);
  if(!Array.isArray(items)||!items.length||typeof delivery_address!=="string"||!delivery_address.trim()||typeof customer_name!=="string"||!customer_name.trim()||typeof customer_phone!=="string"||!customer_phone.trim()||!["pay_on_delivery","paystack","wallet"].includes(payment_method))return reply({error:"Please complete your order details."},400);
  const {data:orderId,error:orderError}=await admin.rpc("create_customer_order_v2",{
   p_vendor_id:vendor_id,p_items:items,p_delivery_address:delivery_address.trim(),p_customer_name:customer_name.trim(),p_customer_phone:customer_phone.trim(),
   p_notes:notes||null,p_payment_method:payment_method,p_delivery_distance_km:distanceKm,p_delivery_lat:delivery_lat,p_delivery_lng:delivery_lng,p_customer_id:auth.user.id,p_promo_code:promo_code||null
  });
  if(orderError||!orderId){console.error("create_customer_order_v2 failed",orderError);return reply({error:orderError?.message||"Could not create your order."},400);}
  return reply({order_id:orderId,distance_km:Number(distanceKm.toFixed(2)),delivery_fee:deliveryFee});
 }catch(error){console.error("create-customer-order error",error);return reply({error:error instanceof Error?error.message:"Unexpected checkout error."},500);}
});