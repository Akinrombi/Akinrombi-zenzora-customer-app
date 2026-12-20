-- Trigger-only SECURITY DEFINER functions are not RPC endpoints.
REVOKE ALL ON FUNCTION public.credit_vendor_order_payout() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.snapshot_order_commission_rate() FROM PUBLIC, anon, authenticated;
ALTER FUNCTION public.snapshot_order_commission_rate() SET search_path = '';
