-- Pin remaining administrator SECURITY DEFINER functions to an empty search path.
ALTER FUNCTION public.admin_assign_order_rider(uuid,uuid) SET search_path = '';
ALTER FUNCTION public.admin_cancel_order(uuid,text) SET search_path = '';
ALTER FUNCTION public.admin_process_withdrawal(uuid,text) SET search_path = '';
ALTER FUNCTION public.admin_review_fraud_case(uuid,text,text) SET search_path = '';
ALTER FUNCTION public.admin_review_rider(uuid,text,text) SET search_path = '';
ALTER FUNCTION public.admin_set_commission(numeric) SET search_path = '';
ALTER FUNCTION public.admin_set_vendor_commission(uuid,numeric) SET search_path = '';
ALTER FUNCTION public.admin_set_vendor_open(uuid,boolean) SET search_path = '';
ALTER FUNCTION public.admin_set_vendor_region(uuid,text) SET search_path = '';
ALTER FUNCTION public.admin_stats() SET search_path = '';
