import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/default_images.dart';
import '../../core/widgets/default_image.dart';
import '../../services/customer_data_service.dart';
import '../../services/cart_store.dart';

class CategoryPage extends StatelessWidget {const CategoryPage({super.key,required this.name});final String name;
 String? get type=>switch(name.toLowerCase()){ 'meals'=>'food','groceries'=>'grocery','drinks'=>'drink','household'=>'household',_=>null};
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(name)),body:FutureBuilder<List<Map<String,dynamic>>>(future:CustomerDataService.searchMenu('',category:type),builder:(context,s){
  if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
  if(s.hasError)return const Center(child:Text('Could not load this category. Check your connection and retry.'));
  final rows=s.data??[];if(rows.isEmpty)return const Center(child:Text('No items are listed in this category yet.'));
  return ListView.builder(padding:const EdgeInsets.all(16),itemCount:rows.length,itemBuilder:(context,i){final x=rows[i];return Card(child:ListTile(
   leading:DefaultImage(imageUrl:x['image_url']?.toString(),fallbackUrl:DefaultImages.shawarma,width:62,height:62),
   title:Text(x['name'].toString()),subtitle:Text('${x['store_name']} • ${NumberFormat.currency(locale:'en_NG',symbol:'₦',decimalDigits:0).format(x['price'])}'),
   onTap:()=>context.push('/food/${x['id']}'),
   trailing:IconButton(icon:const Icon(Icons.add_circle_outline),onPressed:()async{try{await CartStore.add(id:x['id'].toString(),vendorId:x['vendor_id'].toString(),vendorName:x['store_name'].toString(),name:x['name'].toString(),price:(x['price'] as num).toDouble(),imageUrl:x['image_url']?.toString());if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Added to basket')));}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}),
  ));});
 }));
}
