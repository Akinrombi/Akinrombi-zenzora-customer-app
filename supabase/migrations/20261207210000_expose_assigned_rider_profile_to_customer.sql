create or replace function public.get_customer_rider_public_profile(p_rider_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare v_result jsonb;
begin
  if auth.uid() is null then raise exception 'Sign in is required'; end if;
  if not exists (
    select 1 from public.orders o
    where o.customer_id=auth.uid() and o.rider_id=p_rider_id
      and o.status::text not in ('delivered','cancelled')
    union all
    select 1 from public.ride_requests r
    where r.customer_user_id=auth.uid() and r.driver_rider_id=p_rider_id
      and upper(r.status) not in ('COMPLETED','CANCELLED','REJECTED')
  ) then raise exception 'You can only view the profile of a rider assigned to your active trip'; end if;
  select jsonb_build_object(
    'id',r.id,
    'name',coalesce(nullif(p.name,''),'Your Zenzora rider'),
    'avatar_url',p.avatar_url,
    'vehicle_type',r.vehicle_type,
    'vehicle_number',r.vehicle_number,
    'rating',r.rating
  ) into v_result
  from public.riders r
  left join public.profiles p on p.id=r.user_id
  where r.id=p_rider_id;
  return coalesce(v_result,'{}'::jsonb);
end;
$$;
revoke all on function public.get_customer_rider_public_profile(uuid) from public;
grant execute on function public.get_customer_rider_public_profile(uuid) to authenticated;
