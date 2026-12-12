# Supabase Edge Functions

The source for every deployed Zenzora customer Edge Function is kept under `supabase/functions`. Function JWT settings are kept in `supabase/config.toml`.

## Required Edge Function secrets

Supabase automatically provides `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to deployed functions. Configure the following secrets in **Supabase Dashboard → Edge Functions → Secrets**:

- `PAYSTACK_TEST_SECRET_KEY` for test-mode payment initialization and verification.
- `PAYSTACK_SECRET_KEY` and `PAYSTACK_WEBHOOK_SECRET` for the Paystack webhook.
- `CUSTOMER_APP_URL` for payment return links.
- `WHATSAPP_ACCESS_TOKEN`, `WHATSAPP_PHONE_NUMBER_ID`, `WHATSAPP_TEMPLATE_NAME`, `WHATSAPP_TEMPLATE_LANGUAGE`, and `WHATSAPP_GRAPH_API_VERSION` for WhatsApp delivery-code messages.
- `PASSWORD_RESET_CODE_PEPPER` for WhatsApp password-reset code hashing.
- `FIREBASE_SERVICE_ACCOUNT_JSON` for Firebase Admin push delivery.

**Outstanding configuration:** `FIREBASE_SERVICE_ACCOUNT_JSON` is currently missing from the deployed Edge Function environment. Until it is added, the push endpoint returns a configuration error and phone push notifications cannot be delivered. Add the Firebase service-account JSON for project `zenzora-9b10c` directly in Supabase Edge Function Secrets. Never commit it or paste the private key into chat.

The customer push webhook's shared secret and the public Supabase API key are stored in Supabase Vault by the migration. The database trigger sends each new `customer_notifications` row to `send-customer-push`; the function validates the Vault secret before reading customer device tokens.
