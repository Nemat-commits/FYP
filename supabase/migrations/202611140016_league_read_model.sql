-- Add public *bucket* metadata, measured cell area and active-day tie-breaking.
-- Never expose individual activity timestamps or raw coordinates here.
create or replace function public.get_league(p_previous boolean default false) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare uid uuid:=auth.uid(); s integer:=public.season_at(now())-case when p_previous then 1 else 0 end;
 starts timestamptz; ends timestamptz; cutoff timestamptz:=date_trunc('hour',now()-interval '30 minutes');
 week_start date; week_end date; result jsonb;
begin
 if uid is null then raise exception 'Sign in first'; end if;
 starts:='2026-11-02 00:00:00+05'::timestamptz+s*interval '28 days'; ends:=starts+interval '28 days';
 week_start:=date_trunc('week',least(now(),ends-interval '1 microsecond') at time zone 'Asia/Karachi')::date;
 week_end:=(least(now(),ends-interval '1 microsecond') at time zone 'Asia/Karachi')::date;
 with latest as(select distinct on(cell_id) cell_id,owner_id from public.ownership_versions where season=s and created_at<=cutoff order by cell_id,created_at desc,id desc),
 eligible as(select p.id,p.nickname,p.avatar from public.profiles p where p.competition_opt_in and not p.suspended and not exists(
 select 1 from public.player_blocks b where(b.user_id=uid and b.blocked_id=p.id) or(b.blocked_id=uid and b.user_id=p.id))),
 board as(select p.id,p.nickname,p.avatar,count(*) as cells,round((sum(extensions.st_area(pc.boundary::extensions.geography))/1000000)::numeric,6) as area_km2
 from latest l join eligible p on p.id=l.owner_id join public.pilot_cells pc on pc.cell_id=l.cell_id and pc.enabled and pc.reviewed_at is not null group by p.id,p.nickname,p.avatar),
 weekly_board as(select p.id,p.nickname,p.avatar,round(sum(c.minutes),1) as minutes,count(distinct c.league_day) as active_days
 from public.contributions c join eligible p on p.id=c.user_id join public.pilot_cells pc on pc.cell_id=c.cell_id and pc.enabled and pc.reviewed_at is not null
 where c.season=s and c.league_day between week_start and week_end and c.accepted_at<=cutoff group by p.id,p.nickname,p.avatar)
 select jsonb_build_object('season',s,'season_start',starts,'season_end',ends,'as_of',cutoff,'week_start',week_start,'week_end',week_end,
 'reviewed_cells',(select count(*) from public.pilot_cells where enabled and reviewed_at is not null),
 'entries',coalesce((select jsonb_agg(to_jsonb(x)) from(select * from board order by area_km2 desc,cells desc,id limit 100)x),'[]'::jsonb),
 'weekly',coalesce((select jsonb_agg(to_jsonb(x)) from(select * from weekly_board order by minutes desc,active_days desc,id limit 100)x),'[]'::jsonb)) into result;
 return result;
end $$;
