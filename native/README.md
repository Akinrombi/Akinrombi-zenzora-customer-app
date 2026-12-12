# ZENZORA Native Android Customer App

This is a separate React Native / Expo Android application. It does not load the customer website in a WebView. The existing customer website and its Render deployment remain unchanged.

## Native customer features in this build
- Email/password registration and sign-in through Supabase Auth.
- Restaurant, supermarket and mini-mart discovery, live menu/product catalogue and product images.
- Single-vendor basket, quantities, delivery location search/GPS, server-calculated delivery quotes and order creation.
- Cash on delivery, Paystack checkout and wallet checkout through existing ZENZORA Edge Functions.
- Ride fare quotes, ride requests, cash/Paystack/wallet payment choices and ride activity.
- Package delivery request with recipient details, pickup/drop-off location, photo upload and required safety declarations.
- Wallet balance/top-up, order and ride history, profile editing and account-deletion request.
- Android Firebase push-token registration, foreground notifications and order-notification tap handling.

## Push notification setup
The Android app uses Firebase Cloud Messaging through Expo Notifications. The Firebase Android client configuration is in `google-services.json`; the app stores device tokens in `customer_fcm_tokens`. The Supabase database trigger forwards new customer notifications to `send-customer-push`.

Before real push delivery can work, add `FIREBASE_SERVICE_ACCOUNT_JSON` in Supabase Dashboard → Edge Functions → Secrets. Use the Firebase service-account JSON for project `zenzora-9b10c`. Keep the private key in Supabase Secrets only; do not commit it or paste it into chat.

## Local setup
1. Use Node.js 20.19.4 or newer.
2. From this folder run `npm install`.
3. Copy `.env.example` to `.env` and add the existing Supabase project URL and publishable key. Never commit secrets.
4. Run `npx expo install --check`.
5. Run `npx expo prebuild --platform android`, then `npx expo run:android` on an Android development machine.

## Build and release
The GitHub Actions workflow builds a bundled release-mode APK for device testing. For Play Store submission, configure an EAS project ID and production signing credentials, then build an Android App Bundle (AAB). Test all account, location, order, payment, ride and parcel flows on physical Android devices before release.

## Important limitations to validate
- Location search uses Photon/OpenStreetMap geocoding and route quotes use the existing ZENZORA server-side functions. Verify location accuracy and service coverage in each launch area.
- Paystack opens in the phone browser. After returning to ZENZORA, use the in-app payment verification action; never treat a browser return alone as proof of payment.
- Package delivery requires the existing `package-photos` storage bucket and its ownership policies.
- A successful APK build does not prove all live services work or guarantee Play Store approval.
