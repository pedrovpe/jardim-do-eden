# Cidadela sem Sol

Sistema disponível no Paragon. Usa as regras e a árvore elemental do Jardim do Éden, mas possui catálogo de equipamento, bestiário e registros do mestre separados. Personagens são separados pelo `world_id` existente no Supabase.

## Ativação

Execute `cidadela-sem-sol-supabase.sql` no SQL Editor do Supabase antes de criar salas deste sistema. A migração não altera os dados existentes. Não é necessário executar novamente as migrações anteriores.

## Catálogos

- `arsenal.js`: adicionar somente equipamentos da Cidadela sem Sol.
- `bestiario/parte-1.json`: adicionar somente criaturas deste sistema, seguindo a estrutura do catálogo existente. Ao inserir criaturas, atualizar `count`, `parts` e `version` em `salas-portal.js` conforme necessário.
- Os ataques oficiais do Jardim do Éden não são exibidos na Cidadela. O catálogo privado de ataques usa sua própria chave; crie uma nova chave para este universo, sem reutilizar a do Jardim do Éden.
