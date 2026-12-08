import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'customer_data_service.dart';
import 'supabase_service.dart';

class GoogleAuthService {
  GoogleAuthService._();

  static const _webClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  static Future<void> signIn() async {
    if (_webClientId.isEmpty) {
      throw const AuthException(
        'Google Sign-In is not configured. Add GOOGLE_WEB_CLIENT_ID to GitHub Actions secrets.',
      );
    }

    final client = SupabaseService.client;
    if (client == null) {
      throw const AuthException('Supabase is not configured.');
    }

    final google = GoogleSignIn(
      scopes: const ['email', 'profile'],
      serverClientId: _webClientId,
    );
    final account = await google.signIn();
    if (account == null) return;

    final tokens = await account.authentication;
    final idToken = tokens.idToken;
    if (idToken == null) {
      throw const AuthException('Google did not return an ID token.');
    }

    final response = await client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: tokens.accessToken,
    );
    final user = response.user;
    if (user != null) {
      await CustomerDataService.saveCustomerProfile(user);
    }
  }
}
