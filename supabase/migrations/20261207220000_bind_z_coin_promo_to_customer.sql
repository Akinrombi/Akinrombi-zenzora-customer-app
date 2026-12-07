create or replace function public.enforce_zenzora_coin_promo_owner()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare v_code text;
begin
  select code into v_code from public.promo_codes where id=new.promo_code_id;
  if v_code like 'ZCOIN-%' and not exists (
    select 1 from public.user_reward_redemptions r
    where r.promo_code_id=new.promo_code_id and r.user_id=new.customer_id
  ) then
    raise exception 'This Z Coins reward code belongs to another customer';
  end if;
  return new;
end;
$$;
drop trigger if exists trg_enforce_zenzora_coin_promo_owner on public.promo_redemptions;
create trigger trg_enforce_zenzora_coin_promo_owner
before insert on public.promo_redemptions
for each row execute function public.enforce_zenzora_coin_promo_owner();
