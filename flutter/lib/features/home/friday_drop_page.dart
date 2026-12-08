import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/default_images.dart';
import '../../core/widgets/default_image.dart';
import '../../services/supabase_service.dart';
import '../../services/cart_store.dart';

class FridayDropPage extends StatelessWidget {const FridayDropPage({super.key});
 @override Widget build(BuildContext context){final c=SupabaseService.client;return Scaffold(appBar:AppBar(title:const Text('Friday Drop')),body:c==null?const Center(child:Text('Sign in to see current offers.')):FutureBuilder<List<Map<String,dynamic>>>(future:c.from('friday_drop_campaigns').select('id,vendor_id,menu_item_id,original_price,sale_price,starts_at,ends_at,menu_items(name,image_url),vendors(store_name)').gte('ends_at',DateTime.now().toUtc().toIso8601String()).order('starts_at'),builder:(context,s){
  if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
  if(s.hasError)return Center(child:Text('Offers could not load: ${s.error}'));
  final rows=s.data??[];if(rows.isEmpty)return const Center(child:Text('There are no active Friday Drop offers right now.'));
  return ListView.builder(padding:const EdgeInsets.all(16),itemCount:rows.length,itemBuilder:(context,i){final x=rows[i],item=Map<String,dynamic>.from(x['menu_items']??{}),store=Map<String,dynamic>.from(x['vendors']??{});return Card(child:ListTile(
   leading:DefaultImage(imageUrl:item['image_url']?.toString(),fallbackUrl:DefaultImages.shawarma,width:68,height:68),
   title:Text(item['name']?.toString()??'Friday Drop item'),
   subtitle:Text('${store['store_name']??'Store'} • Ends ${DateFormat('d MMM').format(DateTime.parse(x['ends_at'].toString()).toLocal())}'),
   trailing:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.end,children:[
    Text(NumberFormat.currency(locale:'en_NG',symbol:'₦',decimalDigits:0).format(x['sale_price']),style:const TextStyle(fontWeight:FontWeight.w800)),
    Text(NumberFormat.currency(locale:'en_NG',symbol:'₦',decimalDigits:0).format(x['original_price']),style:const TextStyle(decoration:TextDecoration.lineThrough,fontSize:11))
   ]),
   onTap:()=>context.push('/food/${x['menu_item_id']}'),
  ));});
 }));
 }
}
