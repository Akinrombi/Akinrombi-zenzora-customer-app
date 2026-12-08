import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/customer_data_service.dart';

class AddressesPage extends StatefulWidget {const AddressesPage({super.key});@override State<AddressesPage> createState()=>_AddressesPageState();}
class _AddressesPageState extends State<AddressesPage>{
 Future<void> _add()async{final label=TextEditingController(text:'Home'),address=TextEditingController(),lat=TextEditingController(text:'6.5244'),lng=TextEditingController(text:'3.3792');bool isDefault=true;
 final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,set)=>AlertDialog(title:const Text('Add delivery address'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
  TextField(controller:label,decoration:const InputDecoration(labelText:'Label')),
  TextField(controller:address,maxLines:2,decoration:const InputDecoration(labelText:'Full address / landmark')),
  TextField(controller:lat,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:const InputDecoration(labelText:'Latitude')),
  TextField(controller:lng,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:const InputDecoration(labelText:'Longitude')),
  CheckboxListTile(value:isDefault,onChanged:(v)=>set(()=>isDefault=v??false),title:const Text('Set as default'),contentPadding:EdgeInsets.zero)
 ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save'))])));
 if(ok==true){try{final a=double.parse(lat.text),b=double.parse(lng.text);if(a.abs()>90||b.abs()>180)throw const FormatException('Coordinates are outside valid range.');await CustomerDataService.saveAddress(label:label.text,address:address.text,lat:a,lng:b,isDefault:isDefault);if(mounted)setState((){});}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}
 label.dispose();address.dispose();lat.dispose();lng.dispose();
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Saved addresses'),actions:[IconButton(onPressed:_add,icon:const Icon(Icons.add_location_alt))]),floatingActionButton:FloatingActionButton.extended(onPressed:_add,backgroundColor:AppColors.green,icon:const Icon(Icons.add_location_alt),label:const Text('Add address')),body:FutureBuilder<List<Map<String,dynamic>>>(future:CustomerDataService.fetchAddresses(),builder:(context,s){
  if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
  if(s.hasError)return Center(child:Text('Addresses could not load: ${s.error}'));
  final rows=s.data??[];if(rows.isEmpty)return const Center(child:Text('You have not saved a delivery address yet.'));
  return ListView(padding:const EdgeInsets.all(16),children:rows.map((a)=>Card(child:ListTile(
   leading:const Icon(Icons.location_on_outlined),title:Text(a['label']?.toString()??'Address'),subtitle:Text(a['address']?.toString()??''),trailing:PopupMenuButton<String>(onSelected:(v)async{if(v=='default'){await CustomerDataService.saveAddress(id:a['id'].toString(),label:a['label'].toString(),address:a['address'].toString(),lat:(a['lat'] as num).toDouble(),lng:(a['lng'] as num).toDouble(),isDefault:true);}else{await CustomerDataService.deleteAddress(a['id'].toString());}if(mounted)setState((){});},itemBuilder:(_)=>[const PopupMenuItem(value:'default',child:Text('Set as default')),const PopupMenuItem(value:'delete',child:Text('Delete'))]),
   subtitle:Text('${a['address']}\n${a['is_default']==true?'Default address':''}'),
  ))).toList());
 }));
}
