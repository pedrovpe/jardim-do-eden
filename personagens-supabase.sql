-- Personagens por conta e universo. Execute depois das migrações anteriores.
-- Uma transação: em caso de erro nenhuma alteração é aplicada.
begin;
create table if not exists public.eden_characters(
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references auth.users(id) on delete cascade,
 world_id text not null,
 name text not null check(char_length(btrim(name)) between 1 and 60),
 level integer not null default 1 check(level between 1 and 12),
 created_at timestamptz not null default now(),
 unique(id,owner_id)
);
alter table public.eden_characters enable row level security;
revoke all on public.eden_characters from public,anon,authenticated;
alter table public.eden_player_items add column if not exists character_id uuid;
alter table public.eden_player_health add column if not exists character_id uuid;
alter table public.eden_health_presence add column if not exists character_id uuid;
-- Create one imported character only for existing data that has no character.
insert into public.eden_characters(owner_id,world_id,name)
select u.id,'jardim-do-eden',left(coalesce(nullif(split_part(u.email,'@',1),''),'Personagem'),60)
from auth.users u
where (exists(select 1 from public.eden_player_items i where i.owner_id=u.id and i.character_id is null)
or exists(select 1 from public.eden_player_health h where h.owner_id=u.id and h.character_id is null))
and not exists(select 1 from public.eden_characters c where c.owner_id=u.id and c.world_id='jardim-do-eden');
update public.eden_player_items i set character_id=(select c.id from public.eden_characters c where c.owner_id=i.owner_id and c.world_id='jardim-do-eden' order by c.created_at,c.id limit 1) where i.character_id is null;
update public.eden_player_health h set character_id=(select c.id from public.eden_characters c where c.owner_id=h.owner_id and c.world_id='jardim-do-eden' order by c.created_at,c.id limit 1) where h.character_id is null;
alter table public.eden_player_items alter column character_id set not null;
alter table public.eden_player_health alter column character_id set not null;
alter table public.eden_player_items drop constraint if exists eden_player_items_pkey;
alter table public.eden_player_items add primary key(character_id,item_id);
alter table public.eden_player_health drop constraint if exists eden_player_health_pkey;
alter table public.eden_player_health add primary key(character_id);
alter table public.eden_player_items drop constraint if exists eden_items_character_owner_fk;
alter table public.eden_player_items add constraint eden_items_character_owner_fk foreign key(character_id,owner_id) references public.eden_characters(id,owner_id) on delete cascade;
alter table public.eden_player_health drop constraint if exists eden_health_character_owner_fk;
alter table public.eden_player_health add constraint eden_health_character_owner_fk foreign key(character_id,owner_id) references public.eden_characters(id,owner_id) on delete cascade;
alter table public.eden_health_presence drop constraint if exists eden_presence_character_owner_fk;
alter table public.eden_health_presence add constraint eden_presence_character_owner_fk foreign key(character_id,owner_id) references public.eden_characters(id,owner_id) on delete cascade;
create index if not exists eden_characters_owner_world on public.eden_characters(owner_id,world_id);
-- Cancel requests made under the old account-based participant IDs; retain history.
update eden_private.attack_requests a set status='rejected',resolved_at=now() where status='pending' and
 ((direction='player' and exists(select 1 from auth.users u where u.id::text=a.actor_id)) or
 (direction='monster' and exists(select 1 from auth.users u where u.id::text=a.target_id)));

create or replace function public.eden_character_list(p_room uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); w text; result jsonb;
begin
 select r.world_id into w from eden_private.rooms r join public.eden_health_presence p on p.room_id=r.id where p.owner_id=u and r.id=p_room and r.expires_at>now();
 if w is null then raise exception 'Entre na sala primeiro'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'name',c.name,'level',c.level,'current',coalesce((select sum((v.value::text)::numeric) from jsonb_array_elements(h.current_grid) as v(value)),0),'max',coalesce((select sum((v.value::text)::numeric) from jsonb_array_elements(h.max_grid) as v(value)),0)) order by c.created_at,c.id),'[]'::jsonb) into result
 from public.eden_characters c left join public.eden_player_health h on h.character_id=c.id where c.owner_id=u and c.world_id=w;
 return result;
