import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/default_images.dart';
import '../../core/widgets/default_image.dart';
import '../../services/customer_data_service.dart';

class OrdersPage extends StatelessWidget {
 const OrdersPage({super.key});
 @override
 Widget build(BuildContext context){
  return Scaffold(
   appBar:AppBar(title:const Text('Your orders')),
   body:FutureBuilder<List<Map<String,dynamic>>>(
    future:CustomerDataService.fetchOrders(),
    builder:(context,snapshot){
     if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
     if(snapshot.hasError)return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
      const Text('Orders could not load.'),
      TextButton(onPressed:()=>context.go('/activity'),child:const Text('Retry')),
     ]));
     final rows=snapshot.data??[];
     if(rows.isEmpty)return Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[
      DefaultImage(imageUrl:null,fallbackUrl:DefaultImages.delivery,width:220,height:150),
      const SizedBox(height:14),
      const Text('No orders yet',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800)),
      const Text('Your order history will appear here.'),
      const SizedBox(height:12),
      FilledButton(onPressed:()=>context.go('/'),child:const Text('Order now')),
     ])));
     return ListView.builder(
      padding:const EdgeInsets.all(16),
      itemCount:rows.length,
      itemBuilder:(context,index){
       final order=rows[index];
       final created=DateTime.parse(order['created_at'].toString()).toLocal();
       return Card(child:ListTile(
        leading:const CircleAvatar(child:Icon(Icons.receipt_long)),
        title:Text(order['order_number']?.toString()??'Order'),
        subtitle:Text('${order['status']} • ${DateFormat('d MMM, h:mm a').format(created)}'),
        trailing:Text(NumberFormat.currency(locale:'en_NG',symbol:'₦',decimalDigits:0).format(order['total']??0)),
        onTap:()=>context.push('/order/${order['id']}'),
       ));
      },
     );
    },
   ),
  );
 }
}
