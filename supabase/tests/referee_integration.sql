-- Synthetic evidence ONLY in a rolled-back transaction. Never real user data.
begin;
do $$
declare u uuid:=gen_random_uuid(); v uuid:=gen_random_uuid(); sid uuid:=gen_random_uuid();
 t timestamptz:=now()-interval '10 minutes'; points jsonb; receipt jsonb;
 count_before bigint; board jsonb;
begin
 insert into auth.users(id,email) values(u,u::text||'@example.invalid'),(v,v::text||'@example.invalid');
 update public.profiles set adult_confirmed=true,competition_opt_in=true where id in(u,v);
 insert into public.pilot_cells(cell_id,boundary,enabled,reviewed_at) values('89fffffffffffff',extensions.st_geomfromtext('POLYGON((73.21 34.15,73.24 34.15,73.24 34.18,73.21 34.18,73.21 34.15))',4326),true,now());
 insert into public.walk_tickets(user_id,client_id,issued_at) values(u,sid,t);
 insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps)
 values(u,sid,'ROLLBACK TEST',t,t+interval '3 minutes',180,150,216);
 select jsonb_agg(jsonb_build_object('lat',34.16,'lon',73.22+i*0.00008,'timestampUtcMs',extract(epoch from(t+i*interval '10 seconds'))*1000,'elapsedRealtimeMs',100000+i*10000,'accuracy',5,'steps',i*12,'segmentIndex',0,'mock',false) order by i)
 into points from generate_series(0,18) i;
 perform set_config('request.jwt.claim.sub',u::text,true);
 receipt:=public.verify_walk(sid,points);
 if receipt->>'status' is distinct from 'verified' or (receipt->>'awarded_cells')::integer is distinct from 1 then raise exception 'Expected verified, got %',receipt; end if;
 if not exists(select 1 from public.cell_owners where owner_id=u and cell_id='89fffffffffffff') then raise exception 'Neutral capture failed'; end if;
 select count(*) into count_before from public.contributions where user_id=u;
 perform public.verify_walk(sid,points);
 if(select count(*) from public.contributions where user_id=u)<>count_before then raise exception 'Replay double-awarded'; end if;
 board:=public.get_league();
 if exists(select 1 from jsonb_array_elements(board->'entries') x where x->>'id'=u::text) then raise exception 'Public delay leaked'; end if;
 update public.ownership_versions set created_at=now()-interval '91 minutes' where owner_id=u;
 board:=public.get_league();
 if not exists(select 1 from jsonb_array_elements(board->'entries') x where x->>'id'=u::text) then raise exception 'Delayed result missing'; end if;
 perform public.customize_territory('89fffffffffffff','Private export check','river');
 if jsonb_array_length(public.export_my_ranked_data()->'territory_styles')<>1 then raise exception 'Private style export missing'; end if;
 perform set_config('request.jwt.claim.sub',v::text,true);
 insert into public.player_blocks(user_id,blocked_id) values(v,u);
 board:=public.get_league();
 if exists(select 1 from jsonb_array_elements(board->'entries') x where x->>'id'=u::text) then raise exception 'Blocked player leaked'; end if;
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform public.delete_my_account();
 if exists(select 1 from auth.users where id=u) or exists(select 1 from public.activities where user_id=u)
  or exists(select 1 from public.contributions where user_id=u) or exists(select 1 from public.territory_styles where owner_id=u) or exists(select 1 from public.achievements where user_id=u) then raise exception 'Deletion did not cascade'; end if;
end $$;
rollback;