end $$;
create or replace function public.eden_character_create(p_room uuid,p_name text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); w text; c public.eden_characters;
begin
 select r.world_id into w from eden_private.rooms r join public.eden_health_presence p on p.room_id=r.id where p.owner_id=u and r.id=p_room and r.expires_at>now() for update of p;
 if w is null then raise exception 'Entre na sala primeiro'; end if;
 if p_name is null or char_length(btrim(p_name)) not between 1 and 60 then raise exception 'Informe um nome de até 60 caracteres'; end if;
 insert into public.eden_characters(owner_id,world_id,name) values(u,w,btrim(p_name)) returning * into c;
 return jsonb_build_object('id',c.id,'name',c.name,'level',c.level,'current',0,'max',0);
end $$;
create or replace function public.eden_character_select(p_room uuid,p_character uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); r eden_private.rooms; c public.eden_characters; previous uuid;
begin
 select * into r from eden_private.rooms where id=p_room and expires_at>now() for update;
 if not found or r.world_id is null then raise exception 'Sala indisponível'; end if;
 select character_id into previous from public.eden_health_presence where owner_id=u and room_id=p_room for update;
 if not found then raise exception 'Entre na sala primeiro'; end if;
 select * into c from public.eden_characters where id=p_character and owner_id=u and world_id=r.world_id;
 if not found then raise exception 'Personagem indisponível neste universo'; end if;
 if previous is distinct from c.id and previous is not null then
  update eden_private.attack_requests set status='rejected',resolved_at=now() where room_id=p_room and status='pending' and ((direction='player' and actor_id=previous::text) or (direction='monster' and target_id=previous::text));
 end if;
 update public.eden_health_presence set character_id=c.id where owner_id=u and room_id=p_room;
 return jsonb_build_object('id',c.id,'name',c.name,'level',c.level);
end $$;
create or replace function eden_private.require_character(p_room uuid,p_character uuid)
returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); c uuid;
begin
 if u is null or p_character is null then raise exception 'Selecione um personagem'; end if;
 perform 1 from eden_private.rooms where id=p_room and expires_at>now() for update;
 if not found then raise exception 'Sala indisponível'; end if;
 select p.character_id into c from public.eden_health_presence p join public.eden_characters ch on ch.id=p.character_id and ch.owner_id=p.owner_id join eden_private.rooms r on r.id=p.room_id and r.world_id=ch.world_id where p.owner_id=u and p.room_id=p_room for update of p;
 if c is distinct from p_character then raise exception 'Personagem ou sala mudou. Entre novamente.'; end if;
 return c;
