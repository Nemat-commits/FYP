-- Pilot rules v1: moving minutes, 6/cell/day, 45/user/day, linear 7-day decay.
-- Reviewed H3 polygons are installed by an operator, NEVER inferred safe by code.
create table public.pilot_cells (
 cell_id text primary key check(cell_id ~ '^89[0-9a-f]{13}$'),
 boundary extensions.geometry(Polygon,4326) not null,
 name text not null default 'Abbottabad walking area',
 enabled boolean not null default false,
 reviewed_at timestamptz,
 check(not enabled or reviewed_at is not null)
);
create index pilot_cells_boundary on public.pilot_cells using gist(boundary);
create table public.walk_tickets (
 user_id uuid not null references public.profiles(id) on delete cascade,
 client_id uuid not null,
 issued_at timestamptz not null default now(),
 primary key(user_id,client_id)
);
create table public.contributions (
 id bigint generated always as identity primary key,
 user_id uuid not null references public.profiles(id) on delete cascade,
 client_id uuid not null,
 cell_id text not null references public.pilot_cells(cell_id),
 season integer not null,
 activity_at timestamptz not null,
 league_day date not null,
 minutes numeric not null check(minutes>0),
 accepted_at timestamptz not null default now()
);
create index contributions_lookup on public.contributions(season,cell_id,activity_at);
create index contributions_daily on public.contributions(user_id,league_day);
create table public.cell_owners (
 season integer not null,
 cell_id text not null references public.pilot_cells(cell_id),
 owner_id uuid references public.profiles(id) on delete set null,
 primary key(season,cell_id)
);
create table public.ownership_versions (
 id bigint generated always as identity primary key,
 season integer not null,
 cell_id text not null references public.pilot_cells(cell_id),
 owner_id uuid references public.profiles(id) on delete set null,
 created_at timestamptz not null default now()
);
create index ownership_delayed on public.ownership_versions(season,cell_id,created_at desc);
-- All internal referee tables are service-only, even though in the REST schema.
alter table public.pilot_cells enable row level security;
alter table public.walk_tickets enable row level security;
alter table public.contributions enable row level security;
alter table public.cell_owners enable row level security;
alter table public.ownership_versions enable row level security;
revoke all on public.pilot_cells,public.walk_tickets,public.contributions,public.cell_owners,public.ownership_versions from public,anon,authenticated;
grant all on public.pilot_cells,public.walk_tickets,public.contributions,public.cell_owners,public.ownership_versions to service_role;
grant usage,select on all sequences in schema public to service_role;

create function public.season_at(t timestamptz) returns integer language sql immutable set search_path='' as $$
 select floor(extract(epoch from (t-'2026-11-02 00:00:00+05'::timestamptz))/2419200)::integer;
$$;
revoke all on function public.season_at(timestamptz) from public,anon,authenticated;

create function public.begin_ranked_walk(p_client_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); t timestamptz;
begin
 if uid is null then raise exception 'Sign in first'; end if;
 if not exists(select 1 from public.profiles where id=uid and adult_confirmed and competition_opt_in) then
  raise exception 'Confirm adult eligibility and opt in to competition first';
 end if;
 if (select count(*) from public.walk_tickets where user_id=uid and issued_at>now()-interval '1 day')>=100 then
  raise exception 'Too many walk starts today';
 end if;
 insert into public.walk_tickets(user_id,client_id) values(uid,p_client_id) on conflict do nothing;
 select issued_at into t from public.walk_tickets where user_id=uid and client_id=p_client_id;
 return jsonb_build_object('issued_at',t,'rules_version',1);
end $$;

