-- Explicit opt-in exact-route backups; never exposed through public map RPCs.
create table public.gpx_backups (
 user_id uuid not null references public.profiles(id) on delete cascade,
 client_id uuid not null,
 gpx_xml text not null check(octet_length(gpx_xml) between 1 and 8388608),
 updated_at timestamptz not null default now(),
 primary key(user_id,client_id),
 foreign key(user_id,client_id) references public.activities(user_id,client_id) on delete cascade
);
alter table public.gpx_backups enable row level security;
revoke all on public.gpx_backups from anon,public;
grant select,insert,update,delete on public.gpx_backups to authenticated;
create policy own_gpx on public.gpx_backups for all to authenticated
 using(user_id=auth.uid()) with check(user_id=auth.uid());
