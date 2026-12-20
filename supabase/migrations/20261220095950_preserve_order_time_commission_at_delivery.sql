-- Preserve the order-time commission rate even if a later UPDATE attempts to change it.
CREATE OR REPLACE FUNCTION public.orders_commission_calc()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
DECLARE
  v_rate numeric(7,4);
BEGIN
  IF NEW.status = 'delivered' AND OLD.status IS DISTINCT FROM 'delivered' THEN
    IF NEW.vendor_net IS NULL THEN
      SELECT COALESCE(
        OLD.commission_rate,
        NEW.commission_rate,
        (SELECT commission_rate FROM public.vendors WHERE id = NEW.vendor_id),
        (SELECT value::numeric FROM public.platform_settings WHERE key = 'commission_rate'),
        10
      ) INTO v_rate;

      IF v_rate < 0 OR v_rate > 100 THEN
        RAISE EXCEPTION 'Vendor commission rate is outside the allowed range.';
      END IF;

      NEW.commission_rate := v_rate;
      NEW.commission_amount := ROUND(NEW.total * v_rate / 100, 2);
      NEW.vendor_net := NEW.total - NEW.commission_amount;
    ELSE
      IF NEW.commission_amount IS NULL
         OR (NEW.commission_amount = 0 AND NEW.vendor_net < NEW.total) THEN
        NEW.commission_amount := GREATEST(0, NEW.total - NEW.vendor_net);
      END IF;
      IF NEW.commission_rate IS NULL AND NEW.total > 0 THEN
        NEW.commission_rate := ROUND(NEW.commission_amount / NEW.total * 100, 4);
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;
