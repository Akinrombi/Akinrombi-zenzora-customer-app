import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"https://zenzora-customer.onrender.com","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json"};
const reply=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:cors});
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});if(req.method!=="POST")return reply({error:"Method not allowed"},405);
 try{
  const authHeader=req.headers.get("Authorization");if(!authHeader?.startsWith("Bearer "))return reply({error:"Sign in is required."},401);
  const url=Deno.env.get("SUPABASE_URL")!,anon=Deno.env.get("SUPABASE_ANON_KEY")!,service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const userClient=createClient(url,anon,{global:{headers:{Authorization:authHeader}}});const {data:auth,error:authError}=await userClient.auth.getUser();if(authError||!auth.user)return reply({error:"Invalid session."},401);
  const body=await req.json(),code=String(body.code||"").trim().toUpperCase(),items=body.items;
  if(!code||!Array.isArray(items)||!items.length)return reply({error:"Enter a promo code and add items first."},400);
  const admin=createClient(url,service),ids=items.map((x:any)=>String(x.menu_item_id||""));
  if(ids.some((x:string)=>!x))return reply({error:"Invalid basket."},400);
  const {data:menu,error:menuError}=await admin.from("menu_items").select("id,price,in_stock").in("id",ids);
  if(menuError)throw menuError;if(!menu||menu.length!==ids.length||menu.some((m:any)=>!m.in_stock))return reply({error:"Some basket items are unavailable."},409);
  const prices=new Map(menu.map((m:any)=>[m.id,Number(m.price)]));let subtotal=0;
  for(const item of items){const qty=Number(item.quantity),price=prices.get(String(item.menu_item_id));if(!Number.isInteger(qty)||qty<1||qty>30||price===undefined)return reply({error:"Invalid basket quantity."},400);subtotal+=price*qty;}
  const {data:promo,error}=await admin.from("promo_codes").select("*").eq("code",code).eq("is_active",true).maybeSingle();
  if(error)throw error;if(!promo||new Date(promo.starts_at)>new Date()||(promo.expires_at&&new Date(promo.expires_at)<new Date()))return reply({error:"This promo code is invalid or has expired."},404);
  if(subtotal<Number(promo.min_order_amount))return reply({error:"Your item subtotal does not meet this promo minimum."},400);
  if(promo.max_uses!==null){const {count}=await admin.from("promo_redemptions").select("*",{count:"exact",head:true}).eq("promo_code_id",promo.id);if((count||0)>=promo.max_uses)return reply({error:"This promo code has reached its usage limit."},409);}
  const {count:used}=await admin.from("promo_redemptions").select("*",{count:"exact",head:true}).eq("promo_code_id",promo.id).eq("customer_id",auth.user.id);
  if((used||0)>=promo.max_uses_per_customer)return reply({error:"You have already used this promo code."},409);
  let discount=promo.discount_type==="percent"?subtotal*Number(promo.discount_value)/100:Number(promo.discount_value);
  if(promo.max_discount!==null)discount=Math.min(discount,Number(promo.max_discount));discount=Math.min(subtotal,Math.max(0,discount));
  return reply({valid:true,code,subtotal,discount:Number(discount.toFixed(2))});
 }catch(error){console.error("validate-customer-promo error",error);return reply({error:error instanceof Error?error.message:"Could not validate promo."},500);}
});