-- Run as migration owner; raises on unsafe privilege/RLS regressions.
do $$
declare t text;
begin
 foreach t in array array['profiles','activities','verification_receipts','player_reports','player_blocks','privacy_zones'] loop
  if not (select relrowsecurity from pg_class where oid = ('public.' || t)::regclass) then
   raise exception 'RLS missing: %', t;
  end if;
  if has_table_privilege('anon', 'public.' || t, 'SELECT') then
   raise exception 'Anonymous read grant: %', t;
  end if;
 end loop;
 if has_table_privilege('authenticated','public.verification_receipts','INSERT')
 or has_table_privilege('authenticated','public.verification_receipts','UPDATE')
 or has_table_privilege('authenticated','public.verification_receipts','DELETE') then
  raise exception 'Clients can mutate referee receipts';
 end if;
 if has_function_privilege('anon','public.handle_new_user()','EXECUTE')
 or has_function_privilege('authenticated','public.create_pending_receipt()','EXECUTE') then
  raise exception 'Trigger function exposed to API role';
 end if;
end $$;