end $$;
revoke all on function eden_private.require_character(uuid,uuid) from public,anon,authenticated;
revoke all on function public.eden_character_list(uuid),public.eden_character_create(uuid,text),public.eden_character_select(uuid,uuid) from public,anon,authenticated;
grant execute on function public.eden_character_list(uuid),public.eden_character_create(uuid,text),public.eden_character_select(uuid,uuid) to authenticated;
create or replace function public.eden_room_join_named(p_name text,p_password text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); r eden_private.rooms; attempt_record eden_private.room_join_attempts; n integer;
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 if p_name is null or char_length(btrim(p_name)) not between 3 and 60 or p_password is null or octet_length(p_password)>72 then return jsonb_build_object('error','Nome ou senha inválidos'); end if;
 insert into eden_private.room_join_attempts(user_id) values(u) on conflict(user_id) do nothing;
 select * into attempt_record from eden_private.room_join_attempts where user_id=u for update;
 if attempt_record.window_start<=now()-interval '1 minute' then
  update eden_private.room_join_attempts set attempts=0,window_start=now() where user_id=u;
  attempt_record.attempts:=0;
 end if;
 if attempt_record.attempts>=5 then return jsonb_build_object('error','Muitas tentativas. Aguarde um minuto.'); end if;
 update eden_private.room_join_attempts set attempts=attempts+1 where user_id=u;
 select * into r from eden_private.rooms where name_key=lower(btrim(p_name)) and expires_at>now() for update;
 if not found then return jsonb_build_object('error','Nome ou senha incorretos, ou sala indisponível'); end if;
 if r.password_hash is null or eden_private.room_password(p_password,r.password_hash) is distinct from r.password_hash then return jsonb_build_object('error','Nome ou senha incorretos, ou sala indisponível'); end if;
 if r.master_id=u then return jsonb_build_object('error','Você é o mestre desta sala. Entre pelo modo Mestre.'); end if;
 -- Capacity is enforced under the room row lock, not merely in the interface.
 select count(*) into n from public.eden_health_presence where room_id=r.id and owner_id<>u;
 if n>=r.player_limit then return jsonb_build_object('error','Sala cheia'); end if;
 -- Retire pending proposals from the character previously used by this account.
 perform 1 from public.eden_health_presence where owner_id=u for update;
 update eden_private.attack_requests req set status='rejected',resolved_at=now()
 where req.status='pending' and exists(select 1 from public.eden_health_presence p
 where p.owner_id=u and p.room_id=req.room_id and ((req.direction='player' and req.actor_id=p.character_id::text) or (req.direction='monster' and req.target_id=p.character_id::text)));
 insert into public.eden_health_presence(owner_id,room_id) values(u,r.id)
 on conflict(owner_id) do update set room_id=excluded.room_id,joined_at=now(),character_id=null;
 update eden_private.room_join_attempts set attempts=0 where user_id=u;
 return jsonb_build_object('room',r.id,'name',r.room_name,'world',r.world_id,'limit',r.player_limit);
end $$;
create or replace function public.eden_room_resume_player(p_room uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('room',r.id,'name',r.room_name,'world',r.world_id,'limit',r.player_limit,'character_id',p.character_id)
 from eden_private.rooms r join public.eden_health_presence p on p.room_id=r.id
 where p.owner_id=auth.uid() and r.id=p_room and r.master_id is not null and r.expires_at>now();
$$;
create or replace function public.eden_room_leave_named(p_room uuid)
returns boolean language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null then raise exception 'Login obrigatório'; end if;
 perform 1 from eden_private.rooms where id=p_room for update;
 update eden_private.attack_requests a set status='rejected',resolved_at=now() where a.room_id=p_room and a.status='pending' and exists(select 1 from public.eden_health_presence p where p.owner_id=auth.uid() and p.room_id=p_room and ((a.direction='player' and a.actor_id=p.character_id::text) or (a.direction='monster' and a.target_id=p.character_id::text)));
 delete from public.eden_health_presence where owner_id=auth.uid() and room_id=p_room;
 return found;
end $$;
create or replace function public.eden_health_list(p_room uuid default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); valid boolean; result jsonb;
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 valid:=exists(select 1 from public.eden_health_presence p join eden_private.rooms r on r.id=p.room_id where p.owner_id=u and p.room_id=p_room and p.character_id is not null and r.expires_at>now());
 select coalesce(jsonb_agg(jsonb_build_object('owner_id',c.id,'name',c.name,'level',c.level,'current_grid',h.current_grid,'max_grid',h.max_grid,'revision',coalesce(h.revision,0),'mine',p.owner_id=u) order by (p.owner_id=u) desc,c.id),'[]'::jsonb) into result
 from public.eden_health_presence p join public.eden_characters c on c.id=p.character_id and c.owner_id=p.owner_id left join public.eden_player_health h on h.character_id=c.id where valid and p.room_id=p_room;
 return jsonb_build_object('room_active',valid,'players',result);
end $$;
create or replace function eden_private.character_health_save(p_character uuid,p_current jsonb,p_max jsonb,p_revision bigint)
returns bigint language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); i integer; c numeric; m numeric; v bigint;
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 if p_current is null or p_max is null or jsonb_typeof(p_current)<>'array' or jsonb_typeof(p_max)<>'array' then raise exception 'Grid inválido'; end if;
 if jsonb_array_length(p_current)<>81 or jsonb_array_length(p_max)<>81 then raise exception 'Grid inválido'; end if;
 for i in 0..80 loop
  if jsonb_typeof(p_current->i)<>'number' or jsonb_typeof(p_max->i)<>'number' then raise exception 'PV inválido'; end if;
  c := (p_current->>i)::numeric; m := (p_max->>i)::numeric;
  if c<>trunc(c) or m<>trunc(m) or c<0 or m<0 or c>m or m>999999 then raise exception 'PV inválido'; end if;
 end loop;
 if p_revision=0 then
  insert into public.eden_player_health(owner_id,character_id,current_grid,max_grid) values(u,p_character,p_current,p_max) on conflict(character_id) do nothing returning revision into v;
 else
  update public.eden_player_health set current_grid=p_current,max_grid=p_max,revision=revision+1,updated_at=now() where owner_id=u and character_id=p_character and revision=p_revision returning revision into v;
 end if;
 if v is null then raise exception 'Vida alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 return v;
