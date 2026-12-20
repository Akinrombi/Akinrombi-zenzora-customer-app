-- Freeze the vendor commission rate on order creation so later admin rate changes
-- cannot alter the economics of an already accepted order.
CREATE OR REPLACE FUNCTION public.snapshot_order_commission_rate()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $function$
BEGIN
  IF NEW.commission_rate IS NULL THEN
    SELECT COALESCE(
      v.commission_rate,
      (SELECT ps.value::numeric FROM public.platform_settings ps WHERE ps.key = 'commission_rate'),
      10
    )
    INTO NEW.commission_rate
    FROM public.vendors v
    WHERE v.id = NEW.vendor_id;

    IF NEW.commission_rate IS NULL THEN
      NEW.commission_rate := 10;
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS orders_commission_rate_snapshot_before_insert ON public.orders;
CREATE TRIGGER orders_commission_rate_snapshot_before_insert
BEFORE INSERT ON public.orders
FOR EACH ROW EXECUTE FUNCTION public.snapshot_order_commission_rate();

CREATE OR REPLACE FUNCTION public.orders_commission_calc()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $function$
DECLARE
  v_rate NUMERIC;
BEGIN
  IF NEW.status = 'delivered' AND OLD.status IS DISTINCT FROM 'delivered' THEN
    SELECT COALESCE(
      OLD.commission_rate,
      NEW.commission_rate,
      (SELECT commission_rate FROM public.vendors WHERE id = NEW.vendor_id),
      (SELECT value::NUMERIC FROM public.platform_settings WHERE key = 'commission_rate'),
      10
    ) INTO v_rate;
    NEW.commission_rate := v_rate;
    NEW.commission_amount := ROUND(NEW.total * v_rate / 100, 2);
    NEW.vendor_net := NEW.total - NEW.commission_amount;
  END IF;
  RETURN NEW;
END;
$function$;
