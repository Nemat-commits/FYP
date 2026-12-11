do $$
declare item record; definition text;
begin
 for item in select c.oid,c.relname,c.relrowsecurity from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind='r' loop
  if not item.relrowsecurity or has_table_privilege('anon',item.oid,'SELECT') then raise exception 'Unsafe table: %',item.relname; end if;
 end loop;
 if exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and has_function_privilege('anon',p.oid,'EXECUTE')) then raise exception 'Anonymous RPC execution'; end if;
 foreach definition in array array['verification_receipts','contributions','cell_owners','ownership_versions','territory_styles','achievements','moderation_audit','rulesets'] loop
  if has_table_privilege('authenticated','public.'||definition,'INSERT') or has_table_privilege('authenticated','public.'||definition,'UPDATE') or has_table_privilege('authenticated','public.'||definition,'DELETE') then raise exception 'Client can mutate server result: %',definition; end if;
 end loop;
 if has_column_privilege('authenticated','public.profiles','suspended','UPDATE') or has_column_privilege('authenticated','public.player_reports','resolution','INSERT') then raise exception 'Client can change moderation'; end if;
 select pg_get_functiondef('public.verify_walk(uuid,jsonb)'::regprocedure) into definition;
 if position('trunc(piece_seconds/60,6)' in definition)=0 or position('not(cell_id=any(before_cells))' in definition)=0 or position('greatest(last_stamp,stamp)' in definition)=0 then raise exception 'Referee hardening missing'; end if;
end $$;
