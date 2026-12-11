-- Paragon: técnicas marciais na ficha e ações de suporte.
-- Execute após as migrações anteriores; preserva magias, equipamentos e personagens.
begin;
alter table public.eden_player_items drop constraint if exists eden_player_items_kind_check;
alter table public.eden_player_items add constraint eden_player_items_kind_check check(kind in ('spell','weapon','martial'));
create table if not exists eden_private.martial_usage(
 room_id uuid not null references eden_private.rooms(id) on delete cascade,
 character_id uuid not null references public.eden_characters(id) on delete cascade,
 item_id text not null, used integer not null default 0 check(used>=0),
 primary key(room_id,character_id,item_id)
);
create table if not exists eden_private.ability_requests(
 id uuid primary key default gen_random_uuid(),room_id uuid not null references eden_private.rooms(id) on delete cascade,
 character_id uuid not null references public.eden_characters(id) on delete cascade,
 actor_name text not null, item_id text not null, name text not null,effect text not null,
 action text not null check(action in ('effect','heal','defend')), payload jsonb not null default '{}'::jsonb,
 status text not null default 'pending' check(status in ('pending','accepted','rejected')),created_at timestamptz not null default now()
);
revoke all on eden_private.martial_usage,eden_private.ability_requests from public,anon,authenticated;
create or replace function eden_private.martial_catalog(p_id text) returns jsonb language sql immutable set search_path='' as $catalog$
 select value from jsonb_array_elements('[{"id":"marcial:ofensiva:0","name":"Golpe Brutal","effect":"Ao acertar um ataque físico, adicione +1 PV ao dano total efetivo, em uma casa atingida com PV restantes.","uses":3,"mode":"add1","mitigation":0},{"id":"marcial:ofensiva:1","name":"Pressão Contínua","effect":"Ao acertar, recebe +1 no próximo teste de ataque contra o mesmo alvo até o fim do seu próximo turno.","uses":3,"mode":"","mitigation":0},{"id":"marcial:ofensiva:2","name":"Corte Violento","effect":"Escolha uma casa atingida pelo molde da arma: ela recebe +1 dano. O excesso não passa a outra casa.","uses":3,"mode":"add1","mitigation":0},{"id":"marcial:ofensiva:3","name":"Fúria Curta","effect":"Ao derrotar um inimigo, recebe +1 no próximo teste de ataque até o fim do combate.","uses":3,"mode":"","mitigation":0},{"id":"marcial:ofensiva:4","name":"Ataque Duplo","effect":"Depois de realizar um ataque físico, faça um segundo ataque com a arma, com −2 no teste de acerto. Não ativa outra técnica.","uses":2,"mode":"weapon","mitigation":0},{"id":"marcial:ofensiva:5","name":"Quebra de Guarda","effect":"Ao causar dano, reduza a Guarda do alvo em 1 até o fim do próximo turno dele. Não acumula.","uses":2,"mode":"weapon","mitigation":0},{"id":"marcial:ofensiva:6","name":"Investida Devastadora","effect":"Avance 1 zona e faça um ataque físico. Se acertar, acrescente +1 dano total em uma casa atingida.","uses":2,"mode":"add1","mitigation":0},{"id":"marcial:ofensiva:7","name":"Carnificina","effect":"Ao derrotar um alvo com ataque físico, realize outro ataque básico contra um inimigo na mesma zona. Não ativa outra técnica.","uses":1,"mode":"weapon","mitigation":0},{"id":"marcial:ofensiva:8","name":"Demolidor","effect":"Ao acertar, aumente em 1 o multiplicador de uma casa numerada do molde de ataque (ex.: 2 → 3).","uses":1,"mode":"numbered","mitigation":0},{"id":"marcial:ofensiva:9","name":"Execução","effect":"Contra um alvo com metade dos PV máximos ou menos, acrescente +2 dano total se acertar. Distribua apenas em casas atingidas.","uses":1,"mode":"add2","mitigation":0},{"id":"marcial:defesa:0","name":"Postura Defensiva","effect":"Receba +1 Guarda até o início do seu próximo turno.","uses":3,"mode":"","mitigation":0},{"id":"marcial:defesa:1","name":"Aparo Básico","effect":"Ao receber dano de um ataque, reduza o dano total em 1 PV, mínimo zero.","uses":3,"mode":"","mitigation":1},{"id":"marcial:defesa:2","name":"Firmeza","effect":"Receba +1 em testes para resistir a empurrões, quedas e deslocamentos forçados. Enquanto adquirida.","uses":0,"mode":"","mitigation":0},{"id":"marcial:defesa:3","name":"Proteção Instintiva","effect":"Quando um inimigo entrar na sua zona, receba +1 Guarda contra os ataques dele até o fim do turno dele.","uses":3,"mode":"","mitigation":0},{"id":"marcial:defesa:4","name":"Interceptação","effect":"Receba, no lugar de um aliado na mesma zona, um ataque direcionado a ele. O teste usa sua Guarda e seu grid.","uses":2,"mode":"","mitigation":0},{"id":"marcial:defesa:5","name":"Contra-ataque","effect":"Se um inimigo errar um ataque corpo a corpo contra você, faça um ataque básico contra ele. Não ativa outra técnica.","uses":2,"mode":"weapon","mitigation":0},{"id":"marcial:defesa:6","name":"Muralha","effect":"Até o início do seu próximo turno, outros aliados na mesma zona recebem +1 Guarda.","uses":2,"mode":"","mitigation":0},{"id":"marcial:defesa:7","name":"Última Resistência","effect":"Ao receber dano que o derrotaria, permaneça com 1 PV em uma casa que estava viva antes do ataque. Uma vez por combate.","uses":1,"mode":"","mitigation":0},{"id":"marcial:defesa:8","name":"Guarda Inabalável","effect":"Até o início do seu próximo turno, receba +2 Guarda e não pode ser deslocado à força.","uses":1,"mode":"","mitigation":0},{"id":"marcial:defesa:9","name":"Escudo Vivo","effect":"Quando um aliado da mesma zona sofrer dano, reduza o dano recebido por ele em até 2 PV.","uses":1,"mode":"","mitigation":2},{"id":"marcial:mobilidade:0","name":"Passo Rápido","effect":"Pode percorrer 1 zona adicional neste turno, respeitando obstáculos e terreno.","uses":3,"mode":"","mitigation":0},{"id":"marcial:mobilidade:1","name":"Recuo Seguro","effect":"Após atacar, pode mover-se 1 zona adicional, se houver passagem.","uses":3,"mode":"","mitigation":0},{"id":"marcial:mobilidade:2","name":"Deslocamento Leve","effect":"Ignore a primeira penalidade de terreno difícil no turno.","uses":3,"mode":"","mitigation":0},{"id":"marcial:mobilidade:3","name":"Esquiva Curta","effect":"Antes do teste de um ataque inimigo, receba +1 Guarda contra ele até o início do seu turno.","uses":3,"mode":"","mitigation":0},{"id":"marcial:mobilidade:4","name":"Investida","effect":"Mova até 1 zona e faça um ataque físico com +1 no teste de acerto.","uses":2,"mode":"weapon","mitigation":0},{"id":"marcial:mobilidade:5","name":"Dança de Batalha","effect":"Divida seu deslocamento normal antes e depois do ataque no mesmo turno.","uses":2,"mode":"","mitigation":0},{"id":"marcial:mobilidade:6","name":"Salto Tático","effect":"Mude 1 zona usando seu deslocamento, sem provocar reações de saída da zona. Não atravessa obstáculos.","uses":2,"mode":"","mitigation":0},{"id":"marcial:mobilidade:7","name":"Passo Fantasma","effect":"Percorra até 2 zonas adicionais antes ou depois do ataque, sem reações de saída. Não atravessa obstáculos sólidos.","uses":1,"mode":"","mitigation":0},{"id":"marcial:mobilidade:8","name":"Evasão Total","effect":"Anule todo o dano de um ataque que acertou você. Uma vez por combate.","uses":1,"mode":"","mitigation":-1},{"id":"marcial:mobilidade:9","name":"Assalto Relâmpago","effect":"Mova até 2 zonas, faça um ataque físico e mova até 1 zona adicional, se houver passagem.","uses":1,"mode":"weapon","mitigation":0},{"id":"marcial:precisao:0","name":"Concentração","effect":"Receba +1 no próximo teste de ataque físico neste turno.","uses":3,"mode":"weapon","mitigation":0},{"id":"marcial:precisao:1","name":"Ajuste de Golpe","effect":"Após acertar, reposicione o molde da arma em uma casa ortogonal antes de aplicar o dano.","uses":3,"mode":"weapon","mitigation":0},{"id":"marcial:precisao:2","name":"Mão Firme","effect":"Ignore uma penalidade de acerto em um ataque à distância.","uses":3,"mode":"weapon","mitigation":0},{"id":"marcial:precisao:3","name":"Leitura do Alvo","effect":"Receba +1 no teste de ataque contra um alvo que você já atingiu neste combate.","uses":3,"mode":"weapon","mitigation":0},{"id":"marcial:precisao:4","name":"Ponto Fraco","effect":"Escolha uma casa atingida pelo molde da arma: ela recebe +2 dano, limitado aos PV disponíveis.","uses":2,"mode":"add2","mitigation":0},{"id":"marcial:precisao:5","name":"Rotação Perfeita","effect":"Após acertar, gire o molde da arma em 90°, 180° ou 270° e reposicione em até uma casa ortogonal antes do dano.","uses":2,"mode":"weapon","mitigation":0},{"id":"marcial:precisao:6","name":"Acerto Calculado","effect":"Após rolar os 2d6 comuns de um ataque físico, rerrole um deles e mantenha o novo resultado.","uses":2,"mode":"weapon","mitigation":0},{"id":"marcial:precisao:7","name":"Acerto Absoluto","effect":"Repita os 2d6 comuns de um ataque físico que errou. Mantenha o novo resultado.","uses":1,"mode":"weapon","mitigation":0},{"id":"marcial:precisao:8","name":"Perfuração Exata","effect":"Ignore 1 ponto de Guarda do alvo ao resolver este ataque físico.","uses":1,"mode":"weapon","mitigation":0},{"id":"marcial:precisao:9","name":"Golpe Cirúrgico","effect":"Escolha até duas casas atingidas pelo molde da arma; cada uma recebe +1 dano, limitado aos PV disponíveis.","uses":1,"mode":"two","mitigation":0},{"id":"marcial:tatica:0","name":"Provocação","effect":"Escolha um inimigo na mesma zona: ele recebe −1 no próximo teste de ataque contra outro aliado, até o fim do próximo turno dele.","uses":3,"mode":"","mitigation":0},{"id":"marcial:tatica:1","name":"Ordem Rápida","effect":"Um aliado na mesma zona recebe +1 no próximo teste de ataque até o fim do próximo turno dele.","uses":3,"mode":"","mitigation":0},{"id":"marcial:tatica:2","name":"Leitura de Combate","effect":"Receba +1 no seu teste de Iniciativa no começo do combate.","uses":1,"mode":"","mitigation":0},{"id":"marcial:tatica:3","name":"Marcação","effect":"Marque um inimigo na mesma zona. Ele recebe −1 Guarda contra ataques de seus aliados até o fim do seu próximo turno.","uses":3,"mode":"","mitigation":0},{"id":"marcial:tatica:4","name":"Desarme","effect":"Ao acertar um ataque físico, o alvo fica sem usar a arma empunhada até o fim do próximo turno dele. Não afeta armas naturais nem impede outros ataques.","uses":2,"mode":"weapon","mitigation":0},{"id":"marcial:tatica:5","name":"Pressão Coordenada","effect":"Ao acertar um alvo, o próximo aliado que o atacar recebe +1 no teste, até o fim do próximo turno do alvo.","uses":2,"mode":"","mitigation":0},{"id":"marcial:tatica:6","name":"Trava de Movimento","effect":"Ao acertar um ataque físico, impeça o deslocamento voluntário do alvo no próximo turno dele.","uses":2,"mode":"weapon","mitigation":0},{"id":"marcial:tatica:7","name":"Comando Estratégico","effect":"Até dois aliados na mesma zona recebem +1 nos testes de ataque até o fim do próximo turno de cada um.","uses":1,"mode":"","mitigation":0},{"id":"marcial:tatica:8","name":"Antecipação","effect":"Antes de rolar Iniciativa, escolha um inimigo: ele recebe −2 no teste de Iniciativa e −1 no primeiro teste de ataque do combate.","uses":1,"mode":"","mitigation":0},{"id":"marcial:tatica:9","name":"Domínio de Campo","effect":"Escolha a sua zona ou uma adjacente. Inimigos que estiverem nela recebem −1 Guarda enquanto permanecerem na zona, até o início do seu próximo turno.","uses":1,"mode":"","mitigation":0}]'::jsonb) where value->>'id'=p_id
