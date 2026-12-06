# ZENZORA Vendor Native App

A separate Expo React Native Android app for Zenzora store partners. It shares the existing Supabase project with the Customer App and leaves `native/` unchanged.

## Run locally

1. Install Node.js 20.19.4 or later.
2. From this folder run `npm install`.
3. Set `EXPO_PUBLIC_SUPABASE_URL` and `EXPO_PUBLIC_SUPABASE_ANON_KEY` to the existing Zenzora Supabase project values.
4. Run `npx expo start` or `npx expo run:android`.

## Existing backend integration

- Vendor identity: `profiles.role = 'vendor'` and `vendors.owner_id = auth.uid()`.
- Menu records: `public.menu_items` (the production schema does not contain a `products` table).
- Item and store photos: public Storage bucket `vendor-menu-images` (3 MB limit, JPEG/PNG/WebP).
- Orders: `public.orders`; state transitions use existing `vendor_update_order_status` RPC.
- Store accepting-orders switch: `vendor_set_accepting_orders`.
- Wallet and transactions: `vendor_wallets`, `vendor_transactions`.
- Withdrawals: `vendor_get_bank_details` and `vendor_request_withdrawal` RPCs.

Category fallbacks are presentation-only. When a vendor uploads a photo, its Storage URL is saved to `menu_items.image_url`; the Customer App can read the same row and display that uploaded photo.

No database schema, RLS policy, Edge Function, or customer app file is changed by this app addition.
