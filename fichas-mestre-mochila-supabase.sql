-- Paragon: requer personagens e progressao-personagem-supabase.sql.
-- Uma transação; preserva dados existentes, sem abrir acesso direto às tabelas.
begin;
alter table public.eden_characters add column if not exists backpack jsonb not null default '["","","","","",""]'::jsonb;
create or replace function eden_private.validate_backpack(p_backpack jsonb)
returns void language plpgsql set search_path='' as $bag$
begin
 if p_backpack is null or jsonb_typeof(p_backpack)<>'array' then raise exception 'Mochila inválida'; end if;
 if jsonb_array_length(p_backpack)<>6 then raise exception 'A mochila precisa ter seis espaços'; end if;
 if exists(select 1 from jsonb_array_elements(p_backpack) as j(v) where jsonb_typeof(v)<>'string' or char_length(v#>>'{}')>300) then raise exception 'Cada espaço aceita até 300 caracteres'; end if;
end;
$bag$;
revoke all on function eden_private.validate_backpack(jsonb) from public,anon,authenticated;
create or replace function eden_private.require_master_sheet(p_room uuid,p_owner uuid,p_character uuid)
returns void language plpgsql security definer set search_path='' as $auth$
declare w text;
begin
 select world_id into w from eden_private.rooms where id=p_room and master_id=auth.uid() and owner_token=p_owner and expires_at>now() for update;
 if not found then raise exception 'Sala expirada ou mestre não autorizado'; end if;
 perform 1 from public.eden_health_presence p join public.eden_characters c on c.id=p.character_id and c.owner_id=p.owner_id where p.room_id=p_room and c.id=p_character and c.world_id=w for update of p;
 if not found then raise exception 'Personagem não pertence à sala'; end if;
end;
$auth$;
revoke all on function eden_private.require_master_sheet(uuid,uuid,uuid) from public,anon,authenticated;
create or replace function eden_private.character_sheet_json(c public.eden_characters)
returns jsonb language sql stable set search_path='' as $sheet$
 select jsonb_build_object('level',c.level,'cor',c.cor,'agi',c.agi,'ins',c.ins,'esp',c.esp,
 'mana',coalesce(c.mana_current,6+2*c.level+2*c.esp),'revision',c.sheet_revision,'xp',c.xp,'essence',c.essence,'backpack',c.backpack);
$sheet$;
revoke all on function eden_private.character_sheet_json(public.eden_characters) from public,anon,authenticated;
create or replace function public.eden_character_sheet_save_v2(p_room uuid,p_character uuid,p_revision bigint,p_level integer,p_cor integer,p_agi integer,p_ins integer,p_esp integer,p_backpack jsonb)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters; cap integer; budget integer; old_max integer; new_max integer; old_mana integer;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into ch from public.eden_characters where id=p_character and owner_id=auth.uid() for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_level is distinct from ch.level then raise exception 'Use o botão Subir de nível na ficha'; end if;
 cap:=2+ch.level/2; budget:=2*ch.level+2;
 if p_cor is null or p_agi is null or p_ins is null or p_esp is null or
 least(p_cor,p_agi,p_ins,p_esp)<0 or greatest(p_cor,p_agi,p_ins,p_esp)>cap or
 p_cor+p_agi+p_ins+p_esp>budget then raise exception 'Distribuição de atributos inválida'; end if;
 perform eden_private.validate_backpack(p_backpack);
 old_max:=6+2*ch.level+2*ch.esp;
 new_max:=6+2*ch.level+2*p_esp;
 old_mana:=coalesce(ch.mana_current,old_max);
 update public.eden_characters set level=p_level,cor=p_cor,agi=p_agi,ins=p_ins,esp=p_esp,
 mana_current=greatest(0,least(new_max,new_max-greatest(0,old_max-old_mana))),
 backpack=p_backpack,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;
create or replace function public.eden_master_character_sheet_read(p_room uuid,p_owner uuid,p_character uuid)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters;
begin
 perform eden_private.require_master_sheet(p_room,p_owner,p_character);
 select * into ch from public.eden_characters where id=p_character;
 if not found then raise exception 'Personagem indisponível'; end if;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;

create or replace function public.eden_master_character_sheet_save_v2(p_room uuid,p_owner uuid,p_character uuid,p_revision bigint,p_level integer,p_cor integer,p_agi integer,p_ins integer,p_esp integer,p_backpack jsonb)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters; cap integer; budget integer; old_max integer; new_max integer; old_mana integer;
begin
 perform eden_private.require_master_sheet(p_room,p_owner,p_character);
 select * into ch from public.eden_characters where id=p_character for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_level is distinct from ch.level then raise exception 'Use o botão Subir de nível na ficha'; end if;
 cap:=2+ch.level/2; budget:=2*ch.level+2;
 if p_cor is null or p_agi is null or p_ins is null or p_esp is null or
 least(p_cor,p_agi,p_ins,p_esp)<0 or greatest(p_cor,p_agi,p_ins,p_esp)>cap or
 p_cor+p_agi+p_ins+p_esp>budget then raise exception 'Distribuição de atributos inválida'; end if;
 perform eden_private.validate_backpack(p_backpack);
 old_max:=6+2*ch.level+2*ch.esp;
 new_max:=6+2*ch.level+2*p_esp;
 old_mana:=coalesce(ch.mana_current,old_max);
 update public.eden_characters set level=p_level,cor=p_cor,agi=p_agi,ins=p_ins,esp=p_esp,
 mana_current=greatest(0,least(new_max,new_max-greatest(0,old_max-old_mana))),
 backpack=p_backpack,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;

create or replace function public.eden_master_character_mana_change(p_room uuid,p_owner uuid,p_character uuid,p_revision bigint,p_delta integer)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters; maximum integer;
begin
 perform eden_private.require_master_sheet(p_room,p_owner,p_character);
 select * into ch from public.eden_characters where id=p_character for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_delta is null or p_delta not in (-1,1) then raise exception 'Alteração inválida'; end if;
 maximum:=6+2*ch.level+2*ch.esp;
 update public.eden_characters set mana_current=greatest(0,least(maximum,coalesce(mana_current,maximum)+p_delta)),sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;

create or replace function public.eden_master_character_xp_add(p_room uuid,p_owner uuid,p_character uuid,p_revision bigint,p_amount integer)
returns jsonb language plpgsql security definer set search_path='' as $progress$
declare ch public.eden_characters;
begin
 perform eden_private.require_master_sheet(p_room,p_owner,p_character);
 select * into ch from public.eden_characters where id=p_character for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_amount is null or p_amount not between 1 and 100000 or ch.level>=12 or ch.xp+p_amount>1000000000 then raise exception 'Quantidade de XP inválida ou nível máximo atingido'; end if;
 update public.eden_characters set xp=xp+p_amount,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$progress$;

create or replace function public.eden_master_character_level_up(p_room uuid,p_owner uuid,p_character uuid,p_revision bigint)
returns jsonb language plpgsql security definer set search_path='' as $progress$
declare ch public.eden_characters; required_xp integer; reward integer; old_max integer; new_max integer;
begin
 perform eden_private.require_master_sheet(p_room,p_owner,p_character);
 select * into ch from public.eden_characters where id=p_character for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if ch.level>=12 then raise exception 'Nível máximo atingido'; end if;
 required_xp:=250*ch.level; reward:=5*(ch.level+1);
 if ch.xp<required_xp then raise exception 'Experiência insuficiente'; end if;
 if ch.essence+reward>1000000000 then raise exception 'Saldo de Essências excede o limite'; end if;
 old_max:=6+2*ch.level+2*ch.esp; new_max:=old_max+2;
 update public.eden_characters set level=level+1,xp=xp-required_xp,essence=essence+reward,
 mana_current=greatest(0,least(new_max,new_max-greatest(0,old_max-coalesce(ch.mana_current,old_max)))),
 sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$progress$;

create or replace function public.eden_master_character_essence_change(p_room uuid,p_owner uuid,p_character uuid,p_revision bigint,p_delta integer)
returns jsonb language plpgsql security definer set search_path='' as $progress$
declare ch public.eden_characters;
begin
 perform eden_private.require_master_sheet(p_room,p_owner,p_character);
 select * into ch from public.eden_characters where id=p_character for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_delta is null or p_delta=0 or p_delta not between -100000 and 100000 or ch.essence+p_delta not between 0 and 1000000000 then raise exception 'Quantidade inválida ou saldo insuficiente'; end if;
 update public.eden_characters set essence=essence+p_delta,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$progress$;
create or replace function public.eden_master_character_list(p_room uuid,p_owner uuid)
returns jsonb language plpgsql security definer set search_path='' as $roster$
declare w text; result jsonb;
begin
 select world_id into w from eden_private.rooms where id=p_room and master_id=auth.uid() and owner_token=p_owner and expires_at>now();
 if not found then raise exception 'Sala expirada ou mestre não autorizado'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'name',c.name,'level',c.level,'current_grid',h.current_grid,'max_grid',h.max_grid,'health_revision',coalesce(h.revision,0),'protection',case when h.protection_room=p_room then coalesce(h.protection,'[]'::jsonb) else '[]'::jsonb end) order by c.name,c.id),'[]'::jsonb) into result
 from public.eden_health_presence p join public.eden_characters c on c.id=p.character_id and c.owner_id=p.owner_id left join public.eden_player_health h on h.character_id=c.id where p.room_id=p_room and c.world_id=w;
 return result;
