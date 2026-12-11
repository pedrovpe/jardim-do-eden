-- Paragon: classes por personagem. Execute depois de dados-brancos-supabase.sql e essencias-por-nivel-supabase.sql.
begin;
alter table public.eden_characters add column if not exists class_id text not null default 'none' check(class_id in ('none','tanque','conjurador','duelista','atirador','apoiador'));
alter table public.eden_characters add column if not exists aparo_used integer not null default 0 check(aparo_used between 0 and 13);
alter table public.eden_characters add column if not exists precisao_used integer not null default 0 check(precisao_used between 0 and 13);
alter table public.eden_characters add column if not exists cura_used integer not null default 0 check(cura_used between 0 and 26);
create or replace function eden_private.class_mana_max(l integer,e integer,k text)
returns integer language sql immutable set search_path='' as $class$
 select 6+2*l+2*e+case when k='conjurador' then 10+2*(l-1) else 0 end;
$class$;
revoke all on function eden_private.class_mana_max(integer,integer,text) from public,anon,authenticated;

-- Redimensiona a vida real do Tanque na mesma transação da ficha.
-- Mantém as casas e ferimentos sempre que possível, sem apagar proteção.
create or replace function eden_private.class_resize_grid(p_character uuid,p_user uuid,p_target integer)
returns void language plpgsql security definer set search_path='' as $grid$
declare h public.eden_player_health; c jsonb; m jsonb; diff bigint; i integer; v integer; n integer; current_value integer; has_health boolean;
begin
 if p_target not between 1 and 162 then raise exception 'PV máximos inválidos'; end if;
 select * into h from public.eden_player_health where character_id=p_character and owner_id=p_user for update;
 has_health:=found;
 if has_health then c:=h.current_grid; m:=h.max_grid;
 else select jsonb_agg(0) into m from generate_series(1,81); c:=m; end if;
 select p_target-coalesce(sum((value::text)::bigint),0) into diff from jsonb_array_elements(m);
 if diff=0 then return; end if;
 if diff>0 then
  for i in select x from generate_series(0,80) as g(x) order by abs(x%9-4)+abs(x/9-4),x loop
   exit when diff=0;
   if (m->>i)::integer=0 then m:=jsonb_set(m,array[i::text],to_jsonb(1)); c:=jsonb_set(c,array[i::text],to_jsonb(1)); diff:=diff-1; end if;
  end loop;
  for i in select x from generate_series(0,80) as g(x) order by abs(x%9-4)+abs(x/9-4),x loop
   exit when diff=0;
   if (m->>i)::integer=1 then m:=jsonb_set(m,array[i::text],to_jsonb(2)); c:=jsonb_set(c,array[i::text],to_jsonb((c->>i)::integer+1)); diff:=diff-1; end if;
  end loop;
 else
  -- Prioriza PV não feridos para preservar o dano sofrido.
  for i in select x from generate_series(0,80) as g(x) order by abs(x%9-4)+abs(x/9-4) desc,x desc loop
   exit when diff=0;
   v:=(m->>i)::integer; current_value:=(c->>i)::integer; n:=least(current_value,-diff)::integer;
   if n>0 then m:=jsonb_set(m,array[i::text],to_jsonb(v-n)); c:=jsonb_set(c,array[i::text],to_jsonb(current_value-n)); diff:=diff+n; end if;
  end loop;
  for i in select x from generate_series(0,80) as g(x) order by abs(x%9-4)+abs(x/9-4) desc,x desc loop
   exit when diff=0;
   v:=(m->>i)::integer; n:=least(v,-diff)::integer;
   if n>0 then m:=jsonb_set(m,array[i::text],to_jsonb(v-n)); diff:=diff+n; end if;
  end loop;
 end if;
 if diff<>0 then raise exception 'Não foi possível ajustar a grid de vida'; end if;
 if has_health then
  update public.eden_player_health set current_grid=c,max_grid=m,revision=revision+1,updated_at=now() where character_id=p_character and owner_id=p_user;
 else
  insert into public.eden_player_health(owner_id,character_id,current_grid,max_grid) values(p_user,p_character,c,m);
 end if;
