alter table public.profiles add column avatar text not null default 'forest' check(avatar in('forest','river','sunrise'));
grant update(avatar) on public.profiles to authenticated;
create table public.territory_styles (
 id bigint generated always as identity primary key,
 season integer not null,
 cell_id text not null references public.pilot_cells(cell_id),
 owner_id uuid not null references public.profiles(id) on delete cascade,
 name text not null check(char_length(name) between 2 and 32),
 color text not null check(color in('forest','river','sunrise')),
 created_at timestamptz not null default now()
);
alter table public.territory_styles enable row level security;
revoke all on public.territory_styles from public,anon,authenticated;
grant all on public.territory_styles to service_role;
grant usage,select on sequence public.territory_styles_id_seq to service_role;
create function public.my_territories() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('cell_id',c.cell_id,'name',coalesce(s.name,p.name),'color',coalesce(s.color,'forest'))),'[]'::jsonb)
 from public.cell_owners c join public.pilot_cells p using(cell_id) left join lateral(
 select name,color from public.territory_styles where season=c.season and cell_id=c.cell_id and owner_id=auth.uid() order by created_at desc,id desc limit 1) s on true
 where c.owner_id=auth.uid() and c.season=public.season_at(now()) and p.enabled;
$$;
create function public.customize_territory(p_cell_id text,p_name text,p_color text) returns void language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid();
begin
 perform pg_advisory_xact_lock(8472026);
 if uid is null or not exists(select 1 from public.cell_owners c join public.pilot_cells p using(cell_id) where c.cell_id=p_cell_id and c.season=public.season_at(now()) and c.owner_id=uid and p.enabled) then raise exception 'You do not currently own this reviewed cell'; end if;
 if(select count(*) from public.territory_styles where owner_id=uid and created_at>now()-interval '1 day')>=20 then raise exception 'Daily naming limit reached'; end if;
 insert into public.territory_styles(season,cell_id,owner_id,name,color) values(public.season_at(now()),p_cell_id,uid,trim(p_name),p_color);
end $$;
revoke all on function public.my_territories(),public.customize_territory(text,text,text) from public,anon,authenticated;
grant execute on function public.my_territories(),public.customize_territory(text,text,text) to authenticated;
-- Identity changes remain independent of territory freshness. Territory names and
-- colors use the same >=30-minute delay and matching published owner snapshot.
do $$
declare definition text;
begin
 select pg_get_functiondef('public.get_pilot_map()'::regprocedure) into definition;
 if position('l using(cell_id) where p.enabled' in definition)=0 then raise exception 'Unexpected map version'; end if;
 definition:=replace(definition,'''name'',p.name,''owned''','''name'',coalesce(st.name,p.name),''color'',coalesce(st.color,''forest''),''owned''');
 definition:=replace(definition,'l using(cell_id) where p.enabled',
 'l using(cell_id) left join lateral(select name,color from public.territory_styles ts where ts.cell_id=p.cell_id and ts.season=public.season_at(now()) and ts.owner_id=l.owner_id and ts.created_at<=now()-interval ''30 minutes'' order by ts.created_at desc,ts.id desc limit 1) st on true where p.enabled');
 execute definition;
 select pg_get_functiondef('public.get_league(boolean)'::regprocedure) into definition;
 definition:=replace(definition,'p.id,p.nickname,count(*) as cells','p.id,p.nickname,p.avatar,count(*) as cells');
 definition:=replace(definition,'p.id,p.nickname,round(sum(c.minutes),1)','p.id,p.nickname,p.avatar,round(sum(c.minutes),1)');
 execute definition;
end $$;
