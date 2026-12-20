DO $test$
DECLARE
  v_remaining integer;
BEGIN
  SELECT count(*) INTO v_remaining
  FROM information_schema.role_table_grants
  WHERE table_schema = 'public'
    AND grantee IN ('PUBLIC','anon','authenticated')
    AND privilege_type IN ('TRUNCATE','REFERENCES','TRIGGER');

  IF v_remaining <> 0 THEN
    RAISE EXCEPTION 'Client DDL privileges remain on % public relations', v_remaining;
  END IF;
  IF has_function_privilege('anon', 'public.credit_vendor_order_payout()', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.credit_vendor_order_payout()', 'EXECUTE')
     OR has_function_privilege('anon', 'public.snapshot_order_commission_rate()', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.snapshot_order_commission_rate()', 'EXECUTE') THEN
    RAISE EXCEPTION 'A trigger-only SECURITY DEFINER function is executable by a client role';
  END IF;
END;
$test$;
