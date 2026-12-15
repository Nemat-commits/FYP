-- Full function definition supersedes historical string patches.
create or replace function public.recompute_ownership() returns void
language plpgsql security definer set search_path='' as $$
declare c record; incumbent uuid; incumbent_score numeric; winner uuid; winning_score numeric; evaluated_at timestamptz;
begin
 perform pg_advisory_xact_lock(8472026);
 -- Retain prior season through its grace; never write its result into the new season.
 for c in select distinct season,cell_id from public.contributions where activity_at>now()-interval '36 days'
 union select season,cell_id from public.cell_owners where season>=public.season_at(now())-1 loop
  -- Cron may run late or miss the grace-boundary tick. Always evaluate at
  -- the exact terminal instant, never freeze the preceding hourly result.
  evaluated_at:=least(now(),'2026-11-02 00:00:00+05'::timestamptz+(c.season+1)*interval '28 days'+interval '1 day');
  if not exists(select 1 from public.pilot_cells where cell_id=c.cell_id and enabled and reviewed_at is not null) then
   if exists(select 1 from public.cell_owners where season=c.season and cell_id=c.cell_id and owner_id is not null) then
    update public.cell_owners set owner_id=null where season=c.season and cell_id=c.cell_id;
    insert into public.ownership_versions(season,cell_id,owner_id) values(c.season,c.cell_id,null);
   end if;
   continue;
  end if;
  select owner_id into incumbent from public.cell_owners where season=c.season and cell_id=c.cell_id;
  select coalesce(sum(minutes*least(1,greatest(0,1-extract(epoch from(evaluated_at-activity_at))/604800))),0)
   into incumbent_score from public.contributions where season=c.season and cell_id=c.cell_id and user_id=incumbent and exists(select 1 from public.profiles p where p.id=incumbent and p.competition_opt_in and not p.suspended);
  if incumbent_score<1 then incumbent:=null; end if;
  select user_id,sum(minutes*least(1,greatest(0,1-extract(epoch from(evaluated_at-activity_at))/604800))) as score
   into winner,winning_score from public.contributions where season=c.season and cell_id=c.cell_id and exists(select 1 from public.profiles p where p.id=user_id and p.competition_opt_in and not p.suspended)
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