$catalog$;
create or replace function eden_private.heal_catalog(p_key text) returns jsonb language sql immutable set search_path='' as $heal$
 select ('{"jardim-do-eden:agua:6":[8,1],"jardim-do-eden:agua:9":[20,3],"jardim-do-eden:gelo:6":[12,1],"jardim-do-eden:luz:2":[8,1],"jardim-do-eden:luz:5":[15,2],"jardim-do-eden:luz:7":[28,3],"jardim-do-eden:natureza:2":[10,1],"jardim-do-eden:natureza:6":[18,2],"jardim-do-eden:fenix:1":[10,1],"jardim-do-eden:fenix:5":[18,2],"jardim-do-eden:fenix:8":[24,1],"jardim-do-eden:alma:0":[24,1],"jardim-do-eden:alma:5":[40,3],"jardim-do-eden:alma:9":[75,4],"cidadela-sem-sol:agua:6":[4,1],"cidadela-sem-sol:agua:9":[7,3],"cidadela-sem-sol:agua:14":[3,1]}'::jsonb)->p_key
$heal$;
revoke all on function eden_private.martial_catalog(text),eden_private.heal_catalog(text) from public,anon,authenticated;
create or replace function eden_private.martial_spend(p_room uuid,p_character uuid,p_item text) returns void language plpgsql security definer set search_path='' as $spend$
declare spec jsonb; cap integer; n integer;
begin
 spec:=eden_private.martial_catalog(p_item);
 if spec is null or not exists(select 1 from public.eden_player_items where character_id=p_character and owner_id=auth.uid() and item_id=p_item and kind='martial') then raise exception 'Técnica não adquirida'; end if;
 cap:=(spec->>'uses')::integer;
 if cap=0 then return; end if;
 insert into eden_private.martial_usage(room_id,character_id,item_id,used) values(p_room,p_character,p_item,1)
 on conflict(room_id,character_id,item_id) do update set used=eden_private.martial_usage.used+1 where eden_private.martial_usage.used<cap returning used into n;
 if n is null then raise exception 'Sem utilizações disponíveis neste combate'; end if;
