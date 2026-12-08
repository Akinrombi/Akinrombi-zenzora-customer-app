import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../services/supabase_service.dart';

class PaymentResultPage extends StatefulWidget {const PaymentResultPage({super.key,required this.orderId,required this.reference});final String orderId,reference;@override State<PaymentResultPage> createState()=>_PaymentResultPageState();}
class _PaymentResultPageState extends State<PaymentResultPage>{bool busy=false;String? message;
 Future<void> verify()async{final c=SupabaseService.client;if(c==null)return;setState(()=>busy=true);try{final r=await c.functions.invoke('paystack-verify',body:{'reference':widget.reference});final d=Map<String,dynamic>.from(r.data as Map);if(d['success']==true){if(mounted)context.go('/order/${widget.orderId}');}else{setState(()=>message=d['error']?.toString()??'Payment has not been confirmed yet.');}}on FunctionException catch(e){setState(()=>message=e.details?.toString()??e.reasonPhrase??'Payment verification failed.');}catch(e){setState(()=>message=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Confirm payment')),body:Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
  const Icon(Icons.lock_clock,size:64,color:AppColors.green),const SizedBox(height:16),const Text('Confirm your Paystack payment',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800),textAlign:TextAlign.center),
  const SizedBox(height:8),const Text('After completing payment in your browser, return here and verify it. Your order will only be marked paid after Paystack confirms it.',textAlign:TextAlign.center),
  if(message!=null)Padding(padding:const EdgeInsets.all(12),child:Text(message!,style:const TextStyle(color:Colors.red))),
  const SizedBox(height:16),SizedBox(width:double.infinity,child:FilledButton(onPressed:busy?null:verify,child:busy?const CircularProgressIndicator():const Text('I have paid — verify now'))),
  TextButton(onPressed:()=>context.go('/order/${widget.orderId}'),child:const Text('View order status'))
 ]))));
}
