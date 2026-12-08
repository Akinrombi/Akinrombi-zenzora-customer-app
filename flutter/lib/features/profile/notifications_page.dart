import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/customer_data_service.dart';

class NotificationsPage extends StatefulWidget {const NotificationsPage({super.key});@override State<NotificationsPage> createState()=>_NotificationsPageState();}
class _NotificationsPageState extends State<NotificationsPage>{@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Notifications')),body:FutureBuilder<List<Map<String,dynamic>>>(future:CustomerDataService.fetchNotifications(),builder:(context,s){
 if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
 if(s.hasError)return Center(child:Text('Notifications could not load: ${s.error}'));
 final rows=s.data??[];if(rows.isEmpty)return const Center(child:Text('You are all caught up. No notifications yet.'));
 return ListView.builder(itemCount:rows.length,itemBuilder:(context,i){final n=rows[i];return ListTile(leading:Icon(n['is_read']==true?Icons.notifications_none:Icons.notifications_active),title:Text(n['title']?.toString()??'Zenzora update'),subtitle:Text(n['message']?.toString()??''),onTap:()async{await CustomerDataService.markNotificationRead(n['id'].toString());final id=n['related_order_id']?.toString();if(mounted&&id!=null)context.push('/order/$id');else if(mounted)setState((){});});});
 }));
}
