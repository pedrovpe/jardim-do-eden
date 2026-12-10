# Progressão dos personagens — proposta de playtest

Execute `progressao-personagem-supabase.sql` após as migrações de personagens e ficha. O avanço é controlado por XP, não por Essências. Novas fichas do Jardim começam no nível 1; Cidadela no nível 2. Personagens existentes mantêm nível e atributos, com 0 XP inicial e crédito acumulado inicial de Essência (gastos anteriores não eram registrados). Registre gastos manualmente no saldo. A migração não apaga grids nem itens. O excedente de XP passa ao próximo nível. Ao subir, são liberados 2 pontos de atributos, aumenta a Mana máxima e a Vida máxima teórica; ajuste a grid pelo botão existente. A progressão acima do nível 2 e os limiares de XP são provisórios.

| Nível | XP para o próximo | Essências recebidas | Total inicial acumulado | Pontos atributos | Limite por atributo | Vida base | Mana base |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 250 | 10 | 10 | 4 | 2 | 12 | 8 |
| 2 | 500 | 10 | 20 | 6 | 3 | 16 | 10 |
| 3 | 750 | 15 | 35 | 8 | 3 | 20 | 12 |
| 4 | 1000 | 20 | 55 | 10 | 4 | 24 | 14 |
| 5 | 1250 | 25 | 80 | 12 | 4 | 28 | 16 |
| 6 | 1500 | 30 | 110 | 14 | 5 | 32 | 18 |
| 7 | 1750 | 35 | 145 | 16 | 5 | 36 | 20 |
| 8 | 2000 | 40 | 185 | 18 | 6 | 40 | 22 |
| 9 | 2250 | 45 | 230 | 20 | 6 | 44 | 24 |
| 10 | 2500 | 50 | 280 | 22 | 7 | 48 | 26 |
| 11 | 2750 | 55 | 335 | 24 | 7 | 52 | 28 |
| 12 | — | 60 | 395 | 26 | 8 | 56 | 30 |
