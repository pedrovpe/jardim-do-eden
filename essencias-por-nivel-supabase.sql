-- Paragon: Essências apenas informativas por nível. Execute após nivel-manual-supabase.sql.
-- Preserva o saldo histórico sem exibi-lo nem alterá-lo. Nenhum crédito por mudar nível.
begin;
create or replace function public.eden_character_sheet_save_v2(p_room uuid,p_character uuid,p_revision bigint,p_level integer,p_cor integer,p_agi integer,p_ins integer,p_esp integer,p_backpack jsonb)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters; cap integer; budget integer; old_max integer; new_max integer; old_mana integer;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into ch from public.eden_characters where id=p_character and owner_id=auth.uid() for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_level is null or p_level not between 1 and 12 then raise exception 'Nível inválido'; end if;
 cap:=2+p_level/2; budget:=2*p_level+2;
 if p_cor is null or p_agi is null or p_ins is null or p_esp is null or
 least(p_cor,p_agi,p_ins,p_esp)<0 or greatest(p_cor,p_agi,p_ins,p_esp)>cap or
 p_cor+p_agi+p_ins+p_esp>budget then raise exception 'Distribuição de atributos inválida'; end if;
 perform eden_private.validate_backpack(p_backpack);
 old_max:=6+2*ch.level+2*ch.esp;
 new_max:=6+2*p_level+2*p_esp;
 old_mana:=coalesce(ch.mana_current,old_max);
 update public.eden_characters set level=p_level,cor=p_cor,agi=p_agi,ins=p_ins,esp=p_esp,
 mana_current=greatest(0,least(new_max,new_max-greatest(0,old_max-old_mana))),
 backpack=p_backpack,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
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
 if p_level is null or p_level not between 1 and 12 then raise exception 'Nível inválido'; end if;
 cap:=2+p_level/2; budget:=2*p_level+2;
 if p_cor is null or p_agi is null or p_ins is null or p_esp is null or
 least(p_cor,p_agi,p_ins,p_esp)<0 or greatest(p_cor,p_agi,p_ins,p_esp)>cap or
 p_cor+p_agi+p_ins+p_esp>budget then raise exception 'Distribuição de atributos inválida'; end if;
 perform eden_private.validate_backpack(p_backpack);
 old_max:=6+2*ch.level+2*ch.esp;
 new_max:=6+2*p_level+2*p_esp;
 old_mana:=coalesce(ch.mana_current,old_max);
 update public.eden_characters set level=p_level,cor=p_cor,agi=p_agi,ins=p_ins,esp=p_esp,
 mana_current=greatest(0,least(new_max,new_max-greatest(0,old_max-old_mana))),
 backpack=p_backpack,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;
revoke all on function public.eden_character_sheet_save_v2(uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb),
public.eden_master_character_sheet_save_v2(uuid,uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb) from public,anon,authenticated;
grant execute on function public.eden_character_sheet_save_v2(uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb),
public.eden_master_character_sheet_save_v2(uuid,uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb) to authenticated;
-- Bloqueia também os antigos botões de saldo, inclusive em páginas em cache.
revoke all on function public.eden_character_essence_change(uuid,uuid,bigint,integer),
public.eden_master_character_essence_change(uuid,uuid,uuid,bigint,integer) from public,anon,authenticated;
commit;
