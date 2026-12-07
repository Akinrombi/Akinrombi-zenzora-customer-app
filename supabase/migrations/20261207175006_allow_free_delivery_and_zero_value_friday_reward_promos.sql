alter table public.promo_codes drop constraint if exists promo_codes_discount_type_check;
alter table public.promo_codes add constraint promo_codes_discount_type_check
 check(discount_type=any(array['percent'::text,'fixed'::text,'free_delivery'::text]));
alter table public.promo_codes drop constraint if exists promo_codes_discount_value_check;
alter table public.promo_codes add constraint promo_codes_discount_value_check
 check(discount_value>=0 and ((discount_type='free_delivery' and discount_value=0) or discount_type in ('percent','fixed')));
