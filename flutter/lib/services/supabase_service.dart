import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  SupabaseService._();

  static SupabaseClient? get client {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static bool get isConfigured => client != null;
  static User? get currentUser => client?.auth.currentUser;
  static Stream<AuthState>? get authChanges => client?.auth.onAuthStateChange;
}
