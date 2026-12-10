-- Paragon: seleção de nível manual 1–12. Execute APÓS fichas-mestre-mochila-supabase.sql.
-- Não apaga XP antigo, mochila, vida, atributos, Mana, níveis ou saldo.
begin;
alter table public.eden_characters add column if not exists highest_rewarded_level integer check(highest_rewarded_level between 1 and 12);
update public.eden_characters set highest_rewarded_level=level where highest_rewarded_level is null;
create or replace function eden_private.character_sheet_json(c public.eden_characters)
returns jsonb language sql stable set search_path='' as $sheet$
 select jsonb_build_object('level',c.level,'cor',c.cor,'agi',c.agi,'ins',c.ins,'esp',c.esp,
 'mana',coalesce(c.mana_current,6+2*c.level+2*c.esp),'revision',c.sheet_revision,'manual_level',true,'essence',c.essence,'backpack',c.backpack);
$sheet$;
revoke all on function eden_private.character_sheet_json(public.eden_characters) from public,anon,authenticated;

create or replace function public.eden_character_sheet_save_v2(p_room uuid,p_character uuid,p_revision bigint,p_level integer,p_cor integer,p_agi integer,p_ins integer,p_esp integer,p_backpack jsonb)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters; cap integer; budget integer; old_max integer; new_max integer; old_mana integer; highest integer; reward integer;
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
 highest:=greatest(ch.level,coalesce(ch.highest_rewarded_level,ch.level));
 reward:=case when p_level>highest then 5*(p_level*(p_level+1)-highest*(highest+1))/2 else 0 end;
 if ch.essence+reward>1000000000 then raise exception 'Saldo de Essências excede o limite'; end if;
 old_mana:=coalesce(ch.mana_current,old_max);
 update public.eden_characters set level=p_level,cor=p_cor,agi=p_agi,ins=p_ins,esp=p_esp,
 mana_current=greatest(0,least(new_max,new_max-greatest(0,old_max-old_mana))),
 backpack=p_backpack,highest_rewarded_level=greatest(highest,p_level),essence=essence+reward,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;

create or replace function public.eden_master_character_sheet_save_v2(p_room uuid,p_owner uuid,p_character uuid,p_revision bigint,p_level integer,p_cor integer,p_agi integer,p_ins integer,p_esp integer,p_backpack jsonb)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters; cap integer; budget integer; old_max integer; new_max integer; old_mana integer; highest integer; reward integer;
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
 highest:=greatest(ch.level,coalesce(ch.highest_rewarded_level,ch.level));
 reward:=case when p_level>highest then 5*(p_level*(p_level+1)-highest*(highest+1))/2 else 0 end;
 if ch.essence+reward>1000000000 then raise exception 'Saldo de Essências excede o limite'; end if;
 old_mana:=coalesce(ch.mana_current,old_max);
 update public.eden_characters set level=p_level,cor=p_cor,agi=p_agi,ins=p_ins,esp=p_esp,
 mana_current=greatest(0,least(new_max,new_max-greatest(0,old_max-old_mana))),
 backpack=p_backpack,highest_rewarded_level=greatest(highest,p_level),essence=essence+reward,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;
revoke all on function public.eden_character_sheet_save_v2(uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb),
public.eden_master_character_sheet_save_v2(uuid,uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb) from public,anon,authenticated;
grant execute on function public.eden_character_sheet_save_v2(uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb),
public.eden_master_character_sheet_save_v2(uuid,uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb) to authenticated;
-- Desativa a progressão por XP no servidor inclusive para clientes antigos.
revoke all on function public.eden_character_xp_add(uuid,uuid,bigint,integer),public.eden_character_level_up(uuid,uuid,bigint),public.eden_master_character_xp_add(uuid,uuid,uuid,bigint,integer),public.eden_master_character_level_up(uuid,uuid,uuid,bigint) from public,anon,authenticated;
commit;
