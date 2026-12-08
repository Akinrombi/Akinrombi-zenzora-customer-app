import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../services/customer_data_service.dart';
import '../../services/supabase_service.dart';

class SquadOrderPage extends StatefulWidget {const SquadOrderPage({super.key});@override State<SquadOrderPage> createState()=>_SquadOrderPageState();}
class _SquadOrderPageState extends State<SquadOrderPage>{
 final address=TextEditingController(),name=TextEditingController(),phone=TextEditingController(),code=TextEditingController(),notes=TextEditingController(),latController=TextEditingController(text:'6.5244'),lngController=TextEditingController(text:'3.3792');
 List<Map<String,dynamic>> stores=[],menu=[];String? vendorId,itemId,inviteCode,groupId,error,status,creatorId;Map<String,dynamic>? summary;int quantity=1;bool busy=false;
 bool get isCreator=>creatorId==SupabaseService.currentUser?.id;\n bool get allMembersPaid{final members=(summary?['members'] as List?)??[];final total=(summary?['total'] as num?)?.toDouble()??0;final paid=members.fold<double>(0,(sum,row)=>sum+(((row as Map)['paid'] as num?)?.toDouble()??0));return members.isNotEmpty&&paid>=total;}
 @override void initState(){super.initState();_load();}
 Future<void> _load()async{try{stores=await CustomerDataService.fetchStores();final p=await CustomerDataService.fetchCustomerProfile();name.text=p?['full_name']?.toString()??SupabaseService.currentUser?.userMetadata?['full_name']?.toString()??'';phone.text=p?['phone']?.toString()??'';if(mounted)setState((){});}catch(e){if(mounted)setState(()=>error=e.toString());}}
 Future<void> _loadGroup(String id)async{
  final c=SupabaseService.client!;final g=await c.from('customer_group_orders').select('id,vendor_id,status,creator_id,invite_code').eq('id',id).maybeSingle();
  if(g==null)throw Exception('Squad could not be found or you are not a member.');
  groupId=id;vendorId=g['vendor_id'].toString();status=g['status'].toString();creatorId=g['creator_id'].toString();inviteCode=g['invite_code'].toString();
  menu=await CustomerDataService.fetchMenuItems(vendorId!);await _refreshSummary();
 }
 Future<void> _refreshSummary()async{if(groupId==null)return;final value=await SupabaseService.client!.rpc('get_customer_group_order_summary',params:{'p_group_order_id':groupId});if(mounted)setState(()=>summary=Map<String,dynamic>.from(value as Map));}
 Future<void> _loadMenu(String id)async{setState(()=>menu=[]);try{menu=await CustomerDataService.fetchMenuItems(id);if(mounted)setState(()=>itemId=menu.isEmpty?null:menu.first['id'].toString());}catch(e){if(mounted)setState(()=>error=e.toString());}}
 Future<void> _create()async{
  if(vendorId==null||itemId==null||address.text.trim().length<5||name.text.trim().isEmpty||phone.text.trim().isEmpty){setState(()=>error='Choose a store and menu item, and enter your delivery details.');return;}
  final c=SupabaseService.client;if(c==null)return;setState(()=>busy=true);
  try{
   final deliveryLat=double.parse(latController.text),deliveryLng=double.parse(lngController.text);
   if(deliveryLat.abs()>90||deliveryLng.abs()>180)throw const FormatException('Delivery coordinates are invalid.');
   final quote=await c.functions.invoke('create-customer-order',body:{'action':'quote','vendor_id':vendorId,'delivery_lat':deliveryLat,'delivery_lng':deliveryLng});
   final q=Map<String,dynamic>.from(quote.data as Map);
   final result=await c.rpc('create_customer_group_order',params:{
    'p_vendor_id':vendorId,'p_items':[{'menu_item_id':itemId,'quantity':quantity}],
    'p_delivery_address':address.text.trim(),'p_delivery_lat':deliveryLat,'p_delivery_lng':deliveryLng,
    'p_delivery_distance_km':q['distance_km'],'p_customer_name':name.text.trim(),'p_customer_phone':phone.text.trim(),'p_notes':notes.text.trim()
   });
   final group=Map<String,dynamic>.from(result as Map);await c.rpc('set_customer_group_order_item',params:{'p_group_order_id':group['id'],'p_menu_item_id':itemId,'p_quantity':quantity});
   await _loadGroup(group['id'].toString());if(mounted)setState(()=>error=null);
  }catch(e){if(mounted)setState(()=>error=e is FunctionException?e.details.toString():e.toString());}finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> _join()async{
  final c=SupabaseService.client;if(c==null||code.text.trim().isEmpty)return;setState(()=>busy=true);
  try{final result=await c.rpc('join_customer_group_order',params:{'p_invite_code':code.text.trim().toUpperCase()});final d=Map<String,dynamic>.from(result as Map);await _loadGroup(d['id'].toString());if(mounted)setState(()=>error=null);}
  catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> _addItem()async{
  if(groupId==null||itemId==null)return;setState(()=>busy=true);
  try{await SupabaseService.client!.rpc('set_customer_group_order_item',params:{'p_group_order_id':groupId,'p_menu_item_id':itemId,'p_quantity':quantity});await _refreshSummary();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Your items have been added to the squad.')));}
  catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> _lock()async{if(groupId==null)return;setState(()=>busy=true);try{await SupabaseService.client!.rpc('lock_customer_group_order',params:{'p_group_order_id':groupId});await _refreshSummary();setState(()=>status='locked');}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
 Future<void> _contribute()async{if(groupId==null)return;final remaining=(summary?['my_remaining'] as num?)?.toDouble()??0;if(remaining<=0)return;setState(()=>busy=true);try{await SupabaseService.client!.rpc('contribute_customer_group_order',params:{'p_group_order_id':groupId,'p_amount':remaining});await _refreshSummary();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Your squad share has been paid from your wallet.')));}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
 Future<void> _finalize()async{if(groupId==null)return;setState(()=>busy=true);try{final result=Map<String,dynamic>.from(await SupabaseService.client!.rpc('finalize_customer_group_order',params:{'p_group_order_id':groupId}) as Map);if(mounted)context.go('/order/${result['order_id']}');}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
 @override void dispose(){address.dispose();name.dispose();phone.dispose();code.dispose();notes.dispose();latController.dispose();lngController.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Squad Order'),actions:[if(inviteCode!=null)IconButton(onPressed:()=>Clipboard.setData(ClipboardData(text:inviteCode!)),icon:const Icon(Icons.copy))]),body:ListView(padding:const EdgeInsets.all(16),children:[
  if(groupId==null)...[
   const Text('Start a shared basket',style:TextStyle(fontSize:21,fontWeight:FontWeight.w800)),
   const Text('Create a group order, then share the invite code so friends can join and add their food.'),
   const SizedBox(height:16),
   DropdownButtonFormField<String>(value:vendorId,decoration:const InputDecoration(labelText:'Choose store'),items:stores.map((s)=>DropdownMenuItem(value:s['id'].toString(),child:Text(s['store_name'].toString()))).toList(),onChanged:(v){setState(()=>vendorId=v);if(v!=null)_loadMenu(v);}),
   const SizedBox(height:12),
   DropdownButtonFormField<String>(value:itemId,decoration:const InputDecoration(labelText:'Choose first menu item'),items:menu.map((m)=>DropdownMenuItem(value:m['id'].toString(),child:Text('${m['name']} • ₦${m['price']}'))).toList(),onChanged:(v)=>setState(()=>itemId=v)),
   Row(children:[const Text('Quantity'),IconButton(onPressed:quantity>1?()=>setState(()=>quantity--):null,icon:const Icon(Icons.remove_circle_outline)),Text('$quantity'),IconButton(onPressed:quantity<30?()=>setState(()=>quantity++):null,icon:const Icon(Icons.add_circle_outline))]),
   TextField(controller:name,decoration:const InputDecoration(labelText:'Your name')),const SizedBox(height:10),
   TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Phone number')),const SizedBox(height:10),
   TextField(controller:address,maxLines:2,decoration:const InputDecoration(labelText:'Delivery address')),const SizedBox(height:10),
   Row(children:[Expanded(child:TextField(controller:latController,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:const InputDecoration(labelText:'Delivery latitude'))),const SizedBox(width:10),Expanded(child:TextField(controller:lngController,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:const InputDecoration(labelText:'Delivery longitude'))]),const SizedBox(height:10),
   TextField(controller:notes,decoration:const InputDecoration(labelText:'Delivery instructions (optional)')),
   const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton(onPressed:busy?null:_create,style:FilledButton.styleFrom(backgroundColor:AppColors.green),child:busy?const CircularProgressIndicator():const Text('Create squad and invite friends'))),
   const Divider(height:32),const Text('Join a squad',style:TextStyle(fontWeight:FontWeight.w800,fontSize:18)),
   TextField(controller:code,textCapitalization:TextCapitalization.characters,decoration:const InputDecoration(labelText:'Invite code')),
   const SizedBox(height:8),OutlinedButton(onPressed:busy?null:_join,child:const Text('Join squad')),
  ] else ...[
   Card(color:AppColors.mint,child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Squad invite code',style:TextStyle(fontWeight:FontWeight.w700,color:AppColors.darkGreen)),const SizedBox(height:6),
    Row(children:[Expanded(child:Text(inviteCode??'',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900,letterSpacing:2,color:AppColors.darkGreen))),IconButton(onPressed:()=>Clipboard.setData(ClipboardData(text:inviteCode??'')),icon:const Icon(Icons.copy,color:AppColors.darkGreen))]),
    Text('Status: ${status??'open'} • Share this code with friends.',style:const TextStyle(color:AppColors.darkGreen))
   ]))),
   if(status=='open')...[
    const Text('Add your food',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
    DropdownButtonFormField<String>(value:itemId,decoration:const InputDecoration(labelText:'Choose menu item'),items:menu.map((m)=>DropdownMenuItem(value:m['id'].toString(),child:Text('${m['name']} • ₦${m['price']}'))).toList(),onChanged:(v)=>setState(()=>itemId=v)),
    Row(children:[const Text('Quantity'),IconButton(onPressed:quantity>1?()=>setState(()=>quantity--):null,icon:const Icon(Icons.remove_circle_outline)),Text('$quantity'),IconButton(onPressed:quantity<30?()=>setState(()=>quantity++):null,icon:const Icon(Icons.add_circle_outline))]),
    FilledButton(onPressed:busy?null:_addItem,child:busy?const CircularProgressIndicator():const Text('Add to squad basket')),
    if(isCreator)OutlinedButton(onPressed:busy?null:_lock,child:const Text('Close basket and collect payments'))
   ],
   if(summary!=null)...[
    const SizedBox(height:12),const Text('Squad summary',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
    ListTile(title:const Text('Members'),trailing:Text('${summary!['member_count']}')),
    ListTile(title:const Text('Basket subtotal'),trailing:Text('₦${summary!['subtotal']}')),
    ListTile(title:const Text('Delivery fee'),trailing:Text('₦${summary!['delivery_fee']}')),
    ListTile(title:const Text('Your share remaining'),trailing:Text('₦${summary!['my_remaining']}',style:const TextStyle(fontWeight:FontWeight.w900))),
    if(status=='locked'&&(summary!['my_remaining'] as num)>0)FilledButton(onPressed:busy?null:_contribute,child:busy?const CircularProgressIndicator():const Text('Pay my share from wallet')),
    if(status=='locked'&&isCreator&&allMembersPaid)FilledButton.tonal(onPressed:busy?null:_finalize,child:const Text('Place squad order when everyone has paid')),
    if(status=='locked'&&!isCreator)const Text('The organiser will place the order after all members pay their shares.')
   ]
  ],
  if(error!=null)Padding(padding:const EdgeInsets.only(top:12),child:Text(error!,style:const TextStyle(color:Colors.red)))
 ]));
}
