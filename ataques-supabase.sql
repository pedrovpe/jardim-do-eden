-- Jardim do Éden: propostas de ataque com confirmação. Execute após os SQLs de vida/proteção/mestre.
begin;
create table if not exists eden_private.attack_requests(
 id uuid primary key default gen_random_uuid(),
 room_id uuid not null references eden_private.rooms(id) on delete cascade,
 direction text not null check(direction in ('player','monster')),
 actor_id text not null, actor_name text not null, target_id text not null, target_name text not null,
 attack_name text not null, cells jsonb not null, status text not null default 'pending' check(status in ('pending','accepted','rejected')),
 created_at timestamptz not null default now(), resolved_at timestamptz
);
alter table eden_private.attack_requests enable row level security;
revoke all on eden_private.attack_requests from public,anon,authenticated;
create index if not exists eden_attack_room_idx on eden_private.attack_requests(room_id,status,created_at);
create or replace function eden_private.attack_grid(p_grid jsonb,p_anchor integer)
returns jsonb language plpgsql set search_path='' as $$
declare i integer; n integer; minx integer:=9; miny integer:=9; x integer; y integer; out_grid jsonb:='[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb;
begin
 if p_anchor is null or p_anchor not between 0 and 80 or p_grid is null or jsonb_typeof(p_grid)<>'array' then raise exception 'Molde inválido'; end if;
 if jsonb_array_length(p_grid)<>81 then raise exception 'Molde inválido'; end if;
 for i in 0..80 loop
  if jsonb_typeof(p_grid->i)<>'number' then raise exception 'Dano inválido'; end if;
  if (p_grid->>i)::numeric not between 0 and 999 or (p_grid->>i)::numeric<>trunc((p_grid->>i)::numeric) then raise exception 'Dano inválido'; end if;
  if (p_grid->>i)::integer>0 then minx:=least(minx,i%9); miny:=least(miny,i/9); end if;
 end loop;
 if minx=9 then raise exception 'Molde sem dano'; end if;
 for i in 0..80 loop
  n:=(p_grid->>i)::integer; if n=0 then continue; end if;
  x:=p_anchor%9+i%9-minx; y:=p_anchor/9+i/9-miny;
  if x>8 or y>8 then raise exception 'O molde não cabe nesta posição'; end if;
  out_grid:=jsonb_set(out_grid,array[(y*9+x)::text],to_jsonb(n));
 end loop;
 return out_grid;
end $$;
create or replace function public.eden_attack_list(p_room uuid,p_owner uuid default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare r eden_private.rooms; u uuid:=auth.uid();
begin
 select * into r from eden_private.rooms where id=p_room and expires_at>now();
 if not found then raise exception 'Sala indisponível'; end if;
 if p_owner is distinct from r.owner_token and (u is null or not exists(select 1 from public.eden_health_presence where owner_id=u and room_id=p_room)) then raise exception 'Entre na sala com sua conta'; end if;
 return coalesce((select jsonb_agg(to_jsonb(a) order by created_at) from eden_private.attack_requests a where room_id=p_room and status='pending'),'[]'::jsonb);
end $$;
create or replace function public.eden_attack_player(p_room uuid,p_item text,p_secondary boolean,p_target text,p_anchor integer)
returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); r eden_private.rooms; d jsonb; k text; target jsonb; g jsonb; n text; result uuid;
begin
 if u is null or not exists(select 1 from public.eden_health_presence where owner_id=u and room_id=p_room) then raise exception 'Entre na sala com sua conta'; end if;
 select * into r from eden_private.rooms where id=p_room and expires_at>now() for update;
 if not found then raise exception 'Sala indisponível'; end if;
 select data,kind into d,k from public.eden_player_items where owner_id=u and item_id=p_item;
 if not found or (k='weapon' and coalesce(d->>'category','') in ('escudo','roupa')) then raise exception 'Ataque não adquirido'; end if;
 if p_secondary and (k<>'spell' or coalesce(d->>'second','false')<>'true') then raise exception 'Ataque secundário indisponível'; end if;
 select value into target from jsonb_array_elements(r.snapshot->'monsters') where value->>'instanceId'=p_target;
 if target is null then raise exception 'Monstro indisponível; mestre precisa publicar o encontro atualizado'; end if;
 g:=eden_private.attack_grid(case when p_secondary then d->'secondary' else d->'grid' end,p_anchor);
 if exists(select 1 from eden_private.attack_requests where room_id=p_room and actor_id=u::text and direction='player' and status='pending') then raise exception 'Aguarde a confirmação do ataque anterior'; end if;
 select split_part(email,'@',1) into n from auth.users where id=u;
 insert into eden_private.attack_requests(room_id,direction,actor_id,actor_name,target_id,target_name,attack_name,cells) values(p_room,'player',u::text,coalesce(n,'Jogador'),p_target,coalesce(target->>'name','Monstro'),left(coalesce(d->>'name','Ataque'),120)||case when p_secondary then ' (secundário)' else '' end,g) returning id into result;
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
 select split_part(u.email,'@',1) into n from public.eden_health_presence p join auth.users u on u.id=p.owner_id join public.eden_player_health h on h.owner_id=p.owner_id where p.owner_id=p_player and p.room_id=p_room;
 if not found then raise exception 'Jogador indisponível ou sem vida configurada'; end if;
 g:=eden_private.attack_grid(p_grid,p_anchor);
 if exists(select 1 from eden_private.attack_requests where room_id=p_room and actor_id=p_monster and direction='monster' and status='pending') then raise exception 'Aguarde a confirmação do ataque anterior deste monstro'; end if;
 insert into eden_private.attack_requests(room_id,direction,actor_id,actor_name,target_id,target_name,attack_name,cells) values(p_room,'monster',p_monster,coalesce(a->>'name','Monstro'),p_player::text,coalesce(n,'Jogador'),left(coalesce(nullif(p_name,''),'Ataque'),120),g) returning id into result;
 return result;
