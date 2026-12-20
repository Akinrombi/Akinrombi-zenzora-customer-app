-- Keep all dispatch paths serialized on the same lock order: order, then rider.
CREATE OR REPLACE FUNCTION public.accept_order(p_order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_rider public.riders%rowtype;
  v_order public.orders%rowtype;
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode='42501';
  end if;

  -- Lock the order first, then the rider. All dispatch paths use this order
  -- to avoid rider/order lock inversion during simultaneous assignment.
  select * into v_order
  from public.orders
  where id = p_order_id
  for update;

  if v_order.id is null
     or v_order.status::text not in ('ready_for_rider','ready_for_pickup','vendor_accepted')
     or v_order.rider_id is not null then
    return jsonb_build_object('success',false,'message','Job already taken or no longer available.');
  end if;

  if v_order.scheduled_for is not null and v_order.scheduled_for > now() then
    return jsonb_build_object('success',false,'message','This delivery is scheduled for '||to_char(v_order.scheduled_for,'DD Mon YYYY HH12:MI AM')||'. It will appear when it is time to collect.');
  end if;

  select * into v_rider
  from public.riders
  where user_id = auth.uid()
  for update;

  if v_rider.id is null then
    return jsonb_build_object('success',false,'message','Rider profile not found.');
  end if;
  if v_rider.approval_status <> 'approved' then
    return jsonb_build_object('success',false,'message','Complete onboarding and wait for administrator approval before accepting orders.');
  end if;
  if not v_rider.is_online then
    return jsonb_build_object('success',false,'message','Go online before accepting orders.');
  end if;
  if v_rider.lat is null or v_rider.lng is null or v_rider.location_updated_at is null
     or v_rider.location_updated_at < now() - interval '3 minutes' then
    return jsonb_build_object('success',false,'message','Your GPS location is out of date. Update your location before accepting a delivery.');
  end if;
  if exists (
    select 1 from public.orders o
    where o.rider_id = v_rider.id
      and o.id <> p_order_id
      and o.status::text in ('accepted','rider_accepted','arrived_at_vendor','arrived_pickup','picked_up','on_the_way','arrived_at_customer')
  ) then
    return jsonb_build_object('success',false,'message','Finish your current delivery before accepting another job.');
  end if;

  perform set_config('quickeats.internal_order_accept','rider_accept',true);
  update public.orders
  set rider_id = v_rider.id, status = 'accepted', accepted_at = now()
  where id = p_order_id and rider_id is null;
  perform set_config('quickeats.internal_order_accept','',true);

  if not found then
    return jsonb_build_object('success',false,'message','Job was just taken by another rider.');
  end if;
  return jsonb_build_object('success',true,'message','Job accepted!');
exception when others then
  perform set_config('quickeats.internal_order_accept','',true);
  raise;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.quickeats_assign_order(p_order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_order public.orders%ROWTYPE;
  v_vendor_lat double precision;
  v_vendor_lng double precision;
  v_vendor_region text;
  v_rider_id uuid;
BEGIN
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'Order not found.');
  END IF;
  IF v_order.status <> 'ready_for_rider' OR v_order.rider_id IS NOT NULL THEN
    RETURN jsonb_build_object('success', false, 'message', 'Order is not eligible for automatic assignment.');
  END IF;

  SELECT COALESCE(v.lat, v.latitude::double precision),
         COALESCE(v.lng, v.longitude::double precision),
         NULLIF(btrim(v.service_region), '')
    INTO v_vendor_lat, v_vendor_lng, v_vendor_region
  FROM public.vendors v
  WHERE v.id = v_order.vendor_id;

  IF v_vendor_lat IS NULL OR v_vendor_lng IS NULL THEN
    RETURN jsonb_build_object('success', false, 'message', 'Vendor location is missing; order remains unassigned.');
  END IF;

  SELECT r.id INTO v_rider_id
  FROM public.riders r
  WHERE r.is_online IS TRUE
    AND r.approval_status = 'approved'
    AND r.lat IS NOT NULL AND r.lng IS NOT NULL
    AND r.location_updated_at >= now() - interval '3 minutes'
    AND (
      v_vendor_region IS NULL
      OR COALESCE(cardinality(r.service_regions), 0) = 0
      OR EXISTS (
        SELECT 1
        FROM unnest(r.service_regions) AS rider_region
        WHERE lower(btrim(rider_region)) = lower(v_vendor_region)
      )
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.rider_id = r.id
        AND o.status IN ('accepted','rider_accepted','arrived_at_vendor','arrived_pickup','picked_up','on_the_way','arrived_at_customer')
    )
  ORDER BY
    (SELECT count(*) FROM public.orders o2
      WHERE o2.rider_id = r.id
        AND o2.created_at >= now() - interval '7 days'
        AND o2.status <> 'cancelled') ASC,
    (6371 * acos(LEAST(1.0, GREATEST(-1.0,
      cos(radians(v_vendor_lat)) * cos(radians(r.lat)) * cos(radians(r.lng) - radians(v_vendor_lng))
      + sin(radians(v_vendor_lat)) * sin(radians(r.lat))
    )))) ASC,
    r.location_updated_at DESC,
    r.id
  LIMIT 1
  FOR UPDATE OF r SKIP LOCKED;

  IF v_rider_id IS NULL THEN
    RETURN jsonb_build_object('success', false, 'message', 'No eligible approved rider with a recent GPS location is available in this delivery region.');
  END IF;

  UPDATE public.orders
  SET rider_id = v_rider_id, status = 'accepted', accepted_at = now()
  WHERE id = p_order_id AND rider_id IS NULL AND status = 'ready_for_rider';

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'Order was assigned by another process.');
  END IF;

  RETURN jsonb_build_object('success', true, 'rider_id', v_rider_id, 'message', 'Order assigned automatically.');
END;
$function$
;

CREATE OR REPLACE FUNCTION public.admin_assign_order_rider(p_order_id uuid, p_rider_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_order public.orders%rowtype;
  v_rider public.riders%rowtype;
begin
  if not public.quickeats_is_admin() then
    raise exception 'Admin access required' using errcode = '42501';
  end if;
  select * into v_order from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  select * into v_rider from public.riders where id = p_rider_id and is_online = true and approval_status = 'approved' for update;
  if not found then raise exception 'Choose an approved rider who is currently online'; end if;
  if v_rider.lat is null or v_rider.lng is null or v_rider.location_updated_at is null
     or v_rider.location_updated_at < now() - interval '3 minutes' then
    raise exception 'Rider GPS is out of date. Ask the rider to update location before assigning.';
  end if;
  if exists (
    select 1 from public.orders o
    where o.rider_id = v_rider.id
      and o.id <> p_order_id
      and o.status::text in ('accepted','rider_accepted','arrived_at_vendor','arrived_pickup','picked_up','on_the_way','arrived_at_customer')
  ) then
    raise exception 'This rider already has an active delivery.';
  end if;
  if v_order.status::text in ('delivered','cancelled','rejected') then
    raise exception 'Closed orders cannot be assigned';
  end if;
  update public.orders set rider_id = p_rider_id, updated_at = now() where id = p_order_id;
  insert into public.order_events(order_id, from_status, to_status, actor_type, actor_id, note)
  values (p_order_id, v_order.status::text, v_order.status::text, 'admin', auth.uid(),
    case when v_order.rider_id is null then 'Rider assigned' else 'Rider reassigned' end);
  return jsonb_build_object('success', true);
end;
$function$
;
