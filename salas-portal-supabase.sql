-- Portal RPG: salas por universo, nome e senha. Requer o SQL de salas e vida-supabase.sql.
-- Migração aditiva: não apaga contas, fichas nem salas antigas.
begin;
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
alter table eden_private.rooms add column if not exists master_id uuid references auth.users(id) on delete cascade;
alter table eden_private.rooms add column if not exists world_id text;
alter table eden_private.rooms add column if not exists room_name text;
alter table eden_private.rooms add column if not exists name_key text;
alter table eden_private.rooms add column if not exists password_hash text;
alter table eden_private.rooms add column if not exists player_limit integer;
create unique index if not exists eden_named_room_name on eden_private.rooms(name_key) where name_key is not null;
create table if not exists eden_private.room_join_attempts (
 user_id uuid primary key references auth.users(id) on delete cascade,
 window_start timestamptz not null default now(), attempts integer not null default 0
);
alter table eden_private.room_join_attempts enable row level security;
revoke all on eden_private.room_join_attempts from public,anon,authenticated;

-- Resolve pgcrypto's actual schema, including installations outside extensions.
create or replace function eden_private.room_password(p_password text,p_hash text default null)
returns text language plpgsql security definer set search_path='' as $$
declare ns text; result text;
begin
 select n.nspname into ns from pg_catalog.pg_extension e join pg_catalog.pg_namespace n on n.oid=e.extnamespace where e.extname='pgcrypto';
 if ns is null then raise exception 'pgcrypto indisponível'; end if;
 if p_hash is null then
  execute pg_catalog.format('select %I.crypt($1,%I.gen_salt(''bf'',10))',ns,ns) into result using p_password;
 else
  execute pg_catalog.format('select %I.crypt($1,$2)',ns) into result using p_password,p_hash;
 end if;
 return result;
end $$;
revoke all on function eden_private.room_password(text,text) from public,anon,authenticated;

create or replace function public.eden_room_create_named(p_world text,p_name text,p_password text,p_limit integer)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); r eden_private.rooms; k text:=lower(btrim(p_name));
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 if p_world is null or p_world not in ('jardim-do-eden','cidadela-sem-sol') then raise exception 'Universo indisponível'; end if;
 if p_name is null or char_length(btrim(p_name)) not between 3 and 60 then raise exception 'Nome: 3 a 60 caracteres'; end if;
 if p_password is null or char_length(p_password)<4 or octet_length(p_password)>72 then raise exception 'Senha: mínimo 4 caracteres e máximo 72 bytes'; end if;
 if p_limit is null or p_limit not between 1 and 20 then raise exception 'Escolha de 1 a 20 jogadores'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(k,0));
 update eden_private.rooms set name_key=null where name_key=k and expires_at<=now();
 if exists(select 1 from eden_private.rooms where name_key=k) then raise exception 'Já existe uma sala com esse nome'; end if;
 insert into eden_private.rooms(master_id,world_id,room_name,name_key,password_hash,player_limit)
 values(u,p_world,btrim(p_name),k,eden_private.room_password(p_password),p_limit) returning * into r;
 return jsonb_build_object('room',r.id,'owner',r.owner_token,'name',r.room_name,'world',r.world_id,'limit',r.player_limit,'snapshot',r.snapshot);
end $$;

create or replace function public.eden_room_list_mine()
returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('room',r.id,'name',r.room_name,'world',r.world_id,'limit',r.player_limit,'players',(select count(*) from public.eden_health_presence p where p.room_id=r.id)) order by r.updated_at desc),'[]'::jsonb)
 from eden_private.rooms r where r.master_id=auth.uid() and r.expires_at>now();
$$;