end;
$roster$;
create or replace function public.eden_master_character_grid_apply(p_room uuid,p_owner uuid,p_character uuid,p_revision bigint,p_cells integer[],p_damage boolean,p_step integer)
returns bigint language plpgsql security definer set search_path='' as $gridapply$
begin
 perform eden_private.require_master_sheet(p_room,p_owner,p_character);
 return public.eden_master_health_apply(p_room,p_owner,p_character,p_cells,p_damage,p_step,p_revision);
end;
$gridapply$;
create or replace function public.eden_master_character_grid_save(p_room uuid,p_owner uuid,p_character uuid,p_revision bigint,p_current jsonb,p_max jsonb)
returns bigint language plpgsql security definer set search_path='' as $gridsave$
declare u uuid; i integer; c numeric; m numeric; v bigint;
begin
 perform eden_private.require_master_sheet(p_room,p_owner,p_character);
 select owner_id into u from public.eden_characters where id=p_character;
 if p_current is null or p_max is null or jsonb_typeof(p_current)<>'array' or jsonb_typeof(p_max)<>'array' then raise exception 'Grid inválida'; end if;
 if jsonb_array_length(p_current)<>81 or jsonb_array_length(p_max)<>81 then raise exception 'Grid inválida'; end if;
 for i in 0..80 loop
  if jsonb_typeof(p_current->i)<>'number' or jsonb_typeof(p_max->i)<>'number' then raise exception 'PV inválidos'; end if;
  c:=(p_current->>i)::numeric; m:=(p_max->>i)::numeric;
  if c<>trunc(c) or m<>trunc(m) or c<0 or m<0 or c>m or m>999999 then raise exception 'PV inválidos'; end if;
 end loop;
 if p_revision=0 then
  insert into public.eden_player_health(owner_id,character_id,current_grid,max_grid) values(u,p_character,p_current,p_max) on conflict(character_id) do nothing returning revision into v;
 else
  update public.eden_player_health set current_grid=p_current,max_grid=p_max,revision=revision+1,updated_at=now() where character_id=p_character and owner_id=u and revision=p_revision returning revision into v;
 end if;
 if v is null then raise exception 'Vida alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 return v;