end;
$grid$;
revoke all on function eden_private.class_resize_grid(uuid,uuid,integer) from public,anon,authenticated;
create or replace function eden_private.character_sheet_json(c public.eden_characters)
returns jsonb language sql stable set search_path='' as $sheet$
 select jsonb_build_object('level',c.level,'cor',c.cor,'agi',c.agi,'ins',c.ins,'esp',c.esp,
 'mana',coalesce(c.mana_current,eden_private.class_mana_max(c.level,c.esp,c.class_id)),'revision',c.sheet_revision,'manual_level',true,'essence',c.essence,'backpack',c.backpack,'white_dice',c.white_dice,'class_id',c.class_id,'class_used',jsonb_build_object('duelista',c.aparo_used,'atirador',c.precisao_used,'apoiador',c.cura_used));
$sheet$;
revoke all on function eden_private.character_sheet_json(public.eden_characters) from public,anon,authenticated;

create or replace function public.eden_character_sheet_save_v3(p_room uuid,p_character uuid,p_revision bigint,p_level integer,p_cor integer,p_agi integer,p_ins integer,p_esp integer,p_backpack jsonb,p_class text)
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
 if p_class is null or p_class not in ('none','tanque','conjurador','duelista','atirador','apoiador') then raise exception 'Classe inválida'; end if;
 old_max:=eden_private.class_mana_max(ch.level,ch.esp,ch.class_id);
 new_max:=eden_private.class_mana_max(p_level,p_esp,p_class);
 if (p_class='tanque' or ch.class_id='tanque') and (p_class<>ch.class_id or p_level<>ch.level or p_cor<>ch.cor) then
  perform eden_private.class_resize_grid(ch.id,ch.owner_id,8+4*p_level+2*p_cor+case when p_class='tanque' then 10+2*(p_level-1) else 0 end);
 end if;
 old_mana:=coalesce(ch.mana_current,old_max);
 update public.eden_characters set class_id=p_class,level=p_level,cor=p_cor,agi=p_agi,ins=p_ins,esp=p_esp,
 mana_current=greatest(0,least(new_max,new_max-greatest(0,old_max-old_mana))),
 backpack=p_backpack,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;

create or replace function public.eden_character_sheet_save_v2(p_room uuid,p_character uuid,p_revision bigint,p_level integer,p_cor integer,p_agi integer,p_ins integer,p_esp integer,p_backpack jsonb)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare k text;
begin
 perform eden_private.require_character(p_room,p_character);
 select class_id into k from public.eden_characters where id=p_character;
 return public.eden_character_sheet_save_v3(p_room,p_character,p_revision,p_level,p_cor,p_agi,p_ins,p_esp,p_backpack,k);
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
 maximum:=eden_private.class_mana_max(ch.level,ch.esp,ch.class_id);
 update public.eden_characters set mana_current=greatest(0,least(maximum,coalesce(mana_current,maximum)+p_delta)),sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;

create or replace function public.eden_character_class_reserve(p_room uuid,p_character uuid,p_revision bigint,p_action text)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into ch from public.eden_characters where id=p_character and owner_id=auth.uid() for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_action='rest' then
  update public.eden_characters set aparo_used=0,precisao_used=0,cura_used=0,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 elsif p_action='spend' then
  if ch.class_id='duelista' and ch.aparo_used<ch.level+1 then
   update public.eden_characters set aparo_used=aparo_used+1,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
  elsif ch.class_id='atirador' and ch.precisao_used<ch.level+1 then
   update public.eden_characters set precisao_used=precisao_used+1,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
  elsif ch.class_id='apoiador' and ch.cura_used<2*ch.level+2 then
   update public.eden_characters set cura_used=cura_used+1,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
  else raise exception 'Sem pontos de classe disponíveis'; end if;
 else raise exception 'Ação inválida'; end if;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;

create or replace function public.eden_master_character_sheet_save_v3(p_room uuid,p_owner uuid,p_character uuid,p_revision bigint,p_level integer,p_cor integer,p_agi integer,p_ins integer,p_esp integer,p_backpack jsonb,p_class text)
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
 if p_class is null or p_class not in ('none','tanque','conjurador','duelista','atirador','apoiador') then raise exception 'Classe inválida'; end if;
 old_max:=eden_private.class_mana_max(ch.level,ch.esp,ch.class_id);
 new_max:=eden_private.class_mana_max(p_level,p_esp,p_class);
 if (p_class='tanque' or ch.class_id='tanque') and (p_class<>ch.class_id or p_level<>ch.level or p_cor<>ch.cor) then
  perform eden_private.class_resize_grid(ch.id,ch.owner_id,8+4*p_level+2*p_cor+case when p_class='tanque' then 10+2*(p_level-1) else 0 end);
 end if;
 old_mana:=coalesce(ch.mana_current,old_max);
 update public.eden_characters set class_id=p_class,level=p_level,cor=p_cor,agi=p_agi,ins=p_ins,esp=p_esp,
 mana_current=greatest(0,least(new_max,new_max-greatest(0,old_max-old_mana))),
 backpack=p_backpack,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;

