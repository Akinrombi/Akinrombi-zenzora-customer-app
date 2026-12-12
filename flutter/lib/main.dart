import 'dart:async';
import 'package:app_links/app_links.dart';
import 'services/push_notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/constants.dart';
import 'core/router.dart';
import 'core/theme/app_theme.dart';
import 'services/supabase_service.dart';

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Never let a remote configuration problem prevent the app's first screen
  // from appearing. Auth and data screens already handle an unconfigured client.
  if (AppConstants.supabaseUrl.isNotEmpty && AppConstants.supabaseAnonKey.isNotEmpty) {
    try {
      await Supabase.initialize(
        url: AppConstants.supabaseUrl,
        anonKey: AppConstants.supabaseAnonKey,
      );
    } catch (error, stackTrace) {
      debugPrint('Supabase startup initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  bool? savedDarkMode;
  try {
    final preferences = await SharedPreferences.getInstance();
    savedDarkMode = preferences.getBool('dark_mode');
  } catch (error) {
    debugPrint('Preferences startup read failed: $error');
  }
  runApp(
    ProviderScope(
      overrides: [
        themeModeProvider.overrideWith(
          (ref) => savedDarkMode == null
              ? ThemeMode.dark
              : savedDarkMode
                  ? ThemeMode.dark
                  : ThemeMode.light,
        ),
      ],
      child: const ZenzoraApp(),
    ),
  );
}

class ZenzoraApp extends ConsumerStatefulWidget {
  const ZenzoraApp({super.key});
  @override
  ConsumerState<ZenzoraApp> createState() => _ZenzoraAppState();
}

class _ZenzoraAppState extends ConsumerState<ZenzoraApp> {
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSubscription;
  final Set<String> _handledReferences = <String>{};

  @override
  void initState() {
    super.initState();
    bindAuthRefresh();
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) { unawaited(_handlePaymentLink(uri)); });
    if (AppConstants.firebaseEnabled && AppConstants.supabaseUrl.isNotEmpty && AppConstants.supabaseAnonKey.isNotEmpty) {
      PushNotificationService.initialize(
        onOrderTap: (orderId) => appRouter.go('/order/$orderId'),
      ).catchError((error, stackTrace) {
        debugPrint('Push notification setup failed without blocking the customer app: $error');
        debugPrintStack(stackTrace: stackTrace);
      });
    } else {
      debugPrint('Customer startup diagnostic: Firebase push initialization is disabled for this build.');
    }
    _appLinks.getInitialLink().then((uri) {
      if (uri != null) _handlePaymentLink(uri);
    }).catchError((_) {});
  }

  Future<void> _handlePaymentLink(Uri uri) async {
    if (uri.scheme != 'zenzora' || uri.host != 'payment') return;
    final reference = uri.queryParameters['reference'] ?? uri.queryParameters['trxref'];
    final type = uri.queryParameters['type'] ?? 'order';
    if (reference == null || reference.isEmpty || !_handledReferences.add(reference)) return;
    try {
      final client = SupabaseService.client;
      if (client == null) throw StateError('Supabase is not ready to verify this payment.');
      final prefs = await SharedPreferences.getInstance();
      if (type == 'wallet') {
        final result = await client.functions.invoke('wallet-paystack', body: {'action': 'verify', 'reference': reference});
        final payload = result.data;
        if (payload is Map && payload['success'] == true) {
          await prefs.remove('zenzora_pending_wallet_reference');
          if (mounted) appRouter.go('/wallet');
        } else {
          _handledReferences.remove(reference);
        }
      } else if (type == 'order') {
        final orderId = uri.queryParameters['order_id'] ?? prefs.getString('zenzora_pending_order_id');
        final expectedReference = prefs.getString('zenzora_pending_order_reference');
        if (orderId == null || orderId.isEmpty || (expectedReference != null && expectedReference != reference)) {
          _handledReferences.remove(reference);
          return;
        }
        final result = await client.functions.invoke('paystack-verify', body: {'reference': reference});
        final payload = result.data;
        if (payload is Map && payload['success'] == true) {
          await prefs.remove('zenzora_pending_order_id');
          await prefs.remove('zenzora_pending_order_reference');
          if (mounted) appRouter.go('/order/$orderId');
        } else {
          _handledReferences.remove(reference);
        }
      } else {
        _handledReferences.remove(reference);
      }
    } catch (error, stackTrace) {
      debugPrint('Payment deep-link verification failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      _handledReferences.remove(reference);
    }
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: appRouter,
    );
  }
}
