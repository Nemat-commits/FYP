begin;
do $$
declare u uuid:=gen_random_uuid(); v uuid:=gen_random_uuid();
begin
 insert into auth.users(id,email) values(u,u::text||'@example.invalid'),(v,v::text||'@example.invalid');
 insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps)
 values(u,gen_random_uuid(),'RLS TEST',now(),now(),0,0,0),(v,gen_random_uuid(),'RLS TEST',now(),now(),0,0,0);
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('test.other_id',v::text,true);
end $$;
set local role authenticated;
do $$
declare affected integer;
begin
 if(select count(*) from public.activities where title='RLS TEST')<>1 then raise exception 'Cross-account read leaked'; end if;
 update public.profiles set nickname='ATTACK' where id=current_setting('test.other_id')::uuid;
 get diagnostics affected=row_count;
 if affected<>0 then raise exception 'Cross-account update succeeded'; end if;
 begin
  insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps)
  values(current_setting('test.other_id')::uuid,gen_random_uuid(),'RLS ATTACK',now(),now(),0,0,0);
  raise exception 'Cross-account insert succeeded';
 exception when insufficient_privilege then null;
 end;
 begin
  update public.verification_receipts set status='verified';
  raise exception 'Client wrote referee results';
 exception when insufficient_privilege then null;
 end;
 begin
  perform public.recompute_ownership();
  raise exception 'Client invoked privileged referee job';
 exception when insufficient_privilege then null;
 end;
end $$;
reset role;
rollback;
