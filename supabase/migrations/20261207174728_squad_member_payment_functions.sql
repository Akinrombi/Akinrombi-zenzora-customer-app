-- Canonical member-specific split payment and group finalization functions.
CREATE OR REPLACE FUNCTION public.contribute_customer_group_order(p_group_order_id uuid, p_amount numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_uid uuid:=auth.uid(); g public.customer_group_orders%rowtype; v_balance numeric; v_paid numeric; v_ref text; v_contribution uuid; v_count integer; v_subtotal numeric; v_share numeric; v_due numeric; v_member_subtotal numeric;
begin
 if v_uid is null then raise exception 'Sign in is required'; end if;
 if p_amount is null or p_amount<1 or round(p_amount,2)<>p_amount then raise exception 'Contribution must be at least ₦1'; end if;
 select * into g from public.customer_group_orders where id=p_group_order_id for update;
 if not found or g.status<>'locked' then raise exception 'This group order is closed'; end if;
 select count(*) into v_count from public.customer_group_order_members where group_order_id=g.id;
 if not exists(select 1 from public.customer_group_order_members where group_order_id=g.id and user_id=v_uid) then raise exception 'Join this group before contributing'; end if;
 select coalesce(sum(unit_price*quantity),0) into v_member_subtotal from public.customer_group_order_items where group_order_id=g.id and user_id=v_uid;
 select coalesce(sum(amount),0) into v_paid from public.customer_group_order_contributions where group_order_id=g.id and user_id=v_uid and status='paid';
 v_share:=case when v_count<=1 then g.delivery_fee else round(g.delivery_fee/v_count,2) end;
 if v_count>1 and (select count(*) from public.customer_group_order_members m where m.group_order_id=g.id and m.user_id<v_uid)=v_count-1 then v_share:=g.delivery_fee-round(g.delivery_fee/v_count,2)*(v_count-1); end if;
 v_due:=v_member_subtotal+v_share;
 if p_amount>v_due-v_paid then raise exception 'Your remaining squad share is ₦%',greatest(0,v_due-v_paid); end if;
 select balance into v_balance from public.customer_wallets where user_id=v_uid for update;
 if coalesce(v_balance,0)<p_amount then raise exception 'Your wallet balance is too low. Top up your wallet first.'; end if;
 update public.customer_wallets set balance=balance-p_amount,updated_at=now() where user_id=v_uid;
 v_ref:='GROUP:'||g.id::text||':'||gen_random_uuid()::text;
 insert into public.customer_wallet_transactions(user_id,transaction_type,amount,reference,description,metadata) values(v_uid,'debit',p_amount,v_ref,'Contribution to Zenzora squad order',jsonb_build_object('group_order_id',g.id));
 insert into public.customer_group_order_contributions(group_order_id,user_id,amount,reference) values(g.id,v_uid,p_amount,v_ref) returning id into v_contribution;
 return jsonb_build_object('success',true,'contribution_id',v_contribution,'member_due',v_due,'member_paid',v_paid+p_amount,'member_remaining',greatest(0,v_due-v_paid-p_amount));
end $function$


CREATE OR REPLACE FUNCTION public.finalize_customer_group_order(p_group_order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_uid uuid:=auth.uid(); g public.customer_group_orders%rowtype; v_paid numeric; v_current_subtotal numeric; v_current_fee numeric; v_order_id uuid; v_items jsonb; v_member_due numeric; v_members integer;
begin
 if v_uid is null then raise exception 'Sign in is required'; end if;
 select * into g from public.customer_group_orders where id=p_group_order_id for update;
 if not found or g.creator_id<>v_uid then raise exception 'Only the group organiser can place this order'; end if;
 if g.status<>'locked' then raise exception 'This group order is already closed'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('menu_item_id',menu_item_id,'quantity',qty)),'[]'::jsonb),coalesce(sum(mi.price*qty),0)
 into v_items,v_current_subtotal
 from (select menu_item_id,sum(quantity)::int qty from public.customer_group_order_items where group_order_id=g.id group by menu_item_id) q
 join public.menu_items mi on mi.id=q.menu_item_id and mi.vendor_id=g.vendor_id and mi.in_stock=true;
 if jsonb_array_length(v_items)=0 or v_current_subtotal<>g.subtotal then raise exception 'A squad item changed or is unavailable. Review the squad menu before checkout.'; end if;
 v_current_fee:=public.calculate_zenzora_delivery_fee(g.delivery_distance_km);
 if exists(select 1 from public.customer_plus_subscriptions s where s.user_id=g.creator_id and s.status='active' and s.ends_at>now()) then v_current_fee:=round(v_current_fee*0.90,2); end if;
 if v_current_fee<>g.delivery_fee then raise exception 'Your delivery fee changed. Create a new squad order.'; end if;
 select coalesce(sum(amount),0) into v_paid from public.customer_group_order_contributions where group_order_id=g.id and status='paid';
 if v_paid<g.total then raise exception 'The squad has not paid the full amount yet'; end if;
 select count(*) into v_members from public.customer_group_order_members where group_order_id=g.id;
 for v_member_due in select 0 loop null; end loop;
 v_order_id:=public.create_customer_order_v2(g.vendor_id,v_items,g.delivery_address,g.customer_name,g.customer_phone,coalesce(g.notes,'Squad order paid by members'),'pay_on_delivery',g.delivery_distance_km,g.delivery_lat,g.delivery_lng,g.creator_id,null);
 update public.orders set payment_status='paid',customer_payment_method='group_wallet_split',payment_paid_at=now(),wallet_amount=g.total where id=v_order_id;
 update public.customer_group_orders set status='placed',order_id=v_order_id,updated_at=now() where id=g.id;
 return jsonb_build_object('success',true,'order_id',v_order_id);
end $function$

