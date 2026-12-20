-- Any rider-initiated vehicle change requires a fresh admin review.
-- The SECURITY DEFINER RPC is the only client path that may reset review fields.
CREATE OR REPLACE FUNCTION public.rider_update_vehicle_details(
  p_vehicle_type text,
  p_vehicle_number text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $function$
DECLARE
  v_rider public.riders%ROWTYPE;
  v_vehicle_number text := nullif(btrim(coalesce(p_vehicle_number, '')), '');
  v_changed boolean;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;

  IF p_vehicle_type NOT IN ('bicycle', 'motorbike') THEN
    RAISE EXCEPTION 'Choose bicycle or motorbike' USING ERRCODE = '22023';
  END IF;

  IF length(coalesce(v_vehicle_number, '')) > 30 THEN
    RAISE EXCEPTION 'Vehicle number is too long' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_rider
  FROM public.riders
  WHERE user_id = auth.uid()
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Rider profile not found' USING ERRCODE = 'P0002';
  END IF;

  v_changed := v_rider.vehicle_type IS DISTINCT FROM p_vehicle_type
    OR v_rider.vehicle_number IS DISTINCT FROM v_vehicle_number;

  IF v_changed THEN
    PERFORM set_config('app.rider_application_submission', 'on', true);
    UPDATE public.riders
    SET vehicle_type = p_vehicle_type,
        vehicle_number = v_vehicle_number,
        approval_status = 'pending',
        rejection_reason = NULL,
        reviewed_at = NULL,
        is_online = false
    WHERE id = v_rider.id;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'requires_reapproval', v_changed,
    'approval_status', CASE WHEN v_changed THEN 'pending' ELSE v_rider.approval_status END,
    'is_online', CASE WHEN v_changed THEN false ELSE v_rider.is_online END
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.rider_update_vehicle_details(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rider_update_vehicle_details(text, text) TO authenticated;
