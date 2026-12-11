-- Preserve monotonic high-water marks even across malformed/missing points.
-- These replacements intentionally fail if the expected function version differs.
do $$
declare definition text;
begin
 select pg_get_functiondef('public.verify_walk(uuid,jsonb)'::regprocedure) into definition;
 if position('last_stamp:=stamp;' in definition)=0 then raise exception 'Unexpected referee version'; end if;
 definition:=replace(definition,'last_stamp:=stamp;','last_stamp:=greatest(last_stamp,stamp);');
 definition:=replace(definition,'last_elapsed:=(pt->>''elapsedRealtimeMs'')::numeric;',
  'last_elapsed:=greatest(last_elapsed,(pt->>''elapsedRealtimeMs'')::numeric);');
 definition:=replace(definition,'season_no:=public.season_at(ticket);',
  'if jsonb_array_length(p_points)>20000 then update public.verification_receipts set status=''rejected'',reason=''Fitness saved. Evidence exceeds the pilot review size limit.'',decided_at=now() where user_id=uid and client_id=p_client_id returning * into receipt; return to_jsonb(receipt); end if; season_no:=public.season_at(ticket);');
 -- Remove the old exception branch so an oversized real walk cannot poison sync.
 definition:=replace(definition,'or jsonb_array_length(p_points)>20000','');
 execute definition;
 select pg_get_functiondef('public.get_league(boolean)'::regprocedure) into definition;
 definition:=replace(definition,'from latest l join public.profiles',
  'from latest l join public.pilot_cells pc on pc.cell_id=l.cell_id and pc.enabled join public.profiles');
 execute definition;
end $$;
