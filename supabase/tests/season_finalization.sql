-- Synthetic only; no pilot activation persists.
begin;
do $$
declare u uuid:=gen_random_uuid(); s integer:=public.season_at(now())-1;
 grace timestamptz; versions bigint;
begin
 grace:='2026-11-02 00:00:00+05'::timestamptz+(s+1)*interval '28 days'+interval '1 day';
 -- The test is meaningful only after the prior season's grace closes.
 if now()<grace then return; end if;
 insert into auth.users(id,email) values(u,u::text||'@example.invalid');
 update public.profiles set adult_confirmed=true,competition_opt_in=true where id=u;
 insert into public.pilot_cells(cell_id,boundary,enabled,reviewed_at) values('89ccccccccccccc',extensions.st_geomfromtext('POLYGON((73.21 34.15,73.24 34.15,73.24 34.18,73.21 34.18,73.21 34.15))',4326),true,now());
 insert into public.contributions(user_id,client_id,cell_id,season,activity_at,league_day,minutes)
 values(u,gen_random_uuid(),'89ccccccccccccc',s,grace-interval '25 hours',(grace-interval '25 hours')::date,3);
 -- At grace these three minutes retain >2 points, even if today's decay is zero.
 perform public.recompute_ownership();
 if not exists(select 1 from public.cell_owners where season=s and cell_id='89ccccccccccccc' and owner_id=u) then raise exception 'Missed cron tick lost exact-boundary winner'; end if;
 select count(*) into versions from public.ownership_versions where season=s and cell_id='89ccccccccccccc';
 perform public.recompute_ownership();
 if versions<>(select count(*) from public.ownership_versions where season=s and cell_id='89ccccccccccccc') then raise exception 'Finalization replay appended duplicate ownership'; end if;
end $$;
rollback;
