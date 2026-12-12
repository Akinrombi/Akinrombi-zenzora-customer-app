import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json"};
const reply=(status:number,body:Record<string,unknown>)=>new Response(JSON.stringify(body),{status,headers:cors});
const normPhone=(v:unknown)=>{let d=String(v??"").replace(/\D/g,"");if(d.startsWith("0"))d="234"+d.slice(1);return d;};
const hex=(b:Uint8Array)=>[...b].map(x=>x.toString(16).padStart(2,"0")).join("");
async function digest(v:string,p:string){const k=await crypto.subtle.importKey("raw",new TextEncoder().encode(p),{name:"HMAC",hash:"SHA-256"},false,["sign"]);return hex(new Uint8Array(await crypto.subtle.sign("HMAC",k,new TextEncoder().encode(v))));}
function same(a:string,b:string){if(a.length!==b.length)return false;let n=0;for(let i=0;i<a.length;i++)n|=a.charCodeAt(i)^b.charCodeAt(i);return n===0;}
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});if(req.method!=="POST")return reply(405,{success:false,message:"Use POST."});
 const url=Deno.env.get("SUPABASE_URL"),key=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"),pepper=Deno.env.get("PASSWORD_RESET_CODE_PEPPER"),waToken=Deno.env.get("WHATSAPP_ACCESS_TOKEN"),waPhoneId=Deno.env.get("WHATSAPP_PHONE_NUMBER_ID"),version=Deno.env.get("WHATSAPP_GRAPH_API_VERSION")||"v23.0";
 if(!url||!key||!pepper)return reply(503,{success:false,message:"Password reset is not configured yet."});
 const admin=createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false}});
 let body:any;try{body=await req.json();}catch{return reply(400,{success:false,message:"Invalid request."});}
 if(body.action==="request"){
  const phone=normPhone(body.phone),role=String(body.role||"").toLowerCase();
  if(!/^\d{8,15}$/.test(phone)||!["rider","vendor"].includes(role))return reply(200,{success:true,message:"If the details match an eligible account, a code will be sent to its registered WhatsApp number."});
  if(!waToken||!waPhoneId)return reply(503,{success:false,message:"WhatsApp reset messaging is not configured yet. No code was sent."});
  let matched:any=null;
  for(let page=1;page<=20;page++){const {data,error}=await admin.auth.admin.listUsers({page,perPage:1000});if(error)return reply(503,{success:false,message:"Could not start password reset. Try again later."});matched=(data.users||[]).find((u:any)=>normPhone(u.phone)===phone&&!!u.phone_confirmed_at)||null;if(matched||!data.users||data.users.length<1000)break;}
  if(!matched)return reply(200,{success:true,message:"If the details match an eligible account, a code will be sent to its registered WhatsApp number."});
  const {data:profile}=await admin.from("profiles").select("role").eq("id",matched.id).maybeSingle();
  if(String(profile?.role||"").toLowerCase()!==role)return reply(200,{success:true,message:"If the details match an eligible account, a code will be sent to its registered WhatsApp number."});
  const now=new Date(),{data:recent,error:rateError}=await admin.from("password_reset_challenges").select("id").eq("phone_e164",phone).gte("created_at",new Date(now.getTime()-15*60000).toISOString()).limit(3);
  if(rateError)return reply(503,{success:false,message:"Could not start password reset. Try again later."});
  if((recent||[]).length>=3)return reply(429,{success:false,message:"Too many requests. Wait 15 minutes before trying again."});
  const bytes=new Uint8Array(4);crypto.getRandomValues(bytes);const code=String(((((bytes[0]<<24)|(bytes[1]<<16)|(bytes[2]<<8)|bytes[3])>>>0)%100000000)).padStart(8,"0"),id=crypto.randomUUID();
  const codeHash=await digest(id+":"+code,pepper);
  const {error:insertError}=await admin.from("password_reset_challenges").insert({id,user_id:matched.id,role,phone_e164:phone,code_hash:codeHash,expires_at:new Date(now.getTime()+10*60000).toISOString(),attempts:0});
  if(insertError)return reply(503,{success:false,message:"Could not start password reset. Try again later."});
  const sent=await fetch("https://graph.facebook.com/"+version+"/"+waPhoneId+"/messages",{method:"POST",headers:{Authorization:"Bearer "+waToken,"Content-Type":"application/json"},body:JSON.stringify({messaging_product:"whatsapp",recipient_type:"individual",to:phone,type:"text",text:{preview_url:false,body:"Your QuickEats password reset code is "+code+". It expires in 10 minutes. Do not share it with anyone. If you did not request this, ignore this message."}})});
  if(!sent.ok){await admin.from("password_reset_challenges").delete().eq("id",id);console.error("Password reset WhatsApp send failed:",sent.status,(await sent.text()).slice(0,500));return reply(502,{success:false,message:"WhatsApp could not send the code. Check WhatsApp credentials and messaging-window/template settings."});}
  return reply(200,{success:true,request_id:id,message:"If the details match an eligible account, a code will be sent to its registered WhatsApp number."});
 }
 if(body.action==="complete"){
  const id=String(body.request_id||""),code=String(body.code||"").trim(),password=String(body.new_password||"");
  if(!/^[0-9a-f-]{36}$/i.test(id)||!/^\d{8}$/.test(code)||password.length<12||password.length>128)return reply(400,{success:false,message:"Enter the 8-digit code and a new password of at least 12 characters."});
  const {data:c,error}=await admin.from("password_reset_challenges").select("*").eq("id",id).maybeSingle();
  if(error||!c||c.consumed_at||new Date(c.expires_at).getTime()<Date.now()||c.attempts>=5)return reply(400,{success:false,message:"That code is invalid or expired. Request a new code."});
  if(!same(await digest(id+":"+code,pepper),c.code_hash)){await admin.from("password_reset_challenges").update({attempts:c.attempts+1}).eq("id",id).eq("attempts",c.attempts);return reply(400,{success:false,message:"That code is invalid or expired. Request a new code."});}
  const {data:p}=await admin.from("profiles").select("role").eq("id",c.user_id).maybeSingle();
  if(String(p?.role||"").toLowerCase()!==c.role)return reply(400,{success:false,message:"That code is invalid or expired. Request a new code."});
  const {data:claimed,error:claimError}=await admin.from("password_reset_challenges").update({consumed_at:new Date().toISOString()}).eq("id",id).is("consumed_at",null).gt("expires_at",new Date().toISOString()).lt("attempts",5).select("id").maybeSingle();
  if(claimError||!claimed)return reply(400,{success:false,message:"That code is invalid or expired. Request a new code."});
  const {error:passwordError}=await admin.auth.admin.updateUserById(c.user_id,{password});
  if(passwordError){console.error("Password reset update failed:",passwordError.message);return reply(500,{success:false,message:"Could not update password. Contact support."});}
  await admin.from("password_reset_challenges").delete().eq("user_id",c.user_id);
  return reply(200,{success:true,message:"Password updated. You can now sign in with your new password."});
 }
 return reply(400,{success:false,message:"Unknown action."});
});