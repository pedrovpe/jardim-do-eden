-- Jardim do Éden: vida dos jogadores na mesa do mestre.
-- Execute após vida-supabase.sql e protecao-supabase.sql.
begin;
create or replace function public.eden_master_health_list(p_room uuid,p_owner uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 if not exists(select 1 from eden_private.rooms where id=p_room and owner_token=p_owner and expires_at>now()) then raise exception 'Sala expirada ou credencial do mestre inválida'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('owner_id',a.id,'name',split_part(coalesce(a.email,'Jogador'),'@',1),'current_grid',h.current_grid,'max_grid',h.max_grid,'revision',coalesce(h.revision,0),'protection',case when h.protection_room=p_room then h.protection else '[]'::jsonb end) order by a.id),'[]'::jsonb) into result
 from public.eden_health_presence p join auth.users a on a.id=p.owner_id left join public.eden_player_health h on h.owner_id=a.id where p.room_id=p_room;
 return result;
end;
$$;
create or replace function public.eden_master_health_apply(p_room uuid,p_owner uuid,p_player uuid,p_cells integer[],p_damage boolean,p_step integer,p_revision bigint)
returns bigint language plpgsql security definer set search_path='' as $$
declare h public.eden_player_health%rowtype; i integer; k integer; remaining integer; cur integer; m integer; v integer; take integer; layers jsonb; rev bigint;
begin
 if not exists(select 1 from eden_private.rooms where id=p_room and owner_token=p_owner and expires_at>now()) then raise exception 'Sala expirada ou credencial do mestre inválida'; end if;
 perform 1 from public.eden_health_presence where owner_id=p_player and room_id=p_room for update;
 if not found then raise exception 'Jogador não pertence à sala'; end if;
 if p_cells is null or cardinality(p_cells) not between 1 and 81 or p_step is null or p_step not between 1 and 999999 or p_damage is null or p_revision is null then raise exception 'Seleção inválida'; end if;
 if exists(select 1 from unnest(p_cells) x where x is null or x<0 or x>80) then raise exception 'Casa inválida'; end if;
 select * into h from public.eden_player_health where owner_id=p_player for update;
 if not found then raise exception 'O jogador precisa configurar e salvar sua vida primeiro'; end if;
 if h.revision<>p_revision then raise exception 'A vida mudou desde a última consulta. Sincronize e repita o ataque.'; end if;
 layers := case when h.protection_room=p_room then h.protection else '[]'::jsonb end;
 for i in select distinct x from unnest(p_cells) x loop
  cur := (h.current_grid->>i)::integer; m := (h.max_grid->>i)::integer; remaining := p_step;
  if p_damage then
   if jsonb_array_length(layers)>0 then
    for k in 0..jsonb_array_length(layers)-1 loop
     v := coalesce((layers->k->'cells'->>i)::integer,0); take := least(v,remaining);
     if take>0 then layers := jsonb_set(layers,array[k::text,'cells',i::text],to_jsonb(v-take)); remaining := remaining-take; end if;
     exit when remaining=0;
    end loop;
   end if;
   cur := greatest(0,cur-remaining);
  else
   cur := least(m,cur+p_step);
  end if;
  h.current_grid := jsonb_set(h.current_grid,array[i::text],to_jsonb(cur));
 end loop;
 update public.eden_player_health set current_grid=h.current_grid,protection=case when h.protection_room=p_room then layers else h.protection end,revision=revision+1,updated_at=now() where owner_id=p_player returning revision into rev;
 return rev;
end;
$$;
revoke all on function public.eden_master_health_list(uuid,uuid),public.eden_master_health_apply(uuid,uuid,uuid,integer[],boolean,integer,bigint) from public,anon,authenticated;
grant execute on function public.eden_master_health_list(uuid,uuid),public.eden_master_health_apply(uuid,uuid,uuid,integer[],boolean,integer,bigint) to anon,authenticated;
commit;