create function public.recompute_ownership() returns void
language plpgsql security definer set search_path='' as $$
declare c record; incumbent uuid; incumbent_score numeric; winner uuid; winning_score numeric;
begin
 perform pg_advisory_xact_lock(8472026);
 -- Retain prior season through its grace; never write its result into the new season.
 for c in select distinct season,cell_id from public.contributions where activity_at>now()-interval '36 days'
 union select season,cell_id from public.cell_owners where season>=public.season_at(now())-1 loop
  if c.season<public.season_at(now()) and now()>=('2026-11-02 00:00:00+05'::timestamptz+(c.season+1)*interval '28 days'+interval '1 day') then continue; end if;
  select owner_id into incumbent from public.cell_owners where season=c.season and cell_id=c.cell_id;
  select coalesce(sum(minutes*greatest(0,1-extract(epoch from(now()-activity_at))/604800)),0)
   into incumbent_score from public.contributions where season=c.season and cell_id=c.cell_id and user_id=incumbent and exists(select 1 from public.profiles p where p.id=incumbent and p.competition_opt_in);
  if incumbent_score<1 then incumbent:=null; end if;
  select user_id,sum(minutes*greatest(0,1-extract(epoch from(now()-activity_at))/604800)) as score
   into winner,winning_score from public.contributions where season=c.season and cell_id=c.cell_id and exists(select 1 from public.profiles p where p.id=user_id and p.competition_opt_in)
   group by user_id order by score desc,min(accepted_at),user_id limit 1;
  if incumbent is null then
   if coalesce(winning_score,0)<2 then winner:=null; end if;
  elsif winner=incumbent or coalesce(winning_score,0)<incumbent_score+greatest(2,incumbent_score*0.2) then winner:=incumbent;
  end if;
  if not exists(select 1 from public.cell_owners where season=c.season and cell_id=c.cell_id)
   or (select owner_id from public.cell_owners where season=c.season and cell_id=c.cell_id) is distinct from winner then
   insert into public.cell_owners values(c.season,c.cell_id,winner) on conflict(season,cell_id) do update set owner_id=excluded.owner_id;
   insert into public.ownership_versions(season,cell_id,owner_id) values(c.season,c.cell_id,winner);
  end if;
 end loop;
end $$;

create function public.verify_walk(p_client_id uuid,p_points jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); a public.activities; receipt public.verification_receipts;
 ticket timestamptz; pt jsonb; prev jsonb; lat float8; lon float8; stamp timestamptz;
 dt numeric; dm numeric; ds numeric; credit numeric; used numeric; per_cell numeric;
 cell text; day date; season_no integer; accepted numeric:=0; eligible numeric:=0;
 last_stamp timestamptz; last_elapsed numeric;
 rejected integer:=0; before_count integer; after_count integer; status_value text;
