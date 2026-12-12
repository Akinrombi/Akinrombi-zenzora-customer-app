import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../features/auth/auth_page.dart';
import '../features/home/home_page.dart';
import '../features/home/explore_page.dart';
import '../features/home/vendor_detail_page.dart';
import '../features/home/food_detail_page.dart';
import '../features/home/search_page.dart';
import '../features/home/category_page.dart';
import '../features/home/friday_drop_page.dart';
import '../features/home/squad_order_page.dart';
import '../features/profile/profile_page.dart';
import '../features/profile/edit_profile_page.dart';
import '../features/profile/addresses_page.dart';
import '../features/profile/notifications_page.dart';
import '../features/profile/help_page.dart';
import '../features/profile/payment_methods_page.dart';
import '../features/wallet/wallet_page.dart';
import '../features/wallet/wallet_topup_page.dart';
import '../features/cart/cart_page.dart';
import '../features/checkout/checkout_page.dart';
import '../features/checkout/payment_result_page.dart';
import '../features/orders/orders_page.dart';
import '../features/orders/order_detail_page.dart';
import '../features/orders/review_page.dart';
import '../services/supabase_service.dart';

class _AuthRefresh extends ChangeNotifier {
  StreamSubscription<AuthState>? _subscription;
  void bind(Stream<AuthState>? stream) {
    _subscription?.cancel();
    _subscription = stream?.listen((_) => notifyListeners());
  }
  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
final _authRefresh = _AuthRefresh();
void bindAuthRefresh() {
  _authRefresh.bind(SupabaseService.authChanges);
}
final appRouter=GoRouter(
 initialLocation:'/',
 refreshListenable:_authRefresh,
 redirect:(context,state){
  if(!SupabaseService.isConfigured)return null;
  final signedIn=SupabaseService.client?.auth.currentSession!=null;
  final onAuth=state.matchedLocation=='/auth';
  if(!signedIn&&!onAuth)return '/auth';
  if(signedIn&&onAuth)return '/';
  return null;
 },
 routes:[
  GoRoute(path:'/callback',builder:(_,__)=>const Scaffold(body:Center(child:CircularProgressIndicator()))),
  GoRoute(path:'/auth',builder:(_,__)=>const AuthPage()),
  GoRoute(path:'/',builder:(_,__)=>const HomePage()),
  GoRoute(path:'/explore',builder:(_,__)=>const ExplorePage()),
  GoRoute(path:'/profile',builder:(_,__)=>const ProfilePage()),
  GoRoute(path:'/profile/edit',builder:(_,__)=>const EditProfilePage()),
  GoRoute(path:'/addresses',builder:(_,__)=>const AddressesPage()),
  GoRoute(path:'/payment-methods',builder:(_,__)=>const PaymentMethodsPage()),
  GoRoute(path:'/notifications',builder:(_,__)=>const NotificationsPage()),
  GoRoute(path:'/help',builder:(_,__)=>const HelpPage()),
  GoRoute(path:'/wallet',builder:(_,__)=>const WalletPage()),
  GoRoute(path:'/wallet/topup',builder:(_,s)=>WalletTopupPage(reference:s.uri.queryParameters['reference'])),
  GoRoute(path:'/vendor/:id',builder:(_,s)=>VendorDetailPage(vendorId:s.pathParameters['id']!)),
  GoRoute(path:'/food/:id',builder:(_,s)=>FoodDetailPage(itemId:s.pathParameters['id']!)),
  GoRoute(path:'/search',builder:(_,__)=>const SearchPage()),
  GoRoute(path:'/category/:name',builder:(_,s)=>CategoryPage(name:s.pathParameters['name']!)),
  GoRoute(path:'/cart',builder:(_,__)=>const CartPage()),
  GoRoute(path:'/checkout',builder:(_,__)=>const CheckoutPage()),
  GoRoute(path:'/activity',builder:(_,__)=>const OrdersPage()),
  GoRoute(path:'/order/:id',builder:(_,s)=>OrderDetailPage(orderId:s.pathParameters['id']!)),
  GoRoute(path:'/review/:id',builder:(_,s)=>ReviewPage(orderId:s.pathParameters['id']!)),
  GoRoute(path:'/payment-result/:orderId',builder:(_,s)=>PaymentResultPage(orderId:s.pathParameters['orderId']!,reference:s.uri.queryParameters['reference']??'')),
  GoRoute(path:'/friday-drop',builder:(_,__)=>const FridayDropPage()),
  GoRoute(path:'/squad-order',builder:(_,__)=>const SquadOrderPage()),
 ],
 errorBuilder:(_,state)=>Scaffold(appBar:AppBar(title:const Text('Navigation error')),body:Center(child:Padding(padding:const EdgeInsets.all(24),child:Text('Could not open this page. ${state.error}')))),
);
