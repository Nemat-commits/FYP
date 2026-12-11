alter table public.profiles add column age_band text check(age_band in('19_59','other'));
grant update(age_band) on public.profiles to authenticated;
alter table public.activities add column moving_seconds integer not null default 0 check(moving_seconds between 0 and 86400);
alter table public.activities add column estimated_active_kcal numeric check(estimated_active_kcal between 0 and 100000);
alter table public.activities add column calorie_model text check(calorie_model='walking_met3.8_active_v1');
alter table public.activities add column weight_kg_snapshot numeric check(weight_kg_snapshot between 25 and 350);
comment on column public.activities.estimated_active_kcal is 'Private estimate only. (3.8-1)*3.5*kg/200*moving minutes. Never competitive currency.';
create table public.achievements (
 user_id uuid not null references public.profiles(id) on delete cascade,
 badge_id text not null check(badge_id in('first_walk','ten_walks','ten_km','first_claim')),
 earned_at timestamptz not null default now(),
 primary key(user_id,badge_id)
);
alter table public.achievements enable row level security;
revoke all on public.achievements from public,anon,authenticated;
grant select on public.achievements to authenticated;
grant all on public.achievements to service_role;
create policy own_achievements on public.achievements for select to authenticated using(user_id=(select auth.uid()));
create function public.award_private_badges() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.achievements(user_id,badge_id) values(new.user_id,'first_walk') on conflict do nothing;
 if(select count(*) from public.activities where user_id=new.user_id)>=10 then insert into public.achievements(user_id,badge_id) values(new.user_id,'ten_walks') on conflict do nothing; end if;
 if(select coalesce(sum(distance_m),0) from public.activities where user_id=new.user_id)>=10000 then insert into public.achievements(user_id,badge_id) values(new.user_id,'ten_km') on conflict do nothing; end if;
 return new;
end $$;
revoke all on function public.award_private_badges() from public,anon,authenticated;
create trigger activity_private_badges after insert on public.activities for each row execute function public.award_private_badges();
create function public.award_claim_badge() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.owner_id is not null then insert into public.achievements(user_id,badge_id) values(new.owner_id,'first_claim') on conflict do nothing; end if;
 return new;
end $$;
revoke all on function public.award_claim_badge() from public,anon,authenticated;
create trigger claimed_badge after insert or update on public.cell_owners for each row execute function public.award_claim_badge();

create table public.rulesets (
 version integer primary key,
 definition jsonb not null,
 created_at timestamptz not null default now()
);
insert into public.rulesets(version,definition) values(1,'{"points_per_minute":1,"cell_daily_cap":6,"user_daily_cap":45,"decay_days":7,"neutral_threshold":2,"release_below":1,"takeover_minimum":2,"takeover_fraction":0.2,"offline_hours":24,"season_days":28,"timezone":"Asia/Karachi","publication_delay_minutes":30}');
alter table public.rulesets enable row level security;
revoke all on public.rulesets from public,anon,authenticated;
grant select on public.rulesets to authenticated,service_role;
create policy rules_read on public.rulesets for select to authenticated using(true);
create function public.immutable_rules() returns trigger language plpgsql set search_path='' as $$
begin raise exception 'Rules are immutable. Install a new version through a reviewed migration.'; end $$;
revoke all on function public.immutable_rules() from public,anon,authenticated;
create trigger immutable_rules before update or delete on public.rulesets for each row execute function public.immutable_rules();
alter table public.walk_tickets add column rules_version integer not null default 1 references public.rulesets(version);
alter table public.contributions add column rules_version integer not null default 1 references public.rulesets(version);
alter table public.verification_receipts add column rules_version integer not null default 1 references public.rulesets(version);