end;
$gridsave$;
revoke all on function public.eden_character_sheet_save_v2(uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb),
public.eden_master_character_sheet_read(uuid,uuid,uuid),
public.eden_master_character_sheet_save_v2(uuid,uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb),
public.eden_master_character_mana_change(uuid,uuid,uuid,bigint,integer),
public.eden_master_character_xp_add(uuid,uuid,uuid,bigint,integer),
public.eden_master_character_level_up(uuid,uuid,uuid,bigint),
public.eden_master_character_essence_change(uuid,uuid,uuid,bigint,integer),
public.eden_master_character_list(uuid,uuid),
public.eden_master_character_grid_save(uuid,uuid,uuid,bigint,jsonb,jsonb),
public.eden_master_character_grid_apply(uuid,uuid,uuid,bigint,integer[],boolean,integer) from public,anon,authenticated;
grant execute on function public.eden_character_sheet_save_v2(uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb),
public.eden_master_character_sheet_read(uuid,uuid,uuid),
public.eden_master_character_sheet_save_v2(uuid,uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb),
public.eden_master_character_mana_change(uuid,uuid,uuid,bigint,integer),
public.eden_master_character_xp_add(uuid,uuid,uuid,bigint,integer),
public.eden_master_character_level_up(uuid,uuid,uuid,bigint),
public.eden_master_character_essence_change(uuid,uuid,uuid,bigint,integer),
public.eden_master_character_list(uuid,uuid),
public.eden_master_character_grid_save(uuid,uuid,uuid,bigint,jsonb,jsonb),
public.eden_master_character_grid_apply(uuid,uuid,uuid,bigint,integer[],boolean,integer) to authenticated;
commit;
