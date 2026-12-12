-- Paragon: interações marciais avançadas. Execute DEPOIS de habilidades-marciais-supabase.sql.
-- Transação única. Nenhuma ficha, arma ou magia é excluída.
begin;
alter table eden_private.attack_requests add column if not exists martial_info jsonb;
alter table eden_private.ability_requests add column if not exists expired_at timestamptz;
alter table eden_private.ability_requests enable row level security;
alter table eden_private.martial_usage enable row level security;
create table if not exists eden_private.martial_combat_clock(room_id uuid primary key references eden_private.rooms(id) on delete cascade,started_at timestamptz not null default now());
alter table eden_private.martial_combat_clock enable row level security;
revoke all on eden_private.martial_combat_clock from public,anon,authenticated;

create or replace function eden_private.martial_rotate(g jsonb,r integer) returns jsonb
language plpgsql immutable set search_path='' as $rot$
declare a jsonb:=g; b jsonb; i integer; j integer; step integer;
begin
 if r is null or r not between 0 and 3 or jsonb_typeof(g) is distinct from 'array' or jsonb_array_length(g)<>81 then raise exception 'Rotação inválida'; end if;
 for step in 1..r loop
  b:=a;
  for i in 0..80 loop
   j:=(i%9)*9+8-i/9;
   b:=jsonb_set(b,array[j::text],a->i);
  end loop;
  a:=b;
 end loop;
 return a;
end;
$rot$;
create or replace function eden_private.martial_center_anchor(g jsonb,c integer) returns integer
language plpgsql immutable set search_path='' as $center$
declare minx integer; miny integer; maxx integer; maxy integer; x integer; y integer;
begin
 if c is null or c not between 0 and 80 then raise exception 'Centro inválido'; end if;
 select min((ord::integer-1)%9),min((ord::integer-1)/9),max((ord::integer-1)%9),max((ord::integer-1)/9) into minx,miny,maxx,maxy from jsonb_array_elements(g) with ordinality t(v,ord) where (v::text)::integer>0;
 if minx is null then raise exception 'Molde vazio'; end if;
 x:=c%9-(maxx-minx)/2; y:=c/9-(maxy-miny)/2;
 if x<0 or y<0 or x+maxx-minx>8 or y+maxy-miny>8 then raise exception 'O molde não cabe nesta posição'; end if;
 return y*9+x;
end;
$center$;
create or replace function eden_private.martial_anchor_center(g jsonb,a integer) returns integer
language plpgsql immutable set search_path='' as $anchor$
declare dx integer; dy integer; c integer;
begin
 if a is null or a not between 0 and 80 then raise exception 'Posição inválida'; end if;
 select (max((ord::integer-1)%9)-min((ord::integer-1)%9))/2,(max((ord::integer-1)/9)-min((ord::integer-1)/9))/2 into dx,dy from jsonb_array_elements(g) with ordinality t(v,ord) where (v::text)::integer>0;
 c:=(a/9+dy)*9+a%9+dx;
 if eden_private.martial_center_anchor(g,c)<>a then raise exception 'Centro inválido'; end if;
 return c;
end;
$anchor$;
-- Os dados são declarados pelo jogador (inclusive dados físicos). O mestre valida o teste.
create or replace function eden_private.martial_check_roll(id text,r jsonb,hit boolean) returns jsonb
language plpgsql immutable set search_path='' as $roll$
declare a integer;b integer;c integer;d integer;m integer;g integer;
begin
 if id not in ('marcial:precisao:6','marcial:precisao:7') then return coalesce(r,'{}'::jsonb); end if;
 if r is null or jsonb_typeof(r)<>'object' then raise exception 'Registre o teste e a rerrolagem'; end if;
 a:=(r->>'a')::integer;b:=(r->>'b')::integer;c:=(r->>'c')::integer;d:=(r->>'d')::integer;m:=(r->>'modifier')::integer;g:=(r->>'guard')::integer;
 if a is null or b is null or c is null or d is null or m is null or g is null or a not between 1 and 6 or b not between 1 and 6 or c not between 1 and 6 or d not between 1 and 6 or m not between -100 and 100 or g not between 0 and 1000 then raise exception 'Teste inválido'; end if;
 if id='marcial:precisao:6' and a<>c and b<>d then raise exception 'Acerto Calculado permite rerrolar apenas um dado'; end if;
 if id='marcial:precisao:7' and a+b+m>=g then raise exception 'Acerto Absoluto exige erro no teste original'; end if;
 if (c+d+m>=g) is distinct from hit then raise exception 'O resultado do teste não corresponde à ação'; end if;
 return jsonb_build_object('a',a,'b',b,'c',c,'d',d,'modifier',m,'guard',g);
end;
$roll$;
create or replace function eden_private.martial_remaining_pv(h public.eden_player_health,g jsonb,room uuid) returns integer
language plpgsql stable set search_path='' as $pv$
declare i integer; prot integer; total integer:=0;
begin
 for i in 0..80 loop
  prot:=0;
  if h.protection_room=room then select coalesce(sum(coalesce((x->'cells'->>i)::integer,0)),0) into prot from jsonb_array_elements(h.protection) x; end if;
  total:=total+greatest(0,(h.current_grid->>i)::integer-greatest(0,(g->>i)::integer-prot));
 end loop;
 return total;
