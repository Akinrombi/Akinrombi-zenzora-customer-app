# ZENZORA Native Android Customer App

This is a separate React Native / Expo Android application. It does not load the customer website in a WebView. The existing Vite customer website and its Render deployment remain unchanged.

## Included in this first native foundation
- Native Android UI and navigation shell
- Supabase email/password sign-in and account creation
- Native Google Sign-In SDK, exchanging the Google ID token with Supabase
- Android foreground location permission and current-location capture
- Native reads from the existing customer vendor, menu, order and ride tables

## Local setup
1. Install Node.js 20.19.4 or newer.
2. From this folder run npm install.
3. Copy .env.example to .env and fill in the existing Supabase URL, Supabase publishable/anon key, and Google Web OAuth client ID. Never commit real keys or client secrets.
4. Register Android OAuth in Google Cloud for package com.zenzora.customer and the SHA-1 fingerprint from the Android signing certificate. The Google Web OAuth client ID is also supplied to the native SDK.
5. Configure the same Google provider in Supabase Auth. Native sign-in uses signInWithIdToken.
6. Run npx expo prebuild --platform android and npx expo run:android on a configured Android development machine, or configure EAS and run eas build --platform android --profile preview.

## Play Store release
Set the EAS project ID, configure Android signing, and register the final Play App Signing SHA-1 in Google Cloud. Build with eas build --platform android --profile production to create an AAB. Then test sign-in, location, orders, rides, payments, deep links and account deletion on real Android devices before submitting. A successful build does not guarantee Play Store approval.

## Important
The Google native SDK requires a custom native development build; Expo Go is not sufficient. Do not publish the previous Capacitor website-wrapper APK as the native release.
