-- Store identity media shared with the customer-facing directory.
alter table public.vendors
  add column if not exists store_logo_url text;

alter table public.customer_vendors
  add column if not exists store_logo_url text;

create or replace function private.sync_customer_vendor_directory()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if tg_op = 'DELETE' then
    delete from public.customer_vendors where id = old.id;
    return old;
  end if;

  insert into public.customer_vendors
    (id,store_name,address,lat,lng,is_open,phone,open_time,close_time,
     latitude,longitude,landmark,service_region,accepting_orders,store_logo_url)
  values
    (new.id,new.store_name,new.address,new.lat,new.lng,new.is_open,new.phone,
     new.open_time,new.close_time,new.latitude,new.longitude,new.landmark,
     new.service_region,new.accepting_orders,new.store_logo_url)
  on conflict (id) do update set
    store_name=excluded.store_name,
    address=excluded.address,
    lat=excluded.lat,
    lng=excluded.lng,
    is_open=excluded.is_open,
    phone=excluded.phone,
    open_time=excluded.open_time,
    close_time=excluded.close_time,
    latitude=excluded.latitude,
    longitude=excluded.longitude,
    landmark=excluded.landmark,
    service_region=excluded.service_region,
    accepting_orders=excluded.accepting_orders,
    store_logo_url=excluded.store_logo_url;

  return new;
end;
$function$;

update public.customer_vendors cv
set store_logo_url = v.store_logo_url
from public.vendors v
where v.id = cv.id;
