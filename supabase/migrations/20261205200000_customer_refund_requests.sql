-- Customer-initiated full order refunds. All requests require admin review.
create table if not exists public.customer_refund_requests (
 id uuid primary key default gen_random_uuid(),
 customer_id uuid not null references auth.users(id) on delete cascade,
 order_id uuid not null references public.orders(id) on delete restrict,
 order_number text,
 amount numeric(12,2) not null check(amount>0),
 currency text not null default 'NGN' check(currency='NGN'),
 refund_method text not null check(refund_method in ('wallet','original_payment')),
 reason text not null check(char_length(reason) between 8 and 500),
 status text not null default 'requested' check(status in ('requested','under_review','approved','processing','completed','rejected','failed')),
 payment_reference text,
 provider_refund_reference text,
 admin_note text,
 processed_by uuid references auth.users(id),
 processed_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint customer_refund_requests_one_per_order unique(order_id)
);
alter table public.customer_refund_requests enable row level security;
revoke all on public.customer_refund_requests from authenticated, anon;
grant select on public.customer_refund_requests to authenticated;
grant update(status,admin_note,processed_by,processed_at,updated_at,provider_refund_reference) on public.customer_refund_requests to authenticated;
drop policy if exists "Customers read own refund requests" on public.customer_refund_requests;
create policy "Customers read own refund requests" on public.customer_refund_requests for select to authenticated using(customer_id=(select auth.uid()) or (select public.quickeats_is_admin()));
drop policy if exists "Admins update customer refund requests" on public.customer_refund_requests;
create policy "Admins update customer refund requests" on public.customer_refund_requests for update to authenticated using((select public.quickeats_is_admin())) with check((select public.quickeats_is_admin()));
create or replace function public.request_customer_order_refund(p_order_id uuid,p_refund_method text,p_reason text)
returns public.customer_refund_requests language plpgsql security definer set search_path=''
as $$
declare v_uid uuid:=auth.uid(); v_order public.orders%rowtype; v_amount numeric(12,2); v_request public.customer_refund_requests%rowtype; v_existing public.customer_refund_requests%rowtype; v_existing_refunds numeric(12,2);
begin
 if v_uid is null then raise exception 'Please sign in to request a refund.'; end if;
 if p_refund_method not in ('wallet','original_payment') then raise exception 'Choose Zenzora Wallet or original payment method.'; end if;
 if char_length(trim(coalesce(p_reason,'')))<8 or char_length(trim(coalesce(p_reason,'')))>500 then raise exception 'Please enter a refund reason between 8 and 500 characters.'; end if;
 select * into v_order from public.orders where id=p_order_id and customer_id=v_uid for update;
 if not found then raise exception 'This order was not found in your account.'; end if;
 if lower(coalesce(v_order.payment_status,''))<>'paid' then raise exception 'Only paid orders can be refunded. Unpaid or cash-on-delivery orders are not eligible yet.'; end if;
 if lower(v_order.status::text) not in ('delivered','cancelled') then raise exception 'A refund can be requested after the order is delivered or cancelled.'; end if;
 if p_refund_method='original_payment' then
  if coalesce(v_order.payment_reference,'')='' or lower(coalesce(v_order.customer_payment_method,''))<>'paystack' then raise exception 'This order has no eligible Paystack payment to refund to. Choose Zenzora Wallet instead.'; end if;
  if coalesce(v_order.wallet_amount,0)>0 then raise exception 'This order used a combination of Wallet and Paystack. Choose Zenzora Wallet so the full paid amount can be returned together.'; end if;
 end if;
 select * into v_existing from public.customer_refund_requests where order_id=p_order_id;
 if found then raise exception 'A refund request already exists for this order. Check its status in My Activity.'; end if;
 select coalesce(sum(amount),0) into v_existing_refunds from public.order_refunds where order_id=p_order_id and status not in ('failed','cancelled');
 v_amount:=round(greatest(0,coalesce(v_order.total,0)-coalesce(v_order.discount_amount,0)+coalesce(v_order.delivery_fee,0)),2)-v_existing_refunds;
 if v_amount<=0 then raise exception 'This order has already been fully refunded.'; end if;
 insert into public.customer_refund_requests(customer_id,order_id,order_number,amount,refund_method,reason,payment_reference)
 values(v_uid,p_order_id,v_order.order_number,v_amount,p_refund_method,trim(p_reason),case when p_refund_method='original_payment' then v_order.payment_reference else null end) returning * into v_request;
 insert into public.customer_notifications(customer_id,title,message,notification_type) values(v_uid,'Refund request received','Your refund request for order '||coalesce(v_order.order_number,p_order_id::text)||' has been received. We will update you when it is reviewed.','refund_request');
 return v_request;
