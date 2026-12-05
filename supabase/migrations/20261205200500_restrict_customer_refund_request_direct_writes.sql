-- Restrict all customer refund request mutations to the SECURITY DEFINER RPCs.
revoke all on public.customer_refund_requests from authenticated, anon;
grant select on public.customer_refund_requests to authenticated;