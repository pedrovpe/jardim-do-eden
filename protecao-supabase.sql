-- Jardim do Éden · Proteções temporárias e aprimoramentos. Pode executar novamente sem apagar dados.
-- Requer vida-supabase.sql e jogador-supabase.sql.
begin;
alter table public.eden_player_health add column if not exists protection jsonb not null default '[]'::jsonb;
alter table public.eden_player_health add column if not exists protection_room uuid;
create or replace function public.eden_health_list_v2(p_room uuid default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare r jsonb; out_rows jsonb; u uuid := auth.uid();
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 r := public.eden_health_list(p_room);
 select coalesce(jsonb_agg(j || jsonb_build_object('protection',case when h.protection_room is not distinct from p_room then coalesce(h.protection,'[]'::jsonb) else '[]'::jsonb end) order by (j->>'mine')::boolean desc),'[]'::jsonb)
 into out_rows from jsonb_array_elements(r->'players') j
 left join public.eden_player_health h on h.owner_id=(j->>'owner_id')::uuid;
 return jsonb_set(r,'{players}',out_rows);
end;
$$;
create or replace function public.eden_health_save_v2(p_current jsonb,p_max jsonb,p_revision bigint,p_protection jsonb,p_room uuid)
returns bigint language plpgsql security definer set search_path='' as $$
declare u uuid := auth.uid(); e jsonb; n jsonb; v bigint; item text; old_entries jsonb; old_room uuid; seen text[] := array[]::text[];
 saved_pattern jsonb; old_entry jsonb; pattern_row jsonb; cell_limit numeric; total_limit numeric; layer_total numeric; saved_total numeric;
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 if p_protection is null or jsonb_typeof(p_protection)<>'array' then raise exception 'Proteção inválida'; end if;
 if jsonb_array_length(p_protection)>50 then raise exception 'Proteção inválida'; end if;
 select protection,protection_room into old_entries,old_room from public.eden_player_health where owner_id=u;
 for e in select value from jsonb_array_elements(p_protection) loop
  item := e->>'item_id';
  if item is null or char_length(item)>100 or item=any(seen) then raise exception 'Equipamento inválido'; end if;
  seen := array_append(seen,item);
  if not exists(select 1 from public.eden_player_items where owner_id=u and item_id=item and kind='weapon' and data->>'category' in ('escudo','roupa')) and not (old_room is not distinct from p_room and coalesce(old_entries,'[]'::jsonb) @> jsonb_build_array(jsonb_build_object('item_id',item))) then raise exception 'Proteção não adquirida'; end if;
  if e->'cells' is null or jsonb_typeof(e->'cells')<>'array' then raise exception 'Molde inválido'; end if;
  if jsonb_array_length(e->'cells')<>81 then raise exception 'Molde inválido'; end if;
  -- Equipamentos antigos conservam o limite anterior. Equipamentos aprimorados
  -- usam os valores do molde salvo na ficha; proteções já aplicadas são preservadas.
  cell_limit := 3;
  total_limit := null;
  saved_total := 0;
  layer_total := 0;
  old_entry := null;
  saved_pattern := null;
  select data->'protection' into saved_pattern from public.eden_player_items
   where owner_id=u and item_id=item and kind='weapon' and data->>'category' in ('escudo','roupa');
  if saved_pattern is not null and jsonb_typeof(saved_pattern)='array' then
   if jsonb_array_length(saved_pattern) not between 1 and 9 then raise exception 'Molde de proteção salvo inválido'; end if;
   cell_limit := 0;
   for pattern_row in select value from jsonb_array_elements(saved_pattern) loop
    if jsonb_typeof(pattern_row)<>'array' then raise exception 'Molde de proteção salvo inválido'; end if;
    if jsonb_array_length(pattern_row) not between 1 and 9 then raise exception 'Molde de proteção salvo inválido'; end if;
    for n in select value from jsonb_array_elements(pattern_row) loop
     if jsonb_typeof(n)<>'number' then raise exception 'PV de proteção inválido'; end if;
     if (n::text)::numeric not between 0 and 999 or (n::text)::numeric<>trunc((n::text)::numeric) then raise exception 'PV de proteção inválido'; end if;
     cell_limit := greatest(cell_limit,(n::text)::numeric);
     saved_total := saved_total+(n::text)::numeric;
    end loop;
   end loop;
   total_limit := saved_total;
  end if;
  if old_room is not distinct from p_room then
   select prior.value into old_entry from jsonb_array_elements(coalesce(old_entries,'[]'::jsonb)) as prior(value) where prior.value->>'item_id'=item limit 1;
   if old_entry is not null then
    select greatest(cell_limit,coalesce(max((prior.value::text)::numeric),0)),
     case when total_limit is null then null else greatest(total_limit,coalesce(sum((prior.value::text)::numeric),0)) end
     into cell_limit,total_limit from jsonb_array_elements(old_entry->'cells') as prior(value);
   end if;
  end if;
  for n in select value from jsonb_array_elements(e->'cells') loop
   if jsonb_typeof(n)<>'number' then raise exception 'PV de proteção inválido'; end if;
   if (n::text)::numeric not between 0 and least(cell_limit,999) or (n::text)::numeric<>trunc((n::text)::numeric) then raise exception 'PV de proteção excede o molde salvo do equipamento'; end if;
   layer_total := layer_total+(n::text)::numeric;
  end loop;
  if total_limit is not null and layer_total>total_limit then raise exception 'Total de proteção excede o molde salvo do equipamento'; end if;
 end loop;
 v := public.eden_health_save(p_current,p_max,p_revision);
 update public.eden_player_health set protection=p_protection,protection_room=p_room where owner_id=u;
 return v;
end;
$$;
revoke all on function public.eden_health_list_v2(uuid),public.eden_health_save_v2(jsonb,jsonb,bigint,jsonb,uuid) from public,anon,authenticated;
grant execute on function public.eden_health_list_v2(uuid),public.eden_health_save_v2(jsonb,jsonb,bigint,jsonb,uuid) to authenticated;
commit;
