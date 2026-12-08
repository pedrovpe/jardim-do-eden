-- Jardim do Éden: área privada do jogador (não altera salas existentes).
-- Execute UMA VEZ no SQL Editor do projeto Supabase já utilizado.
begin;
create table if not exists public.eden_player_items (
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  item_id text not null check (char_length(item_id) between 1 and 100),
  kind text not null check (kind in ('spell','weapon')),
  data jsonb not null check (jsonb_typeof(data) = 'object' and octet_length(data::text) <= 32768),
  updated_at timestamptz not null default now(),
  primary key (owner_id,item_id)
);
alter table public.eden_player_items enable row level security;
revoke all on public.eden_player_items from anon, public;
grant select, insert, update, delete on public.eden_player_items to authenticated;
drop policy if exists eden_items_select_own on public.eden_player_items;
create policy eden_items_select_own on public.eden_player_items for select to authenticated using ((select auth.uid()) = owner_id);
drop policy if exists eden_items_insert_own on public.eden_player_items;
create policy eden_items_insert_own on public.eden_player_items for insert to authenticated with check ((select auth.uid()) = owner_id);
drop policy if exists eden_items_update_own on public.eden_player_items;
create policy eden_items_update_own on public.eden_player_items for update to authenticated using ((select auth.uid()) = owner_id) with check ((select auth.uid()) = owner_id);
drop policy if exists eden_items_delete_own on public.eden_player_items;
create policy eden_items_delete_own on public.eden_player_items for delete to authenticated using ((select auth.uid()) = owner_id);
commit;
-- Authentication > Providers > Email: habilitar login por senha e novos cadastros.
-- Para nomes de usuário (sem e-mail real), desabilitar Confirm email.
-- A recuperação por e-mail não funciona com os identificadores internos.
-- As fichas são registros pessoais editáveis, não um saldo oficial de Essência.
