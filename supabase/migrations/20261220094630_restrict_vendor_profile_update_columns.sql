-- Vendor clients may edit storefront presentation/contact fields only.
-- Commission, bank, owner, CAC and operational control fields remain RPC/admin-only.
REVOKE UPDATE ON TABLE public.vendors FROM authenticated;
GRANT UPDATE (store_name, phone, address, store_logo_url)
ON TABLE public.vendors TO authenticated;
