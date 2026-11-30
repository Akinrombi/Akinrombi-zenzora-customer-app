-- Expose only the live location fields needed by a customer's active delivery.
-- The view runs with invoker privileges so the riders table RLS policy remains in force.
create or replace view public.customer_rider_locations
with (security_invoker = true)
as
select id, lat, lng, location_updated_at, vehicle_type, vehicle_number
from public.riders;

grant select on public.customer_rider_locations to authenticated;

-- Rider GPS is refreshed through a short, scoped polling query against the safe view.
-- Do not publish the full riders row to Realtime because it contains private rider data.
alter publication supabase_realtime drop table public.riders;
