-- Explicit replacement definitions: no pg_get_functiondef string surgery.
-- Keep global consistency serialization for now, but fail fast on contention.
create index if not exists territory_styles_lookup on public.territory_styles(season,cell_id,owner_id,created_at desc,id desc);
create index if not exists activities_user_received on public.activities(user_id,received_at desc);
create index if not exists activities_user_window on public.activities(user_id,started_at,ended_at);
create index if not exists player_reports_reporter_time on public.player_reports(reporter_id,created_at desc);
create index if not exists walk_tickets_user_issued on public.walk_tickets(user_id,issued_at desc);
create index if not exists player_blocks_reverse on public.player_blocks(blocked_id,user_id);
create index if not exists privacy_zones_user on public.privacy_zones(user_id);

create or replace function public.verify_walk(p_client_id uuid,p_points jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 uid uuid:=auth.uid(); a public.activities; receipt public.verification_receipts; ticket timestamptz;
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
 select * into receipt from public.verification_receipts where user_id=uid and client_id=p_client_id;
 if receipt.status<>'pending' then return to_jsonb(receipt); end if;
 if p_points is null or jsonb_typeof(p_points)<>'array' then invalid_reason:='Evidence must be a point array.';
 elsif jsonb_array_length(p_points)>20000 or octet_length(p_points::text)>6000000 then invalid_reason:='Evidence exceeds the pilot review size limit.';
 end if;
 if not pg_try_advisory_xact_lock(8472026) then raise exception 'Referee busy. Your walk is saved; retry shortly.' using errcode='55P03'; end if;
 select * into receipt from public.verification_receipts where user_id=uid and client_id=p_client_id for update;
 if receipt.status<>'pending' then return to_jsonb(receipt); end if;
 select issued_at into ticket from public.walk_tickets where user_id=uid and client_id=p_client_id;
 if ticket is null or not exists(select 1 from public.profiles where id=uid and adult_confirmed and competition_opt_in and not suspended) then
  invalid_reason:='No eligible server ticket or competition consent.';
 elsif invalid_reason is null then
  season_no:=public.season_at(ticket);
  if a.ended_at>now()+interval '2 minutes' or a.ended_at<now()-interval '24 hours'
   or abs(extract(epoch from(a.started_at-ticket)))>120 or a.ended_at>ticket+interval '24 hours'
   or now()>('2026-11-02 00:00:00+05'::timestamptz+(season_no+1)*interval '28 days'+interval '1 day') then
   invalid_reason:='Ticket or offline upload window expired. Check automatic date/time on your phone.';
  end if;
 end if;
 if invalid_reason is not null then
  update public.verification_receipts set status='rejected',reason='Fitness saved. '||invalid_reason,decided_at=now()
   where user_id=uid and client_id=p_client_id returning * into receipt;
  return to_jsonb(receipt);
 end if;
 -- One query per session instead of repeating it for every point.
 select exists(select 1 from public.activities other join public.verification_receipts r using(user_id,client_id)
  where other.user_id=uid and other.client_id<>p_client_id and r.status in('verified','partially_verified')
  and other.started_at<a.ended_at and other.ended_at>a.started_at) into overlapping;
 select coalesce(array_agg(cell_id),array[]::text[]) into before_cells from public.cell_owners where owner_id=uid and season=season_no;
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
    select pc.cell_id into cell from public.pilot_cells pc where pc.enabled and pc.reviewed_at is not null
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
      if piece_seconds>0 and public.season_at(least(piece_end,((day+1)::timestamp at time zone 'Asia/Karachi')-interval '1 microsecond'))=season_no then
       eligible:=eligible+trunc(piece_seconds/60,6);
       select coalesce(sum(minutes),0),coalesce(sum(minutes) filter(where cell_id=cell),0) into used,per_cell from public.contributions where user_id=uid and league_day=day;
       credit:=least(trunc(piece_seconds/60,6),greatest(0,45-used),greatest(0,6-per_cell),trunc(greatest(0,a.active_seconds::numeric/60-accepted),6));
       if credit>0 then
        insert into public.contributions(user_id,client_id,cell_id,season,activity_at,league_day,minutes)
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
 perform public.recompute_ownership();
 update public.verification_receipts set status=case when accepted=0 then 'rejected' when rejected>0 or accepted<eligible then 'partially_verified' else 'verified' end,
 reason=case when accepted=0 then 'Fitness saved. No ranked minutes: outside reviewed cells, privacy exclusion, cap, overlapping walk or insufficient movement evidence.'
 else round(accepted,2)::text||' ranked minutes accepted under rules v1. Public changes delayed at least 30 minutes.' end,
 awarded_cells=(select count(*) from public.cell_owners where owner_id=uid and season=season_no and not(cell_id=any(before_cells))),decided_at=now()
 where user_id=uid and client_id=p_client_id returning * into receipt;
 return to_jsonb(receipt);
end $$;

create or replace function public.get_pilot_map() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare uid uuid:=auth.uid(); result jsonb;
begin
 if uid is null then raise exception 'Sign in first'; end if;
 with latest as(select distinct on(cell_id) cell_id,owner_id from public.ownership_versions
  where season=public.season_at(now()) and created_at<=date_trunc('hour',now()-interval '30 minutes') order by cell_id,created_at desc,id desc),
 visible as(select latest.* from latest join public.profiles pr on pr.id=latest.owner_id where pr.competition_opt_in and not pr.suspended),
 cells as(select p.*,l.owner_id,exists(select 1 from public.player_blocks b where(b.user_id=uid and b.blocked_id=l.owner_id) or(b.blocked_id=uid and b.user_id=l.owner_id)) as blocked
 from public.pilot_cells p left join visible l using(cell_id) where p.enabled and p.reviewed_at is not null)
 select jsonb_build_object('type','FeatureCollection','features',coalesce(jsonb_agg(jsonb_build_object('type','Feature','geometry',extensions.st_asgeojson(p.boundary)::jsonb,
 'properties',jsonb_build_object('cell_id',p.cell_id,'name',case when p.blocked then p.name else coalesce(st.name,p.name) end,
 'color',case when p.blocked then 'neutral' else coalesce(st.color,'forest') end,'owned',p.owner_id is not null,'mine',coalesce(p.owner_id=uid,false)))),'[]'::jsonb)) into result
 from cells p left join lateral(select name,color from public.territory_styles ts where not p.blocked and ts.cell_id=p.cell_id
 and ts.season=public.season_at(now()) and ts.owner_id=p.owner_id and ts.created_at<=date_trunc('hour',now()-interval '30 minutes') order by ts.created_at desc,ts.id desc limit 1) st on true;
 return result;
end $$;

-- Adding/enlarging/moving an exclusion withdraws this user's intersecting
-- contributions and scrubs their published identities/styles, including history.
-- No restoration of old credit when the zone is later removed.
create function public.apply_privacy_zone() returns trigger language plpgsql security definer set search_path='' as $$
begin
 perform pg_advisory_xact_lock(8472026);
 delete from public.contributions c using public.pilot_cells pc where c.user_id=new.user_id and c.cell_id=pc.cell_id and extensions.st_dwithin(pc.boundary::extensions.geography,extensions.st_setsrid(extensions.st_makepoint(new.longitude,new.latitude),4326)::extensions.geography,new.radius_m);
 update public.ownership_versions ov set owner_id=null from public.pilot_cells pc where ov.owner_id=new.user_id and ov.cell_id=pc.cell_id and extensions.st_dwithin(pc.boundary::extensions.geography,extensions.st_setsrid(extensions.st_makepoint(new.longitude,new.latitude),4326)::extensions.geography,new.radius_m);
 delete from public.territory_styles ts using public.pilot_cells pc where ts.owner_id=new.user_id and ts.cell_id=pc.cell_id and extensions.st_dwithin(pc.boundary::extensions.geography,extensions.st_setsrid(extensions.st_makepoint(new.longitude,new.latitude),4326)::extensions.geography,new.radius_m);
 update public.cell_owners co set owner_id=null from public.pilot_cells pc where co.owner_id=new.user_id and co.cell_id=pc.cell_id and extensions.st_dwithin(pc.boundary::extensions.geography,extensions.st_setsrid(extensions.st_makepoint(new.longitude,new.latitude),4326)::extensions.geography,new.radius_m);
 perform public.recompute_ownership();
 return new;
end $$;
revoke all on function public.apply_privacy_zone() from public,anon,authenticated;
create trigger privacy_zone_withdrawal after insert or update on public.privacy_zones for each row execute function public.apply_privacy_zone();
-- CREATE OR REPLACE retains restricted grants of the existing RPCs.
