import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/supabase_service.dart';
import 'package:intl/intl.dart';
import '../../services/customer_data_service.dart';

class OrderDetailPage extends StatelessWidget {const OrderDetailPage({super.key,required this.orderId});final String orderId;
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Order details')),body:FutureBuilder<Map<String,dynamic>?>(future:CustomerDataService.fetchOrder(orderId),builder:(context,s){
  if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
  if(s.hasError||s.data==null)return const Center(child:Text('This order could not be loaded.'));
  final o=s.data!;final items=(o['items'] as List? ?? const []);
  return ListView(padding:const EdgeInsets.all(16),children:[
   Text(o['order_number']?.toString()??'Order',style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800)),
   Card(child:ListTile(title:Text('Status: ${o['status']}'),subtitle:Text('Payment: ${o['payment_status']}'))),
   const SizedBox(height:12),const Text('Items',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
   ...items.map((e){final x=Map<String,dynamic>.from(e);return ListTile(title:Text(x['name']?.toString()??'Item'),subtitle:Text('Qty ${x['quantity']??1}'),trailing:Text('₦${x['price']??0}'));}),
   ListTile(title:const Text('Delivery address'),subtitle:Text(o['delivery_address']?.toString()??'')),
   ListTile(title:const Text('Total'),trailing:Text(NumberFormat.currency(locale:'en_NG',symbol:'₦').format(o['total']??0))),
   if(o['payment_status']=='pending'&&o['customer_payment_method']=='paystack')FilledButton(onPressed:()async{try{final r=await SupabaseService.client!.functions.invoke('paystack-initialize',body:{'order_id':widget.orderId});final d=Map<String,dynamic>.from(r.data as Map);final url=Uri.parse(d['authorization_url'].toString());if(await launchUrl(url,mode:LaunchMode.externalApplication)&&context.mounted)context.push('/payment-result/${widget.orderId}?reference=${Uri.encodeComponent(d['reference'].toString())}');}on FunctionException catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.details?.toString()??'Could not restart payment.')));}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}},child:const Text('Complete Paystack payment')),\n   if(o['status']=='delivered')FilledButton(onPressed:()=>context.push('/review/${o['id']}'),child:const Text('Rate your order'))
  ]);
 }));
}