end;
$pv$;
create or replace function eden_private.martial_effect_rule(id text) returns jsonb
language sql immutable set search_path='' as $rule$
 select ('{"marcial:ofensiva:1":{"scope":"monster","stat":"attack","value":1,"duration":"Próximo ataque contra este alvo, até o fim do próximo turno","actor":true,"once":true},"marcial:ofensiva:3":{"scope":"self","stat":"attack","value":1,"duration":"Próximo ataque até o fim do combate","once":true},"marcial:ofensiva:5":{"scope":"monster","stat":"guard","value":-1,"duration":"Fim do próximo turno do alvo","onHit":true},"marcial:defesa:0":{"scope":"self","stat":"guard","value":1,"duration":"Início do próximo turno"},"marcial:defesa:2":{"scope":"self","stat":"resist","value":1,"duration":"Enquanto adquirida","passive":true},"marcial:defesa:3":{"scope":"monster","stat":"guard","value":1,"duration":"Fim do turno do inimigo","actor":true},"marcial:defesa:6":{"scope":"allies","stat":"guard","value":1,"duration":"Início do próximo turno","max":20,"others":true},"marcial:defesa:8":{"scope":"self","stat":"guard","value":2,"duration":"Início do próximo turno","condition":"Imune a deslocamento forçado"},"marcial:mobilidade:0":{"scope":"self","stat":"move","value":1,"duration":"Fim deste turno","move":1},"marcial:mobilidade:1":{"scope":"self","stat":"move","value":1,"duration":"Após atacar","move":1},"marcial:mobilidade:2":{"scope":"self","condition":"Ignora a primeira penalidade de terreno difícil","duration":"Fim deste turno"},"marcial:mobilidade:3":{"scope":"monster","stat":"guard","value":1,"duration":"Próximo ataque do inimigo, até o início do seu turno","actor":true,"once":true},"marcial:mobilidade:5":{"scope":"self","condition":"Divide o deslocamento normal antes e depois de atacar","duration":"Fim deste turno"},"marcial:mobilidade:6":{"scope":"self","condition":"Não provoca reação de saída","duration":"Durante o deslocamento","move":1},"marcial:mobilidade:7":{"scope":"self","stat":"move","value":2,"duration":"Antes ou depois do ataque","condition":"Não provoca reação de saída","move":2},"marcial:tatica:0":{"scope":"monster","stat":"attack","value":-1,"duration":"Próximo ataque contra outro aliado, até o fim do próximo turno","excludeActor":true,"once":true},"marcial:tatica:1":{"scope":"ally","stat":"attack","value":1,"duration":"Próximo teste de ataque, até o fim do próximo turno","once":true,"others":true},"marcial:tatica:2":{"scope":"self","stat":"initiative","value":1,"duration":"Início do combate","once":true},"marcial:tatica:3":{"scope":"monster","stat":"guard","value":-1,"duration":"Fim do próximo turno do usuário","excludeActor":true},"marcial:tatica:4":{"scope":"monster","condition":"Sem arma empunhada (armas naturais não afetadas)","duration":"Fim do próximo turno do alvo","onHit":true},"marcial:tatica:5":{"scope":"monster","stat":"attack","value":1,"duration":"Próximo ataque de um aliado, até o fim do próximo turno do alvo","alliesAgainst":true,"excludeActor":true,"once":true},"marcial:tatica:6":{"scope":"monster","condition":"Sem deslocamento voluntário","duration":"Próximo turno do alvo","onHit":true},"marcial:tatica:7":{"scope":"allies","stat":"attack","value":1,"duration":"Fim do próximo turno de cada aliado","max":2,"others":true},"marcial:tatica:8":{"scope":"monster","stat":"initiative","value":-2,"condition":"−1 no primeiro ataque do combate","duration":"Início do combate; primeiro ataque"},"marcial:tatica:9":{"scope":"monsters","stat":"guard","value":-1,"duration":"Início do próximo turno, enquanto permanecer na zona","max":50,"zone":true}}'::jsonb)->id
$rule$;
create or replace function eden_private.martial_validate_targets(room uuid,actor uuid,rule jsonb,p jsonb) returns jsonb
language plpgsql security definer set search_path='' as $targets$
declare scope text:=rule->>'scope'; a jsonb; target_id_text text; k text; n text; seen text[]:=array[]::text[]; out_targets jsonb:='[]'::jsonb; maximum integer:=coalesce((rule->>'max')::integer,1);
begin
 if scope='self' then
  select name into n from public.eden_characters where public.eden_characters.id=actor;
  return jsonb_build_object('targets',jsonb_build_array(jsonb_build_object('id',actor::text,'kind','player','name',n)));
 end if;
 if jsonb_typeof(p->'targets') is distinct from 'array' or jsonb_array_length(p->'targets') not between 1 and maximum then raise exception 'Selecione os alvos válidos'; end if;
 if coalesce((rule->>'zone')::boolean,false) and nullif(trim(p->>'zone'),'') is null then raise exception 'Informe a zona afetada'; end if;
 for a in select value from jsonb_array_elements(p->'targets') loop
  target_id_text:=a->>'id';k:=a->>'kind';
  if target_id_text is null or target_id_text=any(seen) then raise exception 'Alvo duplicado ou inválido';end if;seen:=array_append(seen,target_id_text);
  n:=null;
  if scope in ('ally','allies') and k='player' then
   if coalesce((rule->>'others')::boolean,false) and target_id_text=actor::text then raise exception 'Escolha outro aliado'; end if;
   select c.name into n from public.eden_health_presence p2 join public.eden_characters c on c.id=p2.character_id where p2.room_id=room and c.id::text=target_id_text;
  elsif scope in ('monster','monsters') and k='monster' then
   select x->>'name' into n from eden_private.rooms r cross join lateral jsonb_array_elements(r.snapshot->'monsters') x where r.id=room and x->>'instanceId'=target_id_text;
  end if;
  if n is null then raise exception 'Alvo não pertence à sala'; end if;
  out_targets:=out_targets||jsonb_build_array(jsonb_build_object('id',target_id_text,'kind',k,'name',n));
 end loop;
 return jsonb_build_object('targets',out_targets,'zone',left(coalesce(p->>'zone',''),120));