end;
$spend$;
revoke all on function eden_private.martial_spend(uuid,uuid,text) from public,anon,authenticated;
create or replace function public.eden_character_martial_state(p_room uuid,p_character uuid) returns jsonb language plpgsql security definer set search_path='' as $state$
begin
 perform eden_private.require_character(p_room,p_character);
 return jsonb_build_object('used',coalesce((select jsonb_object_agg(item_id,used) from eden_private.martial_usage where room_id=p_room and character_id=p_character),'{}'::jsonb),
 'requests',coalesce((select jsonb_agg(to_jsonb(q) order by q.created_at desc) from (select id,name,action,status,created_at from eden_private.ability_requests where room_id=p_room and character_id=p_character order by created_at desc limit 15) q),'[]'::jsonb));
end;
$state$;
create or replace function public.eden_character_martial_attack(p_room uuid,p_character uuid,p_item text,p_weapon text,p_target text,p_anchor integer,p_bonus integer[]) returns uuid language plpgsql security definer set search_path='' as $attack$
declare r eden_private.rooms; spec jsonb; d jsonb; target jsonb; g jsonb; placed jsonb; mode text; i integer; count_bonus integer; v integer; damage_bonus integer; result uuid; n text;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into r from eden_private.rooms where id=p_room and expires_at>now() for update;
 if not found then raise exception 'Sala indisponível'; end if;
 spec:=eden_private.martial_catalog(p_item); mode:=spec->>'mode';
 if coalesce(mode,'')='' then raise exception 'Esta técnica não é um ataque de arma'; end if;
 select data into d from public.eden_player_items where character_id=p_character and owner_id=auth.uid() and item_id=p_weapon and kind='weapon' and coalesce(data->>'category','') not in ('escudo','roupa');
 if not found then raise exception 'Arma não adquirida'; end if;
 g:=d->'grid'; if jsonb_typeof(g) is distinct from 'array' or jsonb_array_length(g)<>81 then raise exception 'Molde inválido'; end if;
 count_bonus:=case when mode='weapon' then 0 when mode='two' then least(2,(select count(*) from jsonb_array_elements(g) x where (x::text)::integer>0)) else 1 end;
 if p_bonus is null or cardinality(p_bonus)<>count_bonus or exists(select 1 from unnest(p_bonus) x where x is null or x<0 or x>80) or (select count(distinct x) from unnest(p_bonus) x)<>count_bonus then raise exception 'Seleção de bônus inválida'; end if;
 foreach i in array p_bonus loop
  v:=(g->>i)::integer;
  damage_bonus := case when mode='add2' then 2 else 1 end;
  if v<1 or v+damage_bonus>999 or (mode='numbered' and v<2) then raise exception 'Selecione uma casa atingida válida'; end if;
  g:=jsonb_set(g,array[i::text],to_jsonb(v+damage_bonus));
 end loop;
 select value into target from jsonb_array_elements(r.snapshot->'monsters') where value->>'instanceId'=p_target;
 if target is null then raise exception 'Monstro indisponível'; end if;
 if p_item='marcial:ofensiva:9' and (select sum((x->>'pv')::integer)*2>sum((x->>'max')::integer) from jsonb_array_elements(target->'cells') x) then raise exception 'Execução exige alvo com metade da vida ou menos'; end if;
 placed:=eden_private.attack_grid(g,p_anchor);
 if exists(select 1 from eden_private.attack_requests where room_id=p_room and actor_id=p_character::text and direction='player' and status='pending') then raise exception 'Aguarde a confirmação do ataque anterior'; end if;
 perform eden_private.martial_spend(p_room,p_character,p_item);
 select name into n from public.eden_characters where id=p_character;
 insert into eden_private.attack_requests(room_id,direction,actor_id,actor_name,target_id,target_name,attack_name,cells)
 values(p_room,'player',p_character::text,n,p_target,coalesce(target->>'name','Monstro'),left((spec->>'name')||' · '||coalesce(d->>'name','Arma'),120),placed) returning id into result;
 return result;
