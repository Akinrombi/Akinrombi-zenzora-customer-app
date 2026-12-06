create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $function$
declare
  assigned_role text;
  user_fullname text;
  user_phone_num text;
  new_rider_id uuid;
  requested_store_type text;
begin
  assigned_role := lower(coalesce(new.raw_user_meta_data->>'role', ''));

  -- Customer accounts use customer_profiles and must never be created as riders.
  if assigned_role = 'customer' then
    return new;
  end if;

  -- Only explicit vendor/rider registrations create partner profiles.
  if assigned_role not in ('vendor', 'rider') then
    return new;
  end if;

  user_fullname := coalesce(
    nullif(new.raw_user_meta_data->>'name', ''),
    nullif(new.raw_user_meta_data->>'full_name', ''),
    'New User'
  );
  user_phone_num := coalesce(nullif(new.raw_user_meta_data->>'phone', ''), '');

  insert into public.profiles (id, role, name, phone)
  values (new.id, assigned_role, user_fullname, user_phone_num);

  if assigned_role = 'vendor' then
    requested_store_type := lower(coalesce(new.raw_user_meta_data->>'store_type', 'restaurant'));
    if requested_store_type not in ('restaurant','supermarket','grocery','convenience','drinks','household') then
      requested_store_type := 'restaurant';
    end if;

    insert into public.vendors (
      owner_id, store_name, address, phone, store_type, is_open, accepting_orders
    ) values (
      new.id,
      coalesce(nullif(new.raw_user_meta_data->>'store_name', ''), user_fullname || ' Store'),
      coalesce(nullif(new.raw_user_meta_data->>'address', ''), 'Lagos, Nigeria'),
      user_phone_num,
      requested_store_type,
      false,
      false
    );
  elsif assigned_role = 'rider' then
    insert into public.riders (user_id, approval_status)
    values (new.id, 'needs_resubmission')
    returning id into new_rider_id;

    insert into public.wallets (rider_id) values (new_rider_id);
  end if;

  return new;
end;
$function$;
