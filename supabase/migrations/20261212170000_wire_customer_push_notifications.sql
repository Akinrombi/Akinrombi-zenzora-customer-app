-- Keep customer push notifications wired and authenticated.
create schema if not exists vault;
create extension if not exists supabase_vault with schema vault;
create extension if not exists pg_net;

do $$
begin
  if not exists (select 1 from vault.secrets where name = 'zenzora_push_webhook_secret') then
    perform vault.create_secret(
      replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''),
      'zenzora_push_webhook_secret',
      'Shared secret used only by the customer notification database webhook'
    );
  end if;

  if not exists (select 1 from vault.secrets where name = 'zenzora_publishable_key') then
    perform vault.create_secret(
      'sb_publishable_lQkN8HQP2Tm3tPiDYJbrNw_ydO7bqXU',
      'zenzora_publishable_key',
      'Public Supabase API key used by the database push webhook gateway'
    );
  end if;
end;
$$;

create or replace function public.is_valid_zenzora_push_secret(p_secret text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from vault.decrypted_secrets
    where name = 'zenzora_push_webhook_secret'
      and decrypted_secret = p_secret
  );
$$;

revoke all on function public.is_valid_zenzora_push_secret(text) from public, anon, authenticated;
grant execute on function public.is_valid_zenzora_push_secret(text) to service_role;

create or replace function public.dispatch_customer_push_notification()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  webhook_secret text;
  publishable_key text;
begin
  select decrypted_secret into webhook_secret
  from vault.decrypted_secrets
  where name = 'zenzora_push_webhook_secret'
  limit 1;

  select decrypted_secret into publishable_key
  from vault.decrypted_secrets
  where name = 'zenzora_publishable_key'
  limit 1;

  if webhook_secret is null or publishable_key is null then
    raise warning 'Customer push webhook credentials are missing; notification remains in-app only.';
    return new;
  end if;

  perform net.http_post(
    url := 'https://glkutdkwbrjpiuqcmgwe.supabase.co/functions/v1/send-customer-push',
    body := jsonb_build_object('record', to_jsonb(new)),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'apikey', publishable_key,
      'Authorization', 'Bearer ' || publishable_key,
      'x-zenzora-push-secret', webhook_secret
    ),
    timeout_milliseconds := 5000
  );

  return new;
end;
$$;

revoke all on function public.dispatch_customer_push_notification() from public, anon, authenticated;

do $$
begin
  if not exists (
    select 1 from pg_trigger
    where tgname = 'trg_dispatch_customer_push_notification'
      and tgrelid = 'public.customer_notifications'::regclass
      and not tgisinternal
  ) then
    execute 'create trigger trg_dispatch_customer_push_notification
      after insert on public.customer_notifications
      for each row execute function public.dispatch_customer_push_notification()';
  end if;
end;
$$;

do $$
begin
  if to_regprocedure('public.notify_customer_on_order_status_change()') is not null then
    execute 'revoke execute on function public.notify_customer_on_order_status_change() from public, anon, authenticated';
  end if;
end;
$$;
