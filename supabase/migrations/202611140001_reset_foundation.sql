-- DESTRUCTIVE: authorized reset of Terrasetp's legacy application schema.
-- Managed auth/storage schemas and installed extensions are deliberately retained.
do $$ begin
 if to_regclass('public.verification_receipts') is not null then
  raise exception 'Refusing to reset an installed Terrastep foundation. Do not replay migration 001.';
 end if;
end $$;
select cron.unschedule(jobid) from cron.job where jobname in
 ('prune-decayed','refresh-lb-global','refresh-lb-local','ensure-partition',
 'drop-old-events','vortex-expire-reservations','vortex-refresh-facets','vortex-inventory-aging');
drop schema public cascade;
create schema public;
grant usage on schema public to anon, authenticated, service_role;
grant all on schema public to postgres, service_role;
alter default privileges in schema public revoke execute on functions from public;
alter default privileges in schema public revoke all on tables from anon, authenticated;

create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 nickname text not null default 'Walker' check (char_length(nickname) between 2 and 32),
 adult_confirmed boolean not null default false,
 competition_opt_in boolean not null default false,
 daily_goal integer check (daily_goal between 1000 and 50000),
 weight_kg numeric check (weight_kg between 25 and 350),
 created_at timestamptz not null default now(),
 check (not competition_opt_in or adult_confirmed)
);
create table public.activities (
 user_id uuid not null references public.profiles(id) on delete cascade,
 client_id uuid not null,
 title text not null check (char_length(title) between 1 and 120),
 started_at timestamptz not null,
 ended_at timestamptz not null,
 active_seconds integer not null check (active_seconds between 0 and 86400),
 distance_m numeric not null check (distance_m between 0 and 200000),
 measured_steps integer not null check (measured_steps between 0 and 200000),
 received_at timestamptz not null default now(),
 primary key(user_id, client_id),
 check (ended_at >= started_at)
);
comment on table public.activities is 'Private self-reported fitness summaries. Never a source of competitive awards.';
create table public.verification_receipts (
 user_id uuid not null,
 client_id uuid not null,
 status text not null check(status in ('pending','verified','partially_verified','rejected')),
 reason text not null,
 awarded_cells integer not null default 0 check(awarded_cells >= 0),
 decided_at timestamptz,
 primary key(user_id, client_id),
 foreign key(user_id, client_id) references public.activities(user_id, client_id) on delete cascade
);
create table public.player_reports (
 id uuid primary key default gen_random_uuid(),
 reporter_id uuid not null references public.profiles(id) on delete cascade,
 subject_id uuid references public.profiles(id) on delete set null,
 reason text not null check(char_length(reason) between 5 and 2000),
 created_at timestamptz not null default now()
);
create table public.player_blocks (
 user_id uuid not null references public.profiles(id) on delete cascade,
 blocked_id uuid not null references public.profiles(id) on delete cascade,
 primary key(user_id, blocked_id),
 check(user_id <> blocked_id)
);
create table public.privacy_zones (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id) on delete cascade,
 latitude double precision not null check(latitude between -90 and 90),
 longitude double precision not null check(longitude between -180 and 180),
 radius_m integer not null default 300 check(radius_m between 100 and 5000)
);

alter table public.profiles enable row level security;
alter table public.activities enable row level security;
alter table public.verification_receipts enable row level security;
alter table public.player_reports enable row level security;
alter table public.player_blocks enable row level security;
alter table public.privacy_zones enable row level security;

create policy own_profile_read on public.profiles for select to authenticated using(id = (select auth.uid()));
create policy own_profile_update on public.profiles for update to authenticated using(id = (select auth.uid())) with check(id = (select auth.uid()));
grant select on public.profiles to authenticated;
grant update(nickname, adult_confirmed, competition_opt_in, daily_goal, weight_kg) on public.profiles to authenticated;
create policy own_activity_read on public.activities for select to authenticated using(user_id = (select auth.uid()));
create policy own_activity_insert on public.activities for insert to authenticated with check(user_id = (select auth.uid()));
grant select, insert on public.activities to authenticated;
create policy own_receipt_read on public.verification_receipts for select to authenticated using(user_id = (select auth.uid()));
grant select on public.verification_receipts to authenticated;
create policy own_report_insert on public.player_reports for insert to authenticated with check(reporter_id = (select auth.uid()));
create policy own_report_read on public.player_reports for select to authenticated using(reporter_id = (select auth.uid()));
grant select, insert on public.player_reports to authenticated;
create policy own_blocks on public.player_blocks for all to authenticated using(user_id = (select auth.uid())) with check(user_id = (select auth.uid()));
grant select, insert, delete on public.player_blocks to authenticated;
create policy own_zones on public.privacy_zones for all to authenticated using(user_id = (select auth.uid())) with check(user_id = (select auth.uid()));
grant select, insert, update, delete on public.privacy_zones to authenticated;
grant all on all tables in schema public to service_role;

create function public.handle_new_user() returns trigger language plpgsql security definer set search_path = '' as $$
begin
 insert into public.profiles(id) values(new.id) on conflict do nothing;
 return new;
end;
$$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();
insert into public.profiles(id) select id from auth.users on conflict do nothing;

create function public.create_pending_receipt() returns trigger language plpgsql security definer set search_path = '' as $$
begin
 insert into public.verification_receipts(user_id, client_id, status, reason)
 values(new.user_id, new.client_id, 'pending', 'Saved privately. Competitive verification is not yet available.');
 return new;
end;
$$;
create trigger activity_pending_receipt after insert on public.activities for each row execute function public.create_pending_receipt();
-- No client write grants for receipts. Ranked gameplay remains closed until
-- reviewed pilot cells, evidence verification and atomic awards are deployed.
