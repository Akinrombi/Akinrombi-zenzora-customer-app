alter table public.customer_preferences
  add column if not exists dark_mode boolean not null default false,
  add column if not exists notifications_enabled boolean not null default true;

create table if not exists public.customer_group_order_items (
 id uuid primary key default gen_random_uuid(),
 group_order_id uuid not null references public.customer_group_orders(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 menu_item_id uuid not null references public.menu_items(id),
 quantity integer not null check(quantity between 1 and 30),
 unit_price numeric(12,2) not null check(unit_price>=0),
 item_name text not null,
 image_url text,
 updated_at timestamptz not null default now(),
 unique(group_order_id,user_id,menu_item_id)
);
alter table public.customer_group_order_items enable row level security;
create policy "Squad members can read group items" on public.customer_group_order_items
 for select to authenticated using(public.is_customer_group_member(group_order_id));
grant select on public.customer_group_order_items to authenticated;

create or replace function public.seed_customer_group_items()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin
 insert into public.customer_group_order_items(group_order_id,user_id,menu_item_id,quantity,unit_price,item_name,image_url)
 select new.id,new.creator_id,mi.id,(x.value->>'quantity')::int,mi.price,mi.name,mi.image_url
 from jsonb_array_elements(coalesce(new.items,'[]'::jsonb)) x(value)
 join public.menu_items mi on mi.id=(x.value->>'menu_item_id')::uuid
 where coalesce((x.value->>'quantity')::int,0) between 1 and 30
 on conflict(group_order_id,user_id,menu_item_id) do update
 set quantity=excluded.quantity,unit_price=excluded.unit_price,item_name=excluded.item_name,image_url=excluded.image_url;
 return new;
end $$;
create trigger trg_seed_customer_group_items after insert on public.customer_group_orders
for each row execute function public.seed_customer_group_items();

create or replace function public.set_customer_group_order_item(p_group_order_id uuid,p_menu_item_id uuid,p_quantity integer)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid:=auth.uid(); g public.customer_group_orders%rowtype; mi public.menu_items%rowtype; v_subtotal numeric; v_items jsonb;
begin
 if v_uid is null then raise exception 'Sign in is required'; end if;
 if p_quantity is null or p_quantity<0 or p_quantity>30 then raise exception 'Quantity must be between 0 and 30'; end if;
 select * into g from public.customer_group_orders where id=p_group_order_id for update;
 if not found or g.status<>'open' then raise exception 'This squad order is closed'; end if;
 if not exists(select 1 from public.customer_group_order_members where group_order_id=g.id and user_id=v_uid) then raise exception 'Join this squad before adding food'; end if;
 if p_quantity=0 then
  delete from public.customer_group_order_items where group_order_id=g.id and user_id=v_uid and menu_item_id=p_menu_item_id;
 else
  select * into mi from public.menu_items where id=p_menu_item_id and vendor_id=g.vendor_id and in_stock=true;
  if not found then raise exception 'This food is no longer available'; end if;
  insert into public.customer_group_order_items(group_order_id,user_id,menu_item_id,quantity,unit_price,item_name,image_url)
  values(g.id,v_uid,mi.id,p_quantity,mi.price,mi.name,mi.image_url)
  on conflict(group_order_id,user_id,menu_item_id) do update
  set quantity=excluded.quantity,unit_price=excluded.unit_price,item_name=excluded.item_name,image_url=excluded.image_url,updated_at=now();
 end if;
 select coalesce(sum(unit_price*quantity),0) into v_subtotal from public.customer_group_order_items where group_order_id=g.id;
 select coalesce(jsonb_agg(jsonb_build_object('menu_item_id',menu_item_id,'quantity',qty) order by item_name),'[]'::jsonb)
 into v_items from (select menu_item_id,sum(quantity)::int qty,min(item_name) item_name from public.customer_group_order_items where group_order_id=g.id group by menu_item_id) q;
 update public.customer_group_orders set subtotal=v_subtotal,total=v_subtotal+delivery_fee,items=v_items,updated_at=now() where id=g.id;
 return public.get_customer_group_order_summary(g.id);
end $$;
revoke all on function public.set_customer_group_order_item(uuid,uuid,integer) from public;
grant execute on function public.set_customer_group_order_item(uuid,uuid,integer) to authenticated;

create or replace function public.get_customer_group_order_summary(p_group_order_id uuid)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid:=auth.uid(); g public.customer_group_orders%rowtype; v_count int; v_my_subtotal numeric; v_my_paid numeric; v_share numeric; v_due numeric; v_items jsonb; v_members jsonb;
begin
 if v_uid is null then raise exception 'Sign in is required'; end if;
 select * into g from public.customer_group_orders where id=p_group_order_id;
 if not found or not exists(select 1 from public.customer_group_order_members where group_order_id=g.id and user_id=v_uid) then raise exception 'You are not a member of this squad'; end if;
 select count(*) into v_count from public.customer_group_order_members where group_order_id=g.id;
 select coalesce(sum(unit_price*quantity),0) into v_my_subtotal from public.customer_group_order_items where group_order_id=g.id and user_id=v_uid;
 select coalesce(sum(amount),0) into v_my_paid from public.customer_group_order_contributions where group_order_id=g.id and user_id=v_uid and status='paid';
 v_share:=case when v_count<=1 then g.delivery_fee else round(g.delivery_fee/v_count,2) end;
 if v_count>1 and (select count(*) from public.customer_group_order_members m where m.group_order_id=g.id and m.user_id<v_uid)=v_count-1 then v_share:=g.delivery_fee-round(g.delivery_fee/v_count,2)*(v_count-1); end if;
 v_due:=v_my_subtotal+v_share;
 select coalesce(jsonb_agg(jsonb_build_object('menu_item_id',menu_item_id,'quantity',qty,'name',item_name,'price',unit_price,'image_url',image_url,'added_by',user_id) order by item_name),'[]'::jsonb)
 into v_items from (select menu_item_id,sum(quantity)::int qty,min(item_name) item_name,min(unit_price) unit_price,min(image_url) image_url,min(user_id::text)::uuid user_id from public.customer_group_order_items where group_order_id=g.id group by menu_item_id) q;
 select coalesce(jsonb_agg(jsonb_build_object('user_id',m.user_id,'role',m.role,'name',coalesce(cp.full_name,'Squad member'),'paid',coalesce((select sum(c.amount) from public.customer_group_order_contributions c where c.group_order_id=g.id and c.user_id=m.user_id and c.status='paid'),0)) order by m.joined_at),'[]'::jsonb)
 into v_members from public.customer_group_order_members m left join public.customer_profiles cp on cp.id=m.user_id where m.group_order_id=g.id;
 return jsonb_build_object('id',g.id,'invite_code',g.invite_code,'creator_id',g.creator_id,'vendor_id',g.vendor_id,'status',g.status,'subtotal',g.subtotal,'delivery_fee',g.delivery_fee,'total',g.total,'member_count',v_count,'my_subtotal',v_my_subtotal,'my_delivery_share',v_share,'my_due',v_due,'my_paid',v_my_paid,'my_remaining',greatest(0,v_due-v_my_paid),'items',v_items,'members',v_members);
end $$;
revoke all on function public.get_customer_group_order_summary(uuid) from public;
grant execute on function public.get_customer_group_order_summary(uuid) to authenticated;

create schema if not exists private;
create or replace function private.can_access_customer_rider_chat(p_conversation_id uuid)
returns boolean language plpgsql stable security definer set search_path=public,pg_temp as $
begin
 if auth.uid() is null then return false; end if;
 return exists(select 1 from public.orders o where o.id=p_conversation_id and o.status::text not in ('delivered','cancelled')
   and (o.customer_id=auth.uid() or exists(select 1 from public.riders r where r.id=o.rider_id and r.user_id=auth.uid())))
 or exists(select 1 from public.ride_requests rr where rr.id=p_conversation_id and upper(rr.status) not in ('COMPLETED','CANCELLED','REJECTED')
   and (rr.customer_user_id=auth.uid() or exists(select 1 from public.riders r where r.id=rr.driver_rider_id and r.user_id=auth.uid())));
end $;
revoke all on function private.can_access_customer_rider_chat(uuid) from public;
grant usage on schema private to authenticated;
grant execute on function private.can_access_customer_rider_chat(uuid) to authenticated;

create table if not exists public.customer_rider_chat_messages (
 id uuid primary key default gen_random_uuid(),
 conversation_id uuid not null,
 conversation_type text not null check(conversation_type in ('order','ride')),
 sender_id uuid not null references auth.users(id) on delete cascade,
 message_type text not null check(message_type in ('text','sticker','voice')),
 message text, media_path text, created_at timestamptz not null default now(),
 check((message_type in ('text','sticker') and nullif(trim(coalesce(message,'')),'') is not null and media_path is null) or (message_type='voice' and media_path is not null))
);
create index if not exists idx_customer_rider_chat_conversation on public.customer_rider_chat_messages(conversation_id,created_at);
alter table public.customer_rider_chat_messages enable row level security;
create policy "Trip participants can read rider chat" on public.customer_rider_chat_messages
 for select to authenticated using(private.can_access_customer_rider_chat(conversation_id));
create policy "Trip participants can send rider chat" on public.customer_rider_chat_messages
 for insert to authenticated with check(sender_id=(select auth.uid()) and private.can_access_customer_rider_chat(conversation_id));
grant select,insert on public.customer_rider_chat_messages to authenticated;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('rider-chat-voice','rider-chat-voice',false,5242880,array['audio/mp4','audio/m4a','audio/aac','audio/mpeg','audio/webm'])
on conflict(id) do update set public=false,file_size_limit=5242880,allowed_mime_types=excluded.allowed_mime_types;
create policy "Trip participants can upload chat voice notes" on storage.objects for insert to authenticated
 with check(bucket_id='rider-chat-voice' and private.can_access_customer_rider_chat((storage.foldername(name))[1]::uuid));
create policy "Trip participants can read chat voice notes" on storage.objects for select to authenticated
 using(bucket_id='rider-chat-voice' and private.can_access_customer_rider_chat((storage.foldername(name))[1]::uuid));
do $$ begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='customer_rider_chat_messages') then
  alter publication supabase_realtime add table public.customer_rider_chat_messages;
 end if;