end;
$attack$;
create or replace function public.eden_character_ability_request(p_room uuid,p_character uuid,p_item text,p_action text,p_payload jsonb) returns uuid language plpgsql security definer set search_path='' as $request$
declare d jsonb; k text; spec jsonb; heal jsonb; w text; n text; result uuid; a jsonb; t uuid; i integer; v integer; total integer:=0; target_count integer:=0; seen uuid[]:=array[]::uuid[]; req eden_private.attack_requests; mitigation integer; c jsonb;
begin
 perform eden_private.require_character(p_room,p_character);
 select data,kind into d,k from public.eden_player_items where character_id=p_character and owner_id=auth.uid() and item_id=p_item and kind in ('spell','martial');
 if not found then raise exception 'Habilidade não adquirida'; end if;
 select world_id,name into w,n from public.eden_characters where id=p_character;
 if k='martial' then spec:=eden_private.martial_catalog(p_item);if spec is null then raise exception 'Técnica inválida'; end if; end if;
 if p_action is null or p_action not in ('effect','heal','defend') or p_payload is null or jsonb_typeof(p_payload)<>'object' or octet_length(p_payload::text)>25000 then raise exception 'Ação inválida'; end if;
 if exists(select 1 from eden_private.ability_requests where room_id=p_room and character_id=p_character and status='pending') then raise exception 'Aguarde a decisão do mestre sobre a habilidade anterior'; end if;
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
  if k<>'martial' or mitigation=0 then raise exception 'Técnica sem redução direta de dano'; end if;
  select * into req from eden_private.attack_requests where id=(p_payload->>'attack')::uuid and room_id=p_room and direction='monster' and status='pending' for update;
  if not found or (p_item<>'marcial:defesa:9' and req.target_id<>p_character::text) then raise exception 'Ataque pendente indisponível'; end if;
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
create or replace function public.eden_master_ability_list(p_room uuid,p_owner uuid) returns jsonb language plpgsql security definer set search_path='' as $list$
begin
 if not exists(select 1 from eden_private.rooms where id=p_room and owner_token=p_owner and master_id=auth.uid() and expires_at>now()) then raise exception 'Mestre não autorizado'; end if;
 update eden_private.ability_requests q set status='rejected' where q.room_id=p_room and q.status='pending' and not exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.character_id=q.character_id);
 return coalesce((select jsonb_agg(to_jsonb(q) order by q.created_at) from (select a.*,case when a.action='heal' then (select jsonb_agg(jsonb_build_object('name',c.name,'cells',t->'cells')) from jsonb_array_elements(a.payload->'targets') t join public.eden_characters c on c.id=(t->>'id')::uuid) else '[]'::jsonb end as heal_targets,case when a.action='defend' then (select target_name from eden_private.attack_requests where id=(a.payload->>'attack')::uuid) else null end as defense_target from eden_private.ability_requests a where a.room_id=p_room and a.status='pending') q),'[]'::jsonb);
