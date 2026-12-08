-- Jardim do Éden · Vida dos jogadores. Execute uma vez no SQL Editor.
begin;
create table if not exists public.eden_player_health (
 owner_id uuid primary key references auth.users(id) on delete cascade,
 current_grid jsonb not null,
 max_grid jsonb not null,
 revision bigint not null default 1,
 updated_at timestamptz not null default now()
);
create table if not exists public.eden_health_presence (
 owner_id uuid primary key references auth.users(id) on delete cascade,
 room_id uuid not null,
 joined_at timestamptz not null default now()
);
alter table public.eden_player_health enable row level security;
alter table public.eden_health_presence enable row level security;
revoke all on public.eden_player_health, public.eden_health_presence from public, anon, authenticated;
-- No direct client access. All writes derive identity from the verified JWT.
create or replace function public.eden_health_room_valid(p_room uuid)
returns boolean language plpgsql security definer set search_path = '' as $$
declare v jsonb;
begin
 if p_room is null then return false; end if;
 select to_jsonb(public.eden_read_room(p_room)) into v;
 return v is not null and v <> 'null'::jsonb and v <> '{}'::jsonb and v <> '[]'::jsonb and v <> 'false'::jsonb;
end;
$$;
revoke all on function public.eden_health_room_valid(uuid) from public, anon, authenticated;
create or replace function public.eden_health_join(p_room uuid)
returns boolean language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid();
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 if not public.eden_health_room_valid(p_room) then return false; end if;
 insert into public.eden_health_presence(owner_id,room_id) values(u,p_room)
 on conflict(owner_id) do update set room_id=excluded.room_id,joined_at=now();
 return true;
end;
$$;
create or replace function public.eden_health_list(p_room uuid default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); valid boolean := false; result jsonb;
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 if p_room is not null then
  valid := public.eden_health_room_valid(p_room) and exists(select 1 from public.eden_health_presence p where p.owner_id=u and p.room_id=p_room);
 end if;
 select coalesce(jsonb_agg(jsonb_build_object('owner_id',a.id,'name',split_part(coalesce(a.email,'Jogador'),'@',1),'current_grid',h.current_grid,'max_grid',h.max_grid,'revision',coalesce(h.revision,0),'mine',a.id=u) order by (a.id=u) desc,a.id),'[]'::jsonb) into result
 from auth.users a left join public.eden_player_health h on h.owner_id=a.id
 where a.id=u or (valid and exists(select 1 from public.eden_health_presence p where p.owner_id=a.id and p.room_id=p_room));
 return jsonb_build_object('room_active',valid,'players',result);
end;
$$;
create or replace function public.eden_health_save(p_current jsonb,p_max jsonb,p_revision bigint)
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
  insert into public.eden_player_health(owner_id,current_grid,max_grid) values(u,p_current,p_max) on conflict(owner_id) do nothing returning revision into v;
 else
  update public.eden_player_health set current_grid=p_current,max_grid=p_max,revision=revision+1,updated_at=now() where owner_id=u and revision=p_revision returning revision into v;
 end if;
 if v is null then raise exception 'Vida alterada em outro dispositivo. Sincronize antes de salvar.'; end if;
 return v;
end;
$$;
revoke all on function public.eden_health_join(uuid),public.eden_health_list(uuid),public.eden_health_save(jsonb,jsonb,bigint) from public, anon, authenticated;
grant execute on function public.eden_health_join(uuid),public.eden_health_list(uuid),public.eden_health_save(jsonb,jsonb,bigint) to authenticated;
commit;
