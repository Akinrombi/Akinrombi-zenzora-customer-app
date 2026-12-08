import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/default_images.dart';
import '../../core/widgets/default_image.dart';
import '../../core/theme/app_theme.dart';
import '../../services/supabase_service.dart';
import '../../services/customer_data_service.dart';
import '../../services/cart_store.dart';

class FridayDropPage extends StatefulWidget {const FridayDropPage({super.key});@override State<FridayDropPage> createState()=>_FridayDropPageState();}
class _FridayDropPageState extends State<FridayDropPage>{
 bool busy=false;String? message;
 final money=NumberFormat.currency(locale:'en_NG',symbol:'₦',decimalDigits:0);
 Future<Map<String,dynamic>> _load()=>SupabaseService.client!.rpc('get_friday_drop').then((v)=>Map<String,dynamic>.from(v as Map));
 Future<void> _reserve()async{
  final c=SupabaseService.client;if(c==null)return;
  if(CartStore.items.value.isNotEmpty){final clear=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Friday Drop basket'),content:const Text('To keep the mystery-box discount accurate, clear your current basket before reserving this offer.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Keep basket')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Clear basket'))]));if(clear!=true)return;await CartStore.clear();}
  setState(()=>busy=true);
  try{
   final claim=Map<String,dynamic>.from(await c.rpc('reserve_friday_mystery_box') as Map);
   final item=await CustomerDataService.fetchMenuItem(claim['item_id'].toString());
   final store=await CustomerDataService.fetchStore(claim['vendor_id'].toString());
   if(item==null||store==null)throw Exception('The reserved item is no longer available. Please contact support.');
   await CartStore.add(id:item['id'].toString(),vendorId:item['vendor_id'].toString(),vendorName:store['store_name']?.toString()??claim['vendor_name']?.toString()??'Store',name:item['name'].toString(),price:(item['price'] as num).toDouble(),imageUrl:item['image_url']?.toString());
   await CartStore.setPromoCode(claim['promo_code'].toString());
   if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Mystery box reserved at ₦5,000. Complete checkout within 20 minutes.')));context.go('/cart');}
  }catch(e){if(mounted)setState(()=>message=e.toString());}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Friday Drop')),body:FutureBuilder<Map<String,dynamic>>(future:_load(),builder:(context,s){
  if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
  if(s.hasError)return Center(child:Text('Friday Drop could not load: ${s.error}'));
  final d=s.data??{};final available=d['available']==true;final itemId=d['item_id']?.toString();
  return ListView(padding:const EdgeInsets.all(20),children:[
   const Text('One mystery meal. One special price.',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800)),
   const SizedBox(height:8),const Text('Every Friday at 6 PM Lagos time, a selected meal worth at least ₦5,000 drops to ₦5,000. Limited to 50 boxes.'),
   const SizedBox(height:18),
   Card(clipBehavior:Clip.antiAlias,child:Column(children:[
    DefaultImage(imageUrl:null,fallbackUrl:DefaultImages.shawarma,width:double.infinity,height:190),
    Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text(available?'Friday Drop is LIVE':'Next Friday Drop',style:const TextStyle(fontSize:19,fontWeight:FontWeight.w800)),
     const SizedBox(height:8),
     Text('Sale price: ${money.format(d['sale_price']??5000)}',style:const TextStyle(fontSize:23,fontWeight:FontWeight.w900,color:AppColors.green)),
     if(d['original_price']!=null)Text('Regular price: ${money.format(d['original_price'])}',style:const TextStyle(decoration:TextDecoration.lineThrough)),
     const SizedBox(height:8),
     Text(d['sold_out']==true?'All 50 boxes have been reserved.':available?'Only ${d['boxes_left']??0} boxes left.':'Reservations open Friday at 6:00 PM Lagos time.'),
     if(d['starts_at']!=null)Text('Starts: ${DateFormat('EEE, d MMM • h:mm a').format(DateTime.parse(d['starts_at'].toString()).toLocal())}'),
     const SizedBox(height:14),
     SizedBox(width:double.infinity,child:FilledButton(onPressed:busy||!available||d['sold_out']==true||itemId==null?null:_reserve,style:FilledButton.styleFrom(backgroundColor:AppColors.green,minimumSize:const Size.fromHeight(50)),child:busy?const CircularProgressIndicator():const Text('Reserve mystery box for ₦5,000')))
    ]))
   ])),
   if(message!=null)Padding(padding:const EdgeInsets.only(top:12),child:Text(message!,style:const TextStyle(color:Colors.red))),
  ]);
 }));
}
