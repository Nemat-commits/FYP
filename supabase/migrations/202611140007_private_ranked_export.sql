create function public.export_my_ranked_data() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare uid uuid:=auth.uid(); result jsonb;
begin
 if uid is null then raise exception 'Sign in first'; end if;
 select jsonb_build_object('contributions',coalesce((select jsonb_agg(to_jsonb(c)) from public.contributions c where user_id=uid),'[]'::jsonb),
 'tickets',coalesce((select jsonb_agg(to_jsonb(t)) from public.walk_tickets t where user_id=uid),'[]'::jsonb)) into result;
 return result;
end $$;
revoke all on function public.export_my_ranked_data() from public,anon,authenticated;
grant execute on function public.export_my_ranked_data() to authenticated;
