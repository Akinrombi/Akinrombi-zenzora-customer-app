import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../features/auth/auth_page.dart';
import '../features/home/home_page.dart';
import '../features/profile/profile_page.dart';
import '../features/wallet/wallet_page.dart';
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
  ],
  errorBuilder: (_, state) => Scaffold(body: Center(child: Text('Page not found: ${state.uri}'))),
);