begin
 if uid is null then raise exception 'Sign in first'; end if;
 perform pg_advisory_xact_lock(8472026);
 select * into a from public.activities where user_id=uid and client_id=p_client_id;
 if not found then raise exception 'Save the private activity first'; end if;
 select * into receipt from public.verification_receipts where user_id=uid and client_id=p_client_id for update;
 if receipt.status<>'pending' then return to_jsonb(receipt); end if;
 select issued_at into ticket from public.walk_tickets where user_id=uid and client_id=p_client_id;
 if ticket is null or not exists(select 1 from public.profiles where id=uid and adult_confirmed and competition_opt_in) then
  update public.verification_receipts set status='rejected',reason='Fitness saved. No eligible server ticket or competition consent.',decided_at=now() where user_id=uid and client_id=p_client_id returning * into receipt;
  return to_jsonb(receipt);
 end if;
 if p_points is null or jsonb_typeof(p_points)<>'array' or jsonb_array_length(p_points)>20000 then raise exception 'Invalid evidence size'; end if;
 season_no:=public.season_at(ticket);
 if a.ended_at>now()+interval '2 minutes' or a.ended_at<now()-interval '24 hours'
 or abs(extract(epoch from(a.started_at-ticket)))>120
 or a.ended_at>ticket+interval '24 hours'
 or now()>('2026-11-02 00:00:00+05'::timestamptz+(season_no+1)*interval '28 days'+interval '1 day') then
  update public.verification_receipts set status='rejected',reason='Fitness saved. Ticket or offline upload window expired.',decided_at=now() where user_id=uid and client_id=p_client_id returning * into receipt;
  return to_jsonb(receipt);
 end if;
 select count(*) into before_count from public.cell_owners where owner_id=uid and season=season_no;
 for pt in select value from jsonb_array_elements(p_points) loop
  lat:=(pt->>'lat')::float8; lon:=(pt->>'lon')::float8;
  stamp:=to_timestamp((pt->>'timestampUtcMs')::numeric/1000);
  if last_stamp is not null and (stamp<=last_stamp or (pt->>'elapsedRealtimeMs')::numeric<=last_elapsed) then
   rejected:=rejected+1; prev:=null; continue;
  end if;
  last_stamp:=stamp;
  last_elapsed:=(pt->>'elapsedRealtimeMs')::numeric;
  if lat is null or lon is null or lat not between -90 and 90 or lon not between -180 and 180
   or coalesce((pt->>'accuracy')::numeric,1000)>25 or coalesce((pt->>'accuracy')::numeric,-1)<0
   or coalesce((pt->>'mock')::boolean,true) or (pt->>'elapsedRealtimeMs') is null or (pt->>'steps') is null or stamp is null or stamp<a.started_at or stamp>a.ended_at then
   rejected:=rejected+1; prev:=null; continue;
  end if;
  if prev is not null then
   dt:=((pt->>'elapsedRealtimeMs')::numeric-(prev->>'elapsedRealtimeMs')::numeric)/1000;
   ds:=(pt->>'steps')::numeric-(prev->>'steps')::numeric;
   dm:=extensions.st_distance(extensions.st_setsrid(extensions.st_makepoint(lon,lat),4326)::extensions.geography,
    extensions.st_setsrid(extensions.st_makepoint((prev->>'lon')::float8,(prev->>'lat')::float8),4326)::extensions.geography);
   if dt between 1 and 30 and abs(extract(epoch from(stamp-to_timestamp((prev->>'timestampUtcMs')::numeric/1000)))-dt)<=2
    and (pt->>'segmentIndex')=(prev->>'segmentIndex') and ds>0 and ds<=dt*3.5 and dm>=1.5 and dm<=dt*2.8 and dm<=ds*1.5
    and public.season_at(stamp)=season_no then
    -- No double count across overlapping sessions. Also no bridging unobserved cells.
    if not exists(select 1 from public.activities other join public.verification_receipts r using(user_id,client_id)
      where other.user_id=uid and other.client_id<>p_client_id and r.status in ('verified','partially_verified')
      and other.started_at<a.ended_at and other.ended_at>a.started_at) then
     select pc.cell_id into cell from public.pilot_cells pc where pc.enabled and
      extensions.st_covers(pc.boundary,extensions.st_setsrid(extensions.st_makepoint(lon,lat),4326)) and
      extensions.st_covers(pc.boundary,extensions.st_setsrid(extensions.st_makepoint((prev->>'lon')::float8,(prev->>'lat')::float8),4326))
      and not exists(select 1 from public.privacy_zones z where z.user_id=uid and
       (extensions.st_dwithin(extensions.st_setsrid(extensions.st_makepoint(z.longitude,z.latitude),4326)::extensions.geography,extensions.st_setsrid(extensions.st_makepoint(lon,lat),4326)::extensions.geography,z.radius_m+dm)
       )) order by pc.cell_id limit 1;
     if cell is not null then
      eligible:=eligible+dt/60;
      -- Split midnight windows conservatively: omit the crossing interval.
      day:=(stamp at time zone 'Asia/Karachi')::date;
      if day=(to_timestamp((prev->>'timestampUtcMs')::numeric/1000) at time zone 'Asia/Karachi')::date then
       select coalesce(sum(minutes),0),coalesce(sum(minutes) filter(where cell_id=cell),0) into used,per_cell
        from public.contributions where user_id=uid and league_day=day;
       credit:=least(dt/60,greatest(0,45-used),greatest(0,6-per_cell));
       if credit>0 then
        insert into public.contributions(user_id,client_id,cell_id,season,activity_at,league_day,minutes)
         values(uid,p_client_id,cell,season_no,stamp,day,credit);
        accepted:=accepted+credit;
       end if;
      end if;
     end if;
    end if;
   else rejected:=rejected+1;
   end if;
  end if;
  prev:=pt;
 end loop;
 perform public.recompute_ownership();
 select count(*) into after_count from public.cell_owners where owner_id=uid and season=season_no;
 status_value:=case when accepted=0 then 'rejected' when rejected>0 or accepted<eligible then 'partially_verified' else 'verified' end;
 update public.verification_receipts set status=status_value,
  reason=case when accepted=0 then 'Fitness saved. No ranked minutes: outside reviewed cells, privacy exclusion, cap, overlapping walk or insufficient movement evidence.'
   else round(accepted,2)::text||' ranked minutes accepted under rules v1. Daily caps: 6 per cell, 45 total. Public changes delayed at least 30 minutes.' end,
  awarded_cells=greatest(0,after_count-before_count),decided_at=now()
  where user_id=uid and client_id=p_client_id returning * into receipt;
 return to_jsonb(receipt);
