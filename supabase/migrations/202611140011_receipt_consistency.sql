do $$
declare definition text;
begin
 select pg_get_functiondef('public.verify_walk(uuid,jsonb)'::regprocedure) into definition;
 definition:=replace(definition,'before_count integer;','before_cells text[]; before_count integer;');
 definition:=replace(definition,'select count(*) into before_count from public.cell_owners where owner_id=uid and season=season_no;',
 'select coalesce(array_agg(cell_id),array[]::text[]) into before_cells from public.cell_owners where owner_id=uid and season=season_no;');
 definition:=replace(definition,'awarded_cells=greatest(0,after_count-before_count)',
 'awarded_cells=(select count(*) from public.cell_owners where owner_id=uid and season=season_no and not(cell_id=any(before_cells)))');
 execute definition;
 select pg_get_functiondef('public.recompute_ownership()'::regprocedure) into definition;
 definition:=replace(definition,'greatest(0,1-extract(epoch from(now()-activity_at))/604800)',
 'least(1,greatest(0,1-extract(epoch from(now()-activity_at))/604800))');
 execute definition;
end $$;
