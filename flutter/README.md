# Zenzora Flutter workspace

This is an isolated Flutter migration workspace. The existing React Native apps and production deployments remain on the main branch and are not modified by this migration branch.

## Requirements
- Flutter 3.22+
- Dart 3.4+
- Android Studio / Android SDK or Xcode for iOS builds

## Configure
Pass Supabase public project settings at build time; never commit secrets:
```sh
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
```
Use the Supabase publishable/anon key only. Never place a service-role key in a mobile client.

## Current phase
- Flutter app bootstrap, theme, router and Riverpod setup
- Supabase initialization guarded until public configuration is supplied
- Initial Home, Profile and Wallet UI scaffolds
- Existing database schema must be audited before implementing writes or migrations

## Next phases
1. Map existing Supabase tables, RLS policies and RPC/Edge Function contracts.
2. Implement authentication and read-only customer/vendor/rider data access.
3. Implement food ordering, ride booking, wallet and rewards with server-side payment verification.
4. Add Firebase rider location and push notifications only after platform config is supplied.
5. Add Android/iOS icons, permissions, privacy disclosures and release checks.

No production data or existing app code is changed by this workspace.
