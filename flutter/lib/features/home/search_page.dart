import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/default_images.dart';
import '../../core/widgets/default_image.dart';
import '../../services/customer_data_service.dart';
import '../../services/cart_store.dart';

class SearchPage extends StatefulWidget {const SearchPage({super.key});@override State<SearchPage> createState()=>_SearchPageState();}
class _SearchPageState extends State<SearchPage>{
 final controller=TextEditingController();List<Map<String,dynamic>> results=[];bool loading=false;String? error;
 Future<void> search(String value) async {final q=value.trim();if(q.isEmpty){setState(()=>results=[]);return;}setState(()=>loading=true);try{final rows=await CustomerDataService.searchMenu(q);if(mounted)setState(()=>results=rows);}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>loading=false);}}
 @override void dispose(){controller.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Search Zenzora')),body:Column(children:[
  Padding(padding:const EdgeInsets.all(16),child:TextField(controller:controller,autofocus:true,onChanged:search,decoration:InputDecoration(hintText:'Search meals, drinks and groceries',prefixIcon:const Icon(Icons.search),suffixIcon:IconButton(onPressed:()=>search(controller.text),icon:const Icon(Icons.arrow_forward))))),
  if(loading)const LinearProgressIndicator(),
  if(error!=null)Padding(padding:const EdgeInsets.all(16),child:Text('Search failed: $error')),
  Expanded(child:results.isEmpty?const Center(child:Text('Start typing to find food and stores.')):ListView.builder(itemCount:results.length,itemBuilder:(context,i){final x=results[i];return ListTile(
    leading:DefaultImage(imageUrl:x['image_url']?.toString(),fallbackUrl:DefaultImages.shawarma,width:58,height:58),
    title:Text(x['name']?.toString()??'Menu item'),subtitle:Text('₦${x['price']??0} • ${x['store_name']??'Store'}'),
    trailing:IconButton(icon:const Icon(Icons.add_shopping_cart),onPressed:()async{try{await CartStore.add(id:x['id'].toString(),vendorId:x['vendor_id'].toString(),vendorName:x['store_name']?.toString()??'Store',name:x['name'].toString(),price:(x['price'] as num).toDouble(),imageUrl:x['image_url']?.toString());if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Added to basket')));}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}),
    onTap:()=>context.push('/vendor/${x['vendor_id']}'),
  );}))
 ]));
}
