-- Jardim do Éden · Catálogo permanente e privado de ataques do mestre.
-- Execute uma vez no projeto Supabase utilizado pelo site.
begin;
create table if not exists eden_private.monster_attack_catalogs (
 key_hash text primary key,
 catalog jsonb not null default '{}'::jsonb,
 revision bigint not null default 0,
 updated_at timestamptz not null default now()
);
alter table eden_private.monster_attack_catalogs enable row level security;
revoke all on eden_private.monster_attack_catalogs from public,anon,authenticated;
create or replace function eden_private.monster_catalog_hash(p_key text)
returns text language plpgsql immutable set search_path='' as $$
begin
 if p_key is null or p_key !~ '^[a-f0-9]{64}$' then raise exception 'Chave privada inválida'; end if;
 return pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(p_key,'UTF8')),'hex');
end $$;
create or replace function public.eden_monster_catalog_create(p_room uuid,p_owner uuid,p_key text)
returns boolean language plpgsql security definer set search_path='' as $$
begin
 if not exists(select 1 from eden_private.rooms where id=p_room and owner_token=p_owner and expires_at>now()) then raise exception 'Crie ou recupere uma sala válida como mestre'; end if;
 insert into eden_private.monster_attack_catalogs(key_hash) values(eden_private.monster_catalog_hash(p_key)) on conflict do nothing;
 return true;
end $$;
create or replace function public.eden_monster_catalog_read(p_key text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare r eden_private.monster_attack_catalogs;
begin
 select * into r from eden_private.monster_attack_catalogs where key_hash=eden_private.monster_catalog_hash(p_key);
 if not found then raise exception 'Catálogo não encontrado. Confira a chave privada e o projeto'; end if;
 return jsonb_build_object('catalog',r.catalog,'revision',r.revision,'updated_at',r.updated_at);
end $$;
create or replace function public.eden_monster_catalog_save(p_key text,p_revision bigint,p_catalog jsonb)
returns bigint language plpgsql security definer set search_path='' as $$
declare species text; attacks jsonb; attack jsonb; n jsonb; r bigint; seen text[]; count_items int:=0;
begin
 if p_catalog is null or jsonb_typeof(p_catalog)<>'object' or octet_length(p_catalog::text)>2000000 then raise exception 'Catálogo inválido ou grande demais'; end if;
 if (select count(*) from jsonb_object_keys(p_catalog))>1000 then raise exception 'Limite de espécies excedido'; end if;
 for species,attacks in select key,value from jsonb_each(p_catalog) loop
  if char_length(species) not between 1 and 120 or jsonb_typeof(attacks)<>'array' then raise exception 'Espécie inválida'; end if;
  if jsonb_array_length(attacks)>100 then raise exception 'Limite de ataques por espécie excedido'; end if;
  seen:=array[]::text[];
  for attack in select value from jsonb_array_elements(attacks) loop
   count_items:=count_items+1;
   if count_items>3000 then raise exception 'Limite de ataques excedido'; end if;
   if jsonb_typeof(attack)<>'object' or coalesce(char_length(attack->>'id'),0) not between 1 and 100 or coalesce(char_length(btrim(attack->>'name')),0) not between 1 and 120 then raise exception 'Ataque inválido'; end if;
   if attack->>'id'=any(seen) then raise exception 'Ataque duplicado'; end if;
   seen:=array_append(seen,attack->>'id');
   if coalesce(jsonb_typeof(attack->'grid'),'')<>'array' then raise exception 'Grid inválido'; end if;
   if jsonb_array_length(attack->'grid')<>81 then raise exception 'Grid inválido'; end if;
   for n in select value from jsonb_array_elements(attack->'grid') loop
    if jsonb_typeof(n)<>'number' then raise exception 'Dano inválido'; end if;
    if (n::text)::numeric not between 0 and 999 or (n::text)::numeric<>trunc((n::text)::numeric) then raise exception 'Dano inválido'; end if;
   end loop;
   if not exists(select 1 from jsonb_array_elements(attack->'grid') x where (x::text)::numeric>0) then raise exception 'Ataque sem dano'; end if;
  end loop;
 end loop;
 update eden_private.monster_attack_catalogs set catalog=p_catalog,revision=revision+1,updated_at=now()
 where key_hash=eden_private.monster_catalog_hash(p_key) and revision=p_revision returning revision into r;
 if r is null then raise exception 'Catálogo alterado em outro dispositivo ou chave inválida. Sincronize antes de salvar'; end if;
 return r;
end $$;
revoke all on function eden_private.monster_catalog_hash(text) from public,anon,authenticated;
revoke all on function public.eden_monster_catalog_create(uuid,uuid,text),public.eden_monster_catalog_read(text),public.eden_monster_catalog_save(text,bigint,jsonb) from public,anon,authenticated;
grant execute on function public.eden_monster_catalog_create(uuid,uuid,text),public.eden_monster_catalog_read(text),public.eden_monster_catalog_save(text,bigint,jsonb) to anon,authenticated;
commit;
