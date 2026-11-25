# Zenzora Customer

Mobile-first customer web app for food ordering, groceries/everyday delivery, and ride booking. It connects to the existing Zenzora Supabase project and reuses its vendors, menus, orders and ride requests.

## Local development
1. Copy `.env.example` to `.env`.
2. Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` (use the Supabase publishable key; never put a service-role key in the browser).
3. Run `npm install`, then `npm run dev`.

## Google sign-in
In Supabase Dashboard → Authentication → Providers → Google, enable Google and add the Google OAuth Web Client ID and Client Secret. Add the app's deployed URL and local URL to Authentication → URL Configuration → Redirect URLs. Google OAuth credentials are not stored in this repository.

## Deployment
Build with `npm ci && npm run build`; publish the `dist` directory. Configure the two Vite environment variables in the hosting provider.

## Data safety
The app uses the existing `vendors`, `menu_items`, `orders` and `ride_requests` tables. A migration adds a customer-owned profile table and scoped customer policies. No service-role key is used in the browser.