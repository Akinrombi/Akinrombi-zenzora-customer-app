import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { Alert, ActivityIndicator, AppState, Image, KeyboardAvoidingView, Modal, Platform, Pressable, RefreshControl, ScrollView, StyleSheet, Switch, Text, TextInput, View, Vibration } from 'react-native';
import { StatusBar } from 'expo-status-bar';
import * as ImagePicker from 'expo-image-picker';
import { File } from 'expo-file-system';
import { Ionicons } from '@expo/vector-icons';
import { supabase } from './src/lib/supabase';

const GREEN='#0E9F6E', INK='#15211D', MUTED='#74817B', LINE='#E8EFEB', BG='#F6F9F7';
const DEFAULTS:Record<string,string>={
  'Main meals':'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=800&q=80',
  'Proteins':'https://images.unsplash.com/photo-1532550907401-a500c9a57435?auto=format&fit=crop&w=800&q=80',
  'Drinks':'https://images.unsplash.com/photo-1629203851122-3726ecdf080e?auto=format&fit=crop&w=800&q=80',
  'Snacks':'https://images.unsplash.com/photo-1621939514649-280e2aa9f4ae?auto=format&fit=crop&w=800&q=80',
  'Beans':'https://images.unsplash.com/photo-1515543904379-3d757937f386?auto=format&fit=crop&w=800&q=80',
  'Rice':'https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=800&q=80',
  'Soup':'https://images.unsplash.com/photo-1604908176997-125f25cc6f3d?auto=format&fit=crop&w=800&q=80',
  'Store':'https://images.unsplash.com/photo-1604719312566-8912e9c8a213?auto=format&fit=crop&w=800&q=80'
};
const CATEGORIES=['Main meals','Proteins','Drinks','Snacks','Beans','Rice','Soup'];
const money=(n:any)=>'₦'+Number(n||0).toLocaleString('en-NG',{maximumFractionDigits:0});
const photo=(url?:string|null,cat?:string)=>({uri:url||DEFAULTS[cat||'Main meals']||DEFAULTS['Main meals']});
type Vendor=any; type MenuItem=any; type Order=any;