create or replace function public.eden_room_resume_master(p_room uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('room',r.id,'owner',r.owner_token,'name',r.room_name,'world',r.world_id,'limit',r.player_limit,'snapshot',r.snapshot)
 from eden_private.rooms r where r.id=p_room and r.master_id=auth.uid() and r.expires_at>now();
$$;

create or replace function public.eden_room_join_named(p_name text,p_password text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); r eden_private.rooms; a eden_private.room_join_attempts; n integer;
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 if p_name is null or char_length(btrim(p_name)) not between 3 and 60 or p_password is null or octet_length(p_password)>72 then return jsonb_build_object('error','Nome ou senha inválidos'); end if;
 insert into eden_private.room_join_attempts(user_id) values(u) on conflict(user_id) do nothing;
 select * into a from eden_private.room_join_attempts where user_id=u for update;
 if a.window_start<=now()-interval '1 minute' then
  update eden_private.room_join_attempts set attempts=0,window_start=now() where user_id=u;
  a.attempts:=0;
 end if;
 if a.attempts>=5 then return jsonb_build_object('error','Muitas tentativas. Aguarde um minuto.'); end if;
 update eden_private.room_join_attempts set attempts=attempts+1 where user_id=u;
 select * into r from eden_private.rooms where name_key=lower(btrim(p_name)) and expires_at>now() for update;
 if not found then return jsonb_build_object('error','Nome ou senha incorretos, ou sala indisponível'); end if;
 if r.password_hash is null or eden_private.room_password(p_password,r.password_hash) is distinct from r.password_hash then return jsonb_build_object('error','Nome ou senha incorretos, ou sala indisponível'); end if;
 if r.master_id=u then return jsonb_build_object('error','Você é o mestre desta sala. Entre pelo modo Mestre.'); end if;
 -- Capacity is enforced under the room row lock, not merely in the interface.
 select count(*) into n from public.eden_health_presence where room_id=r.id and owner_id<>u;
 if n>=r.player_limit then return jsonb_build_object('error','Sala cheia'); end if;
 insert into public.eden_health_presence(owner_id,room_id) values(u,r.id)
 on conflict(owner_id) do update set room_id=excluded.room_id,joined_at=now();
 update eden_private.room_join_attempts set attempts=0 where user_id=u;
 return jsonb_build_object('room',r.id,'name',r.room_name,'world',r.world_id,'limit',r.player_limit);
end $$;

create or replace function public.eden_room_resume_player(p_room uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('room',r.id,'name',r.room_name,'world',r.world_id,'limit',r.player_limit)
 from eden_private.rooms r join public.eden_health_presence p on p.room_id=r.id
 where p.owner_id=auth.uid() and r.id=p_room and r.master_id is not null and r.expires_at>now();
$$;
create or replace function public.eden_room_leave_named(p_room uuid)
returns boolean language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null then raise exception 'Login obrigatório'; end if;
 delete from public.eden_health_presence where owner_id=auth.uid() and room_id=p_room;
 return found;
end $$;

-- Named rooms cannot be read or joined simply by discovering their UUID.
-- Legacy rooms retain their previous access behavior.
create or replace function public.eden_read_room(p_room uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object('snapshot',r.snapshot,'updated_at',r.updated_at,'expires_at',r.expires_at)
 from eden_private.rooms r where r.id=p_room and r.expires_at>now()
 and (r.master_id is null or r.master_id=auth.uid() or exists(select 1 from public.eden_health_presence p where p.room_id=r.id and p.owner_id=auth.uid()));
$$;
create or replace function public.eden_health_join(p_room uuid) returns boolean
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); r eden_private.rooms;
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 select * into r from eden_private.rooms where id=p_room and expires_at>now() for update;
 if not found then return false; end if;
 if r.master_id is not null then
  return exists(select 1 from public.eden_health_presence p where p.owner_id=u and p.room_id=p_room);
 end if;
 insert into public.eden_health_presence(owner_id,room_id) values(u,p_room)
 on conflict(owner_id) do update set room_id=excluded.room_id,joined_at=now();
 return true;
end $$;
revoke all on function public.eden_room_create_named(text,text,text,integer),public.eden_room_list_mine(),public.eden_room_resume_master(uuid),public.eden_room_join_named(text,text),public.eden_room_resume_player(uuid),public.eden_room_leave_named(uuid) from public,anon,authenticated;
grant execute on function public.eden_room_create_named(text,text,text,integer),public.eden_room_list_mine(),public.eden_room_resume_master(uuid),public.eden_room_join_named(text,text),public.eden_room_resume_player(uuid),public.eden_room_leave_named(uuid) to authenticated;
commit;