end;
$$;
revoke all on function eden_private.character_health_save(uuid,jsonb,jsonb,bigint) from public,anon,authenticated;
create or replace function public.eden_health_list_v2(p_room uuid default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare r jsonb; out_rows jsonb; u uuid := auth.uid();
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 r := public.eden_health_list(p_room);
 select coalesce(jsonb_agg(j || jsonb_build_object('protection',case when h.protection_room is not distinct from p_room then coalesce(h.protection,'[]'::jsonb) else '[]'::jsonb end) order by (j->>'mine')::boolean desc),'[]'::jsonb)
 into out_rows from jsonb_array_elements(r->'players') j
 left join public.eden_player_health h on h.character_id=(j->>'owner_id')::uuid;
 return jsonb_set(r,'{players}',out_rows);
end;
$$;
create or replace function public.eden_character_health_save(p_character uuid,p_current jsonb,p_max jsonb,p_revision bigint,p_protection jsonb,p_room uuid)
returns bigint language plpgsql security definer set search_path='' as $$
declare u uuid := auth.uid(); e jsonb; n jsonb; v bigint; item text; old_entries jsonb; old_room uuid; seen text[] := array[]::text[];
 saved_pattern jsonb; old_entry jsonb; pattern_row jsonb; cell_limit numeric; total_limit numeric; layer_total numeric; saved_total numeric;
begin
 perform eden_private.require_character(p_room,p_character);
 if p_protection is null or jsonb_typeof(p_protection)<>'array' then raise exception 'Proteção inválida'; end if;
 if jsonb_array_length(p_protection)>50 then raise exception 'Proteção inválida'; end if;
 select protection,protection_room into old_entries,old_room from public.eden_player_health where owner_id=u and character_id=p_character;
 for e in select value from jsonb_array_elements(p_protection) loop
  item := e->>'item_id';
  if item is null or char_length(item)>100 or item=any(seen) then raise exception 'Equipamento inválido'; end if;
  seen := array_append(seen,item);
  if not exists(select 1 from public.eden_player_items where owner_id=u and character_id=p_character and item_id=item and kind='weapon' and data->>'category' in ('escudo','roupa')) and not (old_room is not distinct from p_room and coalesce(old_entries,'[]'::jsonb) @> jsonb_build_array(jsonb_build_object('item_id',item))) then raise exception 'Proteção não adquirida'; end if;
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
   where owner_id=u and character_id=p_character and item_id=item and kind='weapon' and data->>'category' in ('escudo','roupa');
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
 v := eden_private.character_health_save(p_character,p_current,p_max,p_revision);
 update public.eden_player_health set protection=p_protection,protection_room=p_room where owner_id=u and character_id=p_character;
 return v;
end;
$$;
create or replace function public.eden_master_health_list(p_room uuid,p_owner uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 if not exists(select 1 from eden_private.rooms where id=p_room and owner_token=p_owner and expires_at>now()) then raise exception 'Sala expirada ou credencial do mestre inválida'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('owner_id',a.id,'name',a.name,'level',a.level,'current_grid',h.current_grid,'max_grid',h.max_grid,'revision',coalesce(h.revision,0),'protection',case when h.protection_room=p_room then h.protection else '[]'::jsonb end) order by a.id),'[]'::jsonb) into result
 from public.eden_health_presence p join public.eden_characters a on a.id=p.character_id and a.owner_id=p.owner_id left join public.eden_player_health h on h.character_id=a.id where p.room_id=p_room;
 return result;
