-- Synthetic fixtures only. Execute the entire transaction; never remove rollback.
begin;
do $$
declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();sid uuid:=gen_random_uuid();
 t timestamptz:=now()-interval '15 minutes';points jsonb;r jsonb;before_map jsonb;after_map jsonb;payload jsonb;
begin
 insert into auth.users(id,email) values(u,u::text||'@example.invalid'),(v,v::text||'@example.invalid');
 update public.profiles set adult_confirmed=true,competition_opt_in=true where id in(u,v);
 insert into public.pilot_cells(cell_id,boundary,enabled,reviewed_at) values('89ababababababa',extensions.st_geomfromtext('POLYGON((73.21 34.15,73.24 34.15,73.24 34.18,73.21 34.18,73.21 34.15))',4326),true,now());
 insert into public.walk_tickets(user_id,client_id,issued_at) values(u,sid,t);
 insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps) values(u,sid,'AUDIT REGRESSION',t,t+interval '3 minutes',180,150,216);
 select jsonb_agg(jsonb_build_object('lat',34.16,'lon',73.22+i*0.00008,'timestampUtcMs',extract(epoch from(t+i*interval '10 seconds'))*1000,'elapsedRealtimeMs',100000+i*10000,'accuracy',5,'steps',i*12,'segmentIndex',0,'mock',false) order by i) into points from generate_series(0,18) i;
 perform set_config('request.jwt.claim.sub',u::text,true);
 r:=public.verify_walk(sid,points);
 if r->>'status' is distinct from 'verified' or (r->>'awarded_cells')::int is distinct from 1 then raise exception 'Positive control failed: %',r; end if;
 perform public.customize_territory('89ababababababa','Target style','river');
 update public.ownership_versions set created_at=now()-interval '91 minutes' where owner_id=u;
 update public.territory_styles set created_at=now()-interval '91 minutes' where owner_id=u;
 perform set_config('request.jwt.claim.sub',v::text,true);
 before_map:=public.get_pilot_map();
 insert into public.player_blocks(user_id,blocked_id) values(v,u);
 after_map:=public.get_pilot_map();
 if jsonb_array_length(before_map->'features') is distinct from jsonb_array_length(after_map->'features') then raise exception 'Blocking removed a polygon'; end if;
 if after_map#>>'{features,0,properties,name}'='Target style' or after_map#>>'{features,0,properties,color}' is distinct from 'neutral' then raise exception 'Blocked owner style leaked'; end if;
 perform set_config('request.jwt.claim.sub',u::text,true);
 -- Zone intersects only a distant corner of the same cell, not the route.
 insert into public.privacy_zones(user_id,latitude,longitude,radius_m) values(u,34.1501,73.2101,100);
 if exists(select 1 from public.contributions where user_id=u) or exists(select 1 from public.cell_owners where owner_id=u) or exists(select 1 from public.ownership_versions where owner_id=u) or exists(select 1 from public.territory_styles where owner_id=u) then raise exception 'Retroactive exclusion left identifying credit/style'; end if;
 t:=t+interval '5 minutes';sid:=gen_random_uuid();
 insert into public.walk_tickets(user_id,client_id,issued_at) values(u,sid,t);
 insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps) values(u,sid,'AUDIT REGRESSION',t,t+interval '3 minutes',180,150,216);
 select jsonb_agg(jsonb_set(p,'{timestampUtcMs}',to_jsonb((p->>'timestampUtcMs')::numeric+300000))) into points from jsonb_array_elements(points) p;
 r:=public.verify_walk(sid,points);
 if r->>'status' is distinct from 'rejected' then raise exception 'Cell-intersection exclusion bypassed: %',r; end if;
 -- Different IDs: malformed payloads must terminate with receipts, not poison sync.
 for payload in select value from jsonb_array_elements('[null,{},[1],[{"lat":"bad"}],[{"lat":null}]]'::jsonb) loop
  sid:=gen_random_uuid();
  insert into public.walk_tickets(user_id,client_id,issued_at) values(u,sid,t);
  insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps) values(u,sid,'AUDIT REGRESSION',t,t+interval '3 minutes',180,150,216);
  r:=public.verify_walk(sid,payload);
  if r->>'status' is distinct from 'rejected' then raise exception 'Malformed payload did not return rejected receipt: %',r; end if;
 end loop;
end $$;
rollback;
