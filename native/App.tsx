import React, { useEffect, useState } from 'react';
import {
  ActivityIndicator, Alert, FlatList, KeyboardAvoidingView, Platform, Pressable,
  SafeAreaView, ScrollView, StatusBar, StyleSheet, Text, TextInput, View,
} from 'react-native';
import * as Location from 'expo-location';
import { GoogleSignin } from '@react-native-google-signin/google-signin';
import { supabase, configReady } from './src/lib/supabase';

type Vendor = { id: string; store_name: string; address?: string; store_type?: string; is_open?: boolean; accepting_orders?: boolean; store_logo_url?: string };
type MenuItem = { id: string; vendor_id: string; name: string; category?: string; price: number; description?: string; image_url?: string };
type Tab = 'home' | 'orders' | 'rides' | 'profile';

const orange = '#F47721';
const money = (value: number) => new Intl.NumberFormat('en-NG', { style: 'currency', currency: 'NGN', maximumFractionDigits: 0 }).format(Number(value || 0));

GoogleSignin.configure({
  webClientId: process.env.EXPO_PUBLIC_GOOGLE_WEB_CLIENT_ID,
  offlineAccess: false,
});

export default function App() {
  const [session, setSession] = useState<any>(null);
  const [loading, setLoading] = useState(true);
  const [authMode, setAuthMode] = useState<'login' | 'signup'>('login');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [fullName, setFullName] = useState('');
  const [busy, setBusy] = useState(false);
  const [tab, setTab] = useState<Tab>('home');
  const [vendors, setVendors] = useState<Vendor[]>([]);
  const [items, setItems] = useState<MenuItem[]>([]);
  const [selectedVendor, setSelectedVendor] = useState<Vendor | null>(null);
  const [orders, setOrders] = useState<any[]>([]);
  const [rides, setRides] = useState<any[]>([]);
  const [locationText, setLocationText] = useState('Location not set');
  const [locationBusy, setLocationBusy] = useState(false);

  useEffect(() => {
    if (!supabase) { setLoading(false); return; }
    supabase.auth.getSession().then(({ data }) => setSession(data.session)).finally(() => setLoading(false));
    const { data: { subscription } } = supabase.auth.onAuthStateChange((_event, next) => {
      setSession(next);
      setLoading(false);
    });
    return () => subscription.unsubscribe();
  }, []);

  useEffect(() => {
    if (!session?.user || !supabase) return;
    let active = true;
    const load = async () => {
      const uid = session.user.id;
      const [v, o, r] = await Promise.all([
        supabase!.from('customer_vendors').select('id,store_name,address,store_type,is_open,accepting_orders,store_logo_url').order('store_name'),
        supabase!.from('orders').select('*').eq('customer_id', uid).order('created_at', { ascending: false }).limit(40),
        supabase!.from('ride_requests').select('*').eq('customer_user_id', uid).order('created_at', { ascending: false }).limit(40),
      ]);
      if (!active) return;
      if (v.data) setVendors(v.data as Vendor[]);
      if (o.data) setOrders(o.data);
      if (r.data) setRides(r.data);
    };
    void load();
    return () => { active = false; };
  }, [session?.user?.id]);

  const signIn = async () => {
    if (!supabase) return Alert.alert('Setup needed', 'The Supabase settings have not been added to this build.');
    if (!email.trim() || !password) return Alert.alert('Missing details', 'Enter your email and password.');
    setBusy(true);
    const result = authMode === 'login'
      ? await supabase.auth.signInWithPassword({ email: email.trim(), password })
      : await supabase.auth.signUp({ email: email.trim(), password, options: { data: { full_name: fullName.trim() } } });
    setBusy(false);
    if (result.error) return Alert.alert('Could not continue', result.error.message);
    if (authMode === 'signup' && !result.data.session) Alert.alert('Check your email', 'Your account was created. Follow the confirmation instructions if email confirmation is enabled.');
  };

  const googleSignIn = async () => {
    if (!supabase) return Alert.alert('Setup needed', 'Supabase settings are missing.');
    if (!process.env.EXPO_PUBLIC_GOOGLE_WEB_CLIENT_ID) return Alert.alert('Google setup needed', 'Add the Google Web OAuth client ID to the native build configuration.');
    setBusy(true);
    try {
      await GoogleSignin.hasPlayServices({ showPlayServicesUpdateDialog: true });
      const result = await GoogleSignin.signIn();
      if (result.type !== 'success') return;
      const { idToken } = await GoogleSignin.getTokens();
      if (!idToken) throw new Error('Google did not return an ID token. Check the Android OAuth client and signing SHA-1.');
      const { error } = await supabase.auth.signInWithIdToken({ provider: 'google', token: idToken });
      if (error) throw error;
    } catch (error: any) {
      Alert.alert('Google sign-in failed', error?.message || 'Please try again.');
    } finally {
      setBusy(false);
    }
  };

  const getCurrentLocation = async () => {
    setLocationBusy(true);
    try {
      const permission = await Location.requestForegroundPermissionsAsync();
      if (permission.status !== 'granted') {
        Alert.alert('Location permission', 'Allow ZENZORA to access your location while using the app so we can set pickup and delivery points.');
        return;
      }
      const position = await Location.getCurrentPositionAsync({ accuracy: Location.Accuracy.Balanced });
      setLocationText(position.coords.latitude.toFixed(5) + ', ' + position.coords.longitude.toFixed(5));
    } catch (error: any) {
      Alert.alert('Could not get location', error?.message || 'Check that location services are enabled.');
    } finally {
      setLocationBusy(false);
    }
  };

  const openVendor = async (vendor: Vendor) => {
    if (!supabase) return;
    setSelectedVendor(vendor);
    const { data, error } = await supabase.from('menu_items').select('id,vendor_id,name,category,price,description,image_url').eq('vendor_id', vendor.id).eq('in_stock', true).order('name');
    if (error) Alert.alert('Menu unavailable', error.message);
    setItems((data || []) as MenuItem[]);
  };

  const signOut = async () => { await supabase?.auth.signOut(); setSelectedVendor(null); setTab('home'); };

  if (loading) return <SafeAreaView style={styles.center}><ActivityIndicator size="large" color={orange} /><Text style={styles.muted}>Loading ZENZORA…</Text></SafeAreaView>;

  if (!session) return (
    <SafeAreaView style={styles.safe}>
      <StatusBar barStyle="dark-content" backgroundColor="#FFF" />
      <KeyboardAvoidingView behavior={Platform.OS === 'ios' ? 'padding' : undefined} style={styles.authWrap}>
        <View style={styles.brandMark}><Text style={styles.brandO}>Z</Text></View>
        <Text style={styles.brand}>ZENZORA</Text>
        <Text style={styles.tagline}>Everything, delivered.</Text>
        <Text style={styles.heading}>{authMode === 'login' ? 'Welcome back' : 'Create your account'}</Text>
        <Text style={styles.muted}>Sign in to order food, shop and book a ride.</Text>
        {authMode === 'signup' && <TextInput value={fullName} onChangeText={setFullName} placeholder="Full name" style={styles.input} />}
        <TextInput value={email} onChangeText={setEmail} placeholder="Email address" keyboardType="email-address" autoCapitalize="none" style={styles.input} />
        <TextInput value={password} onChangeText={setPassword} placeholder="Password" secureTextEntry style={styles.input} />
        <Pressable style={[styles.primary, busy && styles.disabled]} onPress={signIn} disabled={busy}>
          {busy ? <ActivityIndicator color="#FFF" /> : <Text style={styles.primaryText}>{authMode === 'login' ? 'Sign in' : 'Create account'}</Text>}
        </Pressable>
        <Pressable style={styles.googleButton} onPress={googleSignIn} disabled={busy}>
          <Text style={styles.googleText}>G  Continue with Google</Text>
        </Pressable>
        <Pressable onPress={() => setAuthMode(authMode === 'login' ? 'signup' : 'login')} style={styles.switchAuth}>
          <Text style={styles.switchText}>{authMode === 'login' ? "New to ZENZORA? Create account" : 'Already have an account? Sign in'}</Text>
        </Pressable>
        {!configReady && <Text style={styles.warning}>App setup is incomplete: Supabase environment settings are required.</Text>}
      </KeyboardAvoidingView>
    </SafeAreaView>
  );

  return (
    <SafeAreaView style={styles.safe}>
      <StatusBar barStyle="dark-content" backgroundColor="#FFF" />
      <View style={styles.topbar}>
        <View><Text style={styles.brandSmall}>ZENZORA</Text><Text style={styles.topSub}>Everything, delivered.</Text></View>
        <Pressable style={styles.locationChip} onPress={getCurrentLocation} disabled={locationBusy}>
          {locationBusy ? <ActivityIndicator color={orange} /> : <Text style={styles.locationIcon}>⌖</Text>}
          <Text numberOfLines={1} style={styles.locationLabel}>{locationText === 'Location not set' ? 'Set location' : 'Location set'}</Text>
        </Pressable>
      </View>
      <View style={styles.content}>
        {tab === 'home' && (
          <ScrollView>
            {selectedVendor ? (
              <>
                <Pressable onPress={() => setSelectedVendor(null)}><Text style={styles.back}>‹  All stores</Text></Pressable>
                <Text style={styles.heading}>{selectedVendor.store_name}</Text>
                <Text style={styles.muted}>{selectedVendor.address || 'Menu'}</Text>
                {items.map(item => <View key={item.id} style={styles.listCard}><View style={{flex:1}}><Text style={styles.cardTitle}>{item.name}</Text><Text style={styles.muted}>{item.description || item.category || 'Available now'}</Text></View><Text style={styles.price}>{money(item.price)}</Text></View>)}
                {!items.length && <Text style={styles.empty}>No available menu items at this store right now.</Text>}
              </>
            ) : (
              <>
                <View style={styles.hero}><Text style={styles.heroEyebrow}>WELCOME TO ZENZORA</Text><Text style={styles.heroTitle}>What can we get for you?</Text><Text style={styles.heroBody}>Food, groceries, deliveries and rides in one place.</Text></View>
                <Text style={styles.sectionTitle}>Stores near you</Text>
                {vendors.map(vendor => <Pressable key={vendor.id} style={styles.storeCard} onPress={() => openVendor(vendor)}><View style={styles.storeAvatar}><Text style={styles.storeAvatarText}>{vendor.store_name?.slice(0,1)?.toUpperCase() || 'Z'}</Text></View><View style={{flex:1}}><Text style={styles.cardTitle}>{vendor.store_name}</Text><Text style={styles.muted}>{vendor.address || vendor.store_type || 'Store'}</Text></View><Text style={styles.chevron}>›</Text></Pressable>)}
                {!vendors.length && <Text style={styles.empty}>Stores will appear here when they are available.</Text>}
              </>
            )}
          </ScrollView>
        )}
        {tab === 'orders' && <ScrollView><Text style={styles.heading}>My orders</Text>{orders.map((o,i)=><View key={o.id || i} style={styles.listCard}><View style={{flex:1}}><Text style={styles.cardTitle}>Order {String(o.id || '').slice(0,8)}</Text><Text style={styles.muted}>{o.status || 'Status unavailable'}</Text></View><Text style={styles.price}>{money(o.total_amount || o.total || 0)}</Text></View>)}{!orders.length && <Text style={styles.empty}>Your food and delivery orders will appear here.</Text>}</ScrollView>}
        {tab === 'rides' && <ScrollView><Text style={styles.heading}>My rides</Text>{rides.map((r,i)=><View key={r.id || i} style={styles.listCard}><View style={{flex:1}}><Text style={styles.cardTitle}>Ride {String(r.id || '').slice(0,8)}</Text><Text style={styles.muted}>{r.status || 'Status unavailable'}</Text></View><Text style={styles.price}>{money(r.total_fare || r.fare || 0)}</Text></View>)}{!rides.length && <Text style={styles.empty}>Your ride bookings will appear here.</Text>}</ScrollView>}
        {tab === 'profile' && <View><Text style={styles.heading}>Your account</Text><Text style={styles.muted}>{session.user.email}</Text><View style={styles.listCard}><Text style={styles.cardTitle}>Current location</Text><Text style={styles.muted}>{locationText}</Text></View><Pressable style={styles.secondary} onPress={getCurrentLocation}><Text style={styles.secondaryText}>Use my current location</Text></Pressable><Pressable style={styles.signOut} onPress={signOut}><Text style={styles.signOutText}>Sign out</Text></Pressable></View>}
      </View>
      <View style={styles.tabbar}>
        {(['home','orders','rides','profile'] as Tab[]).map(t=><Pressable key={t} onPress={() => {setTab(t);setSelectedVendor(null);}} style={styles.tab}><Text style={[styles.tabIcon,tab===t&&styles.tabActive]}>{t==='home'?'⌂':t==='orders'?'▤':t==='rides'?'↗':'●'}</Text><Text style={[styles.tabLabel,tab===t&&styles.tabActive]}>{t==='home'?'Home':t==='orders'?'Orders':t==='rides'?'Rides':'Profile'}</Text></Pressable>)}
      </View>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safe:{flex:1,backgroundColor:'#FFF'},center:{flex:1,alignItems:'center',justifyContent:'center',gap:12,backgroundColor:'#FFF'},authWrap:{flex:1,justifyContent:'center',padding:26},brandMark:{width:58,height:58,borderRadius:18,backgroundColor:orange,alignItems:'center',justifyContent:'center',marginBottom:12},brandO:{fontSize:34,fontWeight:'900',color:'#FFF'},brand:{fontSize:27,fontWeight:'900',letterSpacing:2,color:'#171717'},brandSmall:{fontSize:19,fontWeight:'900',letterSpacing:1.4,color:'#171717'},tagline:{fontSize:14,color:'#777',marginBottom:38},topSub:{fontSize:11,color:'#888',marginTop:2},heading:{fontSize:25,fontWeight:'800',color:'#171717',marginTop:18,marginBottom:6},muted:{fontSize:13,color:'#777',lineHeight:19},input:{height:54,borderWidth:1,borderColor:'#E9E9E9',borderRadius:13,paddingHorizontal:15,fontSize:15,marginTop:14,color:'#222',backgroundColor:'#FFF'},primary:{height:54,backgroundColor:orange,borderRadius:13,alignItems:'center',justifyContent:'center',marginTop:20},primaryText:{color:'#FFF',fontWeight:'800',fontSize:16},disabled:{opacity:.6},googleButton:{height:52,borderWidth:1,borderColor:'#E5E5E5',borderRadius:13,alignItems:'center',justifyContent:'center',marginTop:12},googleText:{fontWeight:'700',color:'#222',fontSize:15},switchAuth:{alignItems:'center',marginTop:24},switchText:{color:orange,fontWeight:'700'},warning:{color:'#A15B00',fontSize:12,marginTop:20},topbar:{paddingHorizontal:20,paddingVertical:13,borderBottomWidth:1,borderColor:'#F0F0F0',flexDirection:'row',alignItems:'center',justifyContent:'space-between'},locationChip:{maxWidth:165,flexDirection:'row',alignItems:'center',gap:6,backgroundColor:'#FFF5ED',paddingHorizontal:11,paddingVertical:9,borderRadius:22},locationIcon:{fontSize:18,color:orange},locationLabel:{fontSize:12,color:'#9A4B13',fontWeight:'700'},content:{flex:1,paddingHorizontal:18,paddingTop:12},hero:{backgroundColor:'#FFF1E7',borderRadius:20,padding:22,marginBottom:22},heroEyebrow:{fontSize:10,fontWeight:'900',letterSpacing:1.2,color:'#B95817'},heroTitle:{fontSize:25,fontWeight:'900',color:'#24201D',marginTop:9},heroBody:{fontSize:13,color:'#765E4E',marginTop:8},sectionTitle:{fontSize:18,fontWeight:'800',color:'#222',marginBottom:12},storeCard:{flexDirection:'row',alignItems:'center',gap:12,padding:14,borderWidth:1,borderColor:'#F0F0F0',borderRadius:15,marginBottom:10},storeAvatar:{width:48,height:48,borderRadius:14,backgroundColor:'#FFF1E7',alignItems:'center',justifyContent:'center'},storeAvatarText:{fontSize:20,fontWeight:'900',color:orange},cardTitle:{fontSize:15,fontWeight:'800',color:'#222'},chevron:{fontSize:25,color:orange},listCard:{flexDirection:'row',alignItems:'center',padding:15,borderWidth:1,borderColor:'#EEE',borderRadius:14,marginTop:10,gap:10},price:{fontSize:14,fontWeight:'800',color:orange},empty:{textAlign:'center',color:'#888',padding:25,lineHeight:21},back:{fontSize:15,color:orange,fontWeight:'800',marginTop:4},tabbar:{height:65,borderTopWidth:1,borderColor:'#EEE',flexDirection:'row',alignItems:'center',justifyContent:'space-around'},tab:{alignItems:'center',justifyContent:'center',flex:1,gap:3},tabIcon:{fontSize:20,color:'#999'},tabLabel:{fontSize:11,color:'#888',fontWeight:'600'},tabActive:{color:orange,fontWeight:'900'},secondary:{marginTop:20,borderWidth:1,borderColor:orange,padding:15,borderRadius:12,alignItems:'center'},secondaryText:{color:orange,fontWeight:'800'},signOut:{marginTop:14,backgroundColor:'#FFF0EF',padding:15,borderRadius:12,alignItems:'center'},signOutText:{color:'#C13D35',fontWeight:'800'}}
);
