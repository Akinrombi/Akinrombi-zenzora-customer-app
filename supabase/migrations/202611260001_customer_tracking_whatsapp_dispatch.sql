-- Customer live rider tracking and shared WhatsApp order updates.
-- Safe to apply once through Supabase migrations; no order/payment rows are modified.

CREATE POLICY "Customers read rider location for their active orders"
ON public.riders FOR SELECT TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.orders o
  WHERE o.rider_id = riders.id
    AND o.customer_id = (SELECT auth.uid())
    AND o.status::text IN ('accepted','arrived_at_vendor','arrived_pickup','picked_up','on_the_way','arrived_at_customer')
));

CREATE OR REPLACE FUNCTION public.orders_wa_hooks()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public'
AS $$
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF OLD.delivery_code IS NOT NULL THEN NEW.delivery_code := OLD.delivery_code; END IF;
    IF NEW.status IS DISTINCT FROM OLD.status
       AND NULLIF(trim(COALESCE(NEW.customer_phone,'')), '') IS NOT NULL THEN
      NEW.wa_pending := true;
    END IF;
  ELSE
    -- Link WhatsApp-origin orders to a signed-in customer account when the
    -- customer has saved the same normalized phone number in their profile.
    IF NEW.customer_id IS NULL AND NULLIF(trim(COALESCE(NEW.customer_phone,'')), '') IS NOT NULL THEN
      SELECT cp.id INTO NEW.customer_id
      FROM public.customer_profiles cp
      WHERE regexp_replace(COALESCE(cp.phone,''), '[^0-9]', '', 'g') = regexp_replace(NEW.customer_phone, '[^0-9]', '', 'g')
      LIMIT 1;
    END IF;
    IF NEW.status::text <> 'awaiting_payment'
       AND NULLIF(trim(COALESCE(NEW.customer_phone,'')), '') IS NOT NULL THEN
      NEW.wa_pending := true;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS orders_wa_hooks_trg ON public.orders;
CREATE TRIGGER orders_wa_hooks_trg
BEFORE INSERT OR UPDATE ON public.orders
FOR EACH ROW EXECUTE FUNCTION public.orders_wa_hooks();

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='riders') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.riders;
  END IF;
END;
$$;

-- Rider dispatch begins only after the vendor marks the order ready.
CREATE OR REPLACE FUNCTION public.accept_order(p_order_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $$
DECLARE v_rider public.riders%rowtype; v_order public.orders%rowtype;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501'; END IF;
  SELECT * INTO v_rider FROM public.riders WHERE user_id=auth.uid() FOR UPDATE;
  IF v_rider.id IS NULL THEN RETURN jsonb_build_object('success',false,'message','Rider profile not found.'); END IF;
  IF v_rider.approval_status <> 'approved' THEN RETURN jsonb_build_object('success',false,'message','Complete onboarding and wait for administrator approval before accepting orders.'); END IF;
  IF NOT v_rider.is_online THEN RETURN jsonb_build_object('success',false,'message','Go online before accepting orders.'); END IF;
  SELECT * INTO v_order FROM public.orders WHERE id=p_order_id FOR UPDATE;
  IF v_order.id IS NULL OR v_order.status::text NOT IN ('ready_for_rider','ready_for_pickup') OR v_order.rider_id IS NOT NULL THEN
    RETURN jsonb_build_object('success',false,'message','Job is not ready, was already taken, or is no longer available.');
  END IF;
  PERFORM set_config('quickeats.internal_order_accept','rider_accept',true);
  UPDATE public.orders SET rider_id=v_rider.id,status='accepted',accepted_at=now() WHERE id=p_order_id AND rider_id IS NULL;
  PERFORM set_config('quickeats.internal_order_accept','',true);
  IF NOT FOUND THEN RETURN jsonb_build_object('success',false,'message','Job was just taken by another rider.'); END IF;
  RETURN jsonb_build_object('success',true,'message','Job accepted!');
EXCEPTION WHEN OTHERS THEN
  PERFORM set_config('quickeats.internal_order_accept','',true);
  RAISE;
END;
$$;
