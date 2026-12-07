create schema if not exists private;
create or replace function private.can_access_customer_rider_chat(p_conversation_id uuid)
returns boolean language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
 if auth.uid() is null then return false; end if;
 return exists(select 1 from public.orders o where o.id=p_conversation_id and o.status::text not in ('delivered','cancelled')
   and (o.customer_id=auth.uid() or exists(select 1 from public.riders r where r.id=o.rider_id and r.user_id=auth.uid())))
 or exists(select 1 from public.ride_requests rr where rr.id=p_conversation_id and upper(rr.status) not in ('COMPLETED','CANCELLED','REJECTED')
   and (rr.customer_user_id=auth.uid() or exists(select 1 from public.riders r where r.id=rr.driver_rider_id and r.user_id=auth.uid())));
end $$;
revoke all on function private.can_access_customer_rider_chat(uuid) from public;
grant usage on schema private to authenticated;
grant execute on function private.can_access_customer_rider_chat(uuid) to authenticated;

create or replace function public.get_friday_drop()
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_now timestamp:=now() at time zone 'Africa/Lagos';v_today date:=v_now::date;v_dow integer:=extract(isodow from v_now)::int;v_friday date;v_start timestamptz;c public.friday_drop_campaigns%rowtype;v_left integer;v_live boolean;
begin
 v_friday:=v_today+((5-v_dow+7)%7);v_live:=(v_dow=5 and v_now::time>=time '18:00');
 if v_live then
  update public.friday_drop_claims set status='expired' where status='reserved' and expires_at<=now();
  select * into c from public.friday_drop_campaigns where friday_date=v_today;
  if not found then
   v_start:=(v_today::timestamp+time '18:00') at time zone 'Africa/Lagos';
   select mi.id,mi.vendor_id,mi.price into c.menu_item_id,c.vendor_id,c.original_price
   from public.menu_items mi join public.vendors v on v.id=mi.vendor_id
   where mi.in_stock=true and mi.price>=5000 and v.is_open=true and v.accepting_orders=true
    and lower(coalesce(mi.category,'')) not in ('drink','soft drink','water') order by random() limit 1;
   if c.menu_item_id is not null then
    insert into public.friday_drop_campaigns(friday_date,vendor_id,menu_item_id,original_price,sale_price,max_boxes,starts_at,ends_at)
    values(v_today,c.vendor_id,c.menu_item_id,c.original_price,5000,50,v_start,v_start+interval '7 days')
    on conflict(friday_date) do nothing returning * into c;
    if c.id is null then select * into c from public.friday_drop_campaigns where friday_date=v_today;end if;
   end if;
  end if;
 else
  if v_dow=5 and v_now::time<time '18:00' then v_friday:=v_today;end if;
 end if;
 if c.id is not null then
  select greatest(0,c.max_boxes-count(*)) into v_left from public.friday_drop_claims
  where campaign_id=c.id and (status='purchased' or (status='reserved' and expires_at>now()));
  return jsonb_build_object('available',v_live and now()>=c.starts_at and now()<c.ends_at,'sold_out',v_left=0,'boxes_left',v_left,'campaign_id',c.id,'friday_date',c.friday_date,'starts_at',c.starts_at,'ends_at',c.ends_at,'sale_price',c.sale_price,'original_price',c.original_price,'item_id',c.menu_item_id,'vendor_id',c.vendor_id);
 end if;
 v_start:=(v_friday::timestamp+time '18:00') at time zone 'Africa/Lagos';
 return jsonb_build_object('available',false,'sold_out',false,'boxes_left',50,'friday_date',v_friday,'starts_at',v_start,'sale_price',5000,'message','The next mystery drop is being prepared.');
end $$;
revoke all on function public.get_friday_drop() from public;
grant execute on function public.get_friday_drop() to authenticated;

