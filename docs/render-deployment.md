# Deployment and verification notes

This customer app is a Vite single-page application. Render should deploy the static site from the `main` branch after the approved changes are merged.

## Render static-site settings
- Build command: `npm ci && npm run build`
- Publish directory: `dist`
- Environment variables: `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` (Supabase publishable/anon key only; never use a service-role key in the browser)
- If client-side routes are introduced, add a rewrite from `/*` to `/index.html` with status `200`.

## Deploy safely
1. Verify the GitHub Actions build succeeds.
2. Review and merge the change to `main`; do not deploy unfinished feature branches to the production service.
3. In Render, verify the service watches `main` and use **Manual Deploy → Deploy latest commit** if automatic deploys are disabled.
4. Wait for Render to report **Live**, then smoke-test the production URL: app loads, Supabase-backed content displays, authentication works, cart actions behave as expected, and no secrets appear in browser assets.

The repository connector cannot access Render controls, so production deployment must be triggered and verified in the Render dashboard.