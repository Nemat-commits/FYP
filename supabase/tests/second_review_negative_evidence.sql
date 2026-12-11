-- Isolated synthetic users/evidence; no real account identifiers. Run whole file.
begin;
do $$
declare u uuid; sid uuid; mode text; points jsonb; r jsonb;
 t timestamptz:=now()-interval '10 minutes';
 cases text[]:=array['zero_steps','mock','poor_accuracy','backwards_clock','segment_breaks','outside_pilot','no_ticket','no_consent','private_zone','empty'];
begin
 insert into public.pilot_cells(cell_id,boundary,enabled,reviewed_at)
 values('89ddddddddddddd',extensions.st_geomfromtext('POLYGON((73.21 34.15,73.24 34.15,73.24 34.18,73.21 34.18,73.21 34.15))',4326),true,now());
 foreach mode in array cases loop
  u:=gen_random_uuid();sid:=gen_random_uuid();
  insert into auth.users(id,email) values(u,u::text||'@example.invalid');
  update public.profiles set adult_confirmed=true,competition_opt_in=(mode<>'no_consent') where id=u;
  if mode<>'no_ticket' then insert into public.walk_tickets(user_id,client_id,issued_at) values(u,sid,t); end if;
  insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps)
  values(u,sid,'SECOND REVIEW NEGATIVE',t,t+interval '60 seconds',60,45,72);
  if mode='private_zone' then insert into public.privacy_zones(user_id,latitude,longitude,radius_m) values(u,34.16,73.22,5000); end if;
  select jsonb_agg(jsonb_build_object(
   'lat',case when mode='outside_pilot' then 35.0 else 34.16 end,'lon',73.22+i*0.00008,
   'timestampUtcMs',extract(epoch from(t+i*interval '10 seconds'))*1000,
   'elapsedRealtimeMs',case when mode='backwards_clock' then 200000-i*10000 else 100000+i*10000 end,
   'accuracy',case when mode='poor_accuracy' then 100 else 5 end,
   'steps',case when mode='zero_steps' then 0 else i*12 end,
   'segmentIndex',case when mode='segment_breaks' then i else 0 end,'mock',mode='mock') order by i)
  into points from generate_series(0,6) i;
  if mode='empty' then points:='[]'::jsonb; end if;
  perform set_config('request.jwt.claim.sub',u::text,true);
  r:=public.verify_walk(sid,points);
  if r->>'status' is distinct from 'rejected' or (r->>'awarded_cells')::integer is distinct from 0
   or exists(select 1 from public.contributions where user_id=u) then
   raise exception 'Unsafe evidence accepted for %: %',mode,r;
  end if;
  if not exists(select 1 from public.activities where user_id=u and client_id=sid) then raise exception 'Private fitness lost for %',mode; end if;
  if public.verify_walk(sid,points) is distinct from r then raise exception 'Rejected receipt replay changed for %',mode; end if;
 end loop;
end $$;
rollback;
