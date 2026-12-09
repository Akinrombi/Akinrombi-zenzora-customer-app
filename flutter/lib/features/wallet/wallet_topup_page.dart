import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../services/supabase_service.dart';

class WalletTopupPage extends StatefulWidget {const WalletTopupPage({super.key, this.reference});final String? reference;@override State<WalletTopupPage> createState()=>_WalletTopupPageState();}
class _WalletTopupPageState extends State<WalletTopupPage>{final amount=TextEditingController();bool busy=false;String? reference,message;
 @override void initState(){super.initState();reference=widget.reference;}
 Future<void> start()async{final n=double.tryParse(amount.text.trim());if(n==null||n<500||n>500000||n.roundToDouble()!=n){setState(()=>message='Enter a whole amount between ₦500 and ₦500,000.');return;}final c=SupabaseService.client;if(c==null)return;setState(()=>busy=true);try{final r=await c.functions.invoke('wallet-paystack',body:{'action':'initialize','amount':n.toInt(),'platform':'native'});final d=Map<String,dynamic>.from(r.data as Map);reference=d['reference'].toString();final prefs=await SharedPreferences.getInstance();await prefs.setString('zenzora_pending_wallet_reference',reference!);final url=Uri.parse(d['authorization_url'].toString());if(!await launchUrl(url,mode:LaunchMode.externalApplication))throw Exception('Could not open Paystack.');setState(()=>message='Complete payment in Paystack. Zenzora will reopen and verify your top-up automatically.');}on FunctionException catch(e){setState(()=>message=e.details?.toString()??e.reasonPhrase??'Could not start top-up.');}catch(e){setState(()=>message=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
 Future<void> verify()async{if(reference==null)return;final c=SupabaseService.client;if(c==null)return;setState(()=>busy=true);try{final r=await c.functions.invoke('wallet-paystack',body:{'action':'verify','reference':reference});final d=Map<String,dynamic>.from(r.data as Map);if(d['success']==true&&mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Wallet funded. New balance: ₦${d['balance']}')));context.go('/wallet');}else{setState(()=>message=d['error']?.toString()??'Payment not confirmed yet.');}}on FunctionException catch(e){setState(()=>message=e.details?.toString()??e.reasonPhrase??'Could not verify top-up.');}catch(e){setState(()=>message=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
 @override void dispose(){amount.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Add money')),body:ListView(padding:const EdgeInsets.all(20),children:[
  const Text('Fund your Zenzora wallet securely with Paystack.',style:TextStyle(fontSize:16)),
  const SizedBox(height:20),TextField(controller:amount,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Amount (NGN)',prefixText:'₦',helperText:'Minimum ₦500 • Maximum ₦500,000')),
  const SizedBox(height:16),SizedBox(width:double.infinity,child:FilledButton(onPressed:busy?null:start,style:FilledButton.styleFrom(backgroundColor:AppColors.green,minimumSize:const Size.fromHeight(52)),child:busy?const CircularProgressIndicator():const Text('Continue to Paystack'))),
  if(reference!=null)...[const SizedBox(height:20),Text('Payment reference: $reference'),SizedBox(height:12),FilledButton.tonal(onPressed:busy?null:verify,child:const Text('I have paid — verify top-up'))],
  if(message!=null)Padding(padding:const EdgeInsets.only(top:16),child:Text(message!,style:const TextStyle(color:AppColors.green)))
 ]));
}
