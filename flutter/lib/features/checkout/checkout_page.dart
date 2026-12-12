import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme/app_theme.dart';
import '../../services/cart_store.dart';
import '../../services/customer_data_service.dart';
import '../../services/supabase_service.dart';

class CheckoutPage extends StatefulWidget {const CheckoutPage({super.key});@override State<CheckoutPage> createState()=>_CheckoutPageState();}
class _CheckoutPageState extends State<CheckoutPage>{
 final address=TextEditingController(),name=TextEditingController(),phone=TextEditingController(),notes=TextEditingController();
 final map=MapController();LatLng pin=const LatLng(6.5244,3.3792);String payment='paystack';bool busy=false;
 @override void initState(){super.initState();_loadProfile();}
 Future<void> _loadProfile()async{try{final p=await CustomerDataService.fetchCustomerProfile();final u=SupabaseService.currentUser;if(mounted){name.text=p?['full_name']?.toString()??u?.userMetadata?['full_name']?.toString()??'';phone.text=p?['phone']?.toString()??'';}}catch(_){}}
 Future<void> _locate()async{try{var permission=await Geolocator.checkPermission();if(permission==LocationPermission.denied)permission=await Geolocator.requestPermission();if(permission==LocationPermission.denied||permission==LocationPermission.deniedForever)throw Exception('Location permission was not granted. You can still tap the map to choose a delivery pin.');final p=await Geolocator.getCurrentPosition();setState(()=>pin=LatLng(p.latitude,p.longitude));map.move(pin,16);}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}
 Future<void> _placeOrder()async{
  if(CartStore.items.value.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Your basket is empty.')));return;}
  if(address.text.trim().isEmpty||name.text.trim().isEmpty||phone.text.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enter your name, phone and delivery address.')));return;}
  final client=SupabaseService.client;if(client==null||client.auth.currentUser==null){context.go('/auth');return;}
  setState(()=>busy=true);
  try{
   final cart=CartStore.items.value;
   final response=await client.functions.invoke('create-customer-order',body:{
    'action':'create','vendor_id':cart.first.vendorId,'items':cart.map((x)=>{'menu_item_id':x.id,'quantity':x.quantity}).toList(),
    'delivery_address':address.text.trim(),'customer_name':name.text.trim(),'customer_phone':phone.text.trim(),
    'notes':notes.text.trim(),'payment_method':payment,'delivery_lat':pin.latitude,'delivery_lng':pin.longitude,'promo_code':CartStore.promoCode,
   });
   final payload=response.data;
   if(payload is! Map)throw Exception('The order service returned an invalid response.');
   final data=Map<String,dynamic>.from(payload);
   if(data['success']==false)throw Exception(data['error']?.toString()??'The order could not be created.');
   final orderId=data['order_id']?.toString();
   if(orderId==null||orderId.isEmpty)throw Exception('The server did not return an order reference.');
   if(payment=='paystack'){
    final init=await client.functions.invoke('paystack-initialize',body:{'order_id':orderId,'platform':'native'});
    if(init.data is! Map)throw Exception('Paystack returned an invalid checkout response.');
    final p=Map<String,dynamic>.from(init.data as Map);
    final paymentReference=p['reference']?.toString()??'';
    final url=Uri.tryParse(p['authorization_url']?.toString()??'');
    if(paymentReference.isEmpty||url==null||url.scheme!='https'||url.host.isEmpty){
      throw Exception(p['error']?.toString()??'Paystack did not return a valid secure checkout link.');
    }
    final prefs=await SharedPreferences.getInstance();
    await prefs.setString('zenzora_pending_order_id',orderId);
    await prefs.setString('zenzora_pending_order_reference',paymentReference);
    if(!await launchUrl(url,mode:LaunchMode.externalApplication)){
      await prefs.remove('zenzora_pending_order_id');
      await prefs.remove('zenzora_pending_order_reference');
      throw Exception('Could not open Paystack checkout. Your basket has been kept.');
    }
    await CartStore.clear();
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Complete payment in Paystack. Zenzora will reopen automatically when payment returns.')));
   }else{
    await CartStore.clear();
    if(mounted)context.go('/order/$orderId');
   }
  }on FunctionException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.details?.toString()??e.reasonPhrase??'Order failed')));}
  catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override void dispose(){address.dispose();name.dispose();phone.dispose();notes.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Delivery & payment')),body:ListView(padding:const EdgeInsets.all(16),children:[
  const Text('Delivery details',style:TextStyle(fontSize:19,fontWeight:FontWeight.w800)),
  const SizedBox(height:12),TextField(controller:name,decoration:const InputDecoration(labelText:'Full name')),
  const SizedBox(height:10),TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Phone number')),
  const SizedBox(height:10),TextField(controller:address,maxLines:2,decoration:const InputDecoration(labelText:'Delivery address / landmark',hintText:'House number, street, area')),
  const SizedBox(height:14),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Pin your delivery location',style:TextStyle(fontWeight:FontWeight.w700)),TextButton.icon(onPressed:_locate,icon:const Icon(Icons.my_location),label:const Text('Current location'))]),
  SizedBox(height:250,child:ClipRRect(borderRadius:BorderRadius.circular(18),child:FlutterMap(mapController:map,options:MapOptions(initialCenter:pin,initialZoom:13,onTap:(tap,point)=>setState(()=>pin=point)),children:[
   TileLayer(urlTemplate:'https://tile.openstreetmap.org/{z}/{x}/{y}.png',userAgentPackageName:'com.zenzora.customer'),
   MarkerLayer(markers:[Marker(point:pin,width:48,height:48,child:const Icon(Icons.location_pin,color:AppColors.green,size:46))])
  ]))),
  const SizedBox(height:8),Text('Selected: ${pin.latitude.toStringAsFixed(5)}, ${pin.longitude.toStringAsFixed(5)}',style:const TextStyle(fontSize:12)),
  const SizedBox(height:12),TextField(controller:notes,maxLines:2,decoration:const InputDecoration(labelText:'Delivery instructions (optional)')),
  const SizedBox(height:18),const Text('Payment method',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
  RadioListTile<String>(value:'paystack',groupValue:payment,onChanged:(v)=>setState(()=>payment=v!),title:const Text('Pay online with Paystack')),
  RadioListTile<String>(value:'wallet',groupValue:payment,onChanged:(v)=>setState(()=>payment=v!),title:const Text('Zenzora Wallet')),
  RadioListTile<String>(value:'pay_on_delivery',groupValue:payment,onChanged:(v)=>setState(()=>payment=v!),title:const Text('Pay on delivery')),
  const SizedBox(height:12),Text('Items subtotal: ₦${CartStore.subtotal.toStringAsFixed(0)}'),
  const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton(onPressed:busy?null:_placeOrder,style:FilledButton.styleFrom(backgroundColor:AppColors.green,minimumSize:const Size.fromHeight(54)),child:busy?const CircularProgressIndicator(color:Colors.white):const Text('Place order')))
 ]));
}
