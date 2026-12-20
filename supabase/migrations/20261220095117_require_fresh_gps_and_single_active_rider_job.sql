-- Require fresh GPS and one active delivery per rider for both self-acceptance and admin assignment.
CREATE OR REPLACE FUNCTION public.accept_order(p_order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_rider public.riders%rowtype; v_order public.orders%rowtype;
begin
 if auth.uid() is null then raise exception 'Authentication required' using errcode='42501'; end if;
 select * into v_rider from public.riders where user_id=auth.uid() for update;
 if v_rider.id is null then return jsonb_build_object('success',false,'message','Rider profile not found.'); end if;
 if v_rider.approval_status<>'approved' then return jsonb_build_object('success',false,'message','Complete onboarding and wait for administrator approval before accepting orders.'); end if;
 if not v_rider.is_online then return jsonb_build_object('success',false,'message','Go online before accepting orders.'); end if;
 if v_rider.lat is null or v_rider.lng is null or v_rider.location_updated_at is null
    or v_rider.location_updated_at < now() - interval '3 minutes' then
  return jsonb_build_object('success',false,'message','Your GPS location is out of date. Update your location before accepting a delivery.');
 end if;
 if exists (
   select 1 from public.orders o
   where o.rider_id = v_rider.id
     and o.status::text in ('accepted','rider_accepted','arrived_at_vendor','arrived_pickup','picked_up','on_the_way','arrived_at_customer')
 ) then
  return jsonb_build_object('success',false,'message','Finish your current delivery before accepting another job.');
 end if;
 select * into v_order from public.orders where id=p_order_id for update;
 if v_order.id is null or v_order.status::text not in ('ready_for_rider','ready_for_pickup','vendor_accepted') or v_order.rider_id is not null then
  return jsonb_build_object('success',false,'message','Job already taken or no longer available.');
 end if;
 if v_order.scheduled_for is not null and v_order.scheduled_for>now() then
  return jsonb_build_object('success',false,'message','This delivery is scheduled for '||to_char(v_order.scheduled_for,'DD Mon YYYY HH12:MI AM')||'. It will appear when it is time to collect.');
 end if;
 perform set_config('quickeats.internal_order_accept','rider_accept',true);
 update public.orders set rider_id=v_rider.id,status='accepted',accepted_at=now() where id=p_order_id and rider_id is null;
 perform set_config('quickeats.internal_order_accept','',true);
 if not found then return jsonb_build_object('success',false,'message','Job was just taken by another rider.'); end if;
 return jsonb_build_object('success',true,'message','Job accepted!');
exception when others then
 perform set_config('quickeats.internal_order_accept','',true);
 raise;
end;$function$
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
  select * into v_rider from public.riders where id = p_rider_id and is_online = true and approval_status = 'approved';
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
