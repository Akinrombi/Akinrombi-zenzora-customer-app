import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/default_images.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/default_image.dart';
import '../../services/customer_data_service.dart';
import '../../services/cart_store.dart';
import '../../services/supabase_service.dart';

class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState()=>_HomePageState(); }
class _HomePageState extends State<HomePage>{
 DateTime? _lastBackPress;
 @override void initState(){super.initState();CartStore.load();}
 Future<List<Map<String,dynamic>>> _loadStores() async {\n  if(!SupabaseService.isConfigured)return [];\n  try{return await CustomerDataService.fetchStores();}catch(e){debugPrint('Home stores failed to load: $e');return [];}\n }\n void _handleBack(){final now=DateTime.now();if(_lastBackPress!=null&&now.difference(_lastBackPress!)<=const Duration(seconds:2)){SystemNavigator.pop();return;}_lastBackPress=now;ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(const SnackBar(content:Text('Press back again to exit Zenzora'),duration:Duration(seconds:2)));}
 @override Widget build(BuildContext context){final theme=Theme.of(context).textTheme;return PopScope(canPop:false,onPopInvoked:(didPop){if(!didPop)_handleBack();},child:Scaffold(
  appBar:AppBar(title:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Good day 👋',style:TextStyle(fontSize:13,color:AppColors.muted)),Text('Lekki, Lagos',style:TextStyle(fontSize:17,fontWeight:FontWeight.w700))]),actions:[
   ValueListenableBuilder<List<CartItem>>(valueListenable:CartStore.items,builder:(context,items,_)=>IconButton(onPressed:()=>context.push('/cart'),icon:Badge(isLabelVisible:CartStore.count>0,label:Text('${CartStore.count}'),child:const Icon(Icons.shopping_basket_outlined)))),
   IconButton(onPressed:()=>context.push('/notifications'),icon:const Icon(Icons.notifications_none)),
   IconButton(onPressed:()=>context.push('/profile'),icon:const Icon(Icons.person_outline))
  ]),
  body:ListView(padding:const EdgeInsets.all(16),children:[
   Text('Your food don land.',style:theme.headlineMedium?.copyWith(fontWeight:FontWeight.w800)),
   const SizedBox(height:6),Text('What are you craving today?',style:theme.bodyMedium?.copyWith(color:AppColors.muted)),
   const SizedBox(height:18),TextField(readOnly:true,onTap:()=>context.push('/search'),decoration:const InputDecoration(hintText:'Search meals, stores and groceries',prefixIcon:Icon(Icons.search))),
   const SizedBox(height:24),const Text('Vibe Picks',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),const SizedBox(height:12),
   SizedBox(height:158,child:ListView(scrollDirection:Axis.horizontal,children:[
    _Pick('Local favourites','Naija classics',DefaultImages.shawarma,'Meals'),
    const SizedBox(width:12),_Pick('Quick bites','Small chops & more',DefaultImages.shawarma,'Meals'),
    const SizedBox(width:12),_Pick('Daily needs','Groceries & essentials',DefaultImages.groceries,'Groceries')
   ])),
   const SizedBox(height:24),const Text('Categories',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),const SizedBox(height:12),
   SizedBox(height:96,child:ListView(scrollDirection:Axis.horizontal,children:[
    _Category('Meals',DefaultImages.meals),_Category('Groceries',DefaultImages.groceries),_Category('Drinks',DefaultImages.drinks),_Category('Household',DefaultImages.ride)
   ])),
   const SizedBox(height:24),
   InkWell(onTap:()=>context.push('/friday-drop'),borderRadius:BorderRadius.circular(20),child:Card(color:AppColors.mint,child:const ListTile(title:Text('Friday Drop 🔥',style:TextStyle(color:AppColors.darkGreen,fontWeight:FontWeight.w800)),subtitle:Text('Big flavour. Better prices.',style:TextStyle(color:AppColors.darkGreen)),trailing:Icon(Icons.local_fire_department,color:AppColors.darkGreen,size:32)))),
   const SizedBox(height:16),
   Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Squad Order',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),const SizedBox(height:4),const Text('Bring your people. Everyone adds their own food.'),const SizedBox(height:8),
    Align(alignment:Alignment.centerLeft,child:FilledButton(onPressed:()=>context.push('/squad-order'),style:FilledButton.styleFrom(backgroundColor:AppColors.green),child:const Text('Start a squad order')))
   ]))),
   const SizedBox(height:24),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Near You',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),IconButton(tooltip:'Refresh stores',onPressed:()=>setState((){}),icon:const Icon(Icons.refresh))]),
   const SizedBox(height:10),
   FutureBuilder<List<Map<String,dynamic>>>(future:_loadStores(),builder:(context,s){
    if(s.connectionState==ConnectionState.waiting)return const Center(child:Padding(padding:EdgeInsets.all(20),child:CircularProgressIndicator()));
    if(s.hasError)return Card(child:ListTile(leading:const Icon(Icons.wifi_off,color:AppColors.muted),title:const Text('Stores are temporarily unavailable.'),subtitle:const Text('Check your connection and tap refresh.'),trailing:IconButton(onPressed:()=>setState((){}),icon:const Icon(Icons.refresh))));
    final stores=s.data??[];if(stores.isEmpty)return const Card(child:ListTile(title:Text('No stores are accepting orders right now.'),subtitle:Text('Please check back soon.')));
    return Column(children:stores.map((store)=>Card(margin:const EdgeInsets.only(bottom:10),child:ListTile(
     leading:DefaultImage(imageUrl:store['store_logo_url']?.toString(),fallbackUrl:DefaultImages.restaurant,width:56,height:56,borderRadius:BorderRadius.circular(12)),
     title:Text(store['store_name']?.toString()??'Zenzora store'),subtitle:Text(store['address']?.toString()??''),trailing:const Icon(Icons.chevron_right),
     onTap:()=>context.push('/vendor/${store['id']}'),
    ))).toList());
   })
  ]),
  bottomNavigationBar:NavigationBar(selectedIndex:0,destinations:const[
   NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'Home'),
   NavigationDestination(icon:Icon(Icons.explore_outlined),selectedIcon:Icon(Icons.explore),label:'Explore'),
   NavigationDestination(icon:Icon(Icons.shopping_basket_outlined),label:'Cart'),
   NavigationDestination(icon:Icon(Icons.account_balance_wallet_outlined),label:'Wallet'),
   NavigationDestination(icon:Icon(Icons.person_outline),label:'Profile')
  ],onDestinationSelected:(i){if(i==1)context.push('/explore');if(i==2)context.push('/cart');if(i==3)context.push('/wallet');if(i==4)context.push('/profile');})
 ));}
}
class _Pick extends StatelessWidget{const _Pick(this.title,this.subtitle,this.image,this.category);final String title,subtitle,image,category;
 @override Widget build(BuildContext context)=>SizedBox(width:190,child:InkWell(onTap:()=>context.push('/category/$category'),borderRadius:BorderRadius.circular(20),child:Card(clipBehavior:Clip.antiAlias,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Expanded(child:DefaultImage(imageUrl:image,fallbackUrl:DefaultImages.shawarma,width:double.infinity)),
  Padding(padding:const EdgeInsets.fromLTRB(10,6,10,6),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700)),Text(subtitle,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:AppColors.muted,fontSize:12))]))
 ]))));}
class _Category extends StatelessWidget{const _Category(this.title,this.image);final String title,image;
 @override Widget build(BuildContext context)=>Container(width:86,margin:const EdgeInsets.only(right:12),child:InkWell(onTap:()=>context.push('/category/$title'),child:Column(children:[
  ClipRRect(borderRadius:BorderRadius.circular(14),child:DefaultImage(imageUrl:image,fallbackUrl:DefaultImages.meals,width:64,height:60)),
  const SizedBox(height:5),Text(title,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w600))
 ])));}
