import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import '../../services/supabase_service.dart';
import '../../services/customer_data_service.dart';

class OrderDetailPage extends StatelessWidget {
 const OrderDetailPage({super.key,required this.orderId});
 final String orderId;

 @override
 Widget build(BuildContext context) {
  return Scaffold(
   appBar:AppBar(title:const Text('Order details')),
   body:FutureBuilder<Map<String,dynamic>?>(
    future:CustomerDataService.fetchOrder(orderId),
    builder:(context,snapshot){
     if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
     if(snapshot.hasError||snapshot.data==null)return const Center(child:Text('This order could not be loaded.'));
     final order=snapshot.data!;
     final items=(order['items'] as List? ?? const []);
     final pendingPaystack=order['payment_status']=='pending'&&order['customer_payment_method']=='paystack';
     return ListView(padding:const EdgeInsets.all(16),children:[
      Text(order['order_number']?.toString()??'Order',style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800)),
      Card(child:ListTile(title:Text('Status: ${order['status']}'),subtitle:Text('Payment: ${order['payment_status']}'))),
      const SizedBox(height:12),
      const Text('Items',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
      ...items.map((entry){final item=Map<String,dynamic>.from(entry);return ListTile(title:Text(item['name']?.toString()??'Item'),subtitle:Text('Qty ${item['quantity']??1}'),trailing:Text('₦${item['price']??0}'));}),
      ListTile(title:const Text('Delivery address'),subtitle:Text(order['delivery_address']?.toString()??'')),
      ListTile(title:const Text('Delivery fee'),trailing:Text(NumberFormat.currency(locale:'en_NG',symbol:'₦').format(order['delivery_fee']??0))),
      ListTile(title:const Text('Total'),trailing:Text(NumberFormat.currency(locale:'en_NG',symbol:'₦').format(order['total']??0))),
      if(pendingPaystack)FilledButton(
       onPressed:()async{
        try{
         final response=await SupabaseService.client!.functions.invoke('paystack-initialize',body:{'order_id':orderId});
         final data=Map<String,dynamic>.from(response.data as Map);
         final url=Uri.parse(data['authorization_url'].toString());
         final opened=await launchUrl(url,mode:LaunchMode.externalApplication);
         if(opened&&context.mounted)context.push('/payment-result/$orderId?reference=${Uri.encodeComponent(data['reference'].toString())}');
        }on FunctionException catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.details?.toString()??'Could not restart payment.')));}
        catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
       },
       child:const Text('Complete Paystack payment'),
      ),
      if(order['status']=='delivered')FilledButton(onPressed:()=>context.push('/review/${order['id']}'),child:const Text('Rate your order')),
     ]);
    },
   ),
  );
 }
}