create or replace function public.reserve_friday_mystery_box()
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid:=auth.uid();d jsonb;c public.friday_drop_campaigns%rowtype;cl public.friday_drop_claims%rowtype;v_code text;v_promo_id uuid;mi public.menu_items%rowtype;v public.vendors%rowtype;v_count int;v_discount numeric;
begin
 if v_uid is null then raise exception 'Sign in to reserve a mystery box';end if;
 d:=public.get_friday_drop();
 if coalesce((d->>'available')::boolean,false) is not true then raise exception 'The Friday Drop is not live yet';end if;
 select * into c from public.friday_drop_campaigns where id=(d->>'campaign_id')::uuid for update;
 if not found then raise exception 'The Friday Drop is not available';end if;
 update public.friday_drop_claims set status='expired' where campaign_id=c.id and status='reserved' and expires_at<=now();
 select * into cl from public.friday_drop_claims where campaign_id=c.id and customer_id=v_uid;
 if found and cl.status in ('reserved','purchased') then
  if cl.status='purchased' then raise exception 'You have already purchased this Friday mystery box';end if;
  if cl.expires_at>now() then
   select * into mi from public.menu_items where id=c.menu_item_id;select * into v from public.vendors where id=c.vendor_id;
   return jsonb_build_object('success',true,'campaign_id',c.id,'claim_id',cl.id,'item_id',c.menu_item_id,'vendor_id',c.vendor_id,'item_name',mi.name,'image_url',mi.image_url,'vendor_name',v.store_name,'sale_price',5000,'original_price',c.original_price,'promo_code',cl.promo_code,'expires_at',cl.expires_at);
  end if;
 end if;
 select count(*) into v_count from public.friday_drop_claims where campaign_id=c.id and (status='purchased' or (status='reserved' and expires_at>now()));
 if v_count>=c.max_boxes then raise exception 'Sold out — next Friday';end if;
 select * into mi from public.menu_items where id=c.menu_item_id and in_stock=true;if not found then raise exception 'The mystery item is no longer in stock';end if;
 select * into v from public.vendors where id=c.vendor_id and is_open=true and accepting_orders=true;if not found then raise exception 'The mystery vendor is currently closed';end if;
 v_discount:=greatest(0,c.original_price-5000);v_code:='ZFRIDAY-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10));
 insert into public.promo_codes(code,discount_type,discount_value,min_order_amount,max_uses,max_uses_per_customer,starts_at,expires_at,is_active)
 values(v_code,'fixed',v_discount,0,1,1,now(),now()+interval '20 minutes',true) returning id into v_promo_id;
 if cl.id is not null then
  update public.friday_drop_claims set promo_code_id=v_promo_id,promo_code=v_code,status='reserved',order_id=null,reserved_at=now(),expires_at=now()+interval '20 minutes' where id=cl.id returning * into cl;
 else
  insert into public.friday_drop_claims(campaign_id,customer_id,promo_code_id,promo_code,status,expires_at)
  values(c.id,v_uid,v_promo_id,v_code,'reserved',now()+interval '20 minutes') returning * into cl;
 end if;
 return jsonb_build_object('success',true,'campaign_id',c.id,'claim_id',cl.id,'item_id',c.menu_item_id,'vendor_id',c.vendor_id,'item_name',mi.name,'image_url',mi.image_url,'vendor_name',v.store_name,'sale_price',5000,'original_price',c.original_price,'promo_code',v_code,'expires_at',cl.expires_at);
end $$;
revoke all on function public.reserve_friday_mystery_box() from public;
grant execute on function public.reserve_friday_mystery_box() to authenticated;

create or replace function public.track_friday_drop_order()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if new.promo_code like 'ZFRIDAY-%' then
  update public.friday_drop_claims set order_id=new.id,status=case when new.payment_status='paid' then 'purchased' else status end
  where promo_code=new.promo_code and customer_id=new.customer_id;
 end if;
 return new;
end $$;
drop trigger if exists trg_track_friday_drop_order on public.orders;
create trigger trg_track_friday_drop_order after insert or update of payment_status on public.orders
for each row execute function public.track_friday_drop_order();

