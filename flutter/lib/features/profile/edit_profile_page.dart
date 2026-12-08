import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/customer_data_service.dart';
import '../../services/supabase_service.dart';

class EditProfilePage extends StatefulWidget {const EditProfilePage({super.key});@override State<EditProfilePage> createState()=>_EditProfilePageState();}
class _EditProfilePageState extends State<EditProfilePage>{final name=TextEditingController(),phone=TextEditingController();bool loading=true,saving=false;
 @override void initState(){super.initState();_load();}
 Future<void> _load()async{try{final p=await CustomerDataService.fetchCustomerProfile();name.text=p?['full_name']?.toString()??SupabaseService.currentUser?.userMetadata?['full_name']?.toString()??'';phone.text=p?['phone']?.toString()??'';}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}finally{if(mounted)setState(()=>loading=false);}}
 Future<void> _save()async{if(name.text.trim().isEmpty||phone.text.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Name and phone are required.')));return;}setState(()=>saving=true);try{await CustomerDataService.updateCustomerProfile(fullName:name.text,phone:phone.text);if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Profile updated.')));Navigator.pop(context);}}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not save profile: $e')));}finally{if(mounted)setState(()=>saving=false);}}
 @override void dispose(){name.dispose();phone.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Edit profile')),body:loading?const Center(child:CircularProgressIndicator()):ListView(padding:const EdgeInsets.all(20),children:[
  TextField(controller:name,textCapitalization:TextCapitalization.words,decoration:const InputDecoration(labelText:'Full name')),
  const SizedBox(height:14),TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Phone number')),
  const SizedBox(height:22),FilledButton(onPressed:saving?null:_save,style:FilledButton.styleFrom(backgroundColor:AppColors.green,minimumSize:const Size.fromHeight(52)),child:saving?const CircularProgressIndicator():const Text('Save changes'))
 ]));
}
