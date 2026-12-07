class AppConstants {
  AppConstants._();

  static const appName = 'Zenzora';
  static const currencySymbol = '₦';
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const firebaseEnabled = bool.fromEnvironment('FIREBASE_ENABLED', defaultValue: false);
}
