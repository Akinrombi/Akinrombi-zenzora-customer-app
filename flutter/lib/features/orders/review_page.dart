import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../services/customer_data_service.dart';
import '../../services/supabase_service.dart';

class ReviewPage extends StatefulWidget {const ReviewPage({super.key,required this.orderId});final String orderId;@override State<ReviewPage> createState()=>_ReviewPageState();}
class _ReviewPageState extends State<ReviewPage>{int rating=5;final text=TextEditingController();bool busy=false;
 Future<void> submit()async{final user=SupabaseService.currentUser;if(user==null)return;setState(()=>busy=true);try{final order=await CustomerDataService.fetchOrder(widget.orderId);if(order==null||order['status']!='delivered')throw Exception('Only delivered orders can be reviewed.');await SupabaseService.client!.from('customer_reviews').insert({'customer_id':user.id,'order_id':widget.orderId,'vendor_id':order['vendor_id'],'rating':rating,'review_text':text.text.trim()});if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Thank you for reviewing your order.')));context.go('/order/${widget.orderId}');}}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not submit review: $e')));}finally{if(mounted)setState(()=>busy=false);}}
 @override void dispose(){text.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Rate your order')),body:ListView(padding:const EdgeInsets.all(20),children:[
  const Text('How was your experience?',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800)),
  const SizedBox(height:18),Row(mainAxisAlignment:MainAxisAlignment.center,children:List.generate(5,(i)=>IconButton(iconSize:36,onPressed:()=>setState(()=>rating=i+1),icon:Icon(i<rating?Icons.star:Icons.star_border,color:Colors.amber)))),
  Center(child:Text('$rating out of 5 stars')),
  const SizedBox(height:18),TextField(controller:text,maxLines:5,maxLength:1000,decoration:const InputDecoration(labelText:'Write a review (optional)',alignLabelWithHint:true)),
  const SizedBox(height:18),FilledButton(onPressed:busy?null:submit,style:FilledButton.styleFrom(backgroundColor:AppColors.green,minimumSize:const Size.fromHeight(52)),child:busy?const CircularProgressIndicator():const Text('Submit review'))
 ]));
}
