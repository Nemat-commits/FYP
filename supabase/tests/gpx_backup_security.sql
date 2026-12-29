begin;
do $$ declare u uuid:=gen_random_uuid(); v uuid:=gen_random_uuid(); sid uuid:=gen_random_uuid(); n integer;
begin
 insert into auth.users(id,email) values(u,u::text||'@example.invalid'),(v,v::text||'@example.invalid');
 insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps)
 values(u,sid,'backup fixture',now()-interval '1 minute',now(),60,50,60);
 insert into public.gpx_backups(user_id,client_id,gpx_xml) values(u,sid,'<gpx/>');
 perform set_config('request.jwt.claim.sub',v::text,true);
 set local role authenticated;
 select count(*) into n from public.gpx_backups;
 if n<>0 then raise exception 'Cross-account GPX leaked'; end if;
 begin
  insert into public.gpx_backups(user_id,client_id,gpx_xml) values(u,sid,'attacker');
  raise exception 'Foreign write permitted';
 exception when insufficient_privilege then null; end;
 reset role;
 perform set_config('request.jwt.claim.sub',u::text,true);
 set local role authenticated;
 select count(*) into n from public.gpx_backups;
 if n<>1 then raise exception 'Owner cannot restore GPX'; end if;
 reset role;
 delete from auth.users where id=u;
 if exists(select 1 from public.gpx_backups where user_id=u) then raise exception 'Deletion retained route backup'; end if;
end $$;
rollback;
