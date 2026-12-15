begin;
do $$
declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();sid uuid:=gen_random_uuid();
 t timestamptz:=now()-interval '4 minutes';points jsonb;r jsonb;total numeric;blocked boolean:=false;area text;
begin
 if public.season_at('2026-11-02 00:00:00+05')<>0 or public.season_at('2026-11-30 00:00:00+05')<>1 then raise exception 'Season boundaries failed'; end if;
 insert into auth.users(id,email) values(u,u::text||'@example.invalid'),(v,v::text||'@example.invalid');
 update public.profiles set adult_confirmed=true,competition_opt_in=true where id in(u,v);
 insert into public.pilot_cells(cell_id,boundary,enabled,reviewed_at) values('89aaaaaaaaaaaaa',extensions.st_geomfromtext('POLYGON((73.21 34.15,73.24 34.15,73.24 34.18,73.21 34.18,73.21 34.15))',4326),true,now());
 for i in 0..7 loop
  area:='89bbbbbbbbbbbb'||i::text;
  insert into public.pilot_cells(cell_id,boundary) select area,boundary from public.pilot_cells where cell_id='89aaaaaaaaaaaaa';
  insert into public.contributions(user_id,client_id,cell_id,season,activity_at,league_day,minutes)
  values(u,gen_random_uuid(),area,public.season_at(t),t,(t at time zone 'Asia/Karachi')::date,case when i=7 then 2.9 else 6 end);
 end loop;
 insert into public.walk_tickets(user_id,client_id,issued_at) values(u,sid,t);
 insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps) values(u,sid,'DAILY CAP TEST',t,t+interval '3 minutes',180,150,216);
 select jsonb_agg(jsonb_build_object('lat',34.16,'lon',73.22+i*0.00008,'timestampUtcMs',extract(epoch from(t+i*interval '10 seconds'))*1000,'elapsedRealtimeMs',100000+i*10000,'accuracy',5,'steps',i*12,'segmentIndex',0,'mock',false) order by i) into points from generate_series(0,18) i;
 perform set_config('request.jwt.claim.sub',u::text,true);
 r:=public.verify_walk(sid,points);
 select sum(minutes) into total from public.contributions where user_id=u and league_day=(t at time zone 'Asia/Karachi')::date;
 if total is distinct from 45::numeric or r->>'status' is distinct from 'partially_verified' then raise exception 'User daily cap failed: %, %',total,r; end if;
 -- A missing timestamp cannot reset monotonic high-water marks and replay time.
 sid:=gen_random_uuid();
 insert into public.walk_tickets(user_id,client_id,issued_at) values(v,sid,t);
 insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps) values(v,sid,'REPLAY TEST',t,t+interval '3 minutes',180,150,216);
 perform set_config('request.jwt.claim.sub',v::text,true);
 r:=public.verify_walk(sid,points||'[{}]'::jsonb||points);
 select sum(minutes) into total from public.contributions where user_id=v;
 if total is null or total>3 or total<2.8 or total<>trunc(total,6) then raise exception 'Malformed separator allowed replay: %',total; end if;
 update public.ownership_versions set created_at=now()-interval '91 minutes' where owner_id=v;
 perform public.customize_territory('89aaaaaaaaaaaaa','Private style delay test','river');
 if exists(select 1 from jsonb_array_elements(public.get_pilot_map()->'features') f where f->'properties'->>'name'='Private style delay test') then raise exception 'Style privacy delay leaked'; end if;
 update public.territory_styles set created_at=now()-interval '91 minutes' where owner_id=v;
 if not exists(select 1 from jsonb_array_elements(public.get_pilot_map()->'features') f where f->'properties'->>'name'='Private style delay test') then raise exception 'Delayed style missing'; end if;
 perform set_config('request.jwt.claim.sub',u::text,true);
 begin perform public.customize_territory('89aaaaaaaaaaaaa','Not my cell','forest'); exception when raise_exception then blocked:=true; end;
 if not blocked then raise exception 'Non-owner customized a cell'; end if;
 if has_column_privilege('authenticated','public.profiles','suspended','UPDATE') then raise exception 'Clients can lift suspension'; end if;
 if not exists(select 1 from public.achievements where user_id=v and badge_id='first_claim') then raise exception 'Permanent claim badge missing'; end if;
end $$;
rollback;