end;
$list$;
create or replace function public.eden_master_ability_resolve(p_room uuid,p_owner uuid,p_id uuid,p_accept boolean) returns boolean language plpgsql security definer set search_path='' as $resolve$
declare q eden_private.ability_requests; h public.eden_player_health; a jsonb; t uuid; i integer; v integer; cur integer; mx integer; req eden_private.attack_requests; spec jsonb; mitigation integer; g jsonb;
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
 update eden_private.ability_requests set status=case when p_accept then 'accepted' else 'rejected' end where id=q.id;
 return true;
end;
$resolve$;
create or replace function public.eden_master_martial_reset(p_room uuid,p_owner uuid) returns boolean language plpgsql security definer set search_path='' as $reset$
begin
 perform 1 from eden_private.rooms where id=p_room and owner_token=p_owner and master_id=auth.uid() and expires_at>now() for update;
 if not found then raise exception 'Mestre não autorizado'; end if;
 if exists(select 1 from eden_private.ability_requests where room_id=p_room and status='pending') or exists(select 1 from eden_private.attack_requests where room_id=p_room and status='pending') then raise exception 'Resolva as propostas pendentes antes de iniciar outro combate'; end if;
 delete from eden_private.martial_usage where room_id=p_room;
 return true;
end;
$reset$;
revoke all on function public.eden_character_martial_state(uuid,uuid),public.eden_character_martial_attack(uuid,uuid,text,text,text,integer,integer[]),public.eden_character_ability_request(uuid,uuid,text,text,jsonb),public.eden_master_ability_list(uuid,uuid),public.eden_master_ability_resolve(uuid,uuid,uuid,boolean),public.eden_master_martial_reset(uuid,uuid) from public,anon,authenticated;
grant execute on function public.eden_character_martial_state(uuid,uuid),public.eden_character_martial_attack(uuid,uuid,text,text,text,integer,integer[]),public.eden_character_ability_request(uuid,uuid,text,text,jsonb),public.eden_master_ability_list(uuid,uuid),public.eden_master_ability_resolve(uuid,uuid,uuid,boolean),public.eden_master_martial_reset(uuid,uuid) to authenticated;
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
 insert into eden_private.attack_requests(room_id,direction,actor_id,actor_name,target_id,target_name,attack_name,cells) values(p_room,'player',p_character::text,coalesce(n,'Jogador'),p_target,coalesce(target->>'name','Monstro'),left(coalesce(d->>'name','Ataque'),120)||case when p_secondary then ' (secundário)' else '' end,g) returning id into result;
 return result;
