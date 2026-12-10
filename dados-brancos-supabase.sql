-- Paragon: contador de dados brancos por personagem. Execute depois das migrações de ficha, mochila e nível manual.
-- Preserva todos os dados existentes e inicia a reserva em zero.
begin;
alter table public.eden_characters add column if not exists white_dice integer not null default 0 check(white_dice>=0);
create or replace function eden_private.character_sheet_json(c public.eden_characters)
returns jsonb language sql stable set search_path='' as $sheet$
 select jsonb_build_object('level',c.level,'cor',c.cor,'agi',c.agi,'ins',c.ins,'esp',c.esp,
 'mana',coalesce(c.mana_current,6+2*c.level+2*c.esp),'revision',c.sheet_revision,'manual_level',true,'essence',c.essence,'backpack',c.backpack,'white_dice',c.white_dice);
$sheet$;
revoke all on function eden_private.character_sheet_json(public.eden_characters) from public,anon,authenticated;
create or replace function public.eden_character_white_dice_change(p_room uuid,p_character uuid,p_revision bigint,p_delta integer)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into ch from public.eden_characters where id=p_character and owner_id=auth.uid() for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_delta is null or p_delta not in (-1,1) then raise exception 'Alteração inválida'; end if;
 if p_delta=-1 and ch.white_dice=0 then raise exception 'Nenhum dado branco disponível'; end if;
 if p_delta=1 and ch.white_dice=2147483647 then raise exception 'Limite numérico atingido'; end if;
 update public.eden_characters set white_dice=white_dice+p_delta,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;

create or replace function public.eden_master_character_white_dice_change(p_room uuid,p_owner uuid,p_character uuid,p_revision bigint,p_delta integer)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters;
begin
 perform eden_private.require_master_sheet(p_room,p_owner,p_character);
 select * into ch from public.eden_characters where id=p_character for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_delta is null or p_delta not in (-1,1) then raise exception 'Alteração inválida'; end if;
 if p_delta=-1 and ch.white_dice=0 then raise exception 'Nenhum dado branco disponível'; end if;
 if p_delta=1 and ch.white_dice=2147483647 then raise exception 'Limite numérico atingido'; end if;
 update public.eden_characters set white_dice=white_dice+p_delta,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;
revoke all on function public.eden_character_white_dice_change(uuid,uuid,bigint,integer),
public.eden_master_character_white_dice_change(uuid,uuid,uuid,bigint,integer) from public,anon,authenticated;
grant execute on function public.eden_character_white_dice_change(uuid,uuid,bigint,integer),
public.eden_master_character_white_dice_change(uuid,uuid,uuid,bigint,integer) to authenticated;
commit;
