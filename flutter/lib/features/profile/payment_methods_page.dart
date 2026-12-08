import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';

class PaymentMethodsPage extends StatelessWidget {const PaymentMethodsPage({super.key});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Payment methods')),body:ListView(padding:const EdgeInsets.all(16),children:[
  Card(child:ListTile(leading:const Icon(Icons.credit_card,color:AppColors.green),title:const Text('Paystack'),subtitle:const Text('Pay securely with your bank card, transfer or supported Paystack channels.'),trailing:const Icon(Icons.verified_user_outlined))),
  Card(child:ListTile(leading:const Icon(Icons.account_balance_wallet,color:AppColors.green),title:const Text('Zenzora Wallet'),subtitle:const Text('Pay using your available wallet balance.'),onTap:()=>context.push('/wallet'))),
  Card(child:ListTile(leading:const Icon(Icons.payments_outlined,color:AppColors.green),title:const Text('Pay on delivery'),subtitle:const Text('Pay the rider when your order arrives.'))),
  const SizedBox(height:12),const Text('Choose your payment method during checkout. Online payments are confirmed securely by the payment provider.',style:TextStyle(color:AppColors.muted))
 ]));
}