end $$;

create table if not exists public.friday_drop_campaigns (
 id uuid primary key default gen_random_uuid(),friday_date date not null unique,
 vendor_id uuid not null references public.vendors(id),menu_item_id uuid not null references public.menu_items(id),
 original_price numeric(12,2) not null check(original_price>=5000),sale_price numeric(12,2) not null default 5000 check(sale_price=5000),
 max_boxes integer not null default 50 check(max_boxes=50),starts_at timestamptz not null,ends_at timestamptz not null,created_at timestamptz not null default now()
);
create table if not exists public.friday_drop_claims (
 id uuid primary key default gen_random_uuid(),campaign_id uuid not null references public.friday_drop_campaigns(id) on delete cascade,
 customer_id uuid not null references auth.users(id) on delete cascade,promo_code_id uuid not null references public.promo_codes(id),
 promo_code text not null unique,status text not null default 'reserved' check(status in ('reserved','purchased','expired')),
 order_id uuid references public.orders(id),reserved_at timestamptz not null default now(),expires_at timestamptz not null,unique(campaign_id,customer_id)
);
alter table public.friday_drop_campaigns enable row level security;
alter table public.friday_drop_claims enable row level security;
create policy "Anyone can view Friday drop campaigns" on public.friday_drop_campaigns for select to authenticated using(true);
create policy "Customers can view own Friday drop claims" on public.friday_drop_claims for select to authenticated using(customer_id=(select auth.uid()));
grant select on public.friday_drop_campaigns,public.friday_drop_claims to authenticated;

create table if not exists public.user_streak_reward_redemptions (
 id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete cascade,
 reward_type text not null check(reward_type in ('free_delivery','discount_1000')),promo_code_id uuid not null references public.promo_codes(id),
 promo_code text not null unique,created_at timestamptz not null default now()
);
alter table public.user_streak_reward_redemptions enable row level security;
create policy "Users can read own streak redemptions" on public.user_streak_reward_redemptions for select to authenticated using(user_id=(select auth.uid()));
grant select on public.user_streak_reward_redemptions to authenticated;

-- Companion RPC and trigger definitions are in 20261207174727_customer_vibe_rpcs_and_checkout_guards.sql.