end;
$targets$;
create or replace function eden_private.martial_active(room uuid) returns jsonb
language sql stable security definer set search_path='' as $active$
 select coalesce(jsonb_agg(jsonb_build_object('id',q.id,'item',q.item_id,'actor',q.character_id,'actor_name',q.actor_name,'name',q.name,'effect',q.effect,'targets',q.payload->'targets','zone',q.payload->>'zone','rule',eden_private.martial_effect_rule(q.item_id)) order by q.created_at),'[]'::jsonb)
 from eden_private.ability_requests q where q.room_id=room and q.status='accepted' and q.action='effect' and q.expired_at is null and eden_private.martial_effect_rule(q.item_id) is not null and jsonb_typeof(q.payload->'targets')='array'
$active$;
create or replace function public.eden_master_martial_active(p_room uuid,p_owner uuid) returns jsonb
language plpgsql security definer set search_path='' as $ma$
begin
 if not exists(select 1 from eden_private.rooms where id=p_room and owner_token=p_owner and master_id=auth.uid() and expires_at>now()) then raise exception 'Mestre não autorizado'; end if;
 return eden_private.martial_active(p_room);
end;
$ma$;
create or replace function public.eden_master_martial_expire(p_room uuid,p_owner uuid,p_id uuid) returns boolean
language plpgsql security definer set search_path='' as $expire$
begin
 if not exists(select 1 from eden_private.rooms where id=p_room and owner_token=p_owner and master_id=auth.uid() and expires_at>now()) then raise exception 'Mestre não autorizado'; end if;
 update eden_private.ability_requests set expired_at=now() where id=p_id and room_id=p_room and status='accepted' and action='effect' and expired_at is null;
 return found;
end;
$expire$;
-- Um ataque confirmado cria a proposta do seu efeito adicional, sem gastar a técnica duas vezes.
create or replace function eden_private.martial_on_hit() returns trigger
language plpgsql security definer set search_path='' as $onhit$
declare id text; rule jsonb; spec jsonb;
begin
 if old.status='pending' and new.status='accepted' and new.direction='player' then
  id:=new.martial_info->>'item';rule:=eden_private.martial_effect_rule(id);
  if coalesce((rule->>'onHit')::boolean,false) and (id<>'marcial:ofensiva:5' or coalesce((new.martial_info->>'damage')::integer,0)>0) then
   spec:=eden_private.martial_catalog(id);
   insert into eden_private.ability_requests(room_id,character_id,actor_name,item_id,name,effect,action,payload)
   values(new.room_id,new.actor_id::uuid,new.actor_name,id,spec->>'name',spec->>'effect','effect',jsonb_build_object('targets',jsonb_build_array(jsonb_build_object('id',new.target_id,'kind','monster','name',new.target_name)),'notes','Ataque confirmado. Verifique se causou dano e se a condição se aplica.','attack',new.id));
  end if;
 end if;
 return new;
end;
$onhit$;
drop trigger if exists paragon_martial_on_hit on eden_private.attack_requests;
create trigger paragon_martial_on_hit after update of status on eden_private.attack_requests for each row execute function eden_private.martial_on_hit();
create or replace function eden_private.martial_history(p_room uuid,p_character uuid) returns jsonb
language sql stable security definer set search_path='' as $history$
 select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc),'[]'::jsonb) from (
 select a.id,a.direction,a.actor_id,a.actor_name,a.target_id,a.target_name,a.status,a.created_at,a.martial_info
 from eden_private.attack_requests a where a.room_id=p_room and a.created_at>=coalesce((select c.started_at from eden_private.martial_combat_clock c where c.room_id=p_room),'-infinity'::timestamptz)
 and ((a.direction='player' and a.actor_id=p_character::text and a.status='accepted') or (a.direction='monster' and a.target_id=p_character::text and a.status='rejected' and a.martial_info->>'miss'='true'))
 order by a.created_at desc limit 50) q
$history$;
create or replace function public.eden_master_martial_miss(p_room uuid,p_owner uuid,p_monster text,p_player uuid) returns uuid
language plpgsql security definer set search_path='' as $miss$
declare r eden_private.rooms; a jsonb; n text; result uuid; g jsonb;
begin
 select * into r from eden_private.rooms where id=p_room and owner_token=p_owner and master_id=auth.uid() and expires_at>now() for update;
 if not found then raise exception 'Mestre não autorizado'; end if;
 select value into a from jsonb_array_elements(r.snapshot->'monsters') where value->>'instanceId'=p_monster;
 if a is null then raise exception 'Monstro indisponível'; end if;
 select c.name into n from public.eden_characters c join public.eden_health_presence p on p.character_id=c.id where p.room_id=p_room and c.id=p_player;
 if n is null then raise exception 'Jogador indisponível'; end if;
 select jsonb_agg(0) into g from generate_series(1,81);
 insert into eden_private.attack_requests(room_id,direction,actor_id,actor_name,target_id,target_name,attack_name,cells,status,resolved_at,martial_info)
 values(p_room,'monster',p_monster,a->>'name',p_player::text,n,'Erro corpo a corpo',g,'rejected',now(),jsonb_build_object('miss',true)) returning id into result;
 return result;
end;
$miss$;
create or replace function public.eden_master_martial_participants(p_room uuid,p_owner uuid) returns jsonb
language plpgsql security definer set search_path='' as $participants$
declare r eden_private.rooms;
begin
 select * into r from eden_private.rooms where id=p_room and owner_token=p_owner and master_id=auth.uid() and expires_at>now();
 if not found then raise exception 'Mestre não autorizado'; end if;
 return jsonb_build_object('monsters',coalesce((select jsonb_agg(jsonb_build_object('id',x->>'instanceId','name',x->>'name','agi',x->'agi','cor',x->'cor','guard',x->'guard')) from jsonb_array_elements(r.snapshot->'monsters') x),'[]'::jsonb),
 'players',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'name',c.name,'agi',c.agi,'cor',c.cor,'guard',8+c.agi+(case when c.class_id='duelista' then 1 else 0 end))) from public.eden_health_presence p join public.eden_characters c on c.id=p.character_id where p.room_id=p_room),'[]'::jsonb));