end;
$$;
create or replace function public.eden_master_health_apply(p_room uuid,p_owner uuid,p_player uuid,p_cells integer[],p_damage boolean,p_step integer,p_revision bigint)
returns bigint language plpgsql security definer set search_path='' as $$
declare h public.eden_player_health%rowtype; i integer; k integer; remaining integer; cur integer; m integer; v integer; take integer; layers jsonb; rev bigint;
begin
 perform 1 from eden_private.rooms where id=p_room and owner_token=p_owner and expires_at>now() for update;
 if not found then raise exception 'Sala expirada ou credencial do mestre inválida'; end if;
 perform 1 from public.eden_health_presence where character_id=p_player and room_id=p_room for update;
 if not found then raise exception 'Jogador não pertence à sala'; end if;
 if p_cells is null or cardinality(p_cells) not between 1 and 81 or p_step is null or p_step not between 1 and 999999 or p_damage is null or p_revision is null then raise exception 'Seleção inválida'; end if;
 if exists(select 1 from unnest(p_cells) x where x is null or x<0 or x>80) then raise exception 'Casa inválida'; end if;
 select * into h from public.eden_player_health where character_id=p_player for update;
 if not found then raise exception 'O jogador precisa configurar e salvar sua vida primeiro'; end if;
 if h.revision<>p_revision then raise exception 'A vida mudou desde a última consulta. Sincronize e repita o ataque.'; end if;
 layers := case when h.protection_room=p_room then h.protection else '[]'::jsonb end;
 for i in select distinct x from unnest(p_cells) x loop
  cur := (h.current_grid->>i)::integer; m := (h.max_grid->>i)::integer; remaining := p_step;
  if p_damage then
   if jsonb_array_length(layers)>0 then
    for k in 0..jsonb_array_length(layers)-1 loop
     v := coalesce((layers->k->'cells'->>i)::integer,0); take := least(v,remaining);
     if take>0 then layers := jsonb_set(layers,array[k::text,'cells',i::text],to_jsonb(v-take)); remaining := remaining-take; end if;
     exit when remaining=0;
    end loop;
   end if;
   cur := greatest(0,cur-remaining);
  else
   cur := least(m,cur+p_step);
  end if;
  h.current_grid := jsonb_set(h.current_grid,array[i::text],to_jsonb(cur));
 end loop;
 update public.eden_player_health set current_grid=h.current_grid,protection=case when h.protection_room=p_room then layers else h.protection end,revision=revision+1,updated_at=now() where character_id=p_player returning revision into rev;
 return rev;
end;
$$;
create or replace function public.eden_character_attack_player(p_room uuid,p_character uuid,p_item text,p_secondary boolean,p_target text,p_anchor integer)
returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); r eden_private.rooms; d jsonb; k text; target jsonb; g jsonb; n text; result uuid;
begin
 perform eden_private.require_character(p_room,p_character);
 select * into r from eden_private.rooms where id=p_room and expires_at>now() for update;
 if not found then raise exception 'Sala indisponível'; end if;
 select data,kind into d,k from public.eden_player_items where owner_id=u and character_id=p_character and item_id=p_item;
 if not found or (k='weapon' and coalesce(d->>'category','') in ('escudo','roupa')) then raise exception 'Ataque não adquirido'; end if;
 if p_secondary and (k<>'spell' or coalesce(d->>'second','false')<>'true') then raise exception 'Ataque secundário indisponível'; end if;
 select value into target from jsonb_array_elements(r.snapshot->'monsters') where value->>'instanceId'=p_target;
 if target is null then raise exception 'Monstro indisponível; mestre precisa publicar o encontro atualizado'; end if;
 g:=eden_private.attack_grid(case when p_secondary then d->'secondary' else d->'grid' end,p_anchor);
 if exists(select 1 from eden_private.attack_requests where room_id=p_room and actor_id=p_character::text and direction='player' and status='pending') then raise exception 'Aguarde a confirmação do ataque anterior'; end if;
 select name into n from public.eden_characters where id=p_character and owner_id=u;
 insert into eden_private.attack_requests(room_id,direction,actor_id,actor_name,target_id,target_name,attack_name,cells) values(p_room,'player',p_character::text,coalesce(n,'Jogador'),p_target,coalesce(target->>'name','Monstro'),left(coalesce(d->>'name','Ataque'),120)||case when p_secondary then ' (secundário)' else '' end,g) returning id into result;
 return result;
