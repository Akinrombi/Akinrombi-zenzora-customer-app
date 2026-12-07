create or replace function public.is_customer_group_member(p_group_order_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.customer_group_order_members m
    where m.group_order_id = p_group_order_id
      and m.user_id = auth.uid()
  );
$$;
revoke all on function public.is_customer_group_member(uuid) from public;
grant execute on function public.is_customer_group_member(uuid) to authenticated;

drop policy if exists "Group members can view group orders" on public.customer_group_orders;
create policy "Group members can view group orders"
on public.customer_group_orders for select to authenticated
using (creator_id = (select auth.uid()) or public.is_customer_group_member(id));

drop policy if exists "Members can view own group membership" on public.customer_group_order_members;
create policy "Members can view own group membership"
on public.customer_group_order_members for select to authenticated
using (user_id = (select auth.uid()) or public.is_customer_group_member(group_order_id));

drop policy if exists "Members can view group contributions" on public.customer_group_order_contributions;
create policy "Members can view group contributions"
on public.customer_group_order_contributions for select to authenticated
using (public.is_customer_group_member(group_order_id));
