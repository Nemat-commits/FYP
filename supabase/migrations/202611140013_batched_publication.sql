-- A moving exact 30-minute cutoff lets frequent observers infer an acceptance
-- instant by subtracting 30 minutes. Publish on hourly buckets instead: changes
-- wait 30–90 minutes, and location-related timestamps never leave the read model.
do $$
declare definition text; signature text;
begin
 foreach signature in array array['public.get_pilot_map()','public.get_league(boolean)'] loop
  select pg_get_functiondef(signature::regprocedure) into definition;
  if position('now()-interval ''30 minutes''' in definition)=0 then raise exception 'Unexpected publication version: %',signature; end if;
  definition:=replace(definition,'now()-interval ''30 minutes''','date_trunc(''hour'',now()-interval ''30 minutes'')');
  execute definition;
 end loop;
end $$;
