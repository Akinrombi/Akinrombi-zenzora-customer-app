-- Customer web app foundation for the existing Zenzora delivery ecosystem.
create table if not exists public.customer_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  email text,
  phone text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.customer_profiles enable row level security;
grant select, insert, update on public.customer_profiles to authenticated;
create policy "Customers read own profile" on public.customer_profiles for select to authenticated using ((select auth.uid()) = id);
create policy "Customers create own profile" on public.customer_profiles for insert to authenticated with check ((select auth.uid()) = id);
create policy "Customers update own profile" on public.customer_profiles for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

-- This view deliberately exposes only customer-safe vendor directory fields.
create or replace view public.customer_vendors with (security_invoker = false) as
select id, store_name, address, lat, lng, is_open, phone, open_time, close_time,
       latitude, longitude, landmark, service_region, accepting_orders
from public.vendors;
revoke all on public.customer_vendors from public;
grant select on public.customer_vendors to anon, authenticated;

-- The existing "Menu readable" policy already allows public menu reads.
-- Do not add a second overlapping policy.

alter table public.orders add column if not exists customer_payment_method text;
create policy "Customers create their own app orders" on public.orders for insert to authenticated
with check (customer_id = (select auth.uid()) and status = 'new'::public.order_status_enum and source = 'customer_app');
create policy "Customers read their own app orders" on public.orders for select to authenticated
using (customer_id = (select auth.uid()));

alter table public.ride_requests add column if not exists customer_user_id uuid references auth.users(id) on delete set null;
create policy "Customers read their own ride requests" on public.ride_requests for select to authenticated
using (customer_user_id = (select auth.uid()));
create policy "Customers cancel their own searching rides" on public.ride_requests for update to authenticated
using (customer_user_id = (select auth.uid()) and status = 'SEARCHING')
with check (customer_user_id = (select auth.uid()) and status = 'CANCELLED');
