import React,{useCallback,useEffect,useMemo,useRef,useState} from 'react';
import {Alert,ActivityIndicator,AppState,Image,KeyboardAvoidingView,Linking,Modal,Platform,Pressable,RefreshControl,ScrollView,StyleSheet,Switch,Text,TextInput,View,Vibration} from 'react-native';
import {StatusBar} from 'expo-status-bar';
import {Ionicons} from '@expo/vector-icons';
import * as ImagePicker from 'expo-image-picker';
import * as Location from 'expo-location';
import { useAudioPlayer } from 'expo-audio';
import {supabase} from './src/lib/supabase';
const GREEN='#0E9F6E',INK='#15211D',MUTED='#74817B',LINE='#E8EFEB',BG='#F6F9F7';
const FOOD='https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=900&q=85';
const BIKE='https://images.unsplash.com/photo-1558981806-ec527fa84c39?auto=format&fit=crop&w=900&q=85';
const money=(v:any)=>'₦'+Number(v||0).toLocaleString('en-NG',{maximumFractionDigits:0});
const initials=(v:any)=>String(v||'R').trim().split(/\s+/).slice(0,2).map(x=>x[0]||'').join('').toUpperCase()||'R';
const AVAILABLE=['ready_for_rider','ready_for_pickup'],ACTIVE=['accepted','arrived_at_vendor','picked_up','arrived_at_customer'];
export default function App(){
 const [session,S]=useState<any>(null),[profile,P]=useState<any>(null),[rider,R]=useState<any>(null),[tab,T]=useState('Home'),[filter,F]=useState('Available'),[loading,L]=useState(true),[refreshing,RF]=useState(false),[busy,B]=useState(false),[email,E]=useState(''),[password,PW]=useState(''),[error,ER]=useState(''),[authMode,AM]=useState<'login'|'signup'>('login');
 const [available,A]=useState<any[]>([]),[active,AC]=useState<any[]>([]),[delivered,D]=useState<any[]>([]),[rideJobs,RJ]=useState<any[]>([]),[activeRide,AR]=useState<any>(null),[mode,MODE]=useState('delivery'),[wallet,W]=useState<any>(null),[earnings,EN]=useState<any>(null);
 const [name,N]=useState(''),[phone,PH]=useState(''),[vehicle,V]=useState('motorbike'),[plate,PL]=useState(''),[gps,G]=useState<any>(null),[codeModal,CM]=useState(false),[code,C]=useState(''),[codeJob,CJ]=useState<any>(null),[codeStatus,CS]=useState(''),[cashCollected,CC]=useState(false);
 const [dob,DOB]=useState(''),[homeAddress,HA]=useState(''),[emergencyName,EMN]=useState(''),[emergencyPhone,EMP]=useState(''),[bankName,BN]=useState(''),[accountName,AN]=useState(''),[accountNumber,ACN]=useState(''),[termsAccepted,TA]=useState(false),[documentPaths,DP]=useState<Record<string,string>>({}),[profilePhotoPath,PPP]=useState(''),[applicationBusy,AB]=useState(false);
 const known=useRef<Set<string>>(new Set());
 const [chatVisible,CHATV]=useState(false),[chatId,CHATID]=useState(''),[chatType,CHATTYPE]=useState<'order'|'ride'>('order'),[chatMessages,CHATMS]=useState<any[]>([]),[chatDraft,CHATD]=useState('');const chatPlayer=useAudioPlayer(null);
 const load=useCallback(async(uid?:string)=>{if(!supabase||!uid)return;
  const [p,r]=await Promise.all([supabase.from('profiles').select('*').eq('id',uid).maybeSingle(),supabase.from('riders').select('*').eq('user_id',uid).maybeSingle()]);
  if(p.error)throw p.error;if(r.error)throw r.error;P(p.data);R(r.data);
  if(r.data){const [pay,docs]=await Promise.all([supabase.from('rider_payout_details').select('*').eq('rider_id',r.data.id).maybeSingle(),supabase.from('rider_documents').select('document_type,storage_path,review_status').eq('rider_id',r.data.id)]);if(pay.error)throw pay.error;if(docs.error)throw docs.error;BN(pay.data?.bank_name||'');AN(pay.data?.account_name||'');ACN(pay.data?.account_number||'');DP(Object.fromEntries((docs.data||[]).map((d:any)=>[d.document_type,d.storage_path])));}
  N(p.data?.name||'');PH(p.data?.phone||'');V(r.data?.vehicle_type||'motorbike');PL(r.data?.vehicle_number||'');DOB(r.data?.date_of_birth||'');HA(r.data?.residential_address||'');EMN(r.data?.emergency_contact_name||'');EMP(r.data?.emergency_contact_phone||'');PPP(r.data?.profile_photo_path||'');TA(!!r.data?.terms_accepted_at);MODE(r.data?.active_service_mode||'delivery');
  if(!r.data||r.data.approval_status!=='approved'){A([]);AC([]);D([]);RJ([]);AR(null);return;}
  const [a,b,d,w,e]=await Promise.all([
   supabase.from('orders').select('*,vendors(store_name,address,phone,store_logo_url)').in('status',AVAILABLE).is('rider_id',null).order('created_at',{ascending:false}).limit(50),
   supabase.from('orders').select('*,vendors(store_name,address,phone,store_logo_url)').eq('rider_id',r.data.id).in('status',ACTIVE).order('updated_at',{ascending:false}),
   supabase.from('orders').select('*,vendors(store_name,address,phone,store_logo_url)').eq('rider_id',r.data.id).eq('status','delivered').order('delivered_at',{ascending:false}).limit(40),
   supabase.from('wallets').select('*').eq('rider_id',r.data.id).maybeSingle(),
   supabase.rpc('rider_earnings_summary',{p_period:'today'})
  ]);
  if(a.error)throw a.error;if(b.error)throw b.error;if(d.error)throw d.error;if(w.error)throw w.error;
  const jobs=a.data||[];const fresh=jobs.filter((j:any)=>!known.current.has(j.id));if(known.current.size&&fresh.length){Vibration.vibrate([0,350,180,350]);Alert.alert('New delivery','A new Zenzora delivery is available.');}
  known.current=new Set(jobs.map((j:any)=>j.id));A(jobs);AC(b.data||[]);D(d.data||[]);W(w.data);EN(e.data||null);if(r.data.active_service_mode==='ride_hailing'&&r.data.is_online){const [rr,trip]=await Promise.all([supabase.rpc('get_available_ride_requests'),supabase.rpc('get_my_ride_trip')]);if(rr.error)throw rr.error;if(trip.error)throw trip.error;RJ(rr.data||[]);AR((trip.data||[])[0]||null);}else{RJ([]);AR(null);}
 },[]);
 useEffect(()=>{let mounted=true;if(!supabase){ER('Supabase configuration is missing.');L(false);return;}
  (async()=>{const {data}=await supabase!.auth.getSession();if(mounted){S(data.session);if(data.session)try{await load(data.session.user.id);}catch(e:any){ER(e.message);}L(false);}})();
  const {data:sub}=supabase.auth.onAuthStateChange((_ev,s)=>{S(s);if(s)load(s.user.id).catch((e:any)=>ER(e.message));else{P(null);R(null);A([]);AC([]);D([]);}});
  return()=>{mounted=false;sub.subscription.unsubscribe();};
 },[load]);
 useEffect(()=>{const client=supabase;if(!client||!chatVisible||!chatId)return;const refresh=async()=>{const {data}=await client.from('customer_rider_chat_messages').select('*').eq('conversation_id',chatId).order('created_at',{ascending:true}).limit(100);CHATMS(data||[]);};void refresh();const channel=client.channel('rider-chat-'+chatId).on('postgres_changes',{event:'INSERT',schema:'public',table:'customer_rider_chat_messages',filter:'conversation_id=eq.'+chatId},()=>void refresh()).subscribe();return()=>{void client.removeChannel(channel);};},[chatVisible,chatId]);
 useEffect(()=>{
  const client=supabase;
  const uid=session?.user?.id;
  const riderId=rider?.id;
  if(!client||!uid||!riderId||rider?.approval_status!=='approved')return;
  let active=true;
  let channel:any=null;
  let retryTimer:any=null;
  let pollTimer:any=null;
  let retryAttempt=0;
  const connect=()=>{
   if(!active)return;
   if(retryTimer){clearTimeout(retryTimer);retryTimer=null;}
   if(channel){client.removeChannel(channel);channel=null;}
   const nextChannel=client.channel('rider-orders-'+riderId)
    .on('postgres_changes',{event:'*',schema:'public',table:'orders'},()=>{
     if(active)load(uid).catch((e:any)=>console.warn('Rider order refresh failed:',e.message));
    })
    .on('postgres_changes',{event:'*',schema:'public',table:'ride_requests'},()=>{
     if(active)load(uid).catch((e:any)=>console.warn('Rider trip refresh failed:',e.message));
    });
   channel=nextChannel;
   nextChannel.subscribe((status:any)=>{
    if(!active||channel!==nextChannel)return;
    if(status==='SUBSCRIBED'){retryAttempt=0;if(retryTimer){clearTimeout(retryTimer);retryTimer=null;}return;}
    if(['CHANNEL_ERROR','TIMED_OUT','CLOSED'].includes(status)){
     if(retryTimer)clearTimeout(retryTimer);
     const delay=Math.min(30000,1000*Math.pow(2,Math.min(retryAttempt,5)));
     retryAttempt+=1;
     retryTimer=setTimeout(()=>{
      retryTimer=null;
      if(!active||channel!==nextChannel)return;
      client.removeChannel(nextChannel);
      channel=null;
      connect();
     },delay);
    }
   });
  };
  const refreshOnForeground=()=>{
   if(AppState.currentState!=='active')return;
   load(uid).catch((e:any)=>console.warn('Rider foreground refresh failed:',e.message));
   connect();
  };
  connect();
  pollTimer=setInterval(()=>{
   if(AppState.currentState==='active'){
    load(uid).catch((e:any)=>console.warn('Rider polling refresh failed:',e.message));
   }
  },45000);
  const appStateSubscription=AppState.addEventListener('change',state=>{
   if(state==='active')refreshOnForeground();
  });
  return()=>{
   active=false;
   if(retryTimer)clearTimeout(retryTimer);
   if(pollTimer)clearInterval(pollTimer);
   appStateSubscription.remove();
   if(channel)client.removeChannel(channel);
   channel=null;
  };
 },[rider?.id,rider?.approval_status,session?.user?.id,load]);
 const refresh=async()=>{RF(true);try{await load(session?.user?.id);}catch(e:any){Alert.alert('Refresh failed',e.message);}finally{RF(false);}};
 const signIn=async()=>{if(!supabase)return;B(true);ER('');try{const {data,error}=await supabase.auth.signInWithPassword({email:email.trim(),password});if(error)throw error;if(data.session)await load(data.session.user.id);}catch(e:any){ER(e.message);}finally{B(false);}};
 const openChat=async(type:'order'|'ride',id:string)=>{CHATTYPE(type);CHATID(id);CHATV(true);CHATMS([]);};
 const sendChat=async(type:'text'|'sticker',value:string)=>{if(!supabase||!chatId||!session?.user)return;const message=value.trim();if(!message)return;const {error}=await supabase.from('customer_rider_chat_messages').insert({conversation_id:chatId,conversation_type:chatType,sender_id:session.user.id,message_type:type,message});if(error)Alert.alert('Chat',error.message);else CHATD('');};
 const playChatVoice=async(path:string)=>{if(!supabase)return;const {data,error}=await supabase.storage.from('rider-chat-voice').createSignedUrl(path,120);if(error||!data?.signedUrl)return Alert.alert('Voice note',error?.message||'Could not open recording.');chatPlayer.replace(data.signedUrl);chatPlayer.play();};
 const signUp=async()=>{if(!supabase)return;if(name.trim().length<2||phone.trim().length<7||password.length<8||!email.trim()){ER('Enter your full name, phone, email and a password of at least 8 characters.');return;}B(true);ER('');try{const {data,error}=await supabase.auth.signUp({email:email.trim(),password,options:{data:{role:'rider',name:name.trim(),phone:phone.trim()}}});if(error)throw error;if(data.session){await load(data.session.user.id);Alert.alert('Rider account created','Your rider profile is pending. You must complete the required rider documents and payout verification and receive Admin approval before going online.');}else{Alert.alert('Check your email','Confirm your email address, then sign in. Your rider profile will remain unavailable until verification and Admin approval.');AM('login');}}catch(e:any){ER(e.message||'Could not create your rider account.');}finally{B(false);}};
 const uploadRiderFile=async(kind:string,profilePhoto=false)=>{
  if(!supabase||!session?.user?.id||!rider?.id)return;
  const perm=await ImagePicker.requestMediaLibraryPermissionsAsync();
  if(!perm.granted){Alert.alert('Photo access needed','Allow photo access to attach your rider documents.');return;}
  const pick=await ImagePicker.launchImageLibraryAsync({mediaTypes:['images'],allowsEditing:true,quality:.82});
  if(pick.canceled||!pick.assets[0])return;
  const asset=pick.assets[0];
  if(asset.fileSize&&asset.fileSize>5*1024*1024){Alert.alert('File too large','Choose an image smaller than 5 MB.');return;}
  AB(true);
  try{
   const ext=asset.mimeType?.includes('png')?'png':asset.mimeType?.includes('webp')?'webp':'jpg';
   const path=session.user.id+'/'+rider.id+'/'+(profilePhoto?'profile':kind)+'-'+Date.now()+'.'+ext;
   const blob=await (await fetch(asset.uri)).blob();
   const {error}=await supabase.storage.from('rider-documents').upload(path,blob,{contentType:asset.mimeType||'image/jpeg',upsert:false});
   if(error)throw error;
   if(profilePhoto){
    const {error:e}=await supabase.from('riders').update({profile_photo_path:path}).eq('id',rider.id).eq('user_id',session.user.id);
    if(e)throw e;PPP(path);R({...rider,profile_photo_path:path});
   }else DP(prev=>({...prev,[kind]:path}));
   Alert.alert('Upload complete',profilePhoto?'Your profile photo is saved.':'Document image uploaded securely.');
  }catch(e:any){Alert.alert('Upload failed',e.message||'Please try again.');}
  finally{AB(false);}
 };
 const saveRiderDetails=async()=>{
  if(!supabase||!rider)return;
  if(name.trim().length<2||phone.trim().length<7||!/^\\d{4}-\\d{2}-\\d{2}$/.test(dob)||homeAddress.trim().length<8||emergencyName.trim().length<2||emergencyPhone.replace(/\\D/g,'').length<7||!bankName.trim()||accountName.trim().length<2||!/^\\d{10}$/.test(accountNumber.trim())){
   Alert.alert('Complete your details','Enter your full name, valid phone, date of birth (YYYY-MM-DD), residential address, emergency contact and 10-digit bank account details.');return;
  }
  AB(true);
  try{
   const {error:pError}=await supabase.from('profiles').update({name:name.trim(),phone:phone.trim()}).eq('id',session.user.id);
   if(pError)throw pError;
   const {error:rError}=await supabase.from('riders').update({date_of_birth:dob,residential_address:homeAddress.trim(),emergency_contact_name:emergencyName.trim(),emergency_contact_phone:emergencyPhone.trim(),vehicle_number:plate.trim(),terms_accepted_at:termsAccepted?new Date().toISOString():null,terms_version:termsAccepted?'ZENZORA-RIDER-2026-01':null}).eq('id',rider.id).eq('user_id',session.user.id);
   if(rError)throw rError;
   const {error:bError}=await supabase.from('rider_payout_details').upsert({rider_id:rider.id,bank_name:bankName.trim(),account_name:accountName.trim(),account_number:accountNumber.trim()},{onConflict:'rider_id'});
   if(bError)throw bError;
   P({...profile,name:name.trim(),phone:phone.trim()});R({...rider,date_of_birth:dob,residential_address:homeAddress.trim(),emergency_contact_name:emergencyName.trim(),emergency_contact_phone:emergencyPhone.trim(),vehicle_number:plate.trim(),terms_accepted_at:termsAccepted?new Date().toISOString():null,terms_version:termsAccepted?'ZENZORA-RIDER-2026-01':null});
   Alert.alert('Details saved','Your personal and payout details are saved securely.');
   return true;
  }catch(e:any){Alert.alert('Could not save details',e.message||'Please try again.');return false;}
  finally{AB(false);}
 };
 const submitRiderApplication=async()=>{
  if(!supabase||!rider)return;
  const required=vehicle==='bicycle'?['bicycle_photo','government_id']:['motorbike_photo','government_id','motorcycle_licence','vehicle_registration'];
  const missing=required.filter(k=>!documentPaths[k]);
  if(missing.length){Alert.alert('Documents missing','Upload every required document before submitting.');return;}
  if(!profilePhotoPath&&!rider.profile_photo_path){Alert.alert('Profile photo required','Upload a clear photo of yourself.');return;}
  if(!termsAccepted){Alert.alert('Terms required','Please read and accept the rider safety and delivery terms.');return;}
  if(!await saveRiderDetails())return;
  AB(true);
  try{
   const documents=required.map(document_type=>({document_type,storage_path:documentPaths[document_type]}));
   const {data,error}=await supabase.rpc('submit_rider_application',{p_vehicle_type:vehicle,p_documents:documents});
   if(error)throw error;
   if(!data?.success)throw new Error(data?.message||'Application could not be submitted.');
   await load(session.user.id);
   Alert.alert('Application submitted','Your documents and payout details are with Zenzora Admin for review. You cannot go online until approved.');
  }catch(e:any){Alert.alert('Submission failed',e.message||'Please check your details and documents.');}
  finally{AB(false);}
 };
 const signOut=async()=>{await supabase?.auth.signOut();T('Home');};
 const changeMode=async(next:string)=>{if(!supabase)return;B(true);try{const {data,error}=await supabase.rpc('set_rider_service_mode',{p_mode:next});if(error)throw error;if(!data?.success)throw new Error(data?.message||'Mode unavailable');MODE(next);await load(session.user.id);Alert.alert('Work mode changed',data.message||'You are now offline. Go online to receive jobs.');}catch(e:any){Alert.alert('Mode unavailable',e.message);}finally{B(false);}};
 const acceptRide=async(j:any)=>{if(!supabase)return;B(true);try{const {data,error}=await supabase.rpc('accept_ride_request',{p_ride_request_id:j.id});if(error)throw error;if(!data?.success)throw new Error(data?.message||'Trip unavailable');await load(session.user.id);T('Jobs');}catch(e:any){Alert.alert('Could not accept trip',e.message);}finally{B(false);}};
 const updateRide=async(j:any,status:string)=>{if(!supabase)return;B(true);try{const {data,error}=await supabase.rpc('update_ride_trip_status',{p_ride_request_id:j.id,p_status:status});if(error)throw error;if(!data?.success)throw new Error(data?.message||'Trip update failed');await load(session.user.id);}catch(e:any){Alert.alert('Trip update failed',e.message);}finally{B(false);}};
 const setOnline=async(v:boolean)=>{if(!supabase||!rider)return;if(rider.approval_status!=='approved'){Alert.alert('Approval required','Only approved riders can go online.');return;}B(true);try{const {error}=await supabase.from('riders').update({is_online:v}).eq('id',rider.id).eq('user_id',session.user.id);if(error)throw error;R({...rider,is_online:v});if(v)await updateLocation();await load(session.user.id);}catch(e:any){Alert.alert('Availability update failed',e.message);}finally{B(false);}};
 const updateLocation=async()=>{if(!supabase||!rider)return;let perm=await Location.getForegroundPermissionsAsync();if(!perm.granted)perm=await Location.requestForegroundPermissionsAsync();if(!perm.granted)throw new Error('Allow location permission to share your rider location.');const pos=await Location.getCurrentPositionAsync({accuracy:Location.Accuracy.Balanced});G(pos.coords);const {error}=await supabase.from('riders').update({lat:pos.coords.latitude,lng:pos.coords.longitude,location_updated_at:new Date().toISOString()}).eq('id',rider.id).eq('user_id',session.user.id);if(error)throw error;};
 useEffect(()=>{if(!rider?.id||!rider.is_online||rider.approval_status!=='approved')return;const timer=setInterval(()=>{void updateLocation().catch((e:any)=>console.warn('Rider GPS update failed:',e.message));},5000);return()=>clearInterval(timer);},[rider?.id,rider?.is_online,rider?.approval_status,session?.user?.id]);
 const accept=async(j:any)=>{if(!supabase)return;B(true);try{const {data,error}=await supabase.rpc('accept_order',{p_order_id:j.id});if(error)throw error;if(!data?.success)throw new Error(data?.message||'Job is no longer available.');await load(session.user.id);T('Jobs');}catch(e:any){Alert.alert('Could not accept job',e.message);}finally{B(false);}};
 const update=async(j:any,status:string,verification?:string,cashCollectedConfirmed=false)=>{if(!supabase)return;B(true);try{
  const isDelivery=status==='delivered';
  const isPickup=status==='picked_up';
  const rpcName=isPickup?'rider_verify_vendor_pickup_code':isDelivery?'rider_complete_delivery_with_payment':'update_order_status';
  const rpcArgs=isPickup
   ? {p_order_id:j.id,p_code:verification||null}
   : isDelivery
    ? {p_order_id:j.id,p_verification_code:verification||null,p_cash_collected:cashCollectedConfirmed}
    : {p_order_id:j.id,p_new_status:status,p_verification_code:verification||null};
  const {data,error}=await supabase.rpc(rpcName,rpcArgs);
  if(error)throw error;if(!data?.success)throw new Error(data?.message||'Status update failed.');
  CM(false);C('');CC(false);await load(session.user.id);Alert.alert('Updated',data.message||'Delivery status updated.');
 }catch(e:any){Alert.alert('Could not update job',e.message);}finally{B(false);}};
 const askCode=(j:any,status:string)=>{CJ(j);CS(status);C('');CC(false);CM(true);};
 const saveCode=()=>{
  const requiredLength=codeStatus==='picked_up'?6:4;
  if(code.length!==requiredLength){Alert.alert('Enter the '+requiredLength+'-digit '+(codeStatus==='picked_up'?'vendor handover code':'delivery PIN'));return;}
  if(codeStatus==='delivered'&&codeJob?.customer_payment_method==='pay_on_delivery'&&codeJob?.payment_status!=='paid'&&!cashCollected){
   Alert.alert('Cash collection required','Confirm that you collected the full cash amount from the customer before completing this delivery.');
   return;
  }
  update(codeJob,codeStatus,code,cashCollected);
 };
 const navigate=(j:any)=>{const atPickup=['accepted','arrived_at_vendor'].includes(j.status);const dest=atPickup?(j.vendors?.address||''):j.delivery_lat&&j.delivery_lng?j.delivery_lat+','+j.delivery_lng:(j.delivery_address||'');Linking.openURL('https://www.google.com/maps/dir/?api=1&destination='+encodeURIComponent(dest)+'&travelmode=driving');};
 const call=(j:any)=>{if(j.customer_phone)Linking.openURL('tel:'+String(j.customer_phone).replace(/[^\d+]/g,''));else Alert.alert('No customer phone number');};
 const saveProfile=async()=>{if(!supabase)return;B(true);try{const p=await supabase.from('profiles').update({name:name.trim(),phone:phone.trim()}).eq('id',session.user.id);if(p.error)throw p.error;const r=await supabase.from('riders').update({vehicle_type:vehicle,vehicle_number:plate.trim()}).eq('user_id',session.user.id);if(r.error)throw r.error;await load(session.user.id);Alert.alert('Saved','Profile updated.');}catch(e:any){Alert.alert('Could not save',e.message);}finally{B(false);}};
 const uploadPhoto=async()=>{if(!supabase)return;const perm=await ImagePicker.requestMediaLibraryPermissionsAsync();if(!perm.granted){Alert.alert('Photo permission needed');return;}const pick=await ImagePicker.launchImageLibraryAsync({mediaTypes:['images'],quality:.85});if(pick.canceled||!pick.assets[0])return;B(true);try{const asset=pick.assets[0],ext=asset.mimeType?.includes('png')?'png':'jpg',path=session.user.id+'/avatar.'+ext,blob=await (await fetch(asset.uri)).blob();const {error}=await supabase.storage.from('avatars').upload(path,blob,{contentType:asset.mimeType||'image/jpeg',upsert:true});if(error)throw error;const url=supabase.storage.from('avatars').getPublicUrl(path).data.publicUrl+'?v='+Date.now();const {error:e}=await supabase.from('profiles').update({avatar_url:url}).eq('id',session.user.id);if(e)throw e;P({...profile,avatar_url:url});Alert.alert('Photo updated','Your Zenzora profile photo is saved.');}catch(e:any){Alert.alert('Photo upload failed',e.message);}finally{B(false);}};
 const displayName=name||profile?.name||session?.user?.email?.split('@')[0]||'Rider';
 const Photo=({size=54}:any)=><View style={{width:size,height:size,borderRadius:size/2,backgroundColor:'#E4F5EE',overflow:'hidden',alignItems:'center',justifyContent:'center'}}>{profile?.avatar_url?<Image source={{uri:profile.avatar_url}} style={{width:size,height:size}}/>:<Text style={{fontSize:size*.34,fontWeight:'900',color:GREEN}}>{initials(displayName)}</Text>}</View>;
 const jobPhoto=(j:any)=>Array.isArray(j.items)?(j.items.find((x:any)=>x.image_url)?.image_url||FOOD):FOOD;
 const JobCard=({j}:any)=>{const st=j.status;return <Card style={{marginBottom:14}}><View style={{flexDirection:'row',gap:12}}><Image source={{uri:jobPhoto(j)}} style={s.jobPhoto}/><View style={{flex:1}}><Text style={s.orderNo}>Order #{j.order_number||String(j.id).slice(0,8)}</Text><Text style={s.muted}>{j.vendors?.store_name||'Zenzora store'}</Text><Text style={s.customer}>{j.customer_name||'Customer'}</Text></View></View><View style={s.route}><View style={s.dot}/><View style={{flex:1}}><Text style={s.routeLabel}>PICKUP</Text><Text style={s.routeText}>{j.vendors?.address||'Store address'}</Text></View></View><View style={s.route}><View style={[s.dot,{backgroundColor:'#F59E0B'}]}/><View style={{flex:1}}><Text style={s.routeLabel}>DROP-OFF</Text><Text style={s.routeText}>{j.delivery_address}</Text></View></View><View style={s.between}><View><Text style={s.price}>{money(j.delivery_fee)}</Text><Text style={s.muted}>Delivery earning</Text></View><Text style={s.muted}>{j.delivery_distance_km?Number(j.delivery_distance_km).toFixed(1)+' km':'Distance unavailable'}</Text></View>{j.customer_payment_method==='pay_on_delivery'&&j.payment_status!=='paid'&&<View style={{backgroundColor:'#FFF7E8',padding:10,borderRadius:10,marginTop:8}}><Text style={{fontWeight:'900',color:'#8A5A00'}}>Cash to collect: {money(Number(j.total||0)-Number(j.discount_amount||0)+Number(j.delivery_fee||0))}</Text><Text style={{fontSize:12,color:'#8A5A00'}}>Confirm cash collection when you enter the customer's delivery PIN.</Text></View>}{AVAILABLE.includes(st)&&<Btn title="Accept Job" onPress={()=>accept(j)} disabled={busy||!rider?.is_online}/ >}{st==='accepted'&&<Btn title="Arrived at Pickup" onPress={()=>update(j,'arrived_at_vendor')} disabled={busy}/ >}{st==='arrived_at_vendor'&&<Btn title="Picked Up · Enter Code" onPress={()=>askCode(j,'picked_up')} disabled={busy}/ >}{st==='picked_up'&&<Btn title="Arrived at Drop-off" onPress={()=>update(j,'arrived_at_customer')} disabled={busy}/ >}{st==='arrived_at_customer'&&<Btn title="Delivered · Enter Code" onPress={()=>askCode(j,'delivered')} disabled={busy}/ >}<View style={{flexDirection:'row',gap:8}}><Btn title="Navigate" outline onPress={()=>navigate(j)}/><Btn title="Call customer" outline onPress={()=>call(j)}/></View>{ACTIVE.includes(st)&&<Btn title="Chat with customer" outline onPress={()=>void openChat('order',j.id)}/>}</Card>};
 const RideCard=({j}:any)=><Card style={{marginBottom:14}}><View style={{flexDirection:'row',gap:12}}><Image source={{uri:'https://images.unsplash.com/photo-1503376780353-7e6692767b70?auto=format&fit=crop&w=900&q=85'}} style={s.jobPhoto}/><View style={{flex:1}}><Text style={s.orderNo}>Passenger ride</Text><Text style={s.customer}>{j.customer_phone||'Passenger'}</Text><Text style={s.price}>{money(j.estimated_fare)}</Text></View></View><View style={s.route}><View style={s.dot}/><View style={{flex:1}}><Text style={s.routeLabel}>PICKUP</Text><Text style={s.routeText}>{j.pickup_address}</Text></View></View><View style={s.route}><View style={[s.dot,{backgroundColor:'#F59E0B'}]}/><View style={{flex:1}}><Text style={s.routeLabel}>DESTINATION</Text><Text style={s.routeText}>{j.destination_address}</Text></View></View><Text style={s.muted}>{j.distance_km?Number(j.distance_km).toFixed(1)+' km':'Distance pending'} · {String(j.passenger_count||1)+' passenger(s)'} </Text>{String(j.status).toUpperCase()==='SEARCHING'&&<Btn title='Accept passenger trip' onPress={()=>acceptRide(j)} disabled={busy||!rider?.is_online}/ >}{String(j.status).toUpperCase()==='ACCEPTED'&&<Btn title='Arrived at pickup' onPress={()=>updateRide(j,'ARRIVED_PICKUP')} disabled={busy}/ >}{String(j.status).toUpperCase()==='ARRIVED_PICKUP'&&<Btn title='Start trip' onPress={()=>updateRide(j,'IN_PROGRESS')} disabled={busy}/ >}{String(j.status).toUpperCase()==='IN_PROGRESS'&&<Btn title='Complete trip' onPress={()=>updateRide(j,'COMPLETED')} disabled={busy}/ >}<View style={{flexDirection:'row',gap:8}}><Btn title='Navigate' outline onPress={()=>Linking.openURL('https://www.google.com/maps/dir/?api=1&destination='+encodeURIComponent(j.status==='SEARCHING'||j.status==='ACCEPTED'?j.pickup_address:j.destination_address))}/><Btn title='Call passenger' outline onPress={()=>Linking.openURL('tel:'+String(j.customer_phone||'').replace(/[^\\d+]/g,''))}/></View>{!['SEARCHING','CANCELLED','COMPLETED'].includes(String(j.status).toUpperCase())&&<Btn title='Chat with passenger' outline onPress={()=>void openChat('ride',j.id)}/>}</Card>;
 if(loading)return <View style={s.center}><ActivityIndicator size="large" color={GREEN}/><Text style={s.muted}>Loading Zenzora Rider…</Text></View>;
 if(!session)return <KeyboardAvoidingView style={s.login} behavior={Platform.OS==='ios'?'padding':undefined}><StatusBar style="dark"/><View style={s.brandMark}><Ionicons name="bicycle" size={32} color="#fff"/></View><Text style={s.brand}>ZENZORA <Text style={{color:GREEN}}>RIDER</Text></Text><Text style={s.subtitle}>Deliver with confidence. Earn with every trip.</Text><Card><Text style={s.h2}>{authMode==='login'?'Rider sign in':'Create rider account'}</Text>{authMode==='signup'&&<><Field label="Full name" value={name} onChangeText={N} placeholder="Your full name"/><Field label="Phone number" value={phone} onChangeText={PH} placeholder="080…"/></>}<Field label="Email address" value={email} onChangeText={E} placeholder="you@example.com" keyboardType="email-address"/><Field label="Password" value={password} onChangeText={PW} placeholder={authMode==='signup'?'At least 8 characters':'Your password'} secureTextEntry/>{!!error&&<Text style={s.error}>{error}</Text>}<Btn title={busy?(authMode==='signup'?'Creating account…':'Signing in…'):(authMode==='signup'?'Create account':'Sign in')} onPress={authMode==='signup'?signUp:signIn} disabled={busy}/><Btn title={authMode==='signup'?'Already registered? Sign in':'New rider? Create account'} outline onPress={()=>{AM(authMode==='login'?'signup':'login');ER('');}} disabled={busy}/></Card><Text style={s.muted}>New riders must complete verification and receive Admin approval before going online.</Text></KeyboardAvoidingView>;
 if(!rider||rider.approval_status!=='approved'){
  const requiredDocs=vehicle==='bicycle'?[['bicycle_photo','Bicycle photo'],['government_id','Government-issued ID']]:[['motorbike_photo','Motorcycle photo'],['government_id','Government-issued ID'],['motorcycle_licence','Rider motorcycle licence'],['vehicle_registration','Vehicle registration']];
  const pending=rider?.approval_status==='pending';
  return <View style={{flex:1,backgroundColor:BG}}><StatusBar style="dark"/><ScrollView contentContainerStyle={{padding:20,paddingTop:Platform.OS==='android'?36:54,paddingBottom:40}}>
   <View style={s.brandMark}><Ionicons name="bicycle" size={30} color="#fff"/></View>
   <Text style={s.brand}>ZENZORA <Text style={{color:GREEN}}>RIDER</Text></Text>
   <Text style={s.subtitle}>{pending?'Your application is under review':'Complete your rider application'}</Text>
   <Card><Text style={s.h2}>{pending?'Application received':'Step 1 · Personal information'}</Text>
    {pending?<><Text style={{color:GREEN,fontWeight:'900',marginBottom:8}}>STATUS: PENDING ADMIN APPROVAL</Text><Text style={s.muted}>Your application has been submitted. You cannot go online or receive delivery/ride jobs until Zenzora Admin approves it.</Text><Btn title="Refresh application status" onPress={()=>load(session.user.id)}/></>:<>
    <Field label="Full legal name" value={name} onChangeText={N} placeholder="As shown on your ID"/>
    <Field label="Phone number" value={phone} onChangeText={PH} placeholder="080…"/>
    <Field label="Date of birth (YYYY-MM-DD)" value={dob} onChangeText={DOB} placeholder="1998-05-21"/>
    <Field label="Residential address" value={homeAddress} onChangeText={HA} placeholder="House number, street, area, city"/>
    <Text style={s.label}>Vehicle type</Text><View style={s.filters}>{[['bicycle','Bicycle'],['motorbike','Motorcycle']].map(([v,label])=><Pressable key={v} onPress={()=>V(v)} style={[s.filter,vehicle===v&&s.filterOn]}><Text style={[s.filterText,vehicle===v&&{color:'#fff'}]}>{label}</Text></Pressable>)}</View>
    {vehicle==='motorbike'&&<Field label="Motorcycle plate number" value={plate} onChangeText={PL} placeholder="ABC-123XY"/>}
    <Field label="Emergency contact name" value={emergencyName} onChangeText={EMN} placeholder="Next of kin"/>
    <Field label="Emergency contact phone" value={emergencyPhone} onChangeText={EMP} placeholder="080…"/>
    <Btn title={applicationBusy?'Saving…':'Save personal details and payout'} onPress={saveRiderDetails} disabled={applicationBusy}/>
    </>}
   </Card>
   {!pending&&<><Card><Text style={s.h2}>Step 2 · Profile photo</Text><Text style={s.muted}>Upload a clear recent photo of your face. This is stored privately for rider verification.</Text><Btn title={profilePhotoPath||rider.profile_photo_path?'Change profile photo':'Upload profile photo'} outline onPress={()=>uploadRiderFile('profile',true)} disabled={applicationBusy}/>{!!(profilePhotoPath||rider.profile_photo_path)&&<Text style={{color:GREEN,fontWeight:'800',marginTop:8}}>Profile photo uploaded ✓</Text>}</Card>
   <Card><Text style={s.h2}>Step 3 · Required documents</Text><Text style={s.muted}>Upload clear photos of the original documents. Images are limited to 5 MB and stored in a private bucket.</Text>{requiredDocs.map(([key,label])=><View key={key} style={{paddingVertical:10,borderBottomWidth:1,borderColor:LINE}}><Text style={s.label}>{label}</Text><Btn title={documentPaths[key]?'Replace uploaded image':'Upload '+label} outline onPress={()=>uploadRiderFile(key)} disabled={applicationBusy}/>{!!documentPaths[key]&&<Text style={{color:GREEN,fontSize:12,fontWeight:'800',marginTop:5}}>Uploaded ✓</Text>}</View>)}</Card>
   <Card><Text style={s.h2}>Step 4 · Bank payout details</Text><Text style={s.muted}>Enter the Nigerian bank account where approved rider earnings should be paid.</Text><Field label="Bank name" value={bankName} onChangeText={BN} placeholder="e.g. Access Bank"/><Field label="Account name" value={accountName} onChangeText={AN} placeholder="Name on bank account"/><Field label="10-digit account number" value={accountNumber} onChangeText={v=>ACN(v.replace(/\\D/g,'').slice(0,10))} placeholder="0123456789" keyboardType="number-pad"/><Btn title="Save bank details" outline onPress={saveRiderDetails} disabled={applicationBusy}/></Card>
   <Card><Text style={s.h2}>Step 5 · Safety and terms</Text><Text style={s.muted}>I confirm that my information and documents are accurate, I will obey road and traffic laws, handle customer property safely, protect customer information, never share account access, and report accidents or safety incidents promptly. I understand that Zenzora may verify my identity and documents, and that I cannot work until Admin approval.</Text><View style={{flexDirection:'row',alignItems:'center',justifyContent:'space-between',marginTop:12}}><Text style={[s.label,{flex:1,marginRight:12}]}>I have read and accept the rider terms</Text><Switch value={termsAccepted} onValueChange={TA} trackColor={{false:'#D6DFDA',true:GREEN}}/></View><Btn title={applicationBusy?'Submitting…':'Submit rider application'} onPress={submitRiderApplication} disabled={applicationBusy}/></Card></>}
   <Btn title="Sign out" outline onPress={signOut}/>
  </ScrollView></View>;
 }
 const list=filter==='Available'?(mode==='ride_hailing'?rideJobs:available):filter==='Accepted'?(mode==='ride_hailing'?(activeRide?[activeRide]:[]):active):delivered;
 return <View style={s.app}><StatusBar style="dark"/><View style={s.header}><View style={{flex:1}}><Text style={s.eyebrow}>ZENZORA RIDER</Text><Text style={s.headerTitle}>{tab==='Home'?'Dashboard':tab}</Text></View><Photo size={48}/></View>
 <ScrollView style={{flex:1}} contentContainerStyle={{paddingHorizontal:20,paddingTop:18,paddingBottom:140}} refreshControl={<RefreshControl refreshing={refreshing} onRefresh={refresh} tintColor={GREEN}/>}>
 {tab==='Home'&&<><Card style={s.greetingCard}><View style={s.between}><View style={{flexDirection:'row',alignItems:'center',gap:12}}><Photo size={58}/><View><Text style={s.h2}>Hi, {displayName.split(' ')[0]}</Text><Text style={s.muted}>{rider.vehicle_type||'Rider'} · {rider.vehicle_number||'No plate set'}</Text></View></View><View style={{alignItems:'center',marginLeft:12}}><Switch value={!!rider.is_online} onValueChange={setOnline} trackColor={{false:'#D6DFDA',true:GREEN}} disabled={busy}/><Text style={{fontWeight:'900',color:rider.is_online?GREEN:MUTED}}>{rider.is_online?'ONLINE':'OFFLINE'}</Text></View></View></Card><Card style={s.workModeCard}><Text style={s.h2}>Work mode</Text><View style={s.modeFilters}><Pressable onPress={()=>changeMode('delivery')} style={[s.modeFilter,mode==='delivery'&&s.filterOn]}><Text style={[s.filterText,mode==='delivery'&&{color:'#fff'}]}>Food delivery</Text></Pressable><Pressable onPress={()=>changeMode('ride_hailing')} style={[s.modeFilter,mode==='ride_hailing'&&s.filterOn]}><Text style={[s.filterText,mode==='ride_hailing'&&{color:'#fff'}]}>Car rides</Text></Pressable></View><Text style={s.modeNote}>Car rides require separate driver approval.</Text></Card><Card style={[s.earnCard,{marginTop:20}]}><Text style={s.earnLabel}>TODAY'S EARNINGS</Text><Text style={s.earnValue}>{money(earnings?.earnings||0)}</Text><Text style={{color:'#E8FFF5'}}>Completed delivery earnings</Text></Card><View style={s.statsRow}><Card style={{flex:1,marginBottom:0}}><Text style={s.muted}>Deliveries today</Text><Text style={s.stat}>{earnings?.completed_jobs||0}</Text></Card><Card style={{flex:1}}><Text style={s.muted}>Rating ⭐</Text><Text style={s.stat}>{Number(rider.rating||5).toFixed(1)}</Text></Card></View><Card style={{marginTop:16}}><Image source={{uri:BIKE}} style={s.banner}/><Text style={s.h2}>{rider.is_online?'Waiting for orders…':'Go Online to receive orders'}</Text><Text style={s.muted}>{rider.is_online?'New nearby delivery jobs will appear in Jobs.':'Turn on your availability when you are ready to work.'}</Text>{!rider.is_online&&<Btn title="Go Online" onPress={()=>setOnline(true)}/>}</Card></>}
 {tab==='Jobs'&&<><View style={[s.filters,{gap:10,marginBottom:18}]}>{['Available','Accepted','Delivered'].map(x=><Pressable key={x} onPress={()=>F(x)} style={[s.filter,filter===x&&s.filterOn]}><Text style={[s.filterText,filter===x&&{color:'#fff'}]}>{x}</Text></Pressable>)}</View>{list.length?list.map((j:any)=>mode==='ride_hailing'?<RideCard key={j.id} j={j}/>:<JobCard key={j.id} j={j}/>):<Card><Image source={{uri:filter==='Delivered'?FOOD:BIKE}} style={s.emptyPhoto}/><Text style={s.h2}>{filter==='Available'?(rider.is_online?'No jobs available':'You are offline'):filter==='Accepted'?'No active jobs':'No completed deliveries yet'}</Text><Text style={s.muted}>Jobs update from the shared Zenzora database.</Text>{filter==='Available'&&!rider.is_online&&<Btn title="Go Online" onPress={()=>setOnline(true)}/>}</Card>}</>}
 {tab==='Map'&&<><Card style={{marginTop:2,marginBottom:18}}><View style={s.between}><Text style={s.h2}>Live delivery map</Text><Pressable onPress={()=>updateLocation().then(()=>Alert.alert('Location updated')).catch((e:any)=>Alert.alert('Location unavailable',e.message))}><Ionicons name="locate" size={23} color={GREEN}/></Pressable></View><Image source={{uri:BIKE}} style={s.mapImage}/><Text style={s.muted}>GPS: {gps?gps.latitude.toFixed(5)+', '+gps.longitude.toFixed(5):rider.lat&&rider.lng?Number(rider.lat).toFixed(5)+', '+Number(rider.lng).toFixed(5):'Not updated yet'}</Text><Btn title="Update current location" outline onPress={()=>updateLocation().catch((e:any)=>Alert.alert('GPS error',e.message))}/></Card>{active.map((j:any)=><Card key={j.id}><Text style={s.h2}>Order #{j.order_number}</Text><Text style={s.muted}>Pickup: {j.vendors?.address||'Store'}</Text><Text style={s.muted}>Drop-off: {j.delivery_address}</Text><View style={{flexDirection:'row',gap:8}}><Btn title="Navigate" onPress={()=>navigate(j)}/><Btn title="Call" outline onPress={()=>call(j)}/></View></Card>)}</>}
 {tab==='Profile'&&<><Card style={{alignItems:'center'}}><Pressable onPress={uploadPhoto}><Photo size={100}/><View style={s.camera}><Ionicons name="camera" size={17} color="#fff"/></View></Pressable><Text style={[s.h2,{marginTop:12}]}>{displayName}</Text><Text style={s.muted}>{session.user.email}</Text><Text style={s.photoHint}>Tap photo to upload a profile picture</Text></Card><Card><Text style={s.h2}>Personal details</Text><Field label="Full name" value={name} onChangeText={N} placeholder="Full name"/><Field label="Phone" value={phone} onChangeText={PH} placeholder="080…"/><Text style={s.label}>Vehicle type</Text><View style={s.filters}>{['bicycle','motorbike'].map(v=><Pressable key={v} onPress={()=>V(v)} style={[s.filter,vehicle===v&&s.filterOn]}><Text style={[s.filterText,vehicle===v&&{color:'#fff'}]}>{v==='bicycle'?'Bicycle':'Motorcycle'}</Text></Pressable>)}</View><Field label="Plate number" value={plate} onChangeText={PL} placeholder="ABC-123XY"/><Btn title={busy?'Saving…':'Save profile'} onPress={saveProfile} disabled={busy}/></Card><Card><Text style={s.h2}>Wallet</Text><Text style={s.muted}>Available balance</Text><Text style={s.wallet}>{money(wallet?.available_balance||0)}</Text><Text style={s.muted}>Pending: {money(wallet?.pending_balance||0)}</Text><Text style={[s.muted,{marginTop:10}]}>Withdrawal requests are not enabled for this rider account yet. Admin payout approval is required before funds can be transferred.</Text></Card><Card><Text style={s.h2}>Earnings history</Text>{delivered.slice(0,8).map((j:any)=><View key={j.id} style={s.history}><View><Text style={s.customer}>Order #{j.order_number}</Text><Text style={s.muted}>{j.delivered_at?new Date(j.delivered_at).toLocaleDateString('en-NG'):''}</Text></View><Text style={s.price}>{money(j.delivery_fee)}</Text></View>)}{!delivered.length&&<Text style={s.muted}>Completed deliveries will appear here.</Text>}</Card><Card><Text style={s.h2}>Documents & settings</Text><Text style={s.muted}>Approval: {rider.approval_status}. Your submitted documents are reviewed by Zenzora Admin.</Text><Btn title="Sign out" outline onPress={signOut}/></Card></>}
 </ScrollView><View style={s.nav}>{[{n:'Home',i:'home-outline'},{n:'Jobs',i:'receipt-outline'},{n:'Map',i:'map-outline'},{n:'Profile',i:'person-circle-outline'}].map(x=><Pressable key={x.n} onPress={()=>T(x.n)} style={s.navItem}><Ionicons name={x.i as any} size={23} color={tab===x.n?GREEN:'#A0AAA5'}/><Text style={[s.navText,tab===x.n&&{color:GREEN}]}>{x.n}</Text></Pressable>)}</View>
 <View style={{display:codeModal?'flex':'none'}}><View style={s.modalShade}><View style={s.modalCard}><Text style={s.h2}>{codeStatus==='picked_up'?'Verify pickup':'Verify delivery'}</Text><Text style={s.muted}>{codeStatus==='picked_up'?'Ask the vendor for the 6-digit handover code and enter it here.':'Enter the 4-digit delivery PIN provided by the customer.'}</Text><TextInput value={code} onChangeText={v=>C(v.replace(/\D/g,'').slice(0,codeStatus==='picked_up'?6:4))} keyboardType="number-pad" maxLength={codeStatus==='picked_up'?6:4} placeholder={codeStatus==='picked_up'?'000000':'0000'} style={s.code}/>{codeStatus==='delivered'&&codeJob?.customer_payment_method==='pay_on_delivery'&&codeJob?.payment_status!=='paid'&&<View style={{marginTop:12,padding:12,backgroundColor:'#FFF7E8',borderRadius:12}}><Text style={{fontWeight:'900',color:'#8A5A00'}}>Cash on delivery</Text><Text style={{fontSize:13,color:'#8A5A00',marginTop:4}}>Confirm that you collected {money(Number(codeJob?.total||0)-Number(codeJob?.discount_amount||0)+Number(codeJob?.delivery_fee||0))} from the customer.</Text><View style={{flexDirection:'row',alignItems:'center',justifyContent:'space-between',marginTop:10}}><Text style={{fontWeight:'800',color:INK}}>I collected the cash</Text><Switch value={cashCollected} onValueChange={CC} trackColor={{false:'#D6DFDA',true:GREEN}}/></View></View>}<Btn title={busy?'Verifying…':'Confirm'} onPress={saveCode} disabled={busy}/><Btn title="Cancel" outline onPress={()=>{CM(false);CC(false);}}/></View></View></View>
 <Modal visible={chatVisible} animationType="slide" onRequestClose={()=>CHATV(false)}>
  <KeyboardAvoidingView style={{flex:1,backgroundColor:BG}} behavior={Platform.OS==='ios'?'padding':undefined}>
   <View style={{padding:18,backgroundColor:'#fff',borderBottomWidth:1,borderColor:LINE,flexDirection:'row',alignItems:'center',justifyContent:'space-between'}}><View><Text style={s.h2}>Customer chat</Text><Text style={s.muted}>Trip messages · Keep communication respectful</Text></View><Pressable onPress={()=>CHATV(false)}><Text style={{fontSize:24,color:GREEN,fontWeight:'900'}}>×</Text></Pressable></View>
   <ScrollView style={{flex:1,padding:14}} contentContainerStyle={{paddingBottom:20}}>{chatMessages.map((m:any)=><View key={m.id} style={{alignSelf:m.sender_id===session?.user?.id?'flex-end':'flex-start',maxWidth:'88%',backgroundColor:m.sender_id===session?.user?.id?'#DDF4E8':'#fff',borderRadius:14,padding:11,marginVertical:4}}>{m.message_type==='voice'?<Pressable onPress={()=>void playChatVoice(m.media_path)}><Text style={{fontWeight:'900',color:GREEN}}>▶ Play customer's voice note</Text></Pressable>:<Text style={{fontSize:14,color:INK}}>{m.message}</Text>}<Text style={{fontSize:10,color:MUTED,marginTop:4}}>{new Date(m.created_at).toLocaleTimeString()}</Text></View>)}{!chatMessages.length&&<Text style={s.muted}>No messages yet. Send a quick update.</Text>}</ScrollView>
   <View style={{padding:12,backgroundColor:'#fff',borderTopWidth:1,borderColor:LINE}}><View style={{flexDirection:'row',alignItems:'center',gap:8}}><TextInput value={chatDraft} onChangeText={CHATD} placeholder="Message customer..." style={[s.input,{flex:1}]}/><Pressable onPress={()=>void sendChat('text',chatDraft)} style={{backgroundColor:GREEN,borderRadius:12,padding:13}}><Text style={{color:'#fff',fontWeight:'900'}}>Send</Text></Pressable></View><View style={{flexDirection:'row',gap:8,marginTop:9}}>{['❤️','🙌🏽','🛵','🍔','🙏🏽'].map(x=><Pressable key={x} onPress={()=>void sendChat('sticker',x)} style={{padding:8,backgroundColor:BG,borderRadius:20}}><Text style={{fontSize:19}}>{x}</Text></Pressable>)}</View></View>
  </KeyboardAvoidingView>
 </Modal>
 </View>;
}
const s=StyleSheet.create({
 app:{flex:1,backgroundColor:BG},login:{flex:1,backgroundColor:BG,justifyContent:'center',padding:22},center:{flex:1,backgroundColor:BG,alignItems:'center',justifyContent:'center',padding:24},
 brandMark:{width:66,height:66,borderRadius:22,backgroundColor:GREEN,alignItems:'center',justifyContent:'center',alignSelf:'center',marginBottom:14},brand:{fontSize:27,fontWeight:'900',color:INK,textAlign:'center'},subtitle:{color:MUTED,textAlign:'center',marginTop:7,marginBottom:24},
 header:{minHeight:112,backgroundColor:'#fff',borderBottomWidth:1,borderColor:LINE,paddingTop:Platform.OS==='android'?34:50,paddingBottom:12,paddingHorizontal:20,flexDirection:'row',alignItems:'center',justifyContent:'space-between'},eyebrow:{fontSize:12,fontWeight:'900',letterSpacing:1.3,color:GREEN},headerTitle:{fontSize:28,fontWeight:'900',color:INK},greetingCard:{padding:16,marginTop:16,borderRadius:16},workModeCard:{marginTop:20,padding:16},modeFilters:{flexDirection:'row',gap:12,marginTop:4,flexWrap:'wrap'},modeFilter:{paddingVertical:12,paddingHorizontal:20,borderRadius:20,backgroundColor:'#fff',borderWidth:1,borderColor:LINE},modeNote:{fontSize:13,color:MUTED,lineHeight:19,marginTop:10},statsRow:{flexDirection:'row',gap:12,marginTop:16},
 card:{backgroundColor:'#fff',borderRadius:16,padding:16,marginBottom:14,borderWidth:1,borderColor:'#EDF2EF'},h2:{fontSize:18,fontWeight:'900',color:INK,marginBottom:8},muted:{fontSize:13,color:MUTED,lineHeight:19},label:{fontSize:12,fontWeight:'800',color:INK,marginBottom:6},input:{borderWidth:1,borderColor:LINE,borderRadius:12,paddingHorizontal:13,paddingVertical:12,color:INK,backgroundColor:'#FBFCFB'},error:{color:'#C0392B',fontSize:13,marginVertical:10},
 btn:{backgroundColor:GREEN,borderRadius:12,paddingVertical:14,paddingHorizontal:15,alignItems:'center',justifyContent:'center',flex:1,marginTop:12},outline:{backgroundColor:'#fff',borderWidth:1,borderColor:GREEN},btnText:{fontSize:14,fontWeight:'900',color:'#fff'},between:{flexDirection:'row',alignItems:'center',justifyContent:'space-between'},
 earnCard:{backgroundColor:GREEN,borderColor:GREEN,padding:20},earnLabel:{color:'#DDF7ED',fontSize:11,fontWeight:'900',letterSpacing:1.1},earnValue:{fontSize:34,fontWeight:'900',color:'#fff',marginVertical:6},stat:{fontSize:24,fontWeight:'900',color:INK,marginTop:8},banner:{height:160,width:'100%',borderRadius:12,marginBottom:12},jobPhoto:{width:80,height:80,borderRadius:13},orderNo:{fontSize:16,fontWeight:'900',color:INK},customer:{fontSize:14,fontWeight:'800',color:INK,marginTop:4},route:{flexDirection:'row',gap:12,marginTop:14,alignItems:'flex-start'},dot:{width:10,height:10,borderRadius:5,backgroundColor:GREEN,marginTop:4},routeLabel:{fontSize:10,fontWeight:'900',letterSpacing:1,color:MUTED},routeText:{fontSize:13,color:INK,marginTop:3,lineHeight:18},price:{fontSize:18,fontWeight:'900',color:GREEN},filters:{flexDirection:'row',gap:8,marginBottom:14,flexWrap:'wrap'},filter:{paddingVertical:12,paddingHorizontal:16,borderRadius:22,backgroundColor:'#fff',borderWidth:1,borderColor:LINE},filterOn:{backgroundColor:GREEN,borderColor:GREEN},filterText:{fontSize:12,fontWeight:'800',color:INK},emptyPhoto:{width:180,height:130,borderRadius:18,marginBottom:20},mapImage:{width:'100%',height:210,borderRadius:14,marginVertical:16},nav:{height:68,backgroundColor:'#fff',borderTopWidth:1,borderColor:LINE,flexDirection:'row',alignItems:'center',justifyContent:'space-around'},navItem:{flex:1,alignItems:'center',justifyContent:'center',gap:3},navText:{fontSize:11,fontWeight:'800',color:'#87938D'},camera:{position:'absolute',right:0,bottom:0,width:30,height:30,borderRadius:15,backgroundColor:GREEN,alignItems:'center',justifyContent:'center',borderWidth:2,borderColor:'#fff'},photoHint:{color:GREEN,fontSize:12,marginTop:8,fontWeight:'700'},wallet:{fontSize:30,fontWeight:'900',color:GREEN,marginVertical:5},history:{flexDirection:'row',justifyContent:'space-between',alignItems:'center',paddingVertical:10,borderBottomWidth:1,borderColor:LINE},modalShade:{position:'absolute',top:0,bottom:0,left:0,right:0,backgroundColor:'rgba(0,0,0,.45)',justifyContent:'center',padding:20},modalCard:{backgroundColor:'#fff',borderRadius:18,padding:20},code:{borderWidth:1,borderColor:LINE,borderRadius:12,padding:14,textAlign:'center',fontSize:28,fontWeight:'900',letterSpacing:10,marginTop:16,color:INK}
});
function Card({children,style}:any){return <View style={[s.card,style]}>{children}</View>;}
function Btn({title,onPress,outline=false,disabled=false}:any){return <Pressable onPress={onPress} disabled={disabled} style={[s.btn,outline&&s.outline,disabled&&{opacity:.5}]}><Text style={[s.btnText,outline&&{color:GREEN}]}>{title}</Text></Pressable>;}
function Field({label,value,onChangeText,placeholder,keyboardType,secureTextEntry}:any){return <View style={{marginBottom:12}}><Text style={s.label}>{label}</Text><TextInput value={value} onChangeText={onChangeText} placeholder={placeholder} placeholderTextColor="#9AA59F" keyboardType={keyboardType} secureTextEntry={secureTextEntry} autoCapitalize={keyboardType==='email-address'?'none':'sentences'} autoCorrect={false} blurOnSubmit={false} style={s.input}/></View>;}
