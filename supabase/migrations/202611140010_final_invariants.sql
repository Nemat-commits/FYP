-- Fixed-point micro-points avoid repeating decimal accumulation and make receipt
-- completeness comparisons deterministic. No competitive data existed at rollout.
do $$
declare definition text;
begin
 select pg_get_functiondef('public.verify_walk(uuid,jsonb)'::regprocedure) into definition;
 if position('least(dt/60,' in definition)=0 then raise exception 'Unexpected referee precision version'; end if;
 definition:=replace(definition,'least(dt/60,','least(trunc(dt/60,6),');
 definition:=replace(definition,'eligible:=eligible+dt/60;','eligible:=eligible+trunc(dt/60,6);');
 execute definition;
 select pg_get_functiondef('public.recompute_ownership()'::regprocedure) into definition;
 definition:=replace(definition,'select owner_id into incumbent',
 'if not exists(select 1 from public.pilot_cells where cell_id=c.cell_id and enabled) then if exists(select 1 from public.cell_owners where season=c.season and cell_id=c.cell_id and owner_id is not null) then update public.cell_owners set owner_id=null where season=c.season and cell_id=c.cell_id; insert into public.ownership_versions(season,cell_id,owner_id) values(c.season,c.cell_id,null); end if; continue; end if; select owner_id into incumbent');
 execute definition;
 select pg_get_functiondef('public.customize_territory(text,text,text)'::regprocedure) into definition;
 definition:=replace(definition,'if uid is null or not exists(',
 'if uid is null or not exists(select 1 from public.profiles where id=uid and competition_opt_in and not suspended) or not exists(');
 execute definition;
end $$;
alter table public.contributions add constraint micro_points_only check(minutes=trunc(minutes,6));

create or replace function public.export_my_ranked_data() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare uid uuid:=auth.uid();result jsonb;
begin
 if uid is null then raise exception 'Sign in first'; end if;
 select jsonb_build_object(
  'contributions',coalesce((select jsonb_agg(to_jsonb(c)) from public.contributions c where user_id=uid),'[]'::jsonb),
  'territory_styles',coalesce((select jsonb_agg(to_jsonb(s)) from public.territory_styles s where owner_id=uid),'[]'::jsonb),
  'tickets',coalesce((select jsonb_agg(to_jsonb(t)) from public.walk_tickets t where user_id=uid),'[]'::jsonb)) into result;
 return result;
end $$;