end;
$participants$;
revoke all on function eden_private.martial_history(uuid,uuid),public.eden_master_martial_miss(uuid,uuid,text,uuid),public.eden_master_martial_participants(uuid,uuid) from public,anon,authenticated;
grant execute on function public.eden_master_martial_miss(uuid,uuid,text,uuid),public.eden_master_martial_participants(uuid,uuid) to authenticated;

create or replace function public.eden_character_martial_attack_v2(p_room uuid,p_character uuid,p_item text,p_weapon text,p_target text,p_anchor integer,p_bonus integer[],p_rotation integer,p_origin integer,p_roll jsonb,p_parent uuid) returns uuid language plpgsql security definer set search_path='' as $attack$
declare r eden_private.rooms; spec jsonb; d jsonb; target jsonb; g jsonb; placed jsonb; mode text; i integer; count_bonus integer; v integer; damage_bonus integer; result uuid; n text; original_grid jsonb; final_center integer; test_meta jsonb; label text; prior eden_private.attack_requests; started timestamptz;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into r from eden_private.rooms where id=p_room and expires_at>now() for update;
 if not found then raise exception 'Sala indisponível'; end if;
 spec:=eden_private.martial_catalog(p_item); mode:=spec->>'mode';
 if p_item='marcial:ofensiva:9' then mode:='split2'; end if;
 started:=coalesce((select started_at from eden_private.martial_combat_clock where room_id=p_room),'-infinity'::timestamptz);
 if p_item in ('marcial:ofensiva:4','marcial:ofensiva:7','marcial:defesa:5') then
  select * into prior from eden_private.attack_requests where id=p_parent and room_id=p_room and created_at>=started;
  if not found then raise exception 'Selecione o ataque que ativou esta técnica'; end if;
  if p_item='marcial:defesa:5' then
   if prior.direction<>'monster' or prior.target_id<>p_character::text or prior.martial_info->>'miss' is distinct from 'true' or prior.actor_id<>p_target then raise exception 'Contra-ataque exige o erro corpo a corpo do inimigo'; end if;
  else
   if prior.direction<>'player' or prior.actor_id<>p_character::text or prior.status<>'accepted' or nullif(prior.martial_info->>'weapon','') is null then raise exception 'Ataque físico anterior indisponível'; end if;
   if prior.martial_info->>'item' in ('marcial:ofensiva:4','marcial:ofensiva:7','marcial:defesa:5') then raise exception 'Ataques adicionais não encadeiam outras técnicas'; end if;
   if p_item='marcial:ofensiva:4' and prior.martial_info->>'weapon'<>p_weapon then raise exception 'Use a arma do ataque anterior'; end if;
   if p_item='marcial:ofensiva:7' and (prior.martial_info->>'kill' is distinct from 'true' or prior.target_id=p_target) then raise exception 'Carnificina exige um alvo derrotado e outro inimigo'; end if;
  end if;
  if exists(select 1 from eden_private.attack_requests where room_id=p_room and actor_id=p_character::text and martial_info->>'parent'=p_parent::text and status in ('pending','accepted')) then raise exception 'Esse gatilho já foi utilizado'; end if;
 elsif p_parent is not null then raise exception 'Gatilho inválido'; end if;
 if p_item='marcial:precisao:3' and not exists(select 1 from eden_private.attack_requests where room_id=p_room and actor_id=p_character::text and target_id=p_target and status='accepted' and created_at>=started and coalesce((martial_info->>'damage')::integer,0)>0) then raise exception 'Leitura do Alvo exige ter atingido este inimigo neste combate'; end if;
 if coalesce(mode,'')='' then raise exception 'Esta técnica não é um ataque de arma'; end if;
 select data into d from public.eden_player_items where character_id=p_character and owner_id=auth.uid() and item_id=p_weapon and kind='weapon' and coalesce(data->>'category','') not in ('escudo','roupa');
 if not found then raise exception 'Arma não adquirida'; end if;
 g:=d->'grid'; if jsonb_typeof(g) is distinct from 'array' or jsonb_array_length(g)<>81 then raise exception 'Molde inválido'; end if;
 count_bonus:=case when mode='weapon' then 0 when mode='split2' then 2 when mode='two' then least(2,(select count(*) from jsonb_array_elements(g) x where (x::text)::integer>0)) else 1 end;
 if p_bonus is null or cardinality(p_bonus)<>count_bonus or exists(select 1 from unnest(p_bonus) x where x is null or x<0 or x>80) or (mode<>'split2' and (select count(distinct x) from unnest(p_bonus) x)<>count_bonus) then raise exception 'Seleção de bônus inválida'; end if;
 foreach i in array p_bonus loop
  v:=(g->>i)::integer;
  damage_bonus := case when mode='add2' then 2 else 1 end;
  if v<1 or v+damage_bonus>999 or (mode='numbered' and v<2) then raise exception 'Selecione uma casa atingida válida'; end if;
  g:=jsonb_set(g,array[i::text],to_jsonb(v+damage_bonus));
 end loop;
 select value into target from jsonb_array_elements(r.snapshot->'monsters') where value->>'instanceId'=p_target;
 if target is null then raise exception 'Monstro indisponível'; end if;
 if p_item='marcial:ofensiva:9' and (select sum((x->>'pv')::integer)*2>sum((x->>'max')::integer) from jsonb_array_elements(target->'cells') x) then raise exception 'Execução exige alvo com metade da vida ou menos'; end if;
 original_grid:=g;
 if p_rotation is null or p_rotation not in (0,1,2,3) then raise exception 'Rotação inválida'; end if;
 if p_item<>'marcial:precisao:5' and p_rotation<>0 then raise exception 'A técnica não permite girar o molde'; end if;
 if p_item in ('marcial:precisao:1','marcial:precisao:5') then
  if p_origin is null or p_origin not between 0 and 80 then raise exception 'Fixe a posição original do molde'; end if;
  perform eden_private.attack_grid(original_grid,eden_private.martial_center_anchor(original_grid,p_origin));
  g:=eden_private.martial_rotate(g,p_rotation);
  final_center:=eden_private.martial_anchor_center(g,p_anchor);
  if abs(final_center%9-p_origin%9)+abs(final_center/9-p_origin/9)>1 then raise exception 'O ajuste permite até uma casa ortogonal'; end if;
 else
  if p_origin is not null then raise exception 'A técnica não permite ajuste de posição'; end if;
 end if;
 test_meta:=eden_private.martial_check_roll(p_item,p_roll,true);
 placed:=eden_private.attack_grid(g,p_anchor);
 if exists(select 1 from eden_private.attack_requests where room_id=p_room and actor_id=p_character::text and direction='player' and status='pending') then raise exception 'Aguarde a confirmação do ataque anterior'; end if;
 perform eden_private.martial_spend(p_room,p_character,p_item);
 select name into n from public.eden_characters where id=p_character;
 insert into eden_private.attack_requests(room_id,direction,actor_id,actor_name,target_id,target_name,attack_name,cells,martial_info)
 values(p_room,'player',p_character::text,n,p_target,coalesce(target->>'name','Monstro'),left((spec->>'name')||' · '||coalesce(d->>'name','Arma'),120),placed,jsonb_build_object('item',p_item,'weapon',p_weapon,'rotation',p_rotation,'origin',p_origin,'parent',p_parent,'roll',test_meta,'effect',spec->>'effect')) returning id into result;
 return result;
