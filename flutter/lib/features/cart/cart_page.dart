import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../core/constants/default_images.dart';
import '../../core/widgets/default_image.dart';
import '../../services/cart_store.dart';

class CartPage extends StatefulWidget { const CartPage({super.key}); @override State<CartPage> createState()=>_CartPageState(); }
class _CartPageState extends State<CartPage> {
  final money=NumberFormat.currency(locale:'en_NG',symbol:'₦',decimalDigits:0);
  @override void initState(){super.initState();CartStore.load();}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Your basket')),
    body:ValueListenableBuilder<List<CartItem>>(valueListenable:CartStore.items,builder:(context,items,_){
      if(items.isEmpty)return Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[
        DefaultImage(imageUrl:null,fallbackUrl:DefaultImages.shawarma,width:220,height:150),
        const SizedBox(height:18),const Text('Your cart is empty o',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800)),
        const SizedBox(height:8),const Text('Choose a store and add your favourite items.',textAlign:TextAlign.center),
        const SizedBox(height:18),FilledButton(onPressed:()=>context.go('/'),child:const Text('Explore stores'))
      ])));
      return ListView(padding:const EdgeInsets.all(16),children:[
        Text(items.first.vendorName,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
        const SizedBox(height:10),
        ...items.map((item)=>Card(child:Padding(padding:const EdgeInsets.all(10),child:Row(children:[
          DefaultImage(imageUrl:item.imageUrl,fallbackUrl:DefaultImages.shawarma,width:76,height:76),
          const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(item.name,style:const TextStyle(fontWeight:FontWeight.w700)),Text(money.format(item.price)),
            Row(children:[
              IconButton(onPressed:()=>CartStore.change(item.id,-1),icon:const Icon(Icons.remove_circle_outline)),
              Text('${item.quantity}',style:const TextStyle(fontWeight:FontWeight.w800)),
              IconButton(onPressed:()=>CartStore.change(item.id,1),icon:const Icon(Icons.add_circle_outline)),
              const Spacer(),Text(money.format(item.price*item.quantity),style:const TextStyle(fontWeight:FontWeight.w700))
            ])
          ]))
        ])))),
        const SizedBox(height:12),
        if(CartStore.promoCode!=null)Card(color:AppColors.mint,child:ListTile(leading:const Icon(Icons.local_offer,color:AppColors.darkGreen),title:const Text('Friday Drop discount reserved',style:TextStyle(color:AppColors.darkGreen,fontWeight:FontWeight.w800)),subtitle:Text('Promo: ${CartStore.promoCode}',style:const TextStyle(color:AppColors.darkGreen)))),\n        Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(children:[
          Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Subtotal'),Text(money.format(CartStore.subtotal),style:const TextStyle(fontWeight:FontWeight.w800))]),
          const SizedBox(height:8),const Text('Delivery fee is calculated from the vendor to your selected delivery pin.',style:TextStyle(fontSize:12,color:AppColors.muted)),
          const SizedBox(height:16),SizedBox(width:double.infinity,child:FilledButton(onPressed:()=>context.push('/checkout'),style:FilledButton.styleFrom(backgroundColor:AppColors.green,minimumSize:const Size.fromHeight(52)),child:const Text('Continue to checkout')))
        ])))
      ]);
    }),
  );
}