create or replace function public.redeem_zenzora_streak_reward(p_reward_type text)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid:=auth.uid();v_code text;v_promo_id uuid;v_type text;v_value numeric;
begin
 if v_uid is null then raise exception 'Sign in to redeem your streak reward';end if;
 if p_reward_type not in ('free_delivery','discount_1000') then raise exception 'Unknown streak reward';end if;
 update public.user_rewards set free_delivery_coupons=free_delivery_coupons-case when p_reward_type='free_delivery' then 1 else 0 end,
 discount_1000_coupons=discount_1000_coupons-case when p_reward_type='discount_1000' then 1 else 0 end,updated_at=now()
 where user_id=v_uid and ((p_reward_type='free_delivery' and free_delivery_coupons>0) or (p_reward_type='discount_1000' and discount_1000_coupons>0));
 if not found then raise exception 'You do not have this streak reward yet';end if;
 v_code:='ZSTREAK-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10));
 v_type:=case when p_reward_type='free_delivery' then 'free_delivery' else 'fixed' end;
 v_value:=case when p_reward_type='free_delivery' then 0 else 1000 end;
 insert into public.promo_codes(code,discount_type,discount_value,min_order_amount,max_uses,max_uses_per_customer,starts_at,expires_at,is_active)
 values(v_code,v_type,v_value,0,1,1,now(),now()+interval '30 days',true) returning id into v_promo_id;
 insert into public.user_streak_reward_redemptions(user_id,reward_type,promo_code_id,promo_code) values(v_uid,p_reward_type,v_promo_id,v_code);
 return jsonb_build_object('success',true,'code',v_code,'reward_type',p_reward_type,'discount_amount',v_value,'expires_at',now()+interval '30 days');
end $$;
revoke all on function public.redeem_zenzora_streak_reward(text) from public;
grant execute on function public.redeem_zenzora_streak_reward(text) to authenticated;

create or replace function public.enforce_zenzora_coin_promo_owner()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare v_code text;v_ok boolean:=true;
begin
 select code into v_code from public.promo_codes where id=new.promo_code_id;
 if v_code like 'ZCOIN-%' then
  select exists(select 1 from public.user_reward_redemptions r where r.promo_code_id=new.promo_code_id and r.user_id=new.customer_id) into v_ok;
 elsif v_code like 'ZSTREAK-%' then
  select exists(select 1 from public.user_streak_reward_redemptions r where r.promo_code_id=new.promo_code_id and r.user_id=new.customer_id) into v_ok;
 elsif v_code like 'ZFRIDAY-%' then
  select exists(select 1 from public.friday_drop_claims r where r.promo_code_id=new.promo_code_id and r.customer_id=new.customer_id and r.expires_at>now()) into v_ok;
 end if;
 if not v_ok then raise exception 'This Zenzora reward code belongs to another customer';end if;
 return new;
end $$;
drop trigger if exists trg_enforce_zenzora_coin_promo_owner on public.promo_redemptions;
create trigger trg_enforce_zenzora_coin_promo_owner before insert on public.promo_redemptions
for each row execute function public.enforce_zenzora_coin_promo_owner();

do $$
declare v_def text;
begin
 v_def:=pg_get_functiondef('public.create_customer_order_v2(uuid,jsonb,text,text,text,text,text,numeric,double precision,double precision,uuid,text)'::regprocedure);
 v_def:=replace(v_def,'v_delivery_fee:=public.calculate_zenzora_delivery_fee(p_delivery_distance_km);','v_delivery_fee:=public.calculate_zenzora_delivery_fee(p_delivery_distance_km); if v_code<>'''' and v_promo.discount_type=''free_delivery'' then v_delivery_fee:=0; end if;');
 v_def:=replace(v_def,'if v_prime_max_uses>0 then','if v_prime_max_uses>0 and v_code not like ''ZFRIDAY-%'' then');
 execute v_def;
end $$;

revoke all on function public.award_zenzora_order_rewards() from public,anon,authenticated;
revoke all on function public.enforce_zenzora_coin_promo_owner() from public,anon,authenticated;
revoke all on function public.seed_customer_group_items() from public,anon,authenticated;
revoke all on function public.track_friday_drop_order() from public,anon,authenticated;
