create table if not exists public.user_rewards (
  user_id uuid primary key references auth.users(id) on delete cascade,
  coins_balance integer not null default 0 check (coins_balance >= 0),
  current_streak integer not null default 0 check (current_streak >= 0),
  longest_streak integer not null default 0 check (longest_streak >= 0),
  last_order_date date,
  free_delivery_coupons integer not null default 0 check (free_delivery_coupons >= 0),
  discount_1000_coupons integer not null default 0 check (discount_1000_coupons >= 0),
  updated_at timestamptz not null default now()
);
create table if not exists public.user_reward_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  order_id uuid not null unique references public.orders(id) on delete cascade,
  coins_awarded integer not null default 50,
  streak_after integer not null,
  reward_type text,
  created_at timestamptz not null default now()
);
alter table public.user_rewards enable row level security;
alter table public.user_reward_events enable row level security;
drop policy if exists "Users can read their own rewards" on public.user_rewards;
create policy "Users can read their own rewards" on public.user_rewards
for select to authenticated using ((select auth.uid()) = user_id);
drop policy if exists "Users can read their own reward events" on public.user_reward_events;
create policy "Users can read their own reward events" on public.user_reward_events
for select to authenticated using ((select auth.uid()) = user_id);
grant select on public.user_rewards, public.user_reward_events to authenticated;

create or replace function public.award_zenzora_order_rewards()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user uuid;
  v_today date := (now() at time zone 'Africa/Lagos')::date;
  v_last date;
  v_streak integer;
  v_type text := null;
begin
  if new.status::text <> 'delivered' or new.customer_id is null then return new; end if;
  if tg_op = 'UPDATE' and old.status::text = 'delivered' then return new; end if;
  v_user := new.customer_id;
  insert into public.user_rewards(user_id) values (v_user) on conflict (user_id) do nothing;
  select last_order_date, current_streak into v_last, v_streak
  from public.user_rewards where user_id = v_user for update;
  if exists (select 1 from public.user_reward_events where order_id = new.id) then return new; end if;
  if v_last = v_today then v_streak := greatest(coalesce(v_streak, 1), 1);
  elsif v_last = v_today - 1 then v_streak := coalesce(v_streak, 0) + 1;
  else v_streak := 1; end if;
  if v_streak = 3 then v_type := 'free_delivery';
  elsif v_streak = 7 then v_type := 'discount_1000'; end if;
  insert into public.user_reward_events(user_id, order_id, coins_awarded, streak_after, reward_type)
  values (v_user, new.id, 50, v_streak, v_type) on conflict (order_id) do nothing;
  if not found then return new; end if;
  update public.user_rewards
  set coins_balance = coins_balance + 50,
      current_streak = v_streak,
      longest_streak = greatest(longest_streak, v_streak),
      last_order_date = v_today,
      free_delivery_coupons = free_delivery_coupons + case when v_streak = 3 then 1 else 0 end,
      discount_1000_coupons = discount_1000_coupons + case when v_streak = 7 then 1 else 0 end,
      updated_at = now()
  where user_id = v_user;
  return new;
end;
$$;
drop trigger if exists trg_award_zenzora_order_rewards on public.orders;
create trigger trg_award_zenzora_order_rewards
after insert or update of status on public.orders
for each row execute function public.award_zenzora_order_rewards();
