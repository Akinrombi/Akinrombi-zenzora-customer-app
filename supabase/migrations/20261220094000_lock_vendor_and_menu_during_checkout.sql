CREATE OR REPLACE FUNCTION public.create_customer_order_v2(p_vendor_id uuid, p_items jsonb, p_delivery_address text, p_customer_name text, p_customer_phone text, p_notes text, p_payment_method text, p_delivery_distance_km numeric, p_delivery_lat double precision, p_delivery_lng double precision, p_customer_id uuid, p_promo_code text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_order_id uuid:=gen_random_uuid();v_items jsonb;v_total numeric(12,2);v_count integer;
 v_initial_status public.order_status_enum;v_payment_status text;v_delivery_fee numeric(12,2);
 v_discount numeric(12,2):=0;v_wallet_balance numeric(14,2);v_promo public.promo_codes%rowtype;
 v_code text:=upper(trim(coalesce(p_promo_code,'')));v_due numeric(14,2);
 v_lifetime_spend numeric(12,2):=0;v_prime_rate numeric(5,2):=0;v_prime_cap numeric(12,2):=0;
 v_prime_max_uses integer:=0;v_prime_level text;v_prime_used integer:=0;v_prime_discount numeric(12,2):=0;v_free_delivery boolean:=false;
begin
 if p_customer_id is null or p_customer_id<>auth.uid() then raise exception 'Customer authentication is required'; end if; perform pg_advisory_xact_lock(hashtextextended(p_customer_id::text,0));
 if p_items is null or jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'Add at least one item to your basket'; end if;
 if coalesce(trim(p_delivery_address),'')='' or coalesce(trim(p_customer_name),'')='' or coalesce(trim(p_customer_phone),'')='' then raise exception 'Customer name, phone and delivery address are required'; end if;
 if p_payment_method not in ('pay_on_delivery','paystack','wallet') then raise exception 'Unsupported payment method'; end if;
 if p_delivery_distance_km is null or p_delivery_distance_km<0 or p_delivery_distance_km>250 then raise exception 'Could not calculate a valid delivery route'; end if;
 if p_delivery_lat is null or p_delivery_lng is null or abs(p_delivery_lat)>90 or abs(p_delivery_lng)>180 then raise exception 'Choose a valid delivery location on the map'; end if;
 perform 1 from public.vendors v where v.id=p_vendor_id and v.is_open is true and v.accepting_orders is true for share;
 if not found then raise exception 'This vendor is not accepting orders right now'; end if;
 if not exists(select 1 from public.customer_vendors v where v.id=p_vendor_id and v.is_open is true and v.accepting_orders is true) then raise exception 'This vendor is not accepting orders right now'; end if;
 -- Lock requested menu rows in a stable order so a concurrent stock pause cannot race checkout.
 perform mi.id
 from public.menu_items mi
 cross join lateral (
   select (e.value->>'menu_item_id')::uuid item_id
   from jsonb_array_elements(p_items) e(value)
 ) requested
 where mi.id=requested.item_id and mi.vendor_id=p_vendor_id
 order by mi.id
 for share of mi;
 select jsonb_agg(jsonb_build_object('menu_item_id',mi.id,'name',mi.name,'quantity',x.qty,'price',mi.price)),sum(mi.price*x.qty),count(*) into v_items,v_total,v_count
 from jsonb_array_elements(p_items) e(value)
 cross join lateral(select (e.value->>'menu_item_id')::uuid item_id,(e.value->>'quantity')::integer qty)x
 join public.menu_items mi on mi.id=x.item_id and mi.vendor_id=p_vendor_id and mi.in_stock is true where x.qty between 1 and 30;
 if v_count is null or v_count<>jsonb_array_length(p_items) then raise exception 'One or more items are unavailable or invalid'; end if;
 if v_code<>'' then
  select * into v_promo from public.promo_codes where code=v_code and is_active=true for update;
  if not found or now()<v_promo.starts_at or (v_promo.expires_at is not null and now()>v_promo.expires_at) then raise exception 'This promo code is invalid or has expired'; end if;
  if v_total<v_promo.min_order_amount then raise exception 'Your item subtotal does not meet this promo minimum'; end if;
  if v_promo.max_uses is not null and (select count(*) from public.promo_redemptions where promo_code_id=v_promo.id)>=v_promo.max_uses then raise exception 'This promo code has reached its usage limit'; end if;
  if (select count(*) from public.promo_redemptions where promo_code_id=v_promo.id and customer_id=p_customer_id)>=v_promo.max_uses_per_customer then raise exception 'You have already used this promo code'; end if;
  if v_promo.discount_type='percent' then v_discount:=round(v_total*v_promo.discount_value/100,2);else v_discount:=v_promo.discount_value;end if;
  if v_promo.max_discount is not null then v_discount:=least(v_discount,v_promo.max_discount);end if;
  v_discount:=least(v_total,greatest(0,v_discount));
 end if;

 select coalesce(sum(spend_amount),0) into v_lifetime_spend from public.customer_loyalty_ledger where customer_id=p_customer_id;
 if v_lifetime_spend>=500000 then v_prime_level:='PRIME 4 · PLATINUM';v_prime_rate:=10;v_prime_cap:=1000;v_prime_max_uses:=3;
 elsif v_lifetime_spend>=300000 then v_prime_level:='PRIME 3 · GOLD';v_prime_rate:=7;v_prime_cap:=500;v_prime_max_uses:=2;
 elsif v_lifetime_spend>=150000 then v_prime_level:='PRIME 2 · SILVER';v_prime_rate:=5;v_prime_cap:=300;v_prime_max_uses:=1;
 end if;
 if v_prime_max_uses>0 and v_code not like 'ZFRIDAY-%' then
  select count(*) into v_prime_used from public.customer_prime_discount_uses u
  join public.orders o on o.id=u.order_id
  where u.customer_id=p_customer_id and u.created_at>=date_trunc('month',now()) and o.status::text<>'cancelled';
  if v_prime_used<v_prime_max_uses then
   v_prime_discount:=least(v_prime_cap,round(greatest(0,v_total-v_discount)*v_prime_rate/100,2));
   v_discount:=least(v_total,v_discount+v_prime_discount);
  end if;
 end if;

 v_delivery_fee:=public.calculate_zenzora_delivery_fee(p_delivery_distance_km); if v_code<>'' and v_promo.discount_type='free_delivery' then v_delivery_fee:=0; end if;
 if v_lifetime_spend>=500000 and not exists(select 1 from public.customer_prime_delivery_uses u join public.orders o on o.id=u.order_id where u.customer_id=p_customer_id and u.created_at>=date_trunc('month',now()) and o.status::text<>'cancelled') then
   v_delivery_fee:=0;v_free_delivery:=true;
 end if;
 if exists(select 1 from public.customer_plus_subscriptions s where s.user_id=p_customer_id and s.status='active' and s.ends_at>now()) then v_delivery_fee:=round(v_delivery_fee*0.80,2);end if;
 v_due:=greatest(0,v_total-v_discount)+v_delivery_fee;
 v_initial_status:=case when p_payment_method='paystack' then 'awaiting_payment'::public.order_status_enum else 'new'::public.order_status_enum end;
 v_payment_status:=case when p_payment_method='paystack' then 'pending' when p_payment_method='wallet' then 'paid' else 'unpaid' end;
 insert into public.customers(id,name,phone) values(p_customer_id,trim(p_customer_name),trim(p_customer_phone)) on conflict(id) do update set name=excluded.name,phone=excluded.phone;
 if p_payment_method='wallet' then
  select balance into v_wallet_balance from public.customer_wallets where user_id=p_customer_id for update;
  if coalesce(v_wallet_balance,0)<v_due then raise exception 'Your Zenzora Wallet balance is too low. Add money or choose another payment method';end if;
  update public.customer_wallets set balance=balance-v_due,updated_at=now() where user_id=p_customer_id;
  insert into public.customer_wallet_transactions(user_id,transaction_type,amount,reference,description,metadata) values(p_customer_id,'debit',v_due,'ORDER:'||v_order_id::text,'Payment for Zenzora order',jsonb_build_object('order_id',v_order_id));
 end if;
 insert into public.orders(id,order_number,vendor_id,customer_id,customer_name,customer_phone,delivery_address,delivery_lat,delivery_lng,delivery_distance_km,items,total,delivery_fee,status,source,notes,payment_status,customer_payment_method,promo_code,discount_amount,wallet_amount,payment_paid_at)
 values(v_order_id,'ZEN-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10)),p_vendor_id,p_customer_id,trim(p_customer_name),trim(p_customer_phone),trim(p_delivery_address),p_delivery_lat,p_delivery_lng,p_delivery_distance_km,v_items,v_total,v_delivery_fee,v_initial_status,'customer_app',nullif(trim(coalesce(p_notes,'')),''),v_payment_status,p_payment_method,nullif(v_code,''),v_discount,case when p_payment_method='wallet' then v_due else 0 end,case when p_payment_method='wallet' then now() else null end);
 if v_code<>'' then insert into public.promo_redemptions(promo_code_id,customer_id,order_id,discount_amount) values(v_promo.id,p_customer_id,v_order_id,greatest(0,v_discount-v_prime_discount));end if;
 if v_prime_discount>0 then
  insert into public.customer_prime_discount_uses(customer_id,order_id,prime_level,discount_percent,discount_amount)
  values(p_customer_id,v_order_id,v_prime_level,v_prime_rate,v_prime_discount);
 end if;
 if v_free_delivery then insert into public.customer_prime_delivery_uses(customer_id,order_id) values(p_customer_id,v_order_id); end if;
 return v_order_id;
end;
$function$