end $$;
create or replace function public.eden_attack_resolve_player(p_room uuid,p_id uuid,p_accept boolean)
returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); a eden_private.attack_requests; h public.eden_player_health; layers jsonb; i integer; k integer; remaining integer; v integer; take integer;
begin
 if u is null or p_accept is null then raise exception 'Login obrigatório'; end if;
 perform 1 from eden_private.rooms where id=p_room and expires_at>now() for update;
 if not found then raise exception 'Sala indisponível'; end if;
 perform 1 from public.eden_health_presence where owner_id=u and room_id=p_room for update;
 if not found then raise exception 'Jogador fora da sala'; end if;
 select * into a from eden_private.attack_requests where id=p_id and room_id=p_room and direction='monster' and target_id=u::text and status='pending' for update;
 if not found then raise exception 'Ataque já resolvido ou não autorizado'; end if;
 if p_accept then
  select * into h from public.eden_player_health where owner_id=u for update;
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
  update public.eden_player_health set current_grid=h.current_grid,protection=case when h.protection_room=p_room then layers else h.protection end,revision=revision+1,updated_at=now() where owner_id=u;
 end if;
 update eden_private.attack_requests set status=case when p_accept then 'accepted' else 'rejected' end,resolved_at=now() where id=p_id;
 return true;
end $$;
create or replace function public.eden_attack_resolve_master(p_room uuid,p_owner uuid,p_id uuid,p_accept boolean,p_snapshot jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare r eden_private.rooms; a eden_private.attack_requests; m jsonb; j integer; i integer; pv integer; damage integer; snap jsonb;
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
   damage:=(a.cells->>i)::integer; if damage=0 then continue; end if;
   pv:=greatest(0,(m->'cells'->i->>'pv')::integer-damage);
   snap:=jsonb_set(snap,array['monsters',j::text,'cells',i::text,'pv'],to_jsonb(pv));
  end loop;
  update eden_private.rooms set snapshot=snap,updated_at=now(),expires_at=now()+interval '7 days' where id=p_room;
 end if;
 update eden_private.attack_requests set status=case when p_accept then 'accepted' else 'rejected' end,resolved_at=now() where id=p_id;
 return snap;
end $$;
revoke all on function eden_private.attack_grid(jsonb,integer) from public,anon,authenticated;
revoke all on function public.eden_attack_list(uuid,uuid),public.eden_attack_player(uuid,text,boolean,text,integer),public.eden_attack_monster(uuid,uuid,text,uuid,text,jsonb,integer),public.eden_attack_resolve_player(uuid,uuid,boolean),public.eden_attack_resolve_master(uuid,uuid,uuid,boolean,jsonb) from public,anon,authenticated;
grant execute on function public.eden_attack_list(uuid,uuid),public.eden_attack_monster(uuid,uuid,text,uuid,text,jsonb,integer),public.eden_attack_resolve_master(uuid,uuid,uuid,boolean,jsonb) to anon,authenticated;
grant execute on function public.eden_attack_player(uuid,text,boolean,text,integer),public.eden_attack_resolve_player(uuid,uuid,boolean) to authenticated;
commit;
