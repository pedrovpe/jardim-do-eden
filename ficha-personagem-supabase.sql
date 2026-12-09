-- Paragon: ficha de atributos e Mana, sem alterar grids de vida existentes.
begin;
alter table public.eden_characters add column if not exists cor integer not null default 0;
alter table public.eden_characters add column if not exists agi integer not null default 0;
alter table public.eden_characters add column if not exists ins integer not null default 0;
alter table public.eden_characters add column if not exists esp integer not null default 0;
alter table public.eden_characters add column if not exists mana_current integer;
alter table public.eden_characters add column if not exists sheet_revision bigint not null default 0;

create or replace function eden_private.character_sheet_json(c public.eden_characters)
returns jsonb language sql stable set search_path='' as $sheet$
 select jsonb_build_object('level',c.level,'cor',c.cor,'agi',c.agi,'ins',c.ins,'esp',c.esp,
 'mana',coalesce(c.mana_current,case c.level when 1 then 8 when 2 then 10 else 0 end+2*c.esp),'revision',c.sheet_revision);
$sheet$;
revoke all on function eden_private.character_sheet_json(public.eden_characters) from public,anon,authenticated;

create or replace function public.eden_character_sheet_read(p_room uuid,p_character uuid)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into ch from public.eden_characters where id=p_character and owner_id=auth.uid();
 if not found then raise exception 'Personagem indisponível'; end if;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;

create or replace function public.eden_character_sheet_save(p_room uuid,p_character uuid,p_revision bigint,p_level integer,p_cor integer,p_agi integer,p_ins integer,p_esp integer)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters; cap integer; budget integer; old_max integer; new_max integer; old_mana integer;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into ch from public.eden_characters where id=p_character and owner_id=auth.uid() for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_level is null or p_level not in (1,2) then raise exception 'Progressão disponível para níveis 1 e 2'; end if;
 cap:=p_level+1; budget:=2*p_level+2;
 if p_cor is null or p_agi is null or p_ins is null or p_esp is null or
 least(p_cor,p_agi,p_ins,p_esp)<0 or greatest(p_cor,p_agi,p_ins,p_esp)>cap or
 p_cor+p_agi+p_ins+p_esp>budget then raise exception 'Distribuição de atributos inválida'; end if;
 old_max:=case ch.level when 1 then 8 when 2 then 10 else 0 end+2*ch.esp;
 new_max:=case p_level when 1 then 8 else 10 end+2*p_esp;
 old_mana:=coalesce(ch.mana_current,old_max);
 update public.eden_characters set level=p_level,cor=p_cor,agi=p_agi,ins=p_ins,esp=p_esp,
 mana_current=greatest(0,least(new_max,new_max-greatest(0,old_max-old_mana))),
 sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;

create or replace function public.eden_character_mana_change(p_room uuid,p_character uuid,p_revision bigint,p_delta integer)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters; maximum integer;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into ch from public.eden_characters where id=p_character and owner_id=auth.uid() for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if ch.level not in (1,2) or p_delta is null or p_delta not in (-1,1) then raise exception 'Alteração inválida'; end if;
 maximum:=case ch.level when 1 then 8 else 10 end+2*ch.esp;
 update public.eden_characters set mana_current=greatest(0,least(maximum,coalesce(mana_current,maximum)+p_delta)),sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;
revoke all on function public.eden_character_sheet_read(uuid,uuid),public.eden_character_sheet_save(uuid,uuid,bigint,integer,integer,integer,integer,integer),public.eden_character_mana_change(uuid,uuid,bigint,integer) from public,anon,authenticated;
grant execute on function public.eden_character_sheet_read(uuid,uuid),public.eden_character_sheet_save(uuid,uuid,bigint,integer,integer,integer,integer,integer),public.eden_character_mana_change(uuid,uuid,bigint,integer) to authenticated;
commit;
