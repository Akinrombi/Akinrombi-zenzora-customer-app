import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../features/auth/auth_page.dart';
import '../features/home/home_page.dart';
import '../features/profile/profile_page.dart';
import '../features/wallet/wallet_page.dart';
import '../features/home/vendor_detail_page.dart';
import '../features/home/simple_action_page.dart';
import '../services/supabase_service.dart';

class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<AuthState>? stream) { _subscription = stream?.listen((_) => notifyListeners()); }
  StreamSubscription<AuthState>? _subscription;
  @override
  void dispose() { _subscription?.cancel(); super.dispose(); }
}
final _authRefresh = _AuthRefresh(SupabaseService.authChanges);

final appRouter = GoRouter(
  initialLocation: '/',
  refreshListenable: _authRefresh,
  redirect: (context, state) {
    if (!SupabaseService.isConfigured) return null;
    final signedIn = SupabaseService.client?.auth.currentSession != null;
    final onAuth = state.matchedLocation == '/auth';
    if (!signedIn && !onAuth) return '/auth';
    if (signedIn && onAuth) return '/';
    return null;
  },
  routes: [
    GoRoute(path: '/auth', builder: (_, __) => const AuthPage()),
    GoRoute(path: '/', builder: (_, __) => const HomePage()),
    GoRoute(path: '/profile', builder: (_, __) => const ProfilePage()),
    GoRoute(path: '/wallet', builder: (_, __) => const WalletPage()),
    GoRoute(path: '/vendor/:id', builder: (_, state) => VendorDetailPage(vendorId: state.pathParameters['id']!)),
    GoRoute(path: '/search', builder: (_, __) => const SimpleActionPage(title: 'Search', message: 'Search results will appear here when the search service is connected.')),
    GoRoute(path: '/category/:name', builder: (_, state) => SimpleActionPage(title: state.pathParameters['name']!, message: 'Browse available items in this category.')),
    GoRoute(path: '/cart', builder: (_, __) => const SimpleActionPage(title: 'Cart', message: 'Your cart is empty. Add items from a store to get started.')),
    GoRoute(path: '/activity', builder: (_, __) => const SimpleActionPage(title: 'Activity', message: 'Your orders and delivery updates will appear here.')),
    GoRoute(path: '/squad-order', builder: (_, __) => const SimpleActionPage(title: 'Squad Order', message: 'Group ordering is coming soon.')),
    GoRoute(path: '/friday-drop', builder: (_, __) => const SimpleActionPage(title: 'Friday Drop', message: 'Available Friday Drop offers will appear here.')),
    GoRoute(path: '/addresses', builder: (_, __) => const SimpleActionPage(title: 'Saved addresses', message: 'Add and manage delivery addresses here.')),
    GoRoute(path: '/payment-methods', builder: (_, __) => const SimpleActionPage(title: 'Payment methods', message: 'Your saved payment methods will appear here.')),
    GoRoute(path: '/notifications', builder: (_, __) => const SimpleActionPage(title: 'Notifications', message: 'Your order and delivery notifications will appear here.')),
    GoRoute(path: '/settings', builder: (_, __) => const SimpleActionPage(title: 'Settings', message: 'Account settings will appear here.')),
    GoRoute(path: '/help', builder: (_, __) => const SimpleActionPage(title: 'Help & support', message: 'Customer support options will appear here.')),
  ],
  errorBuilder: (_, state) => Scaffold(body: Center(child: Text('Page not found: ${state.uri}'))),
);
