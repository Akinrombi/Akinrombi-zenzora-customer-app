import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class HelpPage extends StatelessWidget {const HelpPage({super.key});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Help & support')),body:ListView(padding:const EdgeInsets.all(16),children:[
  const Text('How can we help?',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800)),
  const SizedBox(height:14),
  ExpansionTile(title:const Text('Where is my order?'),children:[ListTile(title:const Text('Open Activity to see your order status and delivery updates.'),onTap:()=>context.push('/activity'))]),
  ExpansionTile(title:const Text('How do I pay?'),children:[const ListTile(title:Text('Choose Paystack, Zenzora Wallet or Pay on Delivery during checkout. Online payments are confirmed by Paystack before the order is marked paid.'))]),
  ExpansionTile(title:const Text('How do I add money to my wallet?'),children:[ListTile(title:const Text('Open Wallet and choose Add Money. Top-ups start at ₦500.'),onTap:()=>context.push('/wallet'))]),
  ExpansionTile(title:const Text('How is delivery calculated?'),children:[const ListTile(title:Text('The delivery fee starts at ₦1,000 for the first kilometre, then adds ₦200 for each additional kilometre. The app calculates the road route from the store to your selected map pin.'))]),
  ExpansionTile(title:const Text('Can I cancel an order?'),children:[const ListTile(title:Text('Cancellation depends on the order status. Open the order details to review its current status before contacting support.'))]),
 ]));
}
