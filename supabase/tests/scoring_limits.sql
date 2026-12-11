-- Test-only synthetic polygon/evidence; transaction MUST roll back.
begin;
do $$
declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();sid uuid:=gen_random_uuid();
 t timestamptz:=now()-interval '20 minutes'; points jsonb; r jsonb; credited numeric;
begin
 insert into auth.users(id,email) values(u,u::text||'@example.invalid'),(v,v::text||'@example.invalid');
 update public.profiles set adult_confirmed=true,competition_opt_in=true where id in(u,v);
 insert into public.pilot_cells(cell_id,boundary,enabled,reviewed_at)
 values('89eeeeeeeeeeeee',extensions.st_geomfromtext('POLYGON((73.21 34.15,73.24 34.15,73.24 34.18,73.21 34.18,73.21 34.15))',4326),true,now());
 insert into public.walk_tickets(user_id,client_id,issued_at) values(u,sid,t);
 insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps)
 values(u,sid,'CAP TEST',t,t+interval '8 minutes',480,400,576);
 select jsonb_agg(jsonb_build_object('lat',34.16,'lon',73.22+i*0.00008,'timestampUtcMs',extract(epoch from(t+i*interval '10 seconds'))*1000,'elapsedRealtimeMs',100000+i*10000,'accuracy',5,'steps',i*12,'segmentIndex',0,'mock',false) order by i)
 into points from generate_series(0,48) i;
 perform set_config('request.jwt.claim.sub',u::text,true);
 r:=public.verify_walk(sid,points);
 select sum(minutes) into credited from public.contributions where user_id=u;
 if credited>6 or credited<5.8 or r->>'status'<>'partially_verified' then raise exception 'Cell cap failed: %, %',credited,r; end if;
 -- Equal challenger retains incumbent; margin then allows deterministic takeover.
 insert into public.contributions(user_id,client_id,cell_id,season,activity_at,league_day,minutes)
 values(v,gen_random_uuid(),'89eeeeeeeeeeeee',public.season_at(now()),now(),(now() at time zone 'Asia/Karachi')::date,credited);
 perform public.recompute_ownership();
 if(select owner_id from public.cell_owners where cell_id='89eeeeeeeeeeeee' and season=public.season_at(now()))<>u then raise exception 'Tie must retain incumbent'; end if;
 insert into public.contributions(user_id,client_id,cell_id,season,activity_at,league_day,minutes)
 values(v,gen_random_uuid(),'89eeeeeeeeeeeee',public.season_at(now()),now(),(now() at time zone 'Asia/Karachi')::date,3);
 perform public.recompute_ownership();
 if(select owner_id from public.cell_owners where cell_id='89eeeeeeeeeeeee' and season=public.season_at(now()))<>v then raise exception 'Takeover margin failed'; end if;
 update public.contributions set activity_at=now()-interval '8 days' where user_id in(u,v);
 perform public.recompute_ownership();
 if exists(select 1 from public.cell_owners where cell_id='89eeeeeeeeeeeee' and owner_id is not null) then raise exception 'Expired contributions retained ownership'; end if;
 -- A new account's privacy zone excludes otherwise-valid evidence.
 sid:=gen_random_uuid();
 insert into public.walk_tickets(user_id,client_id,issued_at) values(v,sid,t);
 insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps)
 values(v,sid,'ZONE TEST',t,t+interval '8 minutes',480,400,576);
 insert into public.privacy_zones(user_id,latitude,longitude,radius_m) values(v,34.16,73.22,5000);
 perform set_config('request.jwt.claim.sub',v::text,true);
 r:=public.verify_walk(sid,points);
 if r->>'status'<>'rejected' then raise exception 'Exclusion zone allowed ranked credit'; end if;
end $$;
rollback;
