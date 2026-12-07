import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../services/customer_data_service.dart';
import '../../services/supabase_service.dart';

class WalletPage extends StatelessWidget {
  const WalletPage({super.key});
  String _money(dynamic value){final n=value is num?value.toDouble():double.tryParse(value?.toString()??'')??0;return NumberFormat.currency(locale:'en_NG',symbol:'₦',decimalDigits:2).format(n);}
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Wallet')),body:ListView(padding:const EdgeInsets.all(16),children:[
    FutureBuilder<Map<String,dynamic>?>(future:CustomerDataService.fetchWallet(),builder:(context,s){
      final balance=s.data?['balance']??0;return Card(color:AppColors.darkGreen,child:Padding(padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Available balance',style:TextStyle(color:Colors.white70)),const SizedBox(height:8),Text(s.hasError?'Balance unavailable':_money(balance),style:const TextStyle(color:Colors.white,fontSize:30,fontWeight:FontWeight.w800)),const SizedBox(height:14),const Text('Your Zenzora wallet',style:TextStyle(color:Colors.white70))])));
    }),
    const SizedBox(height:22),const Text('Recent transactions',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),const SizedBox(height:8),
    if(SupabaseService.isConfigured)FutureBuilder<List<Map<String,dynamic>>>(future:CustomerDataService.fetchWalletTransactions(),builder:(context,s){
      if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return const Card(child:ListTile(title:Text('Transactions could not load.')));
      final items=s.data??[];if(items.isEmpty)return const Card(child:ListTile(title:Text('No transactions yet'),subtitle:Text('Your wallet activity will appear here.')));
      return Column(children:items.map((t){final date=DateTime.tryParse(t['created_at']?.toString()??'');final type=t['transaction_type']?.toString()??'Transaction';return Card(margin:const EdgeInsets.only(bottom:8),child:ExpansionTile(leading:const Icon(Icons.receipt_long,color:AppColors.green),title:Text(t['description']?.toString()??type,maxLines:1,overflow:TextOverflow.ellipsis),subtitle:Text(date==null?type:DateFormat('d MMM yyyy, h:mm a').format(date.toLocal())),trailing:Text(_money(t['amount']),style:const TextStyle(fontWeight:FontWeight.w800)),children:[ListTile(title:const Text('Reference'),subtitle:Text(t['reference']?.toString()??'—')),ListTile(title:const Text('Transaction type'),subtitle:Text(type))]));}).toList());
    }) else const Card(child:ListTile(title:Text('Connect Supabase to load wallet transactions.'))),
  ]));
}
