-- Split observed elapsed time proportionally across fixed Asia/Karachi days.
-- Each second belongs to one bucket; cap and season checks apply per bucket.
do $migration$
declare definition text; first_pos integer; last_pos integer; replacement text;
begin
 select pg_get_functiondef('public.verify_walk(uuid,jsonb)'::regprocedure) into definition;
 first_pos:=position('if cell is not null then' in definition);
 last_pos:=first_pos+position('else rejected:=rejected+1;' in substring(definition from first_pos))-1;
 if first_pos=0 or last_pos<=first_pos then raise exception 'Unexpected day-attribution version'; end if;
 replacement:=$body$
 if cell is not null then
  point_start:=to_timestamp((prev->>'timestampUtcMs')::numeric/1000);
  for day in select d from (
   select (point_start at time zone 'Asia/Karachi')::date d union select (stamp at time zone 'Asia/Karachi')::date
  ) days order by d loop
   piece_end:=least(stamp,((day+1)::timestamp at time zone 'Asia/Karachi'));
   piece_seconds:=dt*extract(epoch from(piece_end-greatest(point_start,(day::timestamp at time zone 'Asia/Karachi'))))
    /nullif(extract(epoch from(stamp-point_start)),0);
   if piece_seconds>0 and public.season_at(least(piece_end,((day+1)::timestamp at time zone 'Asia/Karachi')-interval '1 microsecond'))=season_no then
    eligible:=eligible+trunc(piece_seconds/60,6);
    select coalesce(sum(minutes),0),coalesce(sum(minutes) filter(where cell_id=cell),0) into used,per_cell
     from public.contributions where user_id=uid and league_day=day;
    credit:=least(trunc(piece_seconds/60,6),greatest(0,45-used),greatest(0,6-per_cell));
    if credit>0 then
     insert into public.contributions(user_id,client_id,cell_id,season,activity_at,league_day,minutes)
      values(uid,p_client_id,cell,season_no,least(piece_end,((day+1)::timestamp at time zone 'Asia/Karachi')-interval '1 microsecond'),day,credit);
     accepted:=accepted+credit;
    end if;
   elsif piece_seconds>0 then rejected:=rejected+1;
   end if;
  end loop;
 end if;
 end if;
 $body$;
 definition:=substring(definition from 1 for first_pos-1)||replacement||substring(definition from last_pos);
 definition:=replace(definition,'day date;','day date; point_start timestamptz; piece_end timestamptz; piece_seconds numeric;');
 definition:=replace(definition,' and public.season_at(stamp)=season_no','');
 execute definition;
end $migration$;