export default function App(){
 const [session,setSession]=useState<any>(null),[vendor,setVendor]=useState<Vendor>(null),[tab,setTab]=useState('Home'),[loading,setLoading]=useState(true),[refreshing,setRefreshing]=useState(false);
 const [email,setEmail]=useState(''),[password,setPassword]=useState(''),[busy,setBusy]=useState(false),[error,setError]=useState(''),[authMode,setAuthMode]=useState<'login'|'signup'>('login'),[fullName,setFullName]=useState('');
 const [orders,setOrders]=useState<Order[]>([]),[items,setItems]=useState<MenuItem[]>([]),[wallet,setWallet]=useState<any>(null),[transactions,setTransactions]=useState<any[]>([]);
 const [orderFilter,setOrderFilter]=useState('New'),[menuFilter,setMenuFilter]=useState('All items'),[editItem,setEditItem]=useState<MenuItem|null>(null),[modal,setModal]=useState(false);
 const [itemName,setItemName]=useState(''),[category,setCategory]=useState('Main meals'),[price,setPrice]=useState(''),[description,setDescription]=useState(''),[available,setAvailable]=useState(true),[imageUri,setImageUri]=useState<string|null>(null),[imageType,setImageType]=useState('image/jpeg');
 const [storeName,setStoreName]=useState(''),[phone,setPhone]=useState(''),[address,setAddress]=useState('');
 const [withdrawOpen,setWithdrawOpen]=useState(false),[withdrawAmount,setWithdrawAmount]=useState(''),[bankName,setBankName]=useState(''),[accountNumber,setAccountNumber]=useState(''),[accountName,setAccountName]=useState('');
 const knownOrders=useRef<Set<string>>(new Set());

 const loadAll=useCallback(async(uid?:string)=>{
  if(!supabase||!uid)return;
  // Vendor access is granted by an existing vendor ownership record, not by
  // the single profiles.role field. This lets an approved admin who owns a
  // store use the Vendor app without downgrading or losing admin privileges.
  const {data:vendorRow,error:vendorError}=await supabase
   .from('vendors').select('*').eq('owner_id',uid).maybeSingle();
  if(vendorError)throw vendorError;
  if(!vendorRow)throw new Error('No vendor store is linked to this account. Contact Zenzora support to link your vendor profile.');
  setVendor(vendorRow);setStoreName(vendorRow.store_name||'');setPhone(vendorRow.phone||'');setAddress(vendorRow.address||'');
  const [o,m,w,t]=await Promise.all([
   supabase.from('orders').select('*').eq('vendor_id',vendorRow.id).order('created_at',{ascending:false}).limit(100),
   supabase.from('menu_items').select('*').eq('vendor_id',vendorRow.id).order('created_at',{ascending:false}),
   supabase.from('vendor_wallets').select('*').eq('vendor_id',vendorRow.id).maybeSingle(),
   supabase.from('vendor_transactions').select('*').eq('vendor_id',vendorRow.id).order('created_at',{ascending:false}).limit(30)
  ]);
  if(o.error)throw o.error;if(m.error)throw m.error;if(w.error)throw w.error;if(t.error)throw t.error;
  const fresh=o.data||[];
  const newOnes=fresh.filter((x:any)=>!knownOrders.current.has(x.id)&&String(x.status)==='new');
  if(knownOrders.current.size&&newOnes.length){Vibration.vibrate([0,350,180,350]);Alert.alert('New Zenzora order','You have '+newOnes.length+' new order'+(newOnes.length>1?'s':'')+'.');}
  knownOrders.current=new Set(fresh.map((x:any)=>x.id));
  setOrders(fresh);setItems(m.data||[]);setWallet(w.data);setTransactions(t.data||[]);
 },[]);
 const refresh=useCallback(async()=>{if(!session?.user?.id)return;setRefreshing(true);try{await loadAll(session.user.id);}catch(e:any){Alert.alert('Could not refresh',e.message);}finally{setRefreshing(false);}},[session,loadAll]);
 useEffect(()=>{let mounted=true;(async()=>{if(!supabase){setError('App configuration is missing.');setLoading(false);return;}const {data}=await supabase.auth.getSession();if(mounted){setSession(data.session);if(data.session){try{await loadAll(data.session.user.id);}catch(e:any){setError(e.message);}}setLoading(false);}})();const {data:sub}=supabase?.auth.onAuthStateChange((_event,s)=>{setSession(s);if(s)loadAll(s.user.id).catch((e:any)=>setError(e.message));else{setVendor(null);setOrders([]);setItems([]);}})??{data:{subscription:null}};return()=>{mounted=false;sub?.subscription?.unsubscribe();};},[loadAll]);
 useEffect(()=>{
  const client=supabase;
  const uid=session?.user?.id;
  if(!client||!vendor?.id||!uid)return;
  let active=true;
  let channel:any=null;
  let retryTimer:any=null;
  let pollTimer:any=null;
  let retryAttempt=0;
  const connect=()=>{
   if(!active)return;
   if(retryTimer){clearTimeout(retryTimer);retryTimer=null;}
   if(channel){client.removeChannel(channel);channel=null;}
   const nextChannel=client.channel('vendor-orders-'+vendor.id)
    .on('postgres_changes',{event:'*',schema:'public',table:'orders',filter:'vendor_id=eq.'+vendor.id},()=>{
     if(active)loadAll(uid).catch((e:any)=>console.warn('Vendor order refresh failed:',e.message));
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
  const refreshWhenActive=()=>{
   if(AppState.currentState!=='active')return;
   loadAll(uid).catch((e:any)=>console.warn('Vendor foreground refresh failed:',e.message));
   connect();
  };
  connect();
  // Reconcile missed events after mobile data changes, sleep or app suspension.
  pollTimer=setInterval(()=>{
   if(AppState.currentState==='active'){
    loadAll(uid).catch((e:any)=>console.warn('Vendor polling refresh failed:',e.message));
   }
  },45000);
  const appStateSubscription=AppState.addEventListener('change',(state)=>{
   if(state==='active')refreshWhenActive();
  });
  return()=>{
   active=false;
   if(retryTimer)clearTimeout(retryTimer);
   if(pollTimer)clearInterval(pollTimer);
   appStateSubscription.remove();
   if(channel)client.removeChannel(channel);
   channel=null;
  };
 },[vendor?.id,session?.user?.id,loadAll]);
 const signIn=async()=>{if(!supabase)return;setBusy(true);setError('');try{const {data,error}=await supabase.auth.signInWithPassword({email:email.trim(),password});if(error)throw error;if(data.session){try{await loadAll(data.session.user.id);}catch(e:any){await supabase.auth.signOut();throw e;}}}catch(e:any){setError(e.message||'Could not sign in.');}finally{setBusy(false);}};
 const signUp=async()=>{if(!supabase)return;if(fullName.trim().length<2||storeName.trim().length<2||phone.trim().length<7||address.trim().length<5||password.length<8){setError('Enter your name, store name, phone, full address and a password of at least 8 characters.');return;}setBusy(true);setError('');try{const {data,error}=await supabase.auth.signUp({email:email.trim(),password,options:{data:{role:'vendor',name:fullName.trim(),phone:phone.trim(),store_name:storeName.trim(),address:address.trim()}}});if(error)throw error;if(data.session){await loadAll(data.session.user.id);Alert.alert('Vendor account created','Your store has been created but will remain closed until you are ready to accept orders.');}else{Alert.alert('Check your email','Confirm your email address, then sign in to manage your vendor account.');setAuthMode('login');}}catch(e:any){setError(e.message||'Could not create your vendor account.');}finally{setBusy(false);}};
 const signOut=async()=>{await supabase?.auth.signOut();setVendor(null);setSession(null);setTab('Home');};
 const changeStatus=async(order:Order,_next?:string)=>{
  if(!supabase||!order?.id)return;
  // Derive the transition from the order's current database status. Never send
  // an undefined/empty status supplied by a stale card or UI callback.
  const current=String(order.status||'').trim().toLowerCase();
  const transitions:Record<string,string>={new:'vendor_accepted',vendor_accepted:'preparing',preparing:'ready_for_pickup'};
  const next=transitions[current];
  if(!next){Alert.alert('Order cannot be updated','This order is no longer in a status that the vendor can change. Refresh the order list.');return;}
  setBusy(true);
  try{
   const {data,error}=await supabase.rpc('vendor_update_order_status',{p_order_id:order.id,p_status:next});
   if(error)throw error;
   if(!data)throw new Error('The database did not confirm the order update. Refresh and try again.');
   await loadAll(session?.user?.id);
  }catch(e:any){Alert.alert('Order not updated',e.message||'Please refresh and try again.');}
  finally{setBusy(false);}
 };
 const setStoreOpen=async(value:boolean)=>{if(!supabase)return;const {error}=await supabase.rpc('vendor_set_accepting_orders',{p_accepting:value});if(error){Alert.alert('Could not update store',error.message);return;}setVendor((v:any)=>({...v,accepting_orders:value}));};
 const openEditor=(item?:MenuItem)=>{setEditItem(item||null);setItemName(item?.name||'');setCategory(item?.category||'Main meals');setPrice(item?String(item.price):'');setDescription(item?.description||'');setAvailable(item?.in_stock??true);setImageUri(null);setImageType('image/jpeg');setModal(true);};
 const pickPhoto=async(camera=false)=>{const permission=camera?await ImagePicker.requestCameraPermissionsAsync():await ImagePicker.requestMediaLibraryPermissionsAsync();if(!permission.granted){Alert.alert('Permission needed','Allow photo access to upload your food picture.');return;}const result=camera?await ImagePicker.launchCameraAsync({mediaTypes:['images'],quality:.82}):await ImagePicker.launchImageLibraryAsync({mediaTypes:['images'],quality:.82});if(!result.canceled&&result.assets[0]){setImageUri(result.assets[0].uri);setImageType(result.assets[0].mimeType||'image/jpeg');}};
 const uploadPhoto=async(uri:string)=>{if(!supabase||!vendor)throw new Error('Vendor session is not ready. Sign in again and retry.');const ext=imageType.includes('png')?'png':imageType.includes('webp')?'webp':'jpg';const path=vendor.id+'/'+Date.now()+'-'+Math.random().toString(36).slice(2)+'.'+ext;const localFile=new File(uri);if(!localFile.exists)throw new Error('The selected photo is no longer available. Choose the photo again.');const bytes=await localFile.arrayBuffer();if(!bytes.byteLength)throw new Error('The selected photo is empty. Choose another photo.');if(bytes.byteLength>3*1024*1024)throw new Error('This photo is larger than 3 MB. Please choose a smaller photo.');const {data,error}=await supabase.storage.from('vendor-menu-images').upload(path,bytes,{contentType:imageType,upsert:false,cacheControl:'3600'});if(error)throw new Error('Photo upload failed: '+error.message);if(!data?.path)throw new Error('Storage did not confirm the photo upload. Please retry.');return supabase.storage.from('vendor-menu-images').getPublicUrl(data.path).data.publicUrl;};
 const saveItem=async()=>{if(!supabase||!vendor)return;if(!itemName.trim()||!Number.isFinite(Number(price))||Number(price)<=0){Alert.alert('Check item details','Enter an item name and a valid price.');return;}setBusy(true);try{let image_url=editItem?.image_url||null;if(imageUri)image_url=await uploadPhoto(imageUri);const row={name:itemName.trim(),category,price:Number(price),description:description.trim(),in_stock:available,image_url};const result=editItem?await supabase.from('menu_items').update(row).eq('id',editItem.id).eq('vendor_id',vendor.id).select('id').single():await supabase.from('menu_items').insert({...row,vendor_id:vendor.id}).select('id').single();if(result.error)throw new Error('Menu database save failed: '+result.error.message);if(!result.data?.id)throw new Error('Supabase did not confirm that the menu item was saved.');setModal(false);await loadAll(session.user.id);}catch(e:any){Alert.alert('Could not save item',e.message);}finally{setBusy(false);}};
 const toggleItem=async(item:MenuItem)=>{const {error}=await supabase!.from('menu_items').update({in_stock:!item.in_stock}).eq('id',item.id).eq('vendor_id',vendor.id);if(error)Alert.alert('Could not update availability',error.message);else setItems((a)=>a.map(x=>x.id===item.id?{...x,in_stock:!x.in_stock}:x));};
 const saveStore=async()=>{if(!supabase||!vendor)return;const {error}=await supabase.from('vendors').update({store_name:storeName.trim(),phone:phone.trim(),address:address.trim()}).eq('id',vendor.id);if(error)Alert.alert('Could not save store',error.message);else{setVendor((v:any)=>({...v,store_name:storeName,phone,address}));Alert.alert('Saved','Store profile updated.');}};
 const pickStorePhoto=async()=>{const p=await ImagePicker.requestMediaLibraryPermissionsAsync();if(!p.granted){Alert.alert('Permission needed','Allow photo access to upload your store picture.');return;}const r=await ImagePicker.launchImageLibraryAsync({mediaTypes:['images'],quality:.85});if(r.canceled||!r.assets[0])return;setBusy(true);try{const uri=r.assets[0].uri;const response=await fetch(uri);const blob=await response.blob();const path=vendor.id+'/store-'+Date.now()+'.jpg';const {error}=await supabase!.storage.from('vendor-menu-images').upload(path,blob,{contentType:'image/jpeg',upsert:false});if(error)throw error;const url=supabase!.storage.from('vendor-menu-images').getPublicUrl(path).data.publicUrl;const {error:updateError}=await supabase!.from('vendors').update({store_logo_url:url}).eq('id',vendor.id);if(updateError)throw updateError;setVendor((v:any)=>({...v,store_logo_url:url}));}catch(e:any){Alert.alert('Photo upload failed',e.message);}finally{setBusy(false);}};
 const withdraw=async()=>{if(!supabase)return;setBusy(true);try{const {data,error}=await supabase.rpc('vendor_get_bank_details');if(error)throw error;setBankName(data?.bank_name||'');setAccountNumber(data?.account_number||'');setAccountName('');setWithdrawAmount(String(wallet?.available_balance||''));setWithdrawOpen(true);}catch(e:any){Alert.alert('Bank details unavailable',e.message);}finally{setBusy(false);}};
 const submitWithdrawal=async()=>{if(!supabase)return;const amount=Number(withdrawAmount);if(!Number.isFinite(amount)||amount<1000){Alert.alert('Invalid amount','Minimum vendor withdrawal is ₦1,000.');return;}if(accountNumber.trim().length!==10||!bankName.trim()||!accountName.trim()){Alert.alert('Bank details required','Enter bank name, 10-digit account number and account name.');return;}setBusy(true);try{const {data,error}=await supabase.rpc('vendor_request_withdrawal',{p_amount:amount,p_bank:bankName.trim(),p_account:accountNumber.trim(),p_account_name:accountName.trim()});if(error)throw error;if(!data?.success)throw new Error(data?.message||'Withdrawal request could not be submitted.');setWithdrawOpen(false);await loadAll(session.user.id);Alert.alert('Withdrawal requested',data.message||'Your withdrawal request was submitted.');}catch(e:any){Alert.alert('Withdrawal failed',e.message);}finally{setBusy(false);}};

 const today=new Date();today.setHours(0,0,0,0);const todays=orders.filter(o=>new Date(o.created_at)>=today);const sales=todays.filter(o=>o.status==='delivered').reduce((s,o)=>s+Number(o.vendor_net??o.total??0),0);const pending=orders.filter(o=>['new','vendor_accepted','preparing'].includes(String(o.status))).length;
 const filteredOrders=useMemo(()=>{const map:Record<string,string[]>={New:['new'],Preparing:['vendor_accepted','preparing'],Ready:['ready_for_rider','ready_for_pickup','ready'],Completed:['delivered','completed']};return orders.filter(o=>(map[orderFilter]||[]).includes(String(o.status)));},[orders,orderFilter]);
 const filteredItems=items.filter(i=>menuFilter==='All items'||i.category===menuFilter);
 const nextAction=(o:Order)=>{const s=String(o.status);if(s==='new')return {label:'Accept order',status:'vendor_accepted'};if(s==='vendor_accepted')return {label:'Start preparing',status:'preparing'};if(s==='preparing')return {label:'Mark ready for rider',status:'ready_for_pickup'};return null;};
 if(loading)return <View style={styles.center}><ActivityIndicator size="large" color={GREEN}/><Text style={styles.muted}>Loading Zenzora Vendor…</Text></View>;
 if(!session||!vendor)return <KeyboardAvoidingView style={styles.login} behavior={Platform.OS==='ios'?'padding':undefined}><StatusBar style="dark"/><View style={styles.brandMark}><Ionicons name="storefront" size={30} color="#fff"/></View><Text style={styles.brand}>ZENZORA <Text style={{color:GREEN}}>VENDOR</Text></Text><Text style={styles.subtitle}>Manage your store, orders and menu.</Text><Card><Text style={styles.h2}>{authMode==='login'?'Vendor sign in':'Create vendor account'}</Text>{authMode==='signup'&&<><Field label="Your full name" value={fullName} onChangeText={setFullName} placeholder="Owner full name"/><Field label="Store name" value={storeName} onChangeText={setStoreName} placeholder="Business or restaurant name"/><Field label="Phone number" value={phone} onChangeText={setPhone} placeholder="080…"/><Field label="Store address" value={address} onChangeText={setAddress} placeholder="Full business address"/></>}<Field label="Email address" value={email} onChangeText={setEmail} placeholder="you@store.com" keyboardType="email-address"/><Field label="Password" value={password} onChangeText={setPassword} placeholder={authMode==='signup'?'At least 8 characters':'Enter password'} secureTextEntry/>{!!error&&<Text style={styles.error}>{error}</Text>}<Button title={busy?(authMode==='signup'?'Creating account…':'Signing in…'):(authMode==='signup'?'Create account':'Sign in')} onPress={authMode==='signup'?signUp:signIn} disabled={busy}/><Button title={authMode==='signup'?'Already registered? Sign in':'New vendor? Create account'} outline onPress={()=>{setAuthMode(authMode==='login'?'signup':'login');setError('');}} disabled={busy}/></Card><Text style={styles.muted}>New stores start closed so you can set up your menu before accepting customer orders.</Text></KeyboardAvoidingView>;
 return <View style={styles.app}><StatusBar style="dark"/><View style={styles.header}><View><Text style={styles.eyebrow}>ZENZORA VENDOR</Text><Text style={styles.headerTitle}>{tab==='Home'?'Dashboard':tab}</Text></View><Image source={photo(vendor.store_logo_url,'Store')} style={styles.headerAvatar}/></View>
 <ScrollView style={{flex:1}} contentContainerStyle={{padding:16,paddingBottom:140}} refreshControl={<RefreshControl refreshing={refreshing} onRefresh={refresh} tintColor={GREEN}/>}>
 {tab==='Home'&&<><Card><View style={styles.storeRow}><Image source={photo(vendor.store_logo_url,'Store')} style={styles.storePhoto}/><View style={{flex:1}}><Text style={styles.h2}>{vendor.store_name||'Your store'}</Text><Text style={styles.muted}>{vendor.address||'Add your store address in Profile'}</Text></View><Switch value={vendor.accepting_orders!==false} onValueChange={setStoreOpen} trackColor={{true:GREEN,false:'#CBD4CF'}}/></View><Text style={[styles.small,{marginTop:8}]}>{vendor.accepting_orders===false?'Not accepting new orders':'Open for customer orders'}</Text></Card><View style={styles.statGrid}><Card style={styles.stat}><Text style={styles.muted}>Today's sales</Text><Text style={styles.statValue}>{money(sales)}</Text></Card><Card style={styles.stat}><Text style={styles.muted}>Today's orders</Text><Text style={styles.statValue}>{todays.length}</Text></Card><Card style={styles.stat}><Text style={styles.muted}>Pending orders</Text><Text style={styles.statValue}>{pending}</Text></Card></View><Button title="+ Add new item" onPress={()=>openEditor()}/><Text style={styles.sectionTitle}>Recent orders</Text>{orders.slice(0,4).map(o=><OrderCard key={o.id} order={o} photo={photo} next={nextAction(o)} change={changeStatus} money={money} commissionRate={vendor?.commission_rate}/>)}</>}
 {tab==='Orders'&&<><View style={styles.chips}>{['New','Preparing','Ready','Completed'].map(x=><Chip key={x} title={x} active={orderFilter===x} onPress={()=>setOrderFilter(x)}/>)}</View>{filteredOrders.length?filteredOrders.map(o=><OrderCard key={o.id} order={o} photo={photo} next={nextAction(o)} change={changeStatus} money={money} commissionRate={vendor?.commission_rate}/>):<Empty title={'No '+orderFilter.toLowerCase()+' orders'} text="New customer orders will appear here."/>}</>}
 {tab==='Menu'&&<><View style={styles.rowBetween}><Text style={styles.sectionTitle}>Your menu</Text><Pressable onPress={()=>openEditor()}><Text style={styles.link}>+ Add item</Text></Pressable></View><ScrollView horizontal showsHorizontalScrollIndicator={false} style={{marginBottom:12}}>{['All items',...CATEGORIES].map(x=><Chip key={x} title={x} active={menuFilter===x} onPress={()=>setMenuFilter(x)}/>)}</ScrollView>{filteredItems.length?filteredItems.map(i=><Pressable key={i.id} onPress={()=>openEditor(i)} style={styles.menuCard}><Image source={photo(i.image_url,i.category)} style={styles.menuPhoto}/><View style={{flex:1}}><Text style={styles.itemName}>{i.name}</Text><Text style={styles.muted}>{i.category}</Text><Text style={styles.price}>{money(i.price)}</Text></View><View style={{alignItems:'center'}}><Switch value={!!i.in_stock} onValueChange={()=>toggleItem(i)} trackColor={{true:GREEN,false:'#CBD4CF'}}/><Text style={styles.tiny}>{i.in_stock?'Available':'Paused'}</Text></View></Pressable>):<Empty title="No menu items yet" text="Add your first food or grocery item to start selling."/>}</>}
 {tab==='Profile'&&<><Card><View style={styles.profileHead}><Pressable onPress={pickStorePhoto}><Image source={photo(vendor.store_logo_url,'Store')} style={styles.profilePhoto}/><Text style={styles.link}>Change photo</Text></Pressable><View style={{flex:1}}><Text style={styles.h2}>{vendor.store_name}</Text><Text style={styles.muted}>{session.user.email}</Text></View></View><Field label="Store name" value={storeName} onChangeText={setStoreName}/><Field label="Phone" value={phone} onChangeText={setPhone} keyboardType="phone-pad"/><Field label="Address" value={address} onChangeText={setAddress}/><Button title="Save store profile" onPress={saveStore}/></Card><Card><Text style={styles.h2}>Vendor wallet</Text><Text style={styles.muted}>Available balance</Text><Text style={styles.walletAmount}>{money(wallet?.available_balance)}</Text><Button title="Withdraw" onPress={withdraw} outline/><Text style={styles.sectionTitle}>Transaction history</Text>{transactions.length?transactions.slice(0,8).map(t=><View key={t.id} style={styles.transaction}><View><Text style={styles.itemName}>{t.type==='sale'?'Order sale':'Withdrawal'}</Text><Text style={styles.tiny}>{new Date(t.created_at).toLocaleDateString('en-NG')}</Text></View><Text style={styles.price}>{money(t.amount)}</Text></View>):<Text style={styles.muted}>No transactions yet.</Text>}</Card><Card><Text style={styles.h2}>Store settings</Text><View style={styles.rowBetween}><Text style={styles.body}>Accept new customer orders</Text><Switch value={vendor.accepting_orders!==false} onValueChange={setStoreOpen} trackColor={{true:GREEN,false:'#CBD4CF'}}/></View><Text style={styles.muted}>You can pause incoming orders without hiding your store.</Text></Card><Button title="Sign out" outline onPress={signOut}/></>}
 </ScrollView>
 <View style={styles.nav}>{([{name:'Home',icon:'home-outline'},{name:'Orders',icon:'receipt-outline'},{name:'Menu',icon:'restaurant-outline'},{name:'Profile',icon:'person-circle-outline'}] as any[]).map(n=><Pressable key={n.name} onPress={()=>setTab(n.name)} style={styles.navItem}><Ionicons name={n.icon} size={24} color={tab===n.name?GREEN:'#87918C'}/><Text style={[styles.navText,{color:tab===n.name?GREEN:'#87918C'}]}>{n.name}</Text></Pressable>)}</View>
 <Modal visible={withdrawOpen} animationType="slide" onRequestClose={()=>setWithdrawOpen(false)}><KeyboardAvoidingView style={{flex:1,backgroundColor:BG}} behavior={Platform.OS==='ios'?'padding':undefined}><View style={styles.modalHeader}><Pressable onPress={()=>setWithdrawOpen(false)}><Ionicons name="close" size={28} color={INK}/></Pressable><Text style={styles.h2}>Withdraw funds</Text><View style={{width:28}}/></View><ScrollView contentContainerStyle={{padding:16}}><Card><Text style={styles.muted}>Available balance</Text><Text style={styles.walletAmount}>{money(wallet?.available_balance)}</Text><Field label="Amount (minimum ₦1,000)" value={withdrawAmount} onChangeText={setWithdrawAmount} keyboardType="numeric" placeholder="1000"/><Field label="Bank name" value={bankName} onChangeText={setBankName} placeholder="Bank name"/><Field label="Account number" value={accountNumber} onChangeText={setAccountNumber} keyboardType="number-pad" placeholder="10-digit account number"/><Field label="Account name" value={accountName} onChangeText={setAccountName} placeholder="Account holder name"/><Button title={busy?'Submitting…':'Submit withdrawal request'} onPress={submitWithdrawal} disabled={busy}/></Card></ScrollView></KeyboardAvoidingView></Modal><Modal visible={modal} animationType="slide" onRequestClose={()=>setModal(false)}><KeyboardAvoidingView style={{flex:1,backgroundColor:BG}} behavior={Platform.OS==='ios'?'padding':undefined}><View style={styles.modalHeader}><Pressable onPress={()=>setModal(false)}><Ionicons name="close" size={28} color={INK}/></Pressable><Text style={styles.h2}>{editItem?'Edit item':'Add new item'}</Text><View style={{width:28}}/></View><ScrollView contentContainerStyle={{padding:16,paddingBottom:60}}><Image source={imageUri?{uri:imageUri}:photo(editItem?.image_url,category)} style={styles.preview}/><Button title="Tap to upload photo" outline onPress={()=>Alert.alert('Choose photo','Select a source',[{text:'Gallery',onPress:()=>pickPhoto(false)},{text:'Camera',onPress:()=>pickPhoto(true)},{text:'Cancel',style:'cancel'}])}/><Text style={styles.muted}>Vendor photo appears in the customer app. Without an upload, the customer app uses its category photo.</Text><Field label="Item name" value={itemName} onChangeText={setItemName} placeholder="e.g. Party jollof rice"/><Text style={styles.label}>Category</Text><View style={styles.chips}>{CATEGORIES.map(c=><Chip key={c} title={c} active={category===c} onPress={()=>setCategory(c)}/>)}</View><Field label="Price (₦)" value={price} onChangeText={setPrice} placeholder="2500" keyboardType="numeric"/><Text style={styles.label}>Description</Text><TextInput value={description} onChangeText={setDescription} multiline style={[styles.input,{height:90,textAlignVertical:'top'}]} placeholder="Describe this item"/><View style={styles.rowBetween}><Text style={styles.body}>Available to order</Text><Switch value={available} onValueChange={setAvailable} trackColor={{true:GREEN,false:'#CBD4CF'}}/></View><Button title={busy?'Saving…':'Save item'} onPress={saveItem} disabled={busy}/></ScrollView></KeyboardAvoidingView></Modal>
 </View>;
}
function Chip({title,active,onPress}:any){return <Pressable onPress={onPress} style={[styles.chip,active&&styles.chipActive]}><Text style={[styles.chipText,active&&{color:'#fff'}]}>{title}</Text></Pressable>}
function Empty({title,text}:any){return <View style={styles.empty}><Image source={photo(undefined,'Main meals')} style={styles.emptyImage}/><Text style={styles.h2}>{title}</Text><Text style={styles.muted}>{text}</Text></View>}
function OrderCard({order,photo,next,change,money,commissionRate:vendorCommissionRate}:any){
 const [pickupCode,setPickupCode]=useState('');
 const [pickupCodeBusy,setPickupCodeBusy]=useState(false);
 const lines=Array.isArray(order?.items)?order.items:[];
 const foodSubtotal=Number(order?.total||0);
 const deliveryFee=Number(order?.delivery_fee||0);
 const discount=Number(order?.discount_amount||0);
 const customerTotal=Math.max(0,foodSubtotal-discount+deliveryFee);
 const rate=Number(order?.commission_rate??vendorCommissionRate??10);
 const recordedCommission=Number(order?.commission_amount||0);
 const commission=recordedCommission>0?recordedCommission:Math.max(0,foodSubtotal*rate/100);
 const vendorNet=order?.vendor_net!==null&&order?.vendor_net!==undefined
  ? Number(order.vendor_net)
  : Math.max(0,foodSubtotal-commission);
 const address=String(order?.delivery_address||'').trim();
 const notes=String(order?.notes||'').trim();
 const canShowHandoverCode=!!order?.rider_id&&['rider_accepted','arrived_pickup','accepted','arrived_at_vendor'].includes(String(order?.status));
 const showHandoverCode=async()=>{
  if(!supabase||pickupCodeBusy)return;
  setPickupCodeBusy(true);
  try{
   const {data,error}=await supabase.rpc('vendor_get_order_pickup_code',{p_order_id:order.id});
   if(error)throw error;
   const code=String(data||'').trim();
   if(!/^[0-9]{6}$/.test(code))throw new Error('The rider handover code is unavailable. Refresh the order and try again.');
   setPickupCode(code);
  }catch(e:any){Alert.alert('Could not show handover code',e.message||'Please try again.');}
  finally{setPickupCodeBusy(false);}
 };
 return <View style={styles.card}>
  <View style={styles.rowBetween}>
   <Text style={styles.h2}>Order #{order.order_number||String(order.id).slice(0,7)}</Text>
   <Text style={styles.status}>{String(order.status||'new').replace(/_/g,' ')}</Text>
  </View>
  <Text style={styles.body}>{order.customer_name||'Customer'} · {order.customer_phone||'No phone'}</Text>
  <Text style={styles.muted}>{order.created_at?new Date(order.created_at).toLocaleString('en-NG'):'Time unavailable'}</Text>
  {order.scheduled_for&&<Text style={styles.small}>Scheduled: {new Date(order.scheduled_for).toLocaleString('en-NG')}</Text>}
  {!!address&&<View style={{marginTop:10}}><Text style={styles.label}>Customer drop-off</Text><Text style={styles.body}>{address}</Text></View>}
  {!!notes&&<View style={{marginTop:10}}><Text style={styles.label}>Order instructions</Text><Text style={styles.body}>{notes}</Text></View>}
  {lines.length>0&&<View style={{marginTop:10}}>
   <Text style={styles.label}>Items ({lines.length})</Text>
   {lines.map((it:any,i:number)=>{
    const quantity=Number(it.quantity||it.qty||1);
    const name=it.name||it.title||it.item_name||'Item';
    const modifierValue=it.options??it.modifiers??it.addons??it.selected_options;
    const modifierText=Array.isArray(modifierValue)
     ? modifierValue.map((x:any)=>typeof x==='string'?x:(x?.name||x?.option_name||JSON.stringify(x))).join(', ')
     : typeof modifierValue==='string'?modifierValue:modifierValue&&typeof modifierValue==='object'?JSON.stringify(modifierValue):'';
    const itemNote=String(it.note||it.notes||it.special_instructions||'').trim();
    return <View key={String(it.id||it.menu_item_id||i)} style={{paddingVertical:8,borderBottomWidth:i===lines.length-1?0:1,borderColor:LINE}}>
     <View style={styles.rowBetween}>
      <Text style={[styles.body,{flex:1,fontWeight:'700'}]}>{quantity} × {name}</Text>
      <Text style={styles.body}>{money(Number(it.line_total??(Number(it.price||it.unit_price||0)*quantity)))}</Text>
     </View>
     {!!modifierText&&<Text style={styles.muted}>Options: {modifierText.slice(0,300)}</Text>}
     {!!itemNote&&<Text style={styles.muted}>Item note: {itemNote.slice(0,300)}</Text>}
    </View>;
   })}
  </View>}
  <View style={{marginTop:10,paddingTop:10,borderTopWidth:1,borderColor:LINE,gap:6}}>
   <View style={styles.rowBetween}><Text style={styles.muted}>Food subtotal</Text><Text style={styles.body}>{money(foodSubtotal)}</Text></View>
   <View style={styles.rowBetween}><Text style={styles.muted}>Delivery fee</Text><Text style={styles.body}>{money(deliveryFee)}</Text></View>
   {discount>0&&<View style={styles.rowBetween}><Text style={styles.muted}>Customer discount</Text><Text style={styles.body}>−{money(discount)}</Text></View>}
   <View style={styles.rowBetween}><Text style={styles.body}>Customer total</Text><Text style={styles.price}>{money(customerTotal)}</Text></View>
   <View style={styles.rowBetween}><Text style={styles.muted}>Platform commission {order?.vendor_net==null?'(estimated)':''}</Text><Text style={styles.body}>{money(commission)}</Text></View>
   <View style={styles.rowBetween}><Text style={styles.muted}>Vendor earnings {order?.vendor_net==null?'(estimated)':''}</Text><Text style={styles.price}>{money(vendorNet)}</Text></View>
  </View>
  {canShowHandoverCode&&<View style={{marginTop:12,padding:12,backgroundColor:'#EAF8F0',borderRadius:12}}>
   <Text style={{fontWeight:'900',color:'#08783E'}}>Rider handover</Text>
   <Text style={{fontSize:12,color:'#42634F',marginTop:3}}>Show the six-digit code to the rider. The rider must enter it before leaving with the order.</Text>
   <Pressable onPress={showHandoverCode} disabled={pickupCodeBusy} style={[styles.button,{marginTop:8,backgroundColor:'#08783E'}]}>
    <Text style={styles.buttonText}>{pickupCodeBusy?'Generating…':'Show 6-digit handover code'}</Text>
   </Pressable>
   {!!pickupCode&&<Text style={{fontSize:28,fontWeight:'950',letterSpacing:8,color:'#08783E',textAlign:'center',paddingVertical:10}}>{pickupCode}</Text>}
  </View>}
  {next&&<Pressable onPress={()=>change(order,next.status)} style={styles.button}><Text style={styles.buttonText}>{next.label}</Text></Pressable>}
 </View>;
}
const styles=StyleSheet.create({app:{flex:1,backgroundColor:BG},center:{flex:1,alignItems:'center',justifyContent:'center',gap:12,backgroundColor:BG},login:{flex:1,backgroundColor:BG,justifyContent:'center',padding:22},brandMark:{width:58,height:58,borderRadius:18,backgroundColor:GREEN,alignItems:'center',justifyContent:'center',marginBottom:14},brand:{fontSize:25,fontWeight:'900',color:INK,letterSpacing:1},subtitle:{fontSize:14,color:MUTED,marginTop:6,marginBottom:22},header:{height:76,backgroundColor:'#fff',borderBottomWidth:1,borderColor:LINE,paddingHorizontal:18,flexDirection:'row',alignItems:'center',justifyContent:'space-between'},eyebrow:{fontSize:10,fontWeight:'900',color:GREEN,letterSpacing:1.4},headerTitle:{fontSize:22,fontWeight:'900',color:INK,marginTop:2},headerAvatar:{width:42,height:42,borderRadius:14,backgroundColor:BG},card:{backgroundColor:'#fff',borderRadius:16,padding:16,marginBottom:14,borderWidth:1,borderColor:'#EDF1EE'},h2:{fontSize:17,fontWeight:'800',color:INK},muted:{fontSize:12,color:MUTED,marginTop:4,lineHeight:18},small:{fontSize:12,color:GREEN,fontWeight:'700'},body:{fontSize:13,color:INK},label:{fontSize:12,fontWeight:'700',color:INK,marginBottom:6},input:{height:48,borderWidth:1,borderColor:LINE,borderRadius:12,paddingHorizontal:13,color:INK,backgroundColor:'#fff',marginBottom:4},button:{height:48,borderRadius:13,backgroundColor:GREEN,alignItems:'center',justifyContent:'center',marginTop:12,paddingHorizontal:14},outline:{backgroundColor:'#fff',borderWidth:1.5,borderColor:GREEN},buttonText:{color:'#fff',fontWeight:'800',fontSize:14},error:{color:'#B42318',fontSize:12,marginVertical:8},storeRow:{flexDirection:'row',alignItems:'center',gap:12},storePhoto:{width:64,height:64,borderRadius:16,backgroundColor:BG},statGrid:{flexDirection:'row',flexWrap:'wrap',gap:8,marginVertical:2},stat:{flexGrow:1,minWidth:'30%',padding:12},statValue:{fontSize:19,fontWeight:'900',color:INK,marginTop:7},sectionTitle:{fontSize:17,fontWeight:'900',color:INK,marginTop:10,marginBottom:10},chips:{flexDirection:'row',flexWrap:'wrap',gap:7,marginVertical:10},chip:{paddingHorizontal:13,paddingVertical:9,borderRadius:999,borderWidth:1,borderColor:LINE,backgroundColor:'#fff'},chipActive:{backgroundColor:GREEN,borderColor:GREEN},chipText:{fontSize:12,fontWeight:'700',color:MUTED},rowBetween:{flexDirection:'row',alignItems:'center',justifyContent:'space-between',gap:8},link:{color:GREEN,fontSize:13,fontWeight:'800'},menuCard:{backgroundColor:'#fff',borderRadius:16,padding:10,marginBottom:10,flexDirection:'row',alignItems:'center',gap:12,borderWidth:1,borderColor:LINE},menuPhoto:{width:64,height:64,borderRadius:12,backgroundColor:BG},itemName:{fontSize:14,fontWeight:'800',color:INK},price:{fontSize:14,fontWeight:'900',color:GREEN,marginTop:4},tiny:{fontSize:10,color:MUTED,marginTop:3},profileHead:{flexDirection:'row',alignItems:'center',gap:14,marginBottom:16},profilePhoto:{width:82,height:82,borderRadius:20,backgroundColor:BG},walletAmount:{fontSize:28,fontWeight:'900',color:INK,marginTop:8,marginBottom:10},transaction:{paddingVertical:10,borderBottomWidth:1,borderColor:LINE,flexDirection:'row',justifyContent:'space-between'},nav:{height:68,backgroundColor:'#fff',borderTopWidth:1,borderColor:LINE,flexDirection:'row',justifyContent:'space-around',alignItems:'center',paddingBottom:4},navItem:{flex:1,alignItems:'center',justifyContent:'center',gap:2,minHeight:56},navText:{fontSize:11,fontWeight:'700'},empty:{alignItems:'center',padding:20,backgroundColor:'#fff',borderRadius:16,marginTop:6},emptyImage:{width:'100%',height:135,borderRadius:14,marginBottom:14},status:{fontSize:10,fontWeight:'800',color:GREEN,backgroundColor:'#E8F7F0',paddingHorizontal:9,paddingVertical:6,borderRadius:20,textTransform:'capitalize'},orderLine:{flexDirection:'row',alignItems:'center',gap:9,marginTop:10},orderPhoto:{width:42,height:42,borderRadius:10,backgroundColor:BG},profilePhotoPlaceholder:{backgroundColor:GREEN},modalHeader:{height:60,backgroundColor:'#fff',paddingHorizontal:16,flexDirection:'row',alignItems:'center',justifyContent:'space-between',borderBottomWidth:1,borderColor:LINE},preview:{width:'100%',height:200,borderRadius:16,backgroundColor:'#E9F0EC',marginBottom:10}});
function Card({children,style}:any){return <View style={[styles.card,style]}>{children}</View>;}
function Button({title,onPress,outline=false,disabled=false}:any){return <Pressable disabled={disabled} onPress={onPress} style={[styles.button,outline&&styles.outline,disabled&&{opacity:.55}]}><Text style={[styles.buttonText,outline&&{color:GREEN}]}>{title}</Text></Pressable>;}
function Field({label,value,onChangeText,placeholder,keyboardType,secureTextEntry}:any){return <View style={{marginBottom:12}}><Text style={styles.label}>{label}</Text><TextInput value={value} onChangeText={onChangeText} placeholder={placeholder} placeholderTextColor="#A0AAA5" keyboardType={keyboardType} secureTextEntry={secureTextEntry} autoCapitalize={keyboardType==='email-address'?'none':'sentences'} autoCorrect={false} blurOnSubmit={false} style={styles.input}/></View>;}
