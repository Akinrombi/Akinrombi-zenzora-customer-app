CREATE OR REPLACE FUNCTION public.customer_report_missing_items(p_order_id uuid, p_missing_items jsonb, p_reason text)
 RETURNS order_change_requests
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_order public.orders%rowtype;
 v_req jsonb;
 v_line jsonb;
 v_item_id text;
 v_qty integer;
 v_line_qty integer;
 v_refunded_qty integer;
 v_price numeric(12,2);
 v_name text;
 v_gross numeric(12,2):=0;
 v_discount numeric(12,2):=0;
 v_refund numeric(12,2):=0;
 v_missing jsonb:='[]'::jsonb;
 v_seen text[]:='{}';
 v_result public.order_change_requests%rowtype;
begin
 if auth.uid() is null then raise exception 'Please sign in to report a missing item.'; end if;
 if jsonb_typeof(p_missing_items)<>'array' or jsonb_array_length(p_missing_items)=0 then
  raise exception 'Select at least one item that was missing from your delivery.';
 end if;
 if length(trim(coalesce(p_reason,'')))<3 or length(trim(p_reason))>120 then
  raise exception 'Choose a valid reason.';
 end if;

 select * into v_order from public.orders
 where id=p_order_id and customer_id=auth.uid()
 for update;
 if not found then raise exception 'Order not found.'; end if;
 if v_order.status::text<>'delivered' or v_order.delivered_at is null or v_order.delivered_at<now()-interval '30 minutes' then
  raise exception 'Missing-item reports are available only within 30 minutes after delivery.';
 end if;
 if lower(coalesce(v_order.payment_status,''))<>'paid' then
  raise exception 'This order has no captured payment to refund.';
 end if;
 if exists(select 1 from public.order_change_requests where order_id=p_order_id and status in ('pending_vendor','pending_customer')) then
  raise exception 'A missing-item report is already waiting for this order.';
 end if;

 for v_req in select value from jsonb_array_elements(p_missing_items)
 loop
  v_item_id:=trim(coalesce(v_req->>'item_id',v_req->>'id',v_req->>'menu_item_id',''));
  v_qty:=coalesce(nullif(v_req->>'quantity','')::integer,0);
  if v_item_id='' or v_qty<1 then raise exception 'Each report item needs a valid item and quantity.'; end if;
  if v_item_id=any(v_seen) then raise exception 'The same item was selected more than once.'; end if;
  v_seen:=array_append(v_seen,v_item_id);

  select value into v_line from jsonb_array_elements(v_order.items)
   where coalesce(value->>'id',value->>'menu_item_id')=v_item_id limit 1;
  if v_line is null then raise exception 'A selected item does not belong to this delivered order.'; end if;
  v_line_qty:=greatest(1,coalesce(nullif(v_line->>'quantity','')::integer,nullif(v_line->>'qty','')::integer,1));
  v_price:=coalesce(nullif(v_line->>'unit_price','')::numeric,nullif(v_line->>'price','')::numeric,nullif(v_line->>'line_total','')::numeric/v_line_qty);
  v_name:=coalesce(v_line->>'name',v_line->>'item_name','Item');
  if v_price is null or v_price<=0 then raise exception 'A valid saved price is missing for %.',v_name; end if;

  select coalesce(sum(quantity),0)::integer into v_refunded_qty
  from public.order_refunds
  where order_id=p_order_id and item_id=v_item_id
    and status not in ('failed','cancelled')
    and idempotency_key not like 'ORDER-CHANGE:%';
  if v_qty>v_line_qty-coalesce(v_refunded_qty,0) then
   raise exception 'Some of this item quantity has already been refunded.';
  end if;

  v_gross:=v_gross+(v_price*v_qty);
  v_missing:=v_missing||jsonb_build_array(jsonb_build_object(
   'item_id',v_item_id,'id',v_item_id,'name',v_name,'quantity',v_qty,
   'unit_price',v_price,'line_total',round(v_price*v_qty,2)
  ));
 end loop;

 v_discount:=case when coalesce(v_order.total,0)>0
  then round(coalesce(v_order.discount_amount,0)*least(1,v_gross/v_order.total),2) else 0 end;
 v_refund:=greatest(0,v_gross-v_discount);

 insert into public.order_change_requests(
  order_id,vendor_id,customer_id,change_type,missing_items,remaining_items,
  replacement_options,reason,original_total,remaining_total,refund_amount,
  discount_refund,status,expires_at,created_by
 ) values (
  v_order.id,v_order.vendor_id,v_order.customer_id,'partial_refund',v_missing,
  coalesce(v_order.items,'[]'::jsonb),'[]'::jsonb,trim(p_reason),
  coalesce(v_order.total,0),coalesce(v_order.total,0),v_refund,v_discount,
  'pending_vendor',now()+interval '10 minutes',auth.uid()
 ) returning * into v_result;

 insert into public.customer_notifications(customer_id,title,message,notification_type,related_order_id)
 values(v_order.customer_id,'Missing-item report received',
  'Your missing-item report has been sent to the vendor. If the vendor does not respond within 10 minutes, the refund will be credited automatically.',
  'missing_item_report',v_order.id);
 return v_result;
end;
$function$
;
