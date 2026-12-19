-- Isolated real-evidence demonstration. Never enables reviewed pilot cells.
create table public.demo_members(user_id uuid primary key references public.profiles(id) on delete cascade);
create table public.demo_cells(cell_id text primary key check(cell_id ~ '^89[0-9a-f]{13}$'),boundary extensions.geometry(Polygon,4326) not null,enabled boolean not null default true);
create index demo_cells_geom on public.demo_cells using gist(boundary);
create table public.demo_tickets(user_id uuid references public.profiles(id) on delete cascade,client_id uuid,issued_at timestamptz not null default now(),primary key(user_id,client_id));
create table public.demo_receipts(like public.verification_receipts including defaults including constraints including indexes);
alter table public.demo_receipts add foreign key(user_id,client_id) references public.activities(user_id,client_id) on delete cascade;
create table public.demo_contributions(like public.contributions including defaults including identity including constraints including indexes);
alter table public.demo_contributions add foreign key(user_id) references public.profiles(id) on delete cascade;
alter table public.demo_contributions add foreign key(cell_id) references public.demo_cells(cell_id);
create table public.demo_owners(season integer not null default 0,cell_id text primary key references public.demo_cells(cell_id),owner_id uuid references public.profiles(id) on delete cascade,name text not null default 'Test territory',color text not null default 'forest');
do $$ declare t text; begin
 foreach t in array array['demo_members','demo_cells','demo_tickets','demo_receipts','demo_contributions','demo_owners'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on public.%I from public,anon,authenticated',t);
 end loop;
end $$;
grant select on public.demo_members to service_role;
create function public.join_demo() returns void language plpgsql security definer set search_path='' as $$ begin
 if auth.uid() is null then raise exception 'Sign in first'; end if;
 insert into public.demo_members values(auth.uid()) on conflict do nothing;
end $$;
create function public.begin_demo_walk(p_client_id uuid) returns jsonb language plpgsql security definer set search_path='' as $$ declare t timestamptz; begin
 if not exists(select 1 from public.demo_members where user_id=auth.uid()) then raise exception 'Enable test mode first'; end if;
 insert into public.demo_tickets(user_id,client_id) values(auth.uid(),p_client_id) on conflict do nothing;
 select issued_at into t from public.demo_tickets where user_id=auth.uid() and client_id=p_client_id;
 return jsonb_build_object('issued_at',t);
end $$;
create function public.register_demo_cells(p_cells jsonb) returns void language plpgsql security definer set search_path='' as $$ declare c jsonb; begin
 if jsonb_typeof(p_cells)<>'array' or jsonb_array_length(p_cells)>256 then raise exception 'Invalid cells'; end if;
 for c in select value from jsonb_array_elements(p_cells) loop
 insert into public.demo_cells(cell_id,boundary) values(c->>'cell_id',extensions.st_setsrid(extensions.st_geomfromgeojson((c->'boundary')::text),4326)) on conflict do nothing;
 end loop;
end $$;
create function public.recompute_demo_ownership() returns void language plpgsql security definer set search_path='' as $$ declare c record; w uuid; score numeric; begin
 perform pg_advisory_xact_lock(8472026);
 for c in select distinct cell_id from public.demo_contributions loop
 select user_id,sum(minutes) into w,score from public.demo_contributions where cell_id=c.cell_id group by user_id order by sum(minutes) desc,min(accepted_at),user_id limit 1;
 if score>=1 then
 insert into public.demo_owners(cell_id,owner_id) values(c.cell_id,w) on conflict(cell_id) do update set owner_id=excluded.owner_id,name='Test territory',color='forest' where public.demo_owners.owner_id is distinct from excluded.owner_id;
 end if;
 end loop;
end $$;
create or replace function public.verify_demo_walk(p_client_id uuid,p_points jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 uid uuid:=auth.uid(); a public.activities; receipt public.demo_receipts; ticket timestamptz;
 pt jsonb; prev jsonb; lat float8; lon float8; stamp timestamptz; last_stamp timestamptz;
 last_elapsed numeric; dt numeric; ds numeric; dm numeric; used numeric; per_cell numeric;
 credit numeric; accepted numeric:=0; eligible numeric:=0; rejected integer:=0;
 season_no integer; cell text; day date; before_cells text[]; point_start timestamptz;
 piece_end timestamptz; piece_seconds numeric; overlapping boolean; invalid_reason text;
begin
 if uid is null then raise exception 'Sign in first'; end if;
 -- Do cheap ownership/admission/shape checks before acquiring the shared lock.
 select * into a from public.activities where user_id=uid and client_id=p_client_id;
 if not found then raise exception 'Save the private activity first'; end if;
 insert into public.demo_receipts(user_id,client_id,status,reason) values(uid,p_client_id,'pending','Test verification pending') on conflict do nothing;
 select * into receipt from public.demo_receipts where user_id=uid and client_id=p_client_id;
 if receipt.status<>'pending' then return to_jsonb(receipt); end if;
 if p_points is null or jsonb_typeof(p_points)<>'array' then invalid_reason:='Evidence must be a point array.';
 elsif jsonb_array_length(p_points)>20000 or octet_length(p_points::text)>6000000 then invalid_reason:='Evidence exceeds the pilot review size limit.';
 end if;
 if not pg_try_advisory_xact_lock(8472026) then raise exception 'Referee busy. Your walk is saved; retry shortly.' using errcode='55P03'; end if;
 select * into receipt from public.demo_receipts where user_id=uid and client_id=p_client_id for update;
 if receipt.status<>'pending' then return to_jsonb(receipt); end if;
 select issued_at into ticket from public.demo_tickets where user_id=uid and client_id=p_client_id;
 if ticket is null or not exists(select 1 from public.profiles where id=uid and not suspended and exists(select 1 from public.demo_members m where m.user_id=uid)) then
  invalid_reason:='No eligible server ticket or test-mode membership.';
 elsif invalid_reason is null then
  season_no:=0;
  if a.ended_at>now()+interval '2 minutes' or a.ended_at<now()-interval '24 hours'
   or abs(extract(epoch from(a.started_at-ticket)))>120 or a.ended_at>ticket+interval '24 hours' then
   invalid_reason:='Ticket or offline upload window expired. Check automatic date/time on your phone.';
  end if;
 end if;
 if invalid_reason is not null then
  update public.demo_receipts set status='rejected',reason='Fitness saved. '||invalid_reason,decided_at=now()
   where user_id=uid and client_id=p_client_id returning * into receipt;
  return to_jsonb(receipt);
 end if;
 -- One query per session instead of repeating it for every point.
 select exists(select 1 from public.activities other join public.demo_receipts r using(user_id,client_id)
  where other.user_id=uid and other.client_id<>p_client_id and r.status in('verified','partially_verified')
  and other.started_at<a.ended_at and other.ended_at>a.started_at) into overlapping;
 select coalesce(array_agg(cell_id),array[]::text[]) into before_cells from public.demo_owners where owner_id=uid and season=season_no;
 if not overlapping then
 for pt in select value from jsonb_array_elements(p_points) loop
  -- JSON type/range validation precedes casts. Missing or malformed evidence
  -- breaks continuity and yields a final receipt, not an endless sync exception.
  if jsonb_typeof(pt)<>'object' or not (pt ?& array['lat','lon','timestampUtcMs','elapsedRealtimeMs','accuracy','steps','segmentIndex','mock'])
   or jsonb_typeof(pt->'lat')<>'number' or jsonb_typeof(pt->'lon')<>'number'
   or jsonb_typeof(pt->'timestampUtcMs')<>'number' or jsonb_typeof(pt->'elapsedRealtimeMs')<>'number'
   or jsonb_typeof(pt->'accuracy')<>'number' or jsonb_typeof(pt->'steps')<>'number'
   or jsonb_typeof(pt->'segmentIndex')<>'number' or jsonb_typeof(pt->'mock')<>'boolean' then
   rejected:=rejected+1; prev:=null; continue;
  end if;
  if (pt->>'lat')::numeric not between -90 and 90 or (pt->>'lon')::numeric not between -180 and 180
   or (pt->>'timestampUtcMs')::numeric not between extract(epoch from a.started_at)*1000 and extract(epoch from a.ended_at)*1000
   or (pt->>'elapsedRealtimeMs')::numeric not between 0 and 10000000000000
   or (pt->>'steps')::numeric not between 0 and a.measured_steps
   or (pt->>'segmentIndex')::numeric not between 0 and 20000 then
   rejected:=rejected+1; prev:=null; continue;
  end if;
  lat:=(pt->>'lat')::float8;lon:=(pt->>'lon')::float8;stamp:=to_timestamp((pt->>'timestampUtcMs')::numeric/1000);
  if last_stamp is not null and(stamp<=last_stamp or(pt->>'elapsedRealtimeMs')::numeric<=last_elapsed) then
   rejected:=rejected+1;prev:=null;continue;
  end if;
  last_stamp:=greatest(last_stamp,stamp);last_elapsed:=greatest(last_elapsed,(pt->>'elapsedRealtimeMs')::numeric);
  if (pt->>'accuracy')::numeric not between 0 and 25 or (pt->>'mock')::boolean then
   rejected:=rejected+1;prev:=null;continue;
  end if;
  if prev is not null then
   dt:=((pt->>'elapsedRealtimeMs')::numeric-(prev->>'elapsedRealtimeMs')::numeric)/1000;
   ds:=(pt->>'steps')::numeric-(prev->>'steps')::numeric;
   dm:=extensions.st_distance(extensions.st_setsrid(extensions.st_makepoint(lon,lat),4326)::extensions.geography,
    extensions.st_setsrid(extensions.st_makepoint((prev->>'lon')::float8,(prev->>'lat')::float8),4326)::extensions.geography);
   if dt between 1 and 30 and abs(extract(epoch from(stamp-to_timestamp((prev->>'timestampUtcMs')::numeric/1000)))-dt)<=2
    and(pt->>'segmentIndex')=(prev->>'segmentIndex') and ds>0 and ds<=dt*3.5 and dm>=1.5 and dm<=dt*2.8 and dm<=ds*1.5 then
    select pc.cell_id into cell from public.demo_cells pc where pc.enabled
     and extensions.st_covers(pc.boundary,extensions.st_setsrid(extensions.st_makepoint(lon,lat),4326))
     and extensions.st_covers(pc.boundary,extensions.st_setsrid(extensions.st_makepoint((prev->>'lon')::float8,(prev->>'lat')::float8),4326))
     and not exists(select 1 from public.privacy_zones z where z.user_id=uid and
      extensions.st_dwithin(pc.boundary::extensions.geography,extensions.st_setsrid(extensions.st_makepoint(z.longitude,z.latitude),4326)::extensions.geography,z.radius_m))
     order by pc.cell_id limit 1;
    if cell is not null then
     point_start:=to_timestamp((prev->>'timestampUtcMs')::numeric/1000);
     for day in select d from(select(point_start at time zone 'Asia/Karachi')::date d union select(stamp at time zone 'Asia/Karachi')::date) days order by d loop
      piece_end:=least(stamp,((day+1)::timestamp at time zone 'Asia/Karachi'));
      piece_seconds:=dt*extract(epoch from(piece_end-greatest(point_start,(day::timestamp at time zone 'Asia/Karachi'))))/nullif(extract(epoch from(stamp-point_start)),0);
      if piece_seconds>0 then
       eligible:=eligible+trunc(piece_seconds/60,6);
       select coalesce(sum(minutes),0),coalesce(sum(minutes) filter(where cell_id=cell),0) into used,per_cell from public.demo_contributions where user_id=uid and league_day=day;
       credit:=least(trunc(piece_seconds/60,6),greatest(0,45-used),greatest(0,6-per_cell),trunc(greatest(0,a.active_seconds::numeric/60-accepted),6));
       if credit>0 then
        insert into public.demo_contributions(user_id,client_id,cell_id,season,activity_at,league_day,minutes)
        values(uid,p_client_id,cell,season_no,least(piece_end,((day+1)::timestamp at time zone 'Asia/Karachi')-interval '1 microsecond'),day,credit);
        accepted:=accepted+credit;
       end if;
      elsif piece_seconds>0 then rejected:=rejected+1;
      end if;
     end loop;
    end if;
   else rejected:=rejected+1;
   end if;
  end if;
  prev:=pt;
 end loop;
 end if;
 perform public.recompute_demo_ownership();
 update public.demo_receipts set status=case when accepted=0 then 'rejected' when rejected>0 or accepted<eligible then 'partially_verified' else 'verified' end,
 reason=case when accepted=0 then 'Fitness saved. No test minutes: outside test cells, privacy exclusion, cap, overlapping walk or insufficient movement evidence.'
 else round(accepted,2)::text||' test minutes accepted under rules v1. Test claims are visible immediately to signed-in test participants.' end,
 awarded_cells=(select count(*) from public.demo_owners where owner_id=uid and season=season_no and not(cell_id=any(before_cells))),decided_at=now()
 where user_id=uid and client_id=p_client_id returning * into receipt;
 return to_jsonb(receipt);
end $$;

create function public.get_demo_map(p_lat double precision,p_lon double precision) returns jsonb language plpgsql stable security definer set search_path='' as $$ declare result jsonb; begin
 if not exists(select 1 from public.demo_members where user_id=auth.uid()) then raise exception 'Enable test mode'; end if;
 if p_lat not between -90 and 90 or p_lon not between -180 and 180 then raise exception 'Invalid location'; end if;
 select jsonb_build_object('type','FeatureCollection','features',coalesce(jsonb_agg(f),'[]'::jsonb)) into result from (
 select jsonb_build_object('type','Feature','geometry',extensions.st_asgeojson(c.boundary)::jsonb,'properties',jsonb_build_object('cell_id',c.cell_id,'owned',true,'mine',o.owner_id=auth.uid(),'name',case when b.blocked then 'Test territory' else o.name end,'color',case when b.blocked then 'neutral' else o.color end,'test',true)) f
 from public.demo_owners o join public.demo_cells c using(cell_id)
 cross join lateral(select exists(select 1 from public.player_blocks where(user_id=auth.uid() and blocked_id=o.owner_id) or(blocked_id=auth.uid() and user_id=o.owner_id)) blocked) b
 where extensions.st_dwithin(c.boundary::extensions.geography,extensions.st_setsrid(extensions.st_makepoint(p_lon,p_lat),4326)::extensions.geography,5000)
 and not exists(select 1 from public.privacy_zones z where z.user_id=o.owner_id and extensions.st_dwithin(c.boundary::extensions.geography,extensions.st_setsrid(extensions.st_makepoint(z.longitude,z.latitude),4326)::extensions.geography,z.radius_m))
 order by c.cell_id limit 500) features;
 return result;
end $$;
create function public.customize_demo(p_cell_id text,p_name text,p_color text) returns void language plpgsql security definer set search_path='' as $$ begin
 if char_length(trim(p_name)) not between 2 and 32 or p_color not in('forest','river','sunrise') then raise exception 'Choose a 2–32 character name and supported colour'; end if;
 update public.demo_owners set name=trim(p_name),color=p_color where cell_id=p_cell_id and owner_id=auth.uid();
 if not found then raise exception 'Only the current owner can customize'; end if;
end $$;
revoke all on function public.join_demo(),public.begin_demo_walk(uuid),public.register_demo_cells(jsonb),public.recompute_demo_ownership(),public.verify_demo_walk(uuid,jsonb),public.get_demo_map(double precision,double precision),public.customize_demo(text,text,text) from public,anon,authenticated;
grant execute on function public.join_demo(),public.begin_demo_walk(uuid),public.verify_demo_walk(uuid,jsonb),public.get_demo_map(double precision,double precision),public.customize_demo(text,text,text) to authenticated;
grant execute on function public.register_demo_cells(jsonb) to service_role;
grant select on public.demo_receipts to authenticated;
create policy own_demo_receipts on public.demo_receipts for select to authenticated using(user_id=auth.uid());
