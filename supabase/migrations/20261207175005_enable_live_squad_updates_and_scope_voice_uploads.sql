do $$
declare t text;
begin
 foreach t in array array['customer_group_orders','customer_group_order_members','customer_group_order_contributions','customer_group_order_items'] loop
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename=t) then
   execute format('alter publication supabase_realtime add table public.%I',t);
  end if;
 end loop;
end $$;

drop policy if exists "Trip participants can send rider chat" on public.customer_rider_chat_messages;
create policy "Trip participants can send rider chat" on public.customer_rider_chat_messages
for insert to authenticated
with check(sender_id=(select auth.uid())
 and private.can_access_customer_rider_chat(conversation_id)
 and (message_type<>'voice' or media_path like conversation_id::text||'/'||(select auth.uid())::text||'/%'));

drop policy if exists "Trip participants can upload chat voice notes" on storage.objects;
create policy "Trip participants can upload chat voice notes" on storage.objects
for insert to authenticated
with check(bucket_id='rider-chat-voice'
 and private.can_access_customer_rider_chat((storage.foldername(name))[1]::uuid)
 and (storage.foldername(name))[2]=(select auth.uid())::text);
