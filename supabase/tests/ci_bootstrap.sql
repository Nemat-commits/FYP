-- ISOLATED CI ONLY. Minimal Supabase Auth/cron API contract, NOT provider emulation.
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
create schema auth;
create table auth.users(id uuid primary key,email text);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
grant usage on schema auth to anon,authenticated,service_role;
grant execute on function auth.uid() to anon,authenticated,service_role;
create schema extensions;
-- The disposable PostGIS image initializes its extension in public. Recreate
-- it in the same extensions schema used by Supabase before migration 001.
drop extension if exists postgis cascade;
create extension postgis schema extensions;
-- Scheduling is mocked; job registration SQL is exercised, real pg_cron execution
-- and Supabase Auth/email/HTTP behavior are covered separately by live checks.
create schema cron;
create table cron.job(jobid bigserial primary key,jobname text,schedule text,command text,active boolean default true);
create function cron.schedule(text,text,text) returns bigint language sql as $$ insert into cron.job(jobname,schedule,command) values($1,$2,$3) returning jobid $$;
create function cron.unschedule(bigint) returns boolean language sql as $$ with d as(delete from cron.job where jobid=$1 returning 1) select exists(select 1 from d) $$;
