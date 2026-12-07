create table if not exists public.user_reward_redemptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  promo_code_id uuid not null references public.promo_codes(id),
  promo_code text not null unique,
  coins_spent integer not null check (coins_spent > 0),
  created_at timestamptz not null default now()
);
alter table public.user_reward_redemptions enable row level security;
drop policy if exists "Users can view their own reward redemptions" on public.user_reward_redemptions;
create policy "Users can view their own reward redemptions"
on public.user_reward_redemptions for select to authenticated
using ((select auth.uid()) = user_id);
grant select on public.user_reward_redemptions to authenticated;

create or replace function public.redeem_zenzora_coins()
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_code text;
  v_promo_id uuid;
begin
  if v_uid is null then raise exception 'Sign in to redeem Z Coins'; end if;
  update public.user_rewards
    set coins_balance = coins_balance - 100, updated_at = now()
    where user_id = v_uid and coins_balance >= 100;
  if not found then raise exception 'You need at least 100 Z Coins to redeem ₦500 off'; end if;
  v_code := 'ZCOIN-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,10));
  insert into public.promo_codes(code,discount_type,discount_value,min_order_amount,max_uses,max_uses_per_customer,starts_at,expires_at,is_active)
  values(v_code,'fixed',500,0,1,1,now(),now()+interval '30 days',true)
  returning id into v_promo_id;
  insert into public.user_reward_redemptions(user_id,promo_code_id,promo_code,coins_spent)
  values(v_uid,v_promo_id,v_code,100);
  return jsonb_build_object('success',true,'code',v_code,'discount_amount',500,'expires_at',now()+interval '30 days');
end;
$$;
revoke all on function public.redeem_zenzora_coins() from public;
grant execute on function public.redeem_zenzora_coins() to authenticated;
