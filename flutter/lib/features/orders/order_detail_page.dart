import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import '../../services/supabase_service.dart';
import '../../services/customer_data_service.dart';

class OrderDetailPage extends StatefulWidget {
 const OrderDetailPage({super.key,required this.orderId});
 final String orderId;
 @override State<OrderDetailPage> createState()=>_OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
 Map<String,dynamic>? order;
 StreamSubscription<List<Map<String,dynamic>>>? _subscription;
 String? _lastStatus;
 bool _loading=true;

 @override void initState(){super.initState();_start();}
 Future<void> _start() async {
  try {
   final initial=await CustomerDataService.fetchOrder(widget.orderId);
   if(!mounted)return;
   setState(()=>order=initial);
   _lastStatus=initial?['status']?.toString();
   setState(()=>_loading=false);
   _subscription=SupabaseService.client!.from('orders').stream(primaryKey:['id']).eq('id',widget.orderId).listen((rows){
    if(rows.isEmpty||!mounted)return;
    final next=Map<String,dynamic>.from(rows.first);
    final status=next['status']?.toString();
    final changed=_lastStatus!=null&&status!=_lastStatus;
    _lastStatus=status;
    setState(()=>order=next);
    if(changed)_announce(status);
   },onError:(Object e){});
  } catch(_){if(mounted)setState(()=>_loading=false);}
 }
 String? _messageFor(String? status){
  switch(status){
   case 'accepted':
   case 'vendor_accepted': return 'Vendor don accept your order. Dem go soon start prepare am.';
   case 'preparing': return 'Your food don enter kitchen. Vendor dey prepare am.';
   case 'ready_for_pickup':
   case 'ready_for_rider': return 'Your food don ready. We dey arrange rider pickup.';
   case 'rider_accepted': return 'Rider don accept this delivery and dey come for your order.';
   case 'arrived_at_vendor':
   case 'arrived_pickup': return 'Rider don reach the vendor to collect your order.';
   case 'picked_up': return 'Rider don pick your order. E dey come your way.';
   case 'on_the_way': return 'Your order don leave the vendor. Rider dey bring am come.';
   case 'arrived_at_customer': return 'Rider don reach your delivery address. Abeg meet the rider.';
   case 'delivered': return 'Your order don land. Enjoy your food!';
   case 'cancelled': return 'Your order don cancel. Please contact Zenzora support.';
   default:return null;
  }
 }
 Future<void> _announce(String? status) async {
  final message=_messageFor(status);if(message==null)return;
  if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message),duration:const Duration(seconds:5)));
 }
 @override void dispose(){_subscription?.cancel();super.dispose();}

 @override Widget build(BuildContext context) {
  if(_loading)return const Scaffold(body:Center(child:CircularProgressIndicator()));
  final current=order;
  if(current==null)return const Scaffold(body:Center(child:Text('This order could not be loaded.')));
  final items=(current['items'] as List? ?? const []);
  final pendingPaystack=current['payment_status']=='pending'&&current['customer_payment_method']=='paystack';
  return Scaffold(appBar:AppBar(title:const Text('Order details'),actions:[IconButton(onPressed:()async{await _subscription?.cancel();setState(()=>_loading=true);await _start();},icon:const Icon(Icons.refresh))]),body:ListView(padding:const EdgeInsets.all(16),children:[
   Text(current['order_number']?.toString()??'Order',style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800)),
   Card(child:ListTile(title:Text('Status: ${current['status']}'),subtitle:Text('Payment: ${current['payment_status']}'))),
   const SizedBox(height:12),const Text('Items',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
   ...items.map((entry){final item=Map<String,dynamic>.from(entry);return ListTile(title:Text(item['name']?.toString()??'Item'),subtitle:Text('Qty ${item['quantity']??1}'),trailing:Text('₦${item['price']??0}'));}),
   ListTile(title:const Text('Delivery address'),subtitle:Text(current['delivery_address']?.toString()??'')),
   ListTile(title:const Text('Delivery fee'),trailing:Text(NumberFormat.currency(locale:'en_NG',symbol:'₦').format(current['delivery_fee']??0))),
   ListTile(title:const Text('Total'),trailing:Text(NumberFormat.currency(locale:'en_NG',symbol:'₦').format(current['total']??0))),
   if(pendingPaystack)FilledButton(onPressed:()async{try{final response=await SupabaseService.client!.functions.invoke('paystack-initialize',body:{'order_id':widget.orderId});final data=Map<String,dynamic>.from(response.data as Map);final url=Uri.parse(data['authorization_url'].toString());final opened=await launchUrl(url,mode:LaunchMode.externalApplication);if(opened&&context.mounted)context.push('/payment-result/${widget.orderId}?reference=${Uri.encodeComponent(data['reference'].toString())}');}on FunctionException catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.details?.toString()??'Could not restart payment.')));}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}},child:const Text('Complete Paystack payment')),
   if(current['status']=='delivered')FilledButton(onPressed:()=>context.push('/review/${current['id']}'),child:const Text('Rate your order')),
  ]));
 }
}
