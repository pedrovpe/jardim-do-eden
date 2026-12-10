-- Paragon: progressão persistente de personagens. Requer ficha-personagem-supabase.sql e personagens-supabase.sql. Preserva níveis, atributos, Mana e grids existentes.
begin;
alter table public.eden_characters add column if not exists cor integer not null default 0;
alter table public.eden_characters add column if not exists agi integer not null default 0;
alter table public.eden_characters add column if not exists ins integer not null default 0;
alter table public.eden_characters add column if not exists esp integer not null default 0;
alter table public.eden_characters add column if not exists mana_current integer;
alter table public.eden_characters add column if not exists sheet_revision bigint not null default 0;
alter table public.eden_characters add column if not exists xp integer not null default 0 check(xp between 0 and 1000000000);
alter table public.eden_characters add column if not exists essence integer check(essence between 0 and 1000000000);
-- Crédito inicial único para fichas existentes, sem presumir gastos anteriores.
update public.eden_characters set essence=5+5*level*(level+1)/2 where essence is null;
alter table public.eden_characters alter column essence set default 10;
alter table public.eden_characters alter column essence set not null;


create or replace function eden_private.character_sheet_json(c public.eden_characters)
returns jsonb language sql stable set search_path='' as $sheet$
 select jsonb_build_object('level',c.level,'cor',c.cor,'agi',c.agi,'ins',c.ins,'esp',c.esp,
 'mana',coalesce(c.mana_current,6+2*c.level+2*c.esp),'revision',c.sheet_revision,'xp',c.xp,'essence',c.essence);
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
 if p_level is distinct from ch.level then raise exception 'Use o botão Subir de nível na ficha'; end if;
 cap:=2+ch.level/2; budget:=2*ch.level+2;
 if p_cor is null or p_agi is null or p_ins is null or p_esp is null or
 least(p_cor,p_agi,p_ins,p_esp)<0 or greatest(p_cor,p_agi,p_ins,p_esp)>cap or
 p_cor+p_agi+p_ins+p_esp>budget then raise exception 'Distribuição de atributos inválida'; end if;
 old_max:=6+2*ch.level+2*ch.esp;
 new_max:=6+2*ch.level+2*p_esp;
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
 if p_delta is null or p_delta not in (-1,1) then raise exception 'Alteração inválida'; end if;
 maximum:=6+2*ch.level+2*ch.esp;
 update public.eden_characters set mana_current=greatest(0,least(maximum,coalesce(mana_current,maximum)+p_delta)),sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;
revoke all on function public.eden_character_sheet_read(uuid,uuid),public.eden_character_sheet_save(uuid,uuid,bigint,integer,integer,integer,integer,integer),public.eden_character_mana_change(uuid,uuid,bigint,integer) from public,anon,authenticated;
grant execute on function public.eden_character_sheet_read(uuid,uuid),public.eden_character_sheet_save(uuid,uuid,bigint,integer,integer,integer,integer,integer),public.eden_character_mana_change(uuid,uuid,bigint,integer) to authenticated;

-- O bloqueio e a revisão usam o mesmo controle de concorrência da ficha de atributos.
create or replace function public.eden_character_xp_add(p_room uuid,p_character uuid,p_revision bigint,p_amount integer)
returns jsonb language plpgsql security definer set search_path='' as $progress$
declare ch public.eden_characters;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into ch from public.eden_characters where id=p_character and owner_id=auth.uid() for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_amount is null or p_amount not between 1 and 100000 or ch.level>=12 or ch.xp+p_amount>1000000000 then raise exception 'Quantidade de XP inválida ou nível máximo atingido'; end if;
 update public.eden_characters set xp=xp+p_amount,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$progress$;

create or replace function public.eden_character_level_up(p_room uuid,p_character uuid,p_revision bigint)
returns jsonb language plpgsql security definer set search_path='' as $progress$
declare ch public.eden_characters; required_xp integer; reward integer; old_max integer; new_max integer;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into ch from public.eden_characters where id=p_character and owner_id=auth.uid() for update;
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

create or replace function public.eden_character_essence_change(p_room uuid,p_character uuid,p_revision bigint,p_delta integer)
returns jsonb language plpgsql security definer set search_path='' as $progress$
declare ch public.eden_characters;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into ch from public.eden_characters where id=p_character and owner_id=auth.uid() for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_delta is null or p_delta=0 or p_delta not between -100000 and 100000 or ch.essence+p_delta not between 0 and 1000000000 then raise exception 'Quantidade inválida ou saldo insuficiente'; end if;
 update public.eden_characters set essence=essence+p_delta,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$progress$;
create or replace function public.eden_character_create(p_room uuid,p_name text)
returns jsonb language plpgsql security definer set search_path='' as $create_character$
declare u uuid:=auth.uid(); w text; c public.eden_characters;
begin
 select r.world_id into w from eden_private.rooms r join public.eden_health_presence p on p.room_id=r.id where p.owner_id=u and r.id=p_room and r.expires_at>now() for update of p;
 if w is null then raise exception 'Entre na sala primeiro'; end if;
 if p_name is null or char_length(btrim(p_name)) not between 1 and 60 then raise exception 'Informe um nome de até 60 caracteres'; end if;
 insert into public.eden_characters(owner_id,world_id,name,level,essence) values(u,w,btrim(p_name),case when w='cidadela-sem-sol' then 2 else 1 end,case when w='cidadela-sem-sol' then 20 else 10 end) returning * into c;
 return jsonb_build_object('id',c.id,'name',c.name,'level',c.level,'current',0,'max',0);
end $create_character$;
revoke all on function public.eden_character_xp_add(uuid,uuid,bigint,integer),public.eden_character_level_up(uuid,uuid,bigint),public.eden_character_essence_change(uuid,uuid,bigint,integer),public.eden_character_create(uuid,text) from public,anon,authenticated;
grant execute on function public.eden_character_xp_add(uuid,uuid,bigint,integer),public.eden_character_level_up(uuid,uuid,bigint),public.eden_character_essence_change(uuid,uuid,bigint,integer),public.eden_character_create(uuid,text) to authenticated;

commit;
