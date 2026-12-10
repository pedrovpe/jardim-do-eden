-- Migração mínima: habilita Cidadela sem Sol sem alterar salas existentes.
-- Execute no SQL Editor de um projeto que já usa salas-portal-supabase.sql.
begin;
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
commit;
