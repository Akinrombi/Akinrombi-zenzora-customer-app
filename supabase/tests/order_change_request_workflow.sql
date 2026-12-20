DO $test$
DECLARE
  v_definition text;
BEGIN
  SELECT pg_get_functiondef('public.customer_report_missing_items(uuid,jsonb,text)'::regprocedure)
  INTO v_definition;
  IF position('pending_customer' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Duplicate customer report guard does not include pending_customer';
  END IF;

  IF NOT has_function_privilege('authenticated','public.customer_report_missing_items(uuid,jsonb,text)','EXECUTE')
     OR has_function_privilege('anon','public.customer_report_missing_items(uuid,jsonb,text)','EXECUTE') THEN
    RAISE EXCEPTION 'Customer missing-item RPC grants are incorrect';
  END IF;

  IF NOT has_function_privilege('authenticated','public.customer_respond_order_change_request_v2(uuid,text)','EXECUTE')
     OR has_function_privilege('anon','public.customer_respond_order_change_request_v2(uuid,text)','EXECUTE') THEN
    RAISE EXCEPTION 'Customer order-change response RPC grants are incorrect';
  END IF;

  IF NOT has_function_privilege('authenticated','public.vendor_respond_missing_item_report(uuid,text)','EXECUTE')
     OR has_function_privilege('anon','public.vendor_respond_missing_item_report(uuid,text)','EXECUTE') THEN
    RAISE EXCEPTION 'Vendor missing-item response RPC grants are incorrect';
  END IF;

  IF NOT has_function_privilege('authenticated','public.vendor_submit_order_change_request(uuid,jsonb,text,jsonb)','EXECUTE')
     OR has_function_privilege('anon','public.vendor_submit_order_change_request(uuid,jsonb,text,jsonb)','EXECUTE') THEN
    RAISE EXCEPTION 'Vendor substitution RPC grants are incorrect';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM cron.job
    WHERE active
      AND command ILIKE '%expire_pending_order_change_requests%'
  ) THEN
    RAISE EXCEPTION 'Order-change expiry job is not active';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname='supabase_realtime'
      AND schemaname='public'
      AND tablename='order_change_requests'
  ) THEN
    RAISE EXCEPTION 'order_change_requests is not in the realtime publication';
  END IF;
END;
$test$;
