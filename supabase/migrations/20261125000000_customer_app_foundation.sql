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

-- Keep a safe, synchronized directory so customer access never exposes vendor bank fields.
create table if not exists public.customer_vendors (
 id uuid primary key references public.vendors(id) on delete cascade,
 store_name text not null, address text not null, lat double precision, lng double precision,
 is_open boolean, phone text, open_time text, close_time text, latitude numeric, longitude numeric,
 landmark text, service_region text, accepting_orders boolean not null
);
insert into public.customer_vendors
select id,store_name,address,lat,lng,is_open,phone,open_time,close_time,latitude,longitude,landmark,service_region,accepting_orders
from public.vendors on conflict (id) do nothing;
alter table public.customer_vendors enable row level security;
grant select on public.customer_vendors to anon, authenticated;
create policy "Customers can browse safe vendor directory" on public.customer_vendors
for select to anon, authenticated using (true);

create schema if not exists private;
revoke all on schema private from public,anon,authenticated;
create or replace function private.sync_customer_vendor_directory()
returns trigger language plpgsql security definer set search_path = '' as $
begin
 if tg_op = 'DELETE' then delete from public.customer_vendors where id = old.id; return old; end if;
 insert into public.customer_vendors
 (id,store_name,address,lat,lng,is_open,phone,open_time,close_time,latitude,longitude,landmark,service_region,accepting_orders)
 values
 (new.id,new.store_name,new.address,new.lat,new.lng,new.is_open,new.phone,new.open_time,new.close_time,new.latitude,new.longitude,new.landmark,new.service_region,new.accepting_orders)
 on conflict (id) do update set
 store_name=excluded.store_name,address=excluded.address,lat=excluded.lat,lng=excluded.lng,is_open=excluded.is_open,phone=excluded.phone,open_time=excluded.open_time,close_time=excluded.close_time,latitude=excluded.latitude,longitude=excluded.longitude,landmark=excluded.landmark,service_region=excluded.service_region,accepting_orders=excluded.accepting_orders;
 return new;
end; $;
revoke all on function private.sync_customer_vendor_directory() from public,anon,authenticated;
create trigger sync_customer_vendor_directory after insert or update or delete on public.vendors
for each row execute function private.sync_customer_vendor_directory();

-- The existing "Menu readable" policy already allows public menu reads.
-- Do not add a second overlapping policy.

alter table public.orders add column if not exists customer_payment_method text;
-- Customers must use the price-validating RPC below; direct client inserts are not allowed.
drop policy if exists "Customers create their own app orders" on public.orders;
create policy "Customers read their own app orders" on public.orders for select to authenticated
using (customer_id = (select auth.uid()));

alter table public.ride_requests add column if not exists customer_user_id uuid references auth.users(id) on delete set null;
create policy "Customers read their own ride requests" on public.ride_requests for select to authenticated
using (customer_user_id = (select auth.uid()));
create policy "Customers cancel their own searching rides" on public.ride_requests for update to authenticated
using (customer_user_id = (select auth.uid()) and status = 'SEARCHING')
with check (customer_user_id = (select auth.uid()) and status = 'CANCELLED');

create index if not exists idx_orders_customer_created on public.orders (customer_id, created_at desc) where customer_id is not null;
create index if not exists idx_ride_requests_customer_created on public.ride_requests (customer_user_id, created_at desc) where customer_user_id is not null;

-- Server-side order creation recalculates prices from the current menu and checks vendor availability.
create or replace function public.create_customer_order(
 p_vendor_id uuid, p_items jsonb, p_delivery_address text, p_customer_name text,
 p_customer_phone text, p_notes text default null, p_payment_method text default 'pay_on_delivery'
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_order_id uuid; v_items jsonb; v_total numeric(12,2); v_count integer;
begin
 if auth.uid() is null then raise exception 'Sign in is required to place an order'; end if;
 if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then raise exception 'Add at least one item to your basket'; end if;
 if coalesce(trim(p_delivery_address),'') = '' or coalesce(trim(p_customer_name),'') = '' or coalesce(trim(p_customer_phone),'') = '' then raise exception 'Customer name, phone and delivery address are required'; end if;
 if p_payment_method <> 'pay_on_delivery' then raise exception 'Unsupported payment method'; end if;
 if not exists (select 1 from public.customer_vendors v where v.id = p_vendor_id and v.is_open is true and v.accepting_orders is true) then raise exception 'This vendor is not accepting orders right now'; end if;
 select jsonb_agg(jsonb_build_object('menu_item_id',mi.id,'name',mi.name,'quantity',x.qty,'price',mi.price)),sum(mi.price*x.qty),count(*)
 into v_items,v_total,v_count
 from jsonb_array_elements(p_items) as e(value)
 cross join lateral (select (e.value->>'menu_item_id')::uuid as item_id,(e.value->>'quantity')::integer as qty) as x
 join public.menu_items mi on mi.id=x.item_id and mi.vendor_id=p_vendor_id and mi.in_stock is true
 where x.qty between 1 and 30;
 if v_count is null or v_count <> jsonb_array_length(p_items) then raise exception 'One or more items are unavailable or invalid'; end if;
 insert into public.orders(order_number,vendor_id,customer_id,customer_name,customer_phone,delivery_address,items,total,delivery_fee,status,source,notes,payment_status,customer_payment_method)
 values('ZEN-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10)),p_vendor_id,auth.uid(),trim(p_customer_name),trim(p_customer_phone),trim(p_delivery_address),v_items,v_total,0,'new','customer_app',nullif(trim(coalesce(p_notes,'')),''),'unpaid',p_payment_method)
 returning id into v_order_id;
 return v_order_id;
end; $$;
revoke all on function public.create_customer_order(uuid,jsonb,text,text,text,text,text) from public,anon;
grant execute on function public.create_customer_order(uuid,jsonb,text,text,text,text,text) to authenticated;

-- Scope signed-in ride requests to their own customer account while preserving
-- the anonymous integration path for the existing WhatsApp flow.
drop policy if exists "Customers can create ride requests" on public.ride_requests;
create policy "Anonymous integration can create ride requests" on public.ride_requests
for insert to anon
with check (status = 'SEARCHING' and driver_user_id is null and customer_user_id is null);
create policy "Signed-in customers create own ride requests" on public.ride_requests
for insert to authenticated
with check (customer_user_id = (select auth.uid()) and status = 'SEARCHING' and driver_user_id is null);