end;
$attack$;
create or replace function public.eden_character_ability_request(p_room uuid,p_character uuid,p_item text,p_action text,p_payload jsonb) returns uuid language plpgsql security definer set search_path='' as $request$
declare d jsonb; k text; spec jsonb; heal jsonb; w text; n text; result uuid; a jsonb; t uuid; i integer; v integer; total integer:=0; target_count integer:=0; seen uuid[]:=array[]::uuid[]; req eden_private.attack_requests; mitigation integer; c jsonb; structured jsonb; rule jsonb; z text; a_id text; prior eden_private.attack_requests; started timestamptz; h public.eden_player_health; left_pv integer; layer jsonb; absorbed integer; pick integer;
begin
 perform eden_private.require_character(p_room,p_character);
 perform 1 from eden_private.rooms where id=p_room and expires_at>now() for update;
 if not found then raise exception 'Sala indisponível'; end if;
 select data,kind into d,k from public.eden_player_items where character_id=p_character and owner_id=auth.uid() and item_id=p_item and kind in ('spell','martial');
 if not found then raise exception 'Habilidade não adquirida'; end if;
 select world_id,name into w,n from public.eden_characters where id=p_character;
 if k='martial' then spec:=eden_private.martial_catalog(p_item);if spec is null then raise exception 'Técnica inválida'; end if; end if;
 if p_action is null or p_action not in ('effect','heal','defend') or p_payload is null or jsonb_typeof(p_payload)<>'object' or octet_length(p_payload::text)>25000 then raise exception 'Ação inválida'; end if;
 if exists(select 1 from eden_private.ability_requests where room_id=p_room and character_id=p_character and status='pending') then raise exception 'Aguarde a decisão do mestre sobre a habilidade anterior'; end if;
 if p_action='effect' and k='martial' then
  if p_item in ('marcial:defesa:1','marcial:defesa:4','marcial:defesa:7','marcial:defesa:9','marcial:mobilidade:8','marcial:defesa:2') then raise exception 'Use a reação no ataque recebido; Firmeza é passiva'; end if;
  if coalesce(spec->>'mode','')<>'' and p_item not in ('marcial:precisao:6','marcial:precisao:7') then raise exception 'Use esta técnica na ação de ataque'; end if;
  if p_item in ('marcial:precisao:6','marcial:precisao:7') and not (p_payload ? 'roll') then raise exception 'Registre o teste na ação de ataque'; end if;
  rule:=eden_private.martial_effect_rule(p_item);
  if rule is not null then structured:=eden_private.martial_validate_targets(p_room,p_character,rule,p_payload);p_payload:=p_payload||structured; end if;
  if p_item in ('marcial:ofensiva:1','marcial:ofensiva:3','marcial:mobilidade:1','marcial:tatica:5') then
   started:=coalesce((select started_at from eden_private.martial_combat_clock where room_id=p_room),'-infinity'::timestamptz);
   select * into prior from eden_private.attack_requests where id=(p_payload->>'parent')::uuid and room_id=p_room and actor_id=p_character::text and direction='player' and status='accepted' and created_at>=started;
   if not found then raise exception 'Selecione um ataque confirmado neste combate'; end if;
   if p_item='marcial:ofensiva:3' and prior.martial_info->>'kill' is distinct from 'true' then raise exception 'Fúria Curta exige inimigo derrotado'; end if;
   if p_item in ('marcial:ofensiva:1','marcial:tatica:5') then
    if prior.target_id is distinct from p_payload->'targets'->0->>'id' or coalesce((prior.martial_info->>'damage')::integer,0)<=0 then raise exception 'A técnica exige que você tenha atingido o alvo escolhido'; end if;
   end if;
   if exists(select 1 from eden_private.ability_requests where room_id=p_room and character_id=p_character and item_id=p_item and status in ('pending','accepted') and payload->>'parent'=prior.id::text) then raise exception 'Este gatilho já foi usado por esta técnica'; end if;
  end if;
  if p_item in ('marcial:precisao:6','marcial:precisao:7') and p_payload ? 'roll' then perform eden_private.martial_check_roll(p_item,p_payload->'roll',false); end if;
 end if;
 if p_action='heal' then
  heal:=eden_private.heal_catalog(w||':'||substring(p_item from 7));
  if k<>'spell' or heal is null then raise exception 'Esta habilidade não possui cura de PV cadastrada'; end if;
  if jsonb_typeof(p_payload->'targets') is distinct from 'array' then raise exception 'Seleção de cura inválida'; end if;
  for a in select value from jsonb_array_elements(p_payload->'targets') loop
   t:=(a->>'id')::uuid;target_count:=target_count+1;
   if (w='cidadela-sem-sol' and p_item='spell:agua:14' and t<>p_character) or t=any(seen) or not exists(select 1 from public.eden_health_presence p join public.eden_player_health h on h.character_id=p.character_id where p.room_id=p_room and p.character_id=t) then raise exception 'Alvo indisponível'; end if;seen:=array_append(seen,t);
   if jsonb_typeof(a->'cells') is distinct from 'array' or jsonb_array_length(a->'cells')<>81 then raise exception 'Grid de cura inválido'; end if;
   for c in select value from jsonb_array_elements(a->'cells') loop
    if jsonb_typeof(c)<>'number' or (c::text)::numeric<>trunc((c::text)::numeric) or (c::text)::numeric not between 0 and 75 then raise exception 'Valor de cura inválido'; end if;
    total:=total+(c::text)::integer;
   end loop;
  end loop;
  if total not between 1 and (heal->>0)::integer or target_count not between 1 and (heal->>1)::integer then raise exception 'Cura excede o limite da magia'; end if;
 elsif p_action='defend' then
  mitigation:=coalesce((spec->>'mitigation')::integer,0);
  if k<>'martial' or (mitigation=0 and p_item not in ('marcial:defesa:4','marcial:defesa:7')) then raise exception 'Técnica sem reação de dano'; end if;
  select * into req from eden_private.attack_requests where id=(p_payload->>'attack')::uuid and room_id=p_room and direction='monster' and status='pending' for update;
  if not found then raise exception 'Ataque pendente indisponível'; end if;
  if p_item in ('marcial:defesa:4','marcial:defesa:9') then
   if req.target_id=p_character::text then raise exception 'Escolha um ataque contra outro aliado'; end if;
  elsif req.target_id<>p_character::text then raise exception 'O ataque precisa estar direcionado a você'; end if;
  if exists(select 1 from eden_private.ability_requests where room_id=p_room and character_id=p_character and action='defend' and status in ('pending','accepted') and payload->>'attack'=req.id::text) then raise exception 'Você já utilizou uma reação neste ataque'; end if;
  if p_item='marcial:defesa:4' then
   if not exists(select 1 from public.eden_player_health where character_id=p_character) then raise exception 'Configure a própria vida primeiro'; end if;
   perform eden_private.attack_grid(req.cells,(p_payload->>'anchor')::integer);
  elsif p_item='marcial:defesa:7' then
   select * into h from public.eden_player_health where character_id=p_character for update;
   if not found then raise exception 'Vida indisponível'; end if;
   pick:=(p_payload->>'cell')::integer;
   if pick is null or pick not between 0 and 80 or (h.current_grid->>pick)::integer<1 then raise exception 'Escolha uma casa que esteja viva'; end if;
   if eden_private.martial_remaining_pv(h,req.cells,p_room)<>0 then raise exception 'O ataque não seria fatal'; end if;
  end if;
  if mitigation>0 and (jsonb_typeof(p_payload->'cells') is distinct from 'array' or jsonb_array_length(p_payload->'cells')<>81) then raise exception 'Seleção de redução inválida'; end if;
  if mitigation>0 then
   for i in 0..80 loop
    c:=p_payload->'cells'->i;
    if jsonb_typeof(c)<>'number' or (c::text)::numeric<>trunc((c::text)::numeric) or (c::text)::numeric not between 0 and (req.cells->>i)::integer then raise exception 'Redução inválida'; end if;
    total:=total+(c::text)::integer;
   end loop;
   if total not between 1 and mitigation then raise exception 'Redução excede o limite da técnica'; end if;
  end if;
 end if;
 if k='martial' then perform eden_private.martial_spend(p_room,p_character,p_item); end if;
 insert into eden_private.ability_requests(room_id,character_id,actor_name,item_id,name,effect,action,payload)
 values(p_room,p_character,n,p_item,left(coalesce(spec->>'name',d->>'name','Habilidade'),120),left(coalesce(spec->>'effect',d->>'effect',''),2000),p_action,p_payload) returning id into result;
 return result;
