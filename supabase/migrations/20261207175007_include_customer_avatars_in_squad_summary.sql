do $$
declare v_def text;
begin
 v_def:=pg_get_functiondef('public.get_customer_group_order_summary(uuid)'::regprocedure);
 v_def:=replace(v_def,'''name'',coalesce(cp.full_name,''Squad member'')','''name'',coalesce(cp.full_name,''Squad member''),''avatar_url'',cp.avatar_url');
 execute v_def;
end $$;
