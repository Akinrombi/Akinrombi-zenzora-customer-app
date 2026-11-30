import { useEffect, useState } from 'react';
import App from './App';
import PackageDelivery from './PackageDelivery';
import { supabase } from './lib/supabase';
import { ArrowLeft, Package, X } from 'lucide-react';

export default function AppShell(){
 const [userId,setUserId]=useState<string|null>(null);
 const [packagesOpen,setPackagesOpen]=useState(false);
 const [notice,setNotice]=useState('');
 useEffect(()=>{if(!supabase)return;supabase.auth.getSession().then(({data})=>setUserId(data.session?.user?.id||null));const {data:{subscription}}=supabase.auth.onAuthStateChange((_event,session)=>{setUserId(session?.user?.id||null);if(!session)setPackagesOpen(false);});return()=>subscription.unsubscribe();},[]);
 if(packagesOpen&&userId)return <div style={{minHeight:'100vh',background:'#f5f8f6',padding:'12px 16px 30px'}}><div style={{maxWidth:980,margin:'0 auto 12px'}}><button onClick={()=>setPackagesOpen(false)} style={{display:'inline-flex',alignItems:'center',gap:7,border:0,borderRadius:11,padding:'10px 14px',background:'#e7f4eb',color:'#145a3b',fontWeight:800}}><ArrowLeft size={17}/> Back to Zenzora</button></div>{notice&&<div role="status" style={{maxWidth:980,margin:'0 auto 12px',padding:12,borderRadius:12,background:'#fff8e8',color:'#704900',display:'flex',justifyContent:'space-between',gap:8}}>{notice}<button onClick={()=>setNotice('')} aria-label="Dismiss notice" style={{border:0,background:'transparent',color:'inherit'}}><X size={16}/></button></div>}<PackageDelivery userId={userId} onNotice={setNotice}/></div>;
 return <><App/>{userId&&<button onClick={()=>setPackagesOpen(true)} style={{position:'fixed',right:18,bottom:'calc(88px + env(safe-area-inset-bottom,0px))',zIndex:950,display:'inline-flex',alignItems:'center',gap:8,border:0,borderRadius:999,padding:'13px 17px',background:'linear-gradient(135deg,#0b8b52,#075b43)',color:'#fff',fontWeight:900,boxShadow:'0 8px 24px rgba(7,91,67,.28)'}}><Package size={18}/> Send package</button>}</>;
}