end;
$request$;
create or replace function public.eden_master_ability_resolve(p_room uuid,p_owner uuid,p_id uuid,p_accept boolean) returns boolean language plpgsql security definer set search_path='' as $resolve$
declare q eden_private.ability_requests; h public.eden_player_health; a jsonb; t uuid; i integer; v integer; cur integer; mx integer; req eden_private.attack_requests; spec jsonb; mitigation integer; g jsonb; target_label text; layers jsonb; remaining integer; j integer; take integer; prot integer; keep_cell integer;
begin
 perform 1 from eden_private.rooms where id=p_room and owner_token=p_owner and master_id=auth.uid() and expires_at>now() for update;
 if not found then raise exception 'Mestre não autorizado'; end if;
 select * into q from eden_private.ability_requests where id=p_id and room_id=p_room and status='pending' for update;
 if not found or p_accept is null then raise exception 'Proposta já resolvida ou inválida'; end if;
 if p_accept then
  if not exists(select 1 from public.eden_health_presence where room_id=p_room and character_id=q.character_id) then raise exception 'Autor da proposta saiu da sala'; end if;
  if q.action='heal' then
   for a in select value from jsonb_array_elements(q.payload->'targets') loop
    t:=(a->>'id')::uuid;
    if not exists(select 1 from public.eden_health_presence where room_id=p_room and character_id=t) then raise exception 'Alvo saiu da sala'; end if;
    select * into h from public.eden_player_health where character_id=t for update;
    if not found then raise exception 'Vida indisponível'; end if;
    for i in 0..80 loop
     v:=(a->'cells'->>i)::integer; if v=0 then continue; end if;
     cur:=(h.current_grid->>i)::integer; mx:=(h.max_grid->>i)::integer;
     if cur>0 then h.current_grid:=jsonb_set(h.current_grid,array[i::text],to_jsonb(least(mx,cur+v))); end if;
    end loop;
    update public.eden_player_health set current_grid=h.current_grid,revision=revision+1,updated_at=now() where character_id=t;
   end loop;
  elsif q.action='defend' then
   select * into req from eden_private.attack_requests where id=(q.payload->>'attack')::uuid and room_id=p_room and direction='monster' and status='pending' for update;
   if not found then raise exception 'O ataque já foi resolvido. Recuse a proposta.'; end if;
   if q.item_id='marcial:defesa:4' then
    if req.target_id=q.character_id::text then raise exception 'Ataque já redirecionado'; end if;
    select name into target_label from public.eden_characters where id=q.character_id;
    if not exists(select 1 from public.eden_player_health where character_id=q.character_id) then raise exception 'Vida indisponível'; end if;
    g:=eden_private.attack_grid(req.cells,(q.payload->>'anchor')::integer);
    update eden_private.attack_requests set target_id=q.character_id::text,target_name=target_label,cells=g where id=req.id;
   elsif q.item_id='marcial:defesa:7' then
    select * into h from public.eden_player_health where character_id=q.character_id for update;
    if not found or req.target_id<>q.character_id::text then raise exception 'Alvo indisponível'; end if;
    keep_cell:=(q.payload->>'cell')::integer;
    if (h.current_grid->>keep_cell)::integer<1 or eden_private.martial_remaining_pv(h,req.cells,p_room)<>0 then raise exception 'O ataque não é mais fatal. Recuse a proposta.'; end if;
    layers:=case when h.protection_room=p_room then h.protection else '[]'::jsonb end;
    for i in 0..80 loop
     remaining:=(req.cells->>i)::integer;
     if jsonb_array_length(layers)>0 then
      for j in 0..jsonb_array_length(layers)-1 loop
       prot:=coalesce((layers->j->'cells'->>i)::integer,0);take:=least(prot,remaining);
       if take>0 then layers:=jsonb_set(layers,array[j::text,'cells',i::text],to_jsonb(prot-take));remaining:=remaining-take;end if;
       exit when remaining=0;
      end loop;
     end if;
     cur:=greatest(0,(h.current_grid->>i)::integer-remaining);
     if i=keep_cell then cur:=1; end if;
     h.current_grid:=jsonb_set(h.current_grid,array[i::text],to_jsonb(cur));
    end loop;
    update public.eden_player_health set current_grid=h.current_grid,protection=case when h.protection_room=p_room then layers else h.protection end,revision=revision+1,updated_at=now() where character_id=q.character_id;
    update eden_private.attack_requests set status='accepted',resolved_at=now() where id=req.id;
   else
   spec:=eden_private.martial_catalog(q.item_id);mitigation:=(spec->>'mitigation')::integer;g:=req.cells;
   for i in 0..80 loop
    v:=case when mitigation=-1 then (g->>i)::integer else (q.payload->'cells'->>i)::integer end;
    g:=jsonb_set(g,array[i::text],to_jsonb(greatest(0,(g->>i)::integer-v)));
   end loop;
   if mitigation=-1 or not exists(select 1 from jsonb_array_elements(g) x where (x::text)::integer>0) then
    update eden_private.attack_requests set status='rejected',resolved_at=now() where id=req.id;
   else update eden_private.attack_requests set cells=g where id=req.id; end if;
   end if;
  end if;
 end if;
 update eden_private.ability_requests set status=case when p_accept then 'accepted' else 'rejected' end where id=q.id;
 return true;
