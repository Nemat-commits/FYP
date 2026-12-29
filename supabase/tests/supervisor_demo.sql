-- Synthetic evidence is confined to this rolled-back regression, not shipped walks.
begin;
do $$ declare u uuid:=gen_random_uuid(); v uuid:=gen_random_uuid(); sid uuid:=gen_random_uuid(); t timestamptz:=now()-interval '4 minutes'; pts jsonb; r jsonb; n integer; board jsonb;
begin
 insert into auth.users(id,email) values(u,u::text||'@example.invalid'),(v,v::text||'@example.invalid');
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform public.join_demo();
 perform public.register_demo_cells('[{"cell_id":"89209a0859bffff","boundary":{"type":"Polygon","coordinates":[[[73.21845751222324,34.15927828447989],[73.21948408339844,34.15756883931069],[73.22182910450775,34.157440506930214],[73.22314767320061,34.15902160873639],[73.2221211783541,34.16073110121973],[73.2197760384811,34.16085944458326],[73.21845751222324,34.15927828447989]]]}}]');
 insert into public.demo_tickets values(u,sid,t);
 insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps) values(u,sid,'DEMO SQL FIXTURE',t,t+interval '2 minutes',120,120,160);
 -- Oscillation inside a genuine H3 cell: never creates a real saved-device walk.
 select jsonb_agg(jsonb_build_object('lat',34.1595,'lon',73.2205+(i%2)*0.0001,'timestampUtcMs',extract(epoch from(t+i*interval '10 seconds'))*1000,'elapsedRealtimeMs',100000+i*10000,'accuracy',5,'steps',i*12,'segmentIndex',0,'mock',false) order by i) into pts from generate_series(0,12) i;
 r:=public.verify_demo_walk(sid,pts);
 if r->>'status' is distinct from 'verified' or (r->>'awarded_cells')::int<>1 then raise exception 'Demo claim failed: %',r; end if;
 select count(*) into n from public.demo_contributions where user_id=u;
 perform public.verify_demo_walk(sid,pts);
 if n<>(select count(*) from public.demo_contributions where user_id=u) then raise exception 'Replay duplicated score'; end if;
 perform public.customize_demo('89209a0859bffff','Supervisor walk','river');
 perform set_config('request.jwt.claim.sub',v::text,true);
 perform public.join_demo();
 board:=public.get_demo_map(34.1595,73.2205);
 if board#>>'{features,0,properties,name}' is distinct from 'Supervisor walk' or board#>>'{features,0,properties,color}' is distinct from 'river' then raise exception 'Partner cannot see customized claim: %',board; end if;
 begin
 perform public.customize_demo('89209a0859bffff','Stolen name','forest');
 raise exception 'Non-owner customized claim';
 exception when raise_exception then if sqlerrm='Non-owner customized claim' then raise; end if; end;
 if exists(select 1 from public.contributions where user_id in(u,v)) or exists(select 1 from public.cell_owners where owner_id in(u,v)) then raise exception 'Demo leaked into competitive league'; end if;
 -- Ordinary clients must not register arbitrary geometries or write scores.
 set local role authenticated;
 if has_function_privilege('authenticated','public.register_demo_cells(jsonb)','EXECUTE') then raise exception 'Clients can forge canonical cells'; end if;
 select count(*) into n from public.demo_receipts;
 if n<>0 then raise exception 'Partner saw private receipt'; end if;
 reset role;
end $$;
rollback;