end $$;
create or replace function public.eden_attack_monster(p_room uuid,p_owner uuid,p_monster text,p_player uuid,p_name text,p_grid jsonb,p_anchor integer)
returns uuid language plpgsql security definer set search_path='' as $$
declare r eden_private.rooms; a jsonb; n text; g jsonb; result uuid;
begin
 select * into r from eden_private.rooms where id=p_room and owner_token=p_owner and expires_at>now() for update;
 if not found then raise exception 'Credencial do mestre inválida'; end if;
 select value into a from jsonb_array_elements(r.snapshot->'monsters') where value->>'instanceId'=p_monster;
 if a is null then raise exception 'Publique o encontro antes de atacar'; end if;
 select u.name into n from public.eden_health_presence p join public.eden_characters u on u.id=p.character_id and u.owner_id=p.owner_id join public.eden_player_health h on h.character_id=u.id where p.character_id=p_player and p.room_id=p_room;
 if not found then raise exception 'Jogador indisponível ou sem vida configurada'; end if;
 g:=eden_private.attack_grid(p_grid,p_anchor);
 if exists(select 1 from eden_private.attack_requests where room_id=p_room and actor_id=p_monster and direction='monster' and status='pending') then raise exception 'Aguarde a confirmação do ataque anterior deste monstro'; end if;
 insert into eden_private.attack_requests(room_id,direction,actor_id,actor_name,target_id,target_name,attack_name,cells) values(p_room,'monster',p_monster,coalesce(a->>'name','Monstro'),p_player::text,coalesce(n,'Jogador'),left(coalesce(nullif(p_name,''),'Ataque'),120),g) returning id into result;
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
-- Joining the room and selecting its character are distinct steps.
create or replace function public.eden_health_join(p_room uuid) returns boolean
language plpgsql security definer set search_path='' as $$
begin
 return exists(select 1 from public.eden_health_presence p join public.eden_characters c on c.id=p.character_id and c.owner_id=p.owner_id join eden_private.rooms r on r.id=p.room_id and r.world_id=c.world_id where p.owner_id=auth.uid() and p.room_id=p_room and r.expires_at>now());
end $$;
-- Disable obsolete account-wide writes; the new client always passes a character ID.
revoke all on function public.eden_health_save(jsonb,jsonb,bigint),public.eden_health_save_v2(jsonb,jsonb,bigint,jsonb,uuid),public.eden_attack_player(uuid,text,boolean,text,integer),public.eden_attack_resolve_player(uuid,uuid,boolean) from public,anon,authenticated;
revoke all on function public.eden_character_health_save(uuid,jsonb,jsonb,bigint,jsonb,uuid),public.eden_character_attack_player(uuid,uuid,text,boolean,text,integer),public.eden_character_attack_resolve(uuid,uuid,uuid,boolean) from public,anon,authenticated;
grant execute on function public.eden_character_health_save(uuid,jsonb,jsonb,bigint,jsonb,uuid),public.eden_character_attack_player(uuid,uuid,text,boolean,text,integer),public.eden_character_attack_resolve(uuid,uuid,uuid,boolean) to authenticated;
commit;
