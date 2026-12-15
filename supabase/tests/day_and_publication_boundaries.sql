begin;
do $$
declare u uuid:=gen_random_uuid(); sid uuid:=gen_random_uuid();
 t timestamptz:=((now() at time zone 'Asia/Karachi')::date::timestamp at time zone 'Asia/Karachi')-interval '30 seconds';
 points jsonb; receipt jsonb; total numeric; days integer; same_season boolean;
begin
 insert into auth.users(id,email) values(u,u::text||'@example.invalid');
 update public.profiles set adult_confirmed=true,competition_opt_in=true where id=u;
 insert into public.pilot_cells(cell_id,boundary,enabled,reviewed_at) values('89ccccccccccccc',extensions.st_geomfromtext('POLYGON((73.21 34.15,73.24 34.15,73.24 34.18,73.21 34.18,73.21 34.15))',4326),true,now());
 insert into public.walk_tickets(user_id,client_id,issued_at) values(u,sid,t);
 insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps) values(u,sid,'MIDNIGHT TEST',t,t+interval '60 seconds',60,45,72);
 select jsonb_agg(jsonb_build_object('lat',34.16,'lon',73.22+i*0.00008,'timestampUtcMs',extract(epoch from(t+i*interval '10 seconds'))*1000,'elapsedRealtimeMs',100000+i*10000,'accuracy',5,'steps',i*12,'segmentIndex',0,'mock',false) order by i) into points from generate_series(0,6) i;
 perform set_config('request.jwt.claim.sub',u::text,true);
 receipt:=public.verify_walk(sid,points);
 if receipt->>'status' is null or receipt->>'status' not in ('verified','partially_verified') then raise exception 'Missing midnight verification, got %',receipt; end if;
 select sum(minutes),count(distinct league_day) into total,days from public.contributions where user_id=u;
 same_season:=public.season_at(t)=public.season_at(t+interval '60 seconds');
 if same_season and (days<>2 or total is null or total<0.9999 or total>1) then raise exception 'Midnight split lost or duplicated time: %, %',days,total; end if;
 if not same_season and (days<>1 or total is null or total<0.4999 or total>0.5) then raise exception 'Old ticket crossed season ledger: %, %',days,total; end if;
 -- Explicit transaction-local fixture for publication; never a live awarded cell.
 insert into public.cell_owners(season,cell_id,owner_id) values(public.season_at(now()),'89ccccccccccccc',u) on conflict(season,cell_id) do update set owner_id=excluded.owner_id;
 insert into public.ownership_versions(season,cell_id,owner_id) values(public.season_at(now()),'89ccccccccccccc',u);
 perform public.customize_territory('89ccccccccccccc','Bucket publication test','river');
 if exists(select 1 from jsonb_array_elements(public.get_pilot_map()->'features') f where f->'properties'->>'name'='Bucket publication test') then raise exception 'Fresh public style leaked'; end if;
 update public.ownership_versions set created_at=now()-interval '91 minutes' where owner_id=u;
 update public.territory_styles set created_at=now()-interval '91 minutes' where owner_id=u;
 if not exists(select 1 from jsonb_array_elements(public.get_pilot_map()->'features') f where f->'properties'->>'name'='Bucket publication test') then raise exception 'Batched style missing'; end if;
 if not exists(select 1 from jsonb_array_elements(public.get_league()->'entries') e where e->>'id'=u::text) then raise exception 'Batched board disagrees with map'; end if;
end $$;
rollback;
