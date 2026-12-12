begin;
do $$ declare u uuid:=gen_random_uuid();b jsonb;
begin
 insert into auth.users(id,email) values(u,u::text||'@example.invalid');
 perform set_config('request.jwt.claim.sub',u::text,true);
 b:=public.get_league();
 if b->>'as_of' is null or b->>'season_start' is null or b->>'season_end' is null or jsonb_typeof(b->'weekly') is distinct from 'array' then raise exception 'Incomplete league metadata: %',b; end if;
 if (public.get_league(true)->>'season')::int is distinct from (b->>'season')::int-1 then raise exception 'Previous season mismatch'; end if;
 if (b->>'as_of')::timestamptz>now()-interval '30 minutes' then raise exception 'Cutoff violates privacy delay'; end if;
end $$;
rollback;