create or replace function public.eden_master_character_sheet_save_v2(p_room uuid,p_owner uuid,p_character uuid,p_revision bigint,p_level integer,p_cor integer,p_agi integer,p_ins integer,p_esp integer,p_backpack jsonb)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare k text;
begin
 perform eden_private.require_master_sheet(p_room,p_owner,p_character);
 select class_id into k from public.eden_characters where id=p_character;
 return public.eden_master_character_sheet_save_v3(p_room,p_owner,p_character,p_revision,p_level,p_cor,p_agi,p_ins,p_esp,p_backpack,k);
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
 maximum:=eden_private.class_mana_max(ch.level,ch.esp,ch.class_id);
 update public.eden_characters set mana_current=greatest(0,least(maximum,coalesce(mana_current,maximum)+p_delta)),sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;

create or replace function public.eden_master_character_class_reserve(p_room uuid,p_owner uuid,p_character uuid,p_revision bigint,p_action text)
returns jsonb language plpgsql security definer set search_path='' as $sheet$
declare ch public.eden_characters;
begin
 perform eden_private.require_master_sheet(p_room,p_owner,p_character);
 select * into ch from public.eden_characters where id=p_character for update;
 if not found then raise exception 'Personagem indisponível'; end if;
 if ch.sheet_revision is distinct from p_revision then raise exception 'Ficha alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 if p_action='rest' then
  update public.eden_characters set aparo_used=0,precisao_used=0,cura_used=0,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
 elsif p_action='spend' then
  if ch.class_id='duelista' and ch.aparo_used<ch.level+1 then
   update public.eden_characters set aparo_used=aparo_used+1,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
  elsif ch.class_id='atirador' and ch.precisao_used<ch.level+1 then
   update public.eden_characters set precisao_used=precisao_used+1,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
  elsif ch.class_id='apoiador' and ch.cura_used<2*ch.level+2 then
   update public.eden_characters set cura_used=cura_used+1,sheet_revision=sheet_revision+1 where id=p_character returning * into ch;
  else raise exception 'Sem pontos de classe disponíveis'; end if;
 else raise exception 'Ação inválida'; end if;
 return eden_private.character_sheet_json(ch);
end;
$sheet$;
revoke all on function public.eden_character_sheet_save_v3(uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb,text),
public.eden_character_sheet_save_v2(uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb),
public.eden_character_mana_change(uuid,uuid,bigint,integer),
public.eden_character_class_reserve(uuid,uuid,bigint,text),
public.eden_master_character_sheet_save_v3(uuid,uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb,text),
public.eden_master_character_sheet_save_v2(uuid,uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb),
public.eden_master_character_mana_change(uuid,uuid,uuid,bigint,integer),
public.eden_master_character_class_reserve(uuid,uuid,uuid,bigint,text) from public,anon,authenticated;
grant execute on function public.eden_character_sheet_save_v3(uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb,text),
public.eden_character_sheet_save_v2(uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb),
public.eden_character_mana_change(uuid,uuid,bigint,integer),
public.eden_character_class_reserve(uuid,uuid,bigint,text),
public.eden_master_character_sheet_save_v3(uuid,uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb,text),
public.eden_master_character_sheet_save_v2(uuid,uuid,uuid,bigint,integer,integer,integer,integer,integer,jsonb),
public.eden_master_character_mana_change(uuid,uuid,uuid,bigint,integer),
public.eden_master_character_class_reserve(uuid,uuid,uuid,bigint,text) to authenticated;
-- Evita clientes anteriores à mochila alterarem a Mana sem os bônus de classe.
revoke all on function public.eden_character_sheet_save(uuid,uuid,bigint,integer,integer,integer,integer,integer) from public,anon,authenticated;
commit;
