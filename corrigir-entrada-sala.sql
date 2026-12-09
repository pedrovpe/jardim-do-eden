-- Paragon: correção da entrada em salas após migração de personagens.
-- Executar somente se personagens-supabase.sql já foi aplicado.
begin;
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
revoke all on function public.eden_room_join_named(text,text) from public,anon,authenticated;
grant execute on function public.eden_room_join_named(text,text) to authenticated;
commit;
