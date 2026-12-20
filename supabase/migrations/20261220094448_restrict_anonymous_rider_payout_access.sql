-- Reduce the exposed API surface for rider bank details.
-- Rider clients remain authenticated and can manage only their own row through RLS.
REVOKE ALL PRIVILEGES ON TABLE public.rider_payout_details FROM anon;
REVOKE DELETE, TRUNCATE, REFERENCES, TRIGGER ON TABLE public.rider_payout_details FROM authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.rider_payout_details TO authenticated;