end $$;
create or replace function public.eden_character_attack_resolve(p_room uuid,p_character uuid,p_id uuid,p_accept boolean)
returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); a eden_private.attack_requests; h public.eden_player_health; layers jsonb; i integer; k integer; remaining integer; v integer; take integer;
begin
 if p_accept is null then raise exception 'Confirmação inválida'; end if;
 perform eden_private.require_character(p_room,p_character);
 perform 1 from eden_private.rooms where id=p_room and expires_at>now() for update;
 if not found then raise exception 'Sala indisponível'; end if;
 perform 1 from public.eden_health_presence where owner_id=u and room_id=p_room for update;
 if not found then raise exception 'Jogador fora da sala'; end if;
 select * into a from eden_private.attack_requests where id=p_id and room_id=p_room and direction='monster' and target_id=p_character::text and status='pending' for update;
 if not found then raise exception 'Ataque já resolvido ou não autorizado'; end if;
 if exists(select 1 from eden_private.ability_requests where room_id=p_room and status='pending' and action='defend' and payload->>'attack'=p_id::text) then raise exception 'Aguarde o mestre resolver a proposta de defesa antes de confirmar ou recusar o ataque'; end if;
 if p_accept then
  select * into h from public.eden_player_health where owner_id=u and character_id=p_character for update;
  if not found then raise exception 'Configure sua vida'; end if;
  layers:=case when h.protection_room=p_room then h.protection else '[]'::jsonb end;
  for i in 0..80 loop
   remaining:=(a.cells->>i)::integer;
   if remaining=0 then continue; end if;
   if jsonb_array_length(layers)>0 then
    for k in 0..jsonb_array_length(layers)-1 loop
     v:=coalesce((layers->k->'cells'->>i)::integer,0); take:=least(v,remaining);
     if take>0 then layers:=jsonb_set(layers,array[k::text,'cells',i::text],to_jsonb(v-take)); remaining:=remaining-take; end if;
     exit when remaining=0;
    end loop;
   end if;
   h.current_grid:=jsonb_set(h.current_grid,array[i::text],to_jsonb(greatest(0,(h.current_grid->>i)::integer-remaining)));
  end loop;
  update public.eden_player_health set current_grid=h.current_grid,protection=case when h.protection_room=p_room then layers else h.protection end,revision=revision+1,updated_at=now() where owner_id=u and character_id=p_character;
 end if;
 update eden_private.attack_requests set status=case when p_accept then 'accepted' else 'rejected' end,resolved_at=now() where id=p_id;
 return true;
end $$;
commit;
