import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const cors = {"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json"};
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:cors});
async function geocode(address:string){
 const q=address.trim()+", Nigeria";
 const response=await fetch("https://nominatim.openstreetmap.org/search?format=jsonv2&limit=1&q="+encodeURIComponent(q),{headers:{"User-Agent":"ZenzoraRideBooking/1.0 (customer ride quote)"}});
 if(!response.ok)throw new Error("Map search is temporarily unavailable. Please try again.");
 const rows=await response.json();
 if(!Array.isArray(rows)||!rows[0])throw new Error("We could not find one of those locations. Add the area and a nearby landmark.");
 return {lat:Number(rows[0].lat),lng:Number(rows[0].lon)};
}
async function routeFor(pickup:string,destination:string,pickupLat?:number,pickupLng?:number,destinationLat?:number,destinationLng?:number){
 const valid=(lat:number|undefined,lng:number|undefined)=>Number.isFinite(lat)&&Number.isFinite(lng)&&Math.abs(Number(lat))<=90&&Math.abs(Number(lng))<=180&&(Number(lat)!==0||Number(lng)!==0);
 if((!valid(pickupLat,pickupLng)&&pickup.length<4)||(!valid(destinationLat,destinationLng)&&destination.length<4))throw new Error("Choose both locations on the map or enter fuller addresses.");
 const a=valid(pickupLat,pickupLng)?{lat:Number(pickupLat),lng:Number(pickupLng)}:await geocode(pickup);
 if(!valid(pickupLat,pickupLng))await new Promise(resolve=>setTimeout(resolve,1100));
 const b=valid(destinationLat,destinationLng)?{lat:Number(destinationLat),lng:Number(destinationLng)}:await geocode(destination);
 const response=await fetch(`https://router.project-osrm.org/route/v1/driving/${a.lng},${a.lat};${b.lng},${b.lat}?overview=false&steps=false`);
 if(!response.ok)throw new Error("We could not calculate this route. Please try again.");
 const data=await response.json(),route=data?.routes?.[0];
 if(!route||!Number.isFinite(route.distance)||!Number.isFinite(route.duration))throw new Error("No driving route was found between those locations.");
 return {pickup:a,destination:b,distance_km:Math.round(route.distance/10)/100,duration_minutes:Math.max(1,Math.ceil(route.duration/60))};
}
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return json({error:"Method not allowed."},405);
 try{
  const url=Deno.env.get("SUPABASE_URL")!,anon=Deno.env.get("SUPABASE_ANON_KEY")!,service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const authorization=req.headers.get("Authorization");if(!authorization)return json({error:"Please sign in to book a ride."},401);
  const userDb=createClient(url,anon,{global:{headers:{Authorization:authorization}},auth:{persistSession:false,autoRefreshToken:false}});
  const adminDb=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:userData,error:userError}=await userDb.auth.getUser();if(userError||!userData.user)return json({error:"Your session has expired. Please sign in again."},401);
  const body=await req.json(),action=String(body.action||"");
  if(!["quote","create"].includes(action))return json({error:"Invalid ride action."},400);
  const pickupAddress=String(body.pickup_address||"").trim(),destinationAddress=String(body.destination_address||"").trim();
  const route=await routeFor(pickupAddress,destinationAddress,body.pickup_lat==null?undefined:Number(body.pickup_lat),body.pickup_lng==null?undefined:Number(body.pickup_lng),body.destination_lat==null?undefined:Number(body.destination_lat),body.destination_lng==null?undefined:Number(body.destination_lng));
  const {data:rows,error:settingsError}=await adminDb.from("platform_settings").select("key,value").in("key",["ride_base_fare","ride_per_km","ride_per_minute","ride_minimum_fare","ride_commission_rate"]);
  if(settingsError)throw new Error("Ride prices are temporarily unavailable.");
  const settings=Object.fromEntries((rows||[]).map((x:any)=>[x.key,Number(x.value)]));
  const base=Number.isFinite(settings.ride_base_fare)?settings.ride_base_fare:2000;
  const perKm=Number.isFinite(settings.ride_per_km)?settings.ride_per_km:180;
  const perMinute=Number.isFinite(settings.ride_per_minute)?settings.ride_per_minute:40;
  const minimum=Number.isFinite(settings.ride_minimum_fare)?settings.ride_minimum_fare:2000;
  const rate=Number.isFinite(settings.ride_commission_rate)?settings.ride_commission_rate:10;
  const distanceCharge=Math.round(route.distance_km*perKm),timeCharge=Math.round(route.duration_minutes*perMinute);
  const calculated=base+distanceCharge+timeCharge;
  const fare=Math.max(minimum,Math.round(calculated));
  const commission=Math.round(fare*rate)/100;
  const quote={estimated_fare:fare,base_fare:base,distance_charge:distanceCharge,time_charge:timeCharge,minimum_fare_adjustment:Math.max(0,minimum-calculated),distance_km:route.distance_km,estimated_duration_minutes:route.duration_minutes,platform_commission:Math.round(commission*100)/100,driver_earnings:Math.round((fare-commission)*100)/100,commission_rate:rate};
  if(action==="quote")return json({success:true,...quote});
  const phone=String(body.customer_phone||"").trim(),passengers=Math.min(4,Math.max(1,Number(body.passenger_count)||1));
  const paymentMethod=String(body.payment_method||"cash");
  if(!["cash","paystack","wallet"].includes(paymentMethod))return json({error:"Choose cash, Paystack or Zenzora Wallet."},400);
  if(phone.length<7)return json({error:"Add a valid phone number in your profile before booking."},400);
  const paymentStatus=paymentMethod==="cash"?"cash_on_arrival":"pending";
  const {data:created,error:insertError}=await userDb.from("ride_requests").insert({customer_user_id:userData.user.id,customer_phone:phone,pickup_address:pickupAddress,destination_address:destinationAddress,passenger_count:passengers,status:"SEARCHING",driver_user_id:null,pickup_lat:route.pickup.lat,pickup_lng:route.pickup.lng,destination_lat:route.destination.lat,destination_lng:route.destination.lng,distance_km:route.distance_km,estimated_duration_minutes:route.duration_minutes,estimated_fare:quote.estimated_fare,payment_method:paymentMethod,payment_status:paymentStatus}).select("id").single();
  if(insertError)throw new Error(insertError.message);
  if(paymentMethod==="wallet"){
    const {data:walletResult,error:walletError}=await userDb.rpc("pay_ride_with_wallet",{p_ride_request_id:created.id});
    if(walletError||!walletResult?.success){await userDb.from("ride_requests").delete().eq("id",created.id).eq("customer_user_id",userData.user.id);throw new Error(walletResult?.message||walletError?.message||"Wallet payment failed.");}
  }
  return json({success:true,ride_request_id:created.id,payment_method:paymentMethod,payment_status:paymentMethod==="wallet"?"paid":paymentStatus,...quote});
 }catch(error){return json({error:error instanceof Error?error.message:"Ride booking failed. Please try again."},400);}
});