import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/default_images.dart';
import '../../core/widgets/default_image.dart';
import '../../core/theme/app_theme.dart';
import '../../services/customer_data_service.dart';
import '../../services/cart_store.dart';

class FoodDetailPage extends StatelessWidget {const FoodDetailPage({super.key,required this.itemId});final String itemId;
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Food details'),actions:[IconButton(onPressed:()=>context.push('/cart'),icon:const Icon(Icons.shopping_basket_outlined))]),body:FutureBuilder<Map<String,dynamic>?>(future:CustomerDataService.fetchMenuItem(itemId),builder:(context,s){
  if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
  if(s.hasError||s.data==null)return const Center(child:Text('This item is no longer available.'));
  final x=s.data!;return ListView(padding:const EdgeInsets.all(16),children:[
   ClipRRect(borderRadius:BorderRadius.circular(20),child:DefaultImage(imageUrl:x['image_url']?.toString(),fallbackUrl:DefaultImages.shawarma,width:double.infinity,height:250)),
   const SizedBox(height:18),Text(x['name']?.toString()??'Menu item',style:const TextStyle(fontSize:24,fontWeight:FontWeight.w800)),
   const SizedBox(height:8),Text(NumberFormat.currency(locale:'en_NG',symbol:'₦',decimalDigits:0).format(x['price']??0),style:const TextStyle(fontSize:20,fontWeight:FontWeight.w700,color:AppColors.green)),
   const SizedBox(height:12),Text(x['description']?.toString()??'Freshly prepared by the store.',style:const TextStyle(fontSize:15)),
   const SizedBox(height:22),SizedBox(width:double.infinity,child:FilledButton(onPressed:x['in_stock']==false?null:()async{try{final store=await CustomerDataService.fetchStore(x['vendor_id'].toString());await CartStore.add(id:x['id'].toString(),vendorId:x['vendor_id'].toString(),vendorName:store?['store_name']?.toString()??'Store',name:x['name'].toString(),price:(x['price'] as num).toDouble(),imageUrl:x['image_url']?.toString());if(context.mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Added to basket')));context.push('/cart');}}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}},style:FilledButton.styleFrom(backgroundColor:AppColors.green,minimumSize:const Size.fromHeight(52)),child:const Text('Add to basket')))
  ]);
 }));
}
