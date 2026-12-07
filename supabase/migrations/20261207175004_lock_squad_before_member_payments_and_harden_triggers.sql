-- Locks a squad menu before members pay, so the delivery split cannot change
-- after someone has paid.
create or replace function public.lock_customer_group_order(p_group_order_id uuid)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid:=auth.uid(); g public.customer_group_orders%rowtype; v_subtotal numeric;
begin
 if v_uid is null then raise exception 'Sign in is required'; end if;
 select * into g from public.customer_group_orders where id=p_group_order_id for update;
 if not found or g.creator_id<>v_uid then raise exception 'Only the squad organiser can lock this order'; end if;
 if g.status<>'open' then raise exception 'This squad is no longer open for menu changes'; end if;
 select coalesce(sum(unit_price*quantity),0) into v_subtotal from public.customer_group_order_items where group_order_id=g.id;
 if v_subtotal<=0 then raise exception 'Add food to the squad before locking it'; end if;
 update public.customer_group_orders set subtotal=v_subtotal,total=v_subtotal+delivery_fee,status='locked',updated_at=now() where id=g.id;
 return public.get_customer_group_order_summary(g.id);
end $$;
revoke all on function public.lock_customer_group_order(uuid) from public;
grant execute on function public.lock_customer_group_order(uuid) to authenticated;

-- Payment and finalization are permitted only after the organiser locks the menu.
do $$
declare v_def text;
begin
 v_def:=pg_get_functiondef('public.contribute_customer_group_order(uuid,numeric)'::regprocedure);
 v_def:=replace(v_def,'g.status<>''open''','g.status<>''locked''');
 execute v_def;
 v_def:=pg_get_functiondef('public.finalize_customer_group_order(uuid)'::regprocedure);
 v_def:=replace(v_def,'g.status<>''open''','g.status<>''locked''');
 execute v_def;
 v_def:=pg_get_functiondef('public.create_customer_order_v2(uuid,jsonb,text,text,text,text,text,numeric,double precision,double precision,uuid,text)'::regprocedure);
 v_def:=replace(v_def,'if v_prime_max_uses>0 then','if v_prime_max_uses>0 and v_code not like ''ZFRIDAY-%'' then');
 execute v_def;
end $$;

-- Trigger entry points are not API functions.
revoke all on function public.award_zenzora_order_rewards() from public,anon,authenticated;
revoke all on function public.enforce_zenzora_coin_promo_owner() from public,anon,authenticated;
revoke all on function public.seed_customer_group_items() from public,anon,authenticated;
revoke all on function public.track_friday_drop_order() from public,anon,authenticated;