end;
$resolve$;
create or replace function public.eden_character_martial_state(p_room uuid,p_character uuid) returns jsonb language plpgsql security definer set search_path='' as $state$
begin
 perform eden_private.require_character(p_room,p_character);
 return jsonb_build_object('used',coalesce((select jsonb_object_agg(item_id,used) from eden_private.martial_usage where room_id=p_room and character_id=p_character),'{}'::jsonb),
 'active',eden_private.martial_active(p_room),'history',eden_private.martial_history(p_room,p_character), 'requests',coalesce((select jsonb_agg(to_jsonb(q) order by q.created_at desc) from (select id,name,action,status,created_at,payload from eden_private.ability_requests where room_id=p_room and character_id=p_character order by created_at desc limit 15) q),'[]'::jsonb));
end;
$state$;
create or replace function public.eden_master_martial_reset(p_room uuid,p_owner uuid) returns boolean language plpgsql security definer set search_path='' as $reset$
begin
 perform 1 from eden_private.rooms where id=p_room and owner_token=p_owner and master_id=auth.uid() and expires_at>now() for update;
 if not found then raise exception 'Mestre não autorizado'; end if;
 if exists(select 1 from eden_private.ability_requests where room_id=p_room and status='pending') or exists(select 1 from eden_private.attack_requests where room_id=p_room and status='pending') then raise exception 'Resolva as propostas pendentes antes de iniciar outro combate'; end if;
 delete from eden_private.martial_usage where room_id=p_room;
 insert into eden_private.martial_combat_clock(room_id,started_at) values(p_room,now()) on conflict(room_id) do update set started_at=excluded.started_at;
 update eden_private.ability_requests set expired_at=now() where room_id=p_room and action='effect' and status='accepted' and expired_at is null;
 return true;
