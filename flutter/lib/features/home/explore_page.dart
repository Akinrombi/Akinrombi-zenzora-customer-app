import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/default_images.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/default_image.dart';

class ExplorePage extends StatelessWidget {const ExplorePage({super.key});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Explore Zenzora')),body:ListView(padding:const EdgeInsets.all(16),children:[
  InkWell(onTap:()=>context.push('/search'),child:const IgnorePointer(child:TextField(decoration:InputDecoration(hintText:'Search meals, stores and groceries',prefixIcon:Icon(Icons.search))))),
  const SizedBox(height:22),const Text('Shop by category',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800)),
  const SizedBox(height:12),
  GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,mainAxisSpacing:12,crossAxisSpacing:12,childAspectRatio:1.12,children:[
   _ExploreCard('Meals',DefaultImages.meals),_ExploreCard('Groceries',DefaultImages.groceries),_ExploreCard('Drinks',DefaultImages.drinks),_ExploreCard('Household',DefaultImages.ride)
  ]),
  const SizedBox(height:22),Card(child:ListTile(leading:const Icon(Icons.local_fire_department,color:AppColors.green),title:const Text('Friday Drop'),subtitle:const Text('Browse active deals'),trailing:const Icon(Icons.chevron_right),onTap:()=>context.push('/friday-drop'))),
  Card(child:ListTile(leading:const Icon(Icons.groups,color:AppColors.green),title:const Text('Squad Order'),subtitle:const Text('Order together with friends'),trailing:const Icon(Icons.chevron_right),onTap:()=>context.push('/squad-order')))
 ]));
}
class _ExploreCard extends StatelessWidget{const _ExploreCard(this.title,this.image);final String title,image;
 @override Widget build(BuildContext context)=>InkWell(onTap:()=>context.push('/category/$title'),borderRadius:BorderRadius.circular(18),child:Card(clipBehavior:Clip.antiAlias,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  Expanded(child:DefaultImage(imageUrl:image,fallbackUrl:DefaultImages.meals,width:double.infinity)),
  Padding(padding:const EdgeInsets.all(10),child:Text(title,style:const TextStyle(fontWeight:FontWeight.w800)))
 ])));}
}