end; $$;
revoke all on function public.request_customer_order_refund(uuid,text,text) from public,anon;
grant execute on function public.request_customer_order_refund(uuid,text,text) to authenticated;
create or replace function public.admin_process_customer_refund_request(p_request_id uuid,p_action text,p_admin_note text default null,p_provider_refund_reference text default null)
returns public.customer_refund_requests language plpgsql security definer set search_path=''
as $$
declare v_request public.customer_refund_requests%rowtype; v_uid uuid:=auth.uid(); v_reference text;
begin
 if v_uid is null or not public.quickeats_is_admin() then raise exception 'Administrator access is required.'; end if;
 if p_action not in ('under_review','approve','reject','complete') then raise exception 'Unsupported refund action.'; end if;
 select * into v_request from public.customer_refund_requests where id=p_request_id for update;
 if not found then raise exception 'Refund request not found.'; end if;
 if v_request.status in ('completed','rejected','failed') then raise exception 'This refund request is already closed.'; end if;
 if p_action='under_review' then
  update public.customer_refund_requests set status='under_review',admin_note=nullif(trim(coalesce(p_admin_note,'')),''),updated_at=now() where id=p_request_id returning * into v_request;
 elsif p_action='approve' then
  update public.customer_refund_requests set status='approved',admin_note=nullif(trim(coalesce(p_admin_note,'')),''),processed_by=v_uid,updated_at=now() where id=p_request_id returning * into v_request;
 elsif p_action='reject' then
  if char_length(trim(coalesce(p_admin_note,'')))<3 then raise exception 'Please provide a reason for rejecting this refund.'; end if;
  update public.customer_refund_requests set status='rejected',admin_note=trim(p_admin_note),processed_by=v_uid,processed_at=now(),updated_at=now() where id=p_request_id returning * into v_request;
 elsif p_action='complete' then
  if v_request.status not in ('approved','processing') then raise exception 'Approve the refund request before completing it.'; end if;
  if v_request.refund_method='wallet' then
   v_reference:='CUSTOMER-REFUND:'||v_request.id::text;
   insert into public.customer_wallets(user_id,balance) values(v_request.customer_id,0) on conflict(user_id) do nothing;
   insert into public.customer_wallet_transactions(user_id,transaction_type,amount,reference,description,metadata) values(v_request.customer_id,'credit',v_request.amount,v_reference,'Refund for Zenzora order '||coalesce(v_request.order_number,v_request.order_id::text),jsonb_build_object('refund_request_id',v_request.id,'order_id',v_request.order_id)) on conflict(reference) do nothing;
   if found then update public.customer_wallets set balance=balance+v_request.amount,updated_at=now() where user_id=v_request.customer_id; end if;
  else
   if char_length(trim(coalesce(p_provider_refund_reference,'')))<3 then raise exception 'Enter the Paystack refund reference after issuing the refund in Paystack.'; end if;
  end if;
  update public.customer_refund_requests set status='completed',admin_note=coalesce(nullif(trim(coalesce(p_admin_note,'')),''),admin_note),provider_refund_reference=case when refund_method='original_payment' then trim(p_provider_refund_reference) else provider_refund_reference end,processed_by=v_uid,processed_at=now(),updated_at=now() where id=p_request_id returning * into v_request;
  insert into public.customer_notifications(customer_id,title,message,notification_type) values(v_request.customer_id,'Refund completed','Your refund of ₦'||to_char(v_request.amount,'FM999,999,990.00')||' for order '||coalesce(v_request.order_number,v_request.order_id::text)||' has been completed.','refund_completed');
 end if;
 return v_request;
end; $$;
revoke all on function public.admin_process_customer_refund_request(uuid,text,text,text) from public,anon;
grant execute on function public.admin_process_customer_refund_request(uuid,text,text,text) to authenticated;
