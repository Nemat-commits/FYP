-- Moderation and admission controls. Client profile column grants intentionally
-- exclude suspended: opting back in cannot undo an operator's suspension.
alter table public.profiles add column suspended boolean not null default false;
alter table public.player_reports add column reviewed_at timestamptz;
alter table public.player_reports add column resolution text;
-- Previously granted INSERT on reports must not allow submitting resolutions.
revoke insert on public.player_reports from authenticated;
grant insert(reporter_id,subject_id,reason) on public.player_reports to authenticated;
create table public.moderation_audit (
 id bigint generated always as identity primary key,
 subject_id uuid references public.profiles(id) on delete set null,
 suspended boolean not null,
 reason text not null,
 performed_at timestamptz not null default now()
);
alter table public.moderation_audit enable row level security;
revoke all on public.moderation_audit from public,anon,authenticated;
grant all on public.moderation_audit to service_role;
grant usage,select on sequence public.moderation_audit_id_seq to service_role;

create function public.moderate_player(p_user_id uuid,p_suspend boolean,p_reason text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if char_length(p_reason)<5 then raise exception 'Document the moderation reason'; end if;
 perform pg_advisory_xact_lock(8472026);
 update public.profiles set suspended=p_suspend,competition_opt_in=case when p_suspend then false else competition_opt_in end where id=p_user_id;
 insert into public.moderation_audit(subject_id,suspended,reason) values(p_user_id,p_suspend,p_reason);
 perform public.recompute_ownership();
end $$;
revoke all on function public.moderate_player(uuid,boolean,text) from public,anon,authenticated;
grant execute on function public.moderate_player(uuid,boolean,text) to service_role;

create function public.guard_competition_opt_in() returns trigger language plpgsql set search_path='' as $$
begin
 if new.competition_opt_in and new.suspended then raise exception 'Competition suspended. Contact your pilot organizer to appeal.'; end if;
 return new;
end $$;
revoke all on function public.guard_competition_opt_in() from public,anon,authenticated;
create trigger guard_competition_opt_in before update on public.profiles for each row execute function public.guard_competition_opt_in();

create function public.limit_private_submissions() returns trigger language plpgsql security definer set search_path='' as $$
begin
 -- Serialize quotas per account, including concurrent requests.
 perform 1 from public.profiles where id=new.user_id for update;
 if(select count(*) from public.activities where user_id=new.user_id and received_at>now()-interval '1 day')>=100 then
  raise exception 'Daily backup limit reached. Local data is safe; retry tomorrow.';
 end if;
 return new;
end $$;
revoke all on function public.limit_private_submissions() from public,anon,authenticated;
create trigger private_submission_quota before insert on public.activities for each row execute function public.limit_private_submissions();

create function public.limit_reports() returns trigger language plpgsql security definer set search_path='' as $$
begin
 perform 1 from public.profiles where id=new.reporter_id for update;
 if(select count(*) from public.player_reports where reporter_id=new.reporter_id and created_at>now()-interval '1 day')>=20 then
  raise exception 'Daily report limit reached. Contact your pilot organizer for urgent safety concerns.';
 end if;
 return new;
end $$;
revoke all on function public.limit_reports() from public,anon,authenticated;
create trigger report_quota before insert on public.player_reports for each row execute function public.limit_reports();
-- Tickets carry no route evidence; remove them after the upload grace expires.
select cron.schedule('terrastep-ticket-retention','15 * * * *',
 $$delete from public.walk_tickets where issued_at<now()-interval '72 hours'$$);