end $$;

create function public.get_pilot_map() returns jsonb language sql stable security definer set search_path='' as $$
 with latest as (select distinct on(cell_id) cell_id,owner_id from public.ownership_versions
 where season=public.season_at(now()) and created_at<=now()-interval '30 minutes' order by cell_id,created_at desc,id desc)
 select jsonb_build_object('type','FeatureCollection','features',coalesce(jsonb_agg(jsonb_build_object(
 'type','Feature','geometry',extensions.st_asgeojson(p.boundary)::jsonb,'properties',jsonb_build_object(
 'cell_id',p.cell_id,'name',p.name,'owned',l.owner_id is not null,'mine',l.owner_id=auth.uid()))),'[]'::jsonb))
 from public.pilot_cells p left join (select latest.* from latest join public.profiles pr on pr.id=latest.owner_id where pr.competition_opt_in) l using(cell_id) where p.enabled
 and (l.owner_id is null or not exists(select 1 from public.player_blocks b where (b.user_id=auth.uid() and b.blocked_id=l.owner_id) or(b.blocked_id=auth.uid() and b.user_id=l.owner_id)));
$$;
create function public.get_league(p_previous boolean default false) returns jsonb language sql stable security definer set search_path='' as $$
 with latest as (select distinct on(cell_id) cell_id,owner_id from public.ownership_versions
 where season=public.season_at(now())-case when p_previous then 1 else 0 end and created_at<=now()-interval '30 minutes'
 order by cell_id,created_at desc,id desc), board as (
 select p.id,p.nickname,count(*) as cells from latest l join public.profiles p on p.id=l.owner_id
 where p.competition_opt_in and not exists(select 1 from public.player_blocks b where
 (b.user_id=auth.uid() and b.blocked_id=p.id) or(b.blocked_id=auth.uid() and b.user_id=p.id)) group by p.id,p.nickname)
 select jsonb_build_object('season',public.season_at(now())-case when p_previous then 1 else 0 end,
 'reviewed_cells',(select count(*) from public.pilot_cells where enabled),
 'entries',coalesce((select jsonb_agg(to_jsonb(x)) from(select * from board order by cells desc,id limit 100) x),'[]'::jsonb),
 'weekly',coalesce((select jsonb_agg(to_jsonb(w)) from (
 select p.id,p.nickname,round(sum(c.minutes),1) as minutes from public.contributions c join public.profiles p on p.id=c.user_id
 where c.league_day>=date_trunc('week',now() at time zone 'Asia/Karachi')::date and c.accepted_at<=now()-interval '30 minutes'
 and p.competition_opt_in and not exists(select 1 from public.player_blocks b where (b.user_id=auth.uid() and b.blocked_id=p.id) or(b.blocked_id=auth.uid() and b.user_id=p.id))
 group by p.id,p.nickname order by minutes desc,p.id limit 100) w),'[]'::jsonb));
$$;
revoke all on function public.recompute_ownership(),public.verify_walk(uuid,jsonb),public.begin_ranked_walk(uuid),public.get_pilot_map(),public.get_league(boolean) from public,anon,authenticated;
grant execute on function public.verify_walk(uuid,jsonb),public.begin_ranked_walk(uuid),public.get_pilot_map(),public.get_league(boolean) to authenticated;
grant execute on function public.recompute_ownership() to service_role;
select cron.schedule('terrastep-hourly-decay','0 * * * *','select public.recompute_ownership()');
