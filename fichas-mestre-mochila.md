# Fichas do mestre e mochila

Nos dois universos, a aba Fichas do mestre lista os personagens selecionados na sala, não toda a conta do jogador. Reutiliza a ficha do jogador (atributos, XP, nível, Essências, Mana, Guarda e iniciativa derivadas), com a grid de vida editável e seis campos de mochila de até 300 caracteres. Atributos e mochila salvam após 900 ms sem edição, ou pelo botão Salvar ficha. As fichas e a lista são consultadas a cada segundo, com verificação de revisão e preservação das alterações locais em caso de conflito. Vida é gravada por ação do mestre. Magias e arsenal continuam nas abas próprias. A proteção existente é mantida na configuração de PV e consumida pelo dano. A migração exige a progressão anterior já instalada. Apenas o mestre autenticado da sala (com seu token) pode ler/editar personagens presentes; jogadores continuam restritos ao próprio personagem. Não modifica as regras de progressão nem os catálogos.

Execute `fichas-mestre-mochila-supabase.sql` no SQL Editor. Teste com duas contas distintas, em dois dispositivos; verifique a sincronização, a mochila, os conflitos e a impossibilidade de editar uma ficha fora da sala.

**Atualização posterior:** execute `nivel-manual-supabase.sql` após esta migração. A progressão por XP foi substituída pela seleção manual de níveis 1 a 12.