end;
$reset$;
revoke all on function eden_private.martial_rotate(jsonb,integer),eden_private.martial_center_anchor(jsonb,integer),eden_private.martial_anchor_center(jsonb,integer),eden_private.martial_check_roll(text,jsonb,boolean),eden_private.martial_remaining_pv(public.eden_player_health,jsonb,uuid),eden_private.martial_effect_rule(text),eden_private.martial_validate_targets(uuid,uuid,jsonb,jsonb),eden_private.martial_active(uuid),eden_private.martial_on_hit() from public,anon,authenticated;
revoke all on function public.eden_character_martial_attack_v2(uuid,uuid,text,text,text,integer,integer[],integer,integer,jsonb,uuid),public.eden_master_martial_active(uuid,uuid),public.eden_master_martial_expire(uuid,uuid,uuid) from public,anon,authenticated;
revoke all on function public.eden_character_martial_attack(uuid,uuid,text,text,text,integer,integer[]) from public,anon,authenticated;
grant execute on function public.eden_character_martial_attack_v2(uuid,uuid,text,text,text,integer,integer[],integer,integer,jsonb,uuid),public.eden_master_martial_active(uuid,uuid),public.eden_master_martial_expire(uuid,uuid,uuid) to authenticated;
create or replace function public.eden_character_attack_player(p_room uuid,p_character uuid,p_item text,p_secondary boolean,p_target text,p_anchor integer)
returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); r eden_private.rooms; d jsonb; k text; target jsonb; g jsonb; n text; result uuid;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into r from eden_private.rooms where id=p_room and expires_at>now() for update;
 if not found then raise exception 'Sala indisponível'; end if;
 select data,kind into d,k from public.eden_player_items where owner_id=u and character_id=p_character and item_id=p_item;
 if not found or k not in ('weapon','spell') or (k='weapon' and coalesce(d->>'category','') in ('escudo','roupa')) then raise exception 'Ataque não adquirido'; end if;
 if p_secondary and (k<>'spell' or coalesce(d->>'second','false')<>'true') then raise exception 'Ataque secundário indisponível'; end if;
 select value into target from jsonb_array_elements(r.snapshot->'monsters') where value->>'instanceId'=p_target;
 if target is null then raise exception 'Monstro indisponível; mestre precisa publicar o encontro atualizado'; end if;
 g:=eden_private.attack_grid(case when p_secondary then d->'secondary' else d->'grid' end,p_anchor);
 if exists(select 1 from eden_private.attack_requests where room_id=p_room and actor_id=p_character::text and direction='player' and status='pending') then raise exception 'Aguarde a confirmação do ataque anterior'; end if;
 select name into n from public.eden_characters where id=p_character and owner_id=u;
 insert into eden_private.attack_requests(room_id,direction,actor_id,actor_name,target_id,target_name,attack_name,cells,martial_info) values(p_room,'player',p_character::text,coalesce(n,'Jogador'),p_target,coalesce(target->>'name','Monstro'),left(coalesce(d->>'name','Ataque'),120)||case when p_secondary then ' (secundário)' else '' end,g,case when k='weapon' then jsonb_build_object('weapon',p_item) else '{}'::jsonb end) returning id into result;
 return result;
end $$;
create or replace function public.eden_attack_resolve_master(p_room uuid,p_owner uuid,p_id uuid,p_accept boolean,p_snapshot jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare r eden_private.rooms; a eden_private.attack_requests; m jsonb; j integer; i integer; pv integer; damage integer; snap jsonb; actual integer:=0; before_total integer:=0; after_total integer:=0; initial_pv integer;
begin
 if p_accept is null then raise exception 'Confirmação inválida'; end if;
 select * into r from eden_private.rooms where id=p_room and owner_token=p_owner and expires_at>now() for update;
 if not found then raise exception 'Credencial do mestre inválida'; end if;
 select * into a from eden_private.attack_requests where id=p_id and room_id=p_room and direction='player' and status='pending' for update;
 if not found then raise exception 'Ataque já resolvido'; end if;
 snap:=r.snapshot;
 if p_accept then
  if p_snapshot is null or jsonb_typeof(p_snapshot->'monsters')<>'array' or octet_length(p_snapshot::text)>2000000 then raise exception 'Encontro inválido'; end if;
  snap:=p_snapshot;
  select (ord-1)::integer,value into j,m from jsonb_array_elements(snap->'monsters') with ordinality as t(value,ord) where value->>'instanceId'=a.target_id;
  if not found or jsonb_array_length(m->'cells')<>81 then raise exception 'Alvo não está mais no encontro'; end if;
  for i in 0..80 loop
   initial_pv:=(m->'cells'->i->>'pv')::integer;damage:=(a.cells->>i)::integer;
   pv:=greatest(0,initial_pv-damage);before_total:=before_total+initial_pv;after_total:=after_total+pv;actual:=actual+initial_pv-pv;
   if damage=0 then continue; end if;
   snap:=jsonb_set(snap,array['monsters',j::text,'cells',i::text,'pv'],to_jsonb(pv));
  end loop;
  update eden_private.rooms set snapshot=snap,updated_at=now(),expires_at=now()+interval '7 days' where id=p_room;
 end if;
 update eden_private.attack_requests set status=case when p_accept then 'accepted' else 'rejected' end,resolved_at=now(),martial_info=coalesce(martial_info,'{}'::jsonb)||jsonb_build_object('damage',actual,'kill',p_accept and before_total>0 and after_total=0) where id=p_id;
 return snap;
end $$;
commit;
