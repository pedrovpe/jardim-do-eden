/* Catálogo marcial compartilhado. Custos e limites iniciais de playtest. */
window.PARAGON_MARTIAL=[
  {
    "id": "ofensiva",
    "name": "Ofensiva",
    "description": "Dano, pressão e agressividade.",
    "color": "#e28b83",
    "symbol": "⚔",
    "skills": [
      {
        "id": "marcial:ofensiva:0",
        "name": "Golpe Brutal",
        "tier": "Fraca",
        "points": 4,
        "type": "Ataque",
        "effect": "Ao acertar um ataque físico, adicione +1 PV ao dano total efetivo, em uma casa atingida com PV restantes.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:ofensiva:1",
        "name": "Pressão Contínua",
        "tier": "Fraca",
        "points": 5,
        "type": "Gatilho",
        "effect": "Ao acertar, recebe +1 no próximo teste de ataque contra o mesmo alvo até o fim do seu próximo turno.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:ofensiva:2",
        "name": "Corte Violento",
        "tier": "Fraca",
        "points": 5,
        "type": "Ataque",
        "effect": "Escolha uma casa atingida pelo molde da arma: ela recebe +1 dano. O excesso não passa a outra casa.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:ofensiva:3",
        "name": "Fúria Curta",
        "tier": "Fraca",
        "points": 6,
        "type": "Gatilho",
        "effect": "Ao derrotar um inimigo, recebe +1 no próximo teste de ataque até o fim do combate.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:ofensiva:4",
        "name": "Ataque Duplo",
        "tier": "Média",
        "points": 16,
        "type": "Ataque",
        "effect": "Depois de realizar um ataque físico, faça um segundo ataque com a arma, com −2 no teste de acerto. Não ativa outra técnica.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:ofensiva:5",
        "name": "Quebra de Guarda",
        "tier": "Média",
        "points": 10,
        "type": "Ataque",
        "effect": "Ao causar dano, reduza a Guarda do alvo em 1 até o fim do próximo turno dele. Não acumula.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:ofensiva:6",
        "name": "Investida Devastadora",
        "tier": "Média",
        "points": 12,
        "type": "Ação",
        "effect": "Avance 1 zona e faça um ataque físico. Se acertar, acrescente +1 dano total em uma casa atingida.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:ofensiva:7",
        "name": "Carnificina",
        "tier": "Forte",
        "points": 23,
        "type": "Gatilho",
        "effect": "Ao derrotar um alvo com ataque físico, realize outro ataque básico contra um inimigo na mesma zona. Não ativa outra técnica.",
        "limit": "1 por combate",
        "mana": 0
      },
      {
        "id": "marcial:ofensiva:8",
        "name": "Demolidor",
        "tier": "Forte",
        "points": 21,
        "type": "Ataque",
        "effect": "Ao acertar, aumente em 1 o multiplicador de uma casa numerada do molde de ataque (ex.: 2 → 3).",
        "limit": "1 por combate",
        "mana": 0
      },
      {
        "id": "marcial:ofensiva:9",
        "name": "Execução",
        "tier": "Forte",
        "points": 25,
        "type": "Ataque",
        "effect": "Contra um alvo com metade dos PV máximos ou menos, acrescente +2 dano total se acertar. Distribua apenas em casas atingidas.",
        "limit": "1 por combate",
        "mana": 0
      }
    ]
  },
  {
    "id": "defesa",
    "name": "Defesa",
    "description": "Resistência, bloqueio e proteção.",
    "color": "#88b6ec",
    "symbol": "⛨",
    "skills": [
      {
        "id": "marcial:defesa:0",
        "name": "Postura Defensiva",
        "tier": "Fraca",
        "points": 4,
        "type": "Ação",
        "effect": "Receba +1 Guarda até o início do seu próximo turno.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:defesa:1",
        "name": "Aparo Básico",
        "tier": "Fraca",
        "points": 5,
        "type": "Reação",
        "effect": "Ao receber dano de um ataque, reduza o dano total em 1 PV, mínimo zero.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:defesa:2",
        "name": "Firmeza",
        "tier": "Fraca",
        "points": 4,
        "type": "Passiva",
        "effect": "Receba +1 em testes para resistir a empurrões, quedas e deslocamentos forçados. Enquanto adquirida.",
        "limit": "Permanente",
        "mana": 0
      },
      {
        "id": "marcial:defesa:3",
        "name": "Proteção Instintiva",
        "tier": "Fraca",
        "points": 6,
        "type": "Reação",
        "effect": "Quando um inimigo entrar na sua zona, receba +1 Guarda contra os ataques dele até o fim do turno dele.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:defesa:4",
        "name": "Interceptação",
        "tier": "Média",
        "points": 10,
        "type": "Reação",
        "effect": "Receba, no lugar de um aliado na mesma zona, um ataque direcionado a ele. O teste usa sua Guarda e seu grid.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:defesa:5",
        "name": "Contra-ataque",
        "tier": "Média",
        "points": 16,
        "type": "Reação",
        "effect": "Se um inimigo errar um ataque corpo a corpo contra você, faça um ataque básico contra ele. Não ativa outra técnica.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:defesa:6",
        "name": "Muralha",
        "tier": "Média",
        "points": 12,
        "type": "Ação",
        "effect": "Até o início do seu próximo turno, outros aliados na mesma zona recebem +1 Guarda.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:defesa:7",
        "name": "Última Resistência",
        "tier": "Forte",
        "points": 28,
        "type": "Reação",
        "effect": "Ao receber dano que o derrotaria, permaneça com 1 PV em uma casa que estava viva antes do ataque. Uma vez por combate.",
        "limit": "1 por combate",
        "mana": 0
      },
      {
        "id": "marcial:defesa:8",
        "name": "Guarda Inabalável",
        "tier": "Forte",
        "points": 20,
        "type": "Ação",
        "effect": "Até o início do seu próximo turno, receba +2 Guarda e não pode ser deslocado à força.",
        "limit": "1 por combate",
        "mana": 0
      },
      {
        "id": "marcial:defesa:9",
        "name": "Escudo Vivo",
        "tier": "Forte",
        "points": 18,
        "type": "Reação",
        "effect": "Quando um aliado da mesma zona sofrer dano, reduza o dano recebido por ele em até 2 PV.",
        "limit": "1 por combate",
        "mana": 0
      }
    ]
  },
  {
    "id": "mobilidade",
    "name": "Mobilidade",
    "description": "Movimentação, evasão e reposicionamento.",
    "color": "#81c9a4",
    "symbol": "➶",
    "skills": [
      {
        "id": "marcial:mobilidade:0",
        "name": "Passo Rápido",
        "tier": "Fraca",
        "points": 4,
        "type": "Movimento",
        "effect": "Pode percorrer 1 zona adicional neste turno, respeitando obstáculos e terreno.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:mobilidade:1",
        "name": "Recuo Seguro",
        "tier": "Fraca",
        "points": 5,
        "type": "Gatilho",
        "effect": "Após atacar, pode mover-se 1 zona adicional, se houver passagem.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:mobilidade:2",
        "name": "Deslocamento Leve",
        "tier": "Fraca",
        "points": 4,
        "type": "Movimento",
        "effect": "Ignore a primeira penalidade de terreno difícil no turno.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:mobilidade:3",
        "name": "Esquiva Curta",
        "tier": "Fraca",
        "points": 6,
        "type": "Reação",
        "effect": "Antes do teste de um ataque inimigo, receba +1 Guarda contra ele até o início do seu turno.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:mobilidade:4",
        "name": "Investida",
        "tier": "Média",
        "points": 10,
        "type": "Ação",
        "effect": "Mova até 1 zona e faça um ataque físico com +1 no teste de acerto.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:mobilidade:5",
        "name": "Dança de Batalha",
        "tier": "Média",
        "points": 9,
        "type": "Movimento",
        "effect": "Divida seu deslocamento normal antes e depois do ataque no mesmo turno.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:mobilidade:6",
        "name": "Salto Tático",
        "tier": "Média",
        "points": 12,
        "type": "Movimento",
        "effect": "Mude 1 zona usando seu deslocamento, sem provocar reações de saída da zona. Não atravessa obstáculos.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:mobilidade:7",
        "name": "Passo Fantasma",
        "tier": "Forte",
        "points": 20,
        "type": "Movimento",
        "effect": "Percorra até 2 zonas adicionais antes ou depois do ataque, sem reações de saída. Não atravessa obstáculos sólidos.",
        "limit": "1 por combate",
        "mana": 0
      },
      {
        "id": "marcial:mobilidade:8",
        "name": "Evasão Total",
        "tier": "Forte",
        "points": 28,
        "type": "Reação",
        "effect": "Anule todo o dano de um ataque que acertou você. Uma vez por combate.",
        "limit": "1 por combate",
        "mana": 0
      },
      {
        "id": "marcial:mobilidade:9",
        "name": "Assalto Relâmpago",
        "tier": "Forte",
        "points": 24,
        "type": "Ação",
        "effect": "Mova até 2 zonas, faça um ataque físico e mova até 1 zona adicional, se houver passagem.",
        "limit": "1 por combate",
        "mana": 0
      }
    ]
  },
  {
    "id": "precisao",
    "name": "Precisão",
    "description": "Acerto, técnica e aproveitamento do grid.",
    "color": "#e4c47b",
    "symbol": "◎",
    "skills": [
      {
        "id": "marcial:precisao:0",
        "name": "Concentração",
        "tier": "Fraca",
        "points": 5,
        "type": "Ataque",
        "effect": "Receba +1 no próximo teste de ataque físico neste turno.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:precisao:1",
        "name": "Ajuste de Golpe",
        "tier": "Fraca",
        "points": 6,
        "type": "Ataque",
        "effect": "Após acertar, reposicione o molde da arma em uma casa ortogonal antes de aplicar o dano.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:precisao:2",
        "name": "Mão Firme",
        "tier": "Fraca",
        "points": 4,
        "type": "Ataque",
        "effect": "Ignore uma penalidade de acerto em um ataque à distância.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:precisao:3",
        "name": "Leitura do Alvo",
        "tier": "Fraca",
        "points": 6,
        "type": "Ataque",
        "effect": "Receba +1 no teste de ataque contra um alvo que você já atingiu neste combate.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:precisao:4",
        "name": "Ponto Fraco",
        "tier": "Média",
        "points": 12,
        "type": "Ataque",
        "effect": "Escolha uma casa atingida pelo molde da arma: ela recebe +2 dano, limitado aos PV disponíveis.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:precisao:5",
        "name": "Rotação Perfeita",
        "tier": "Média",
        "points": 10,
        "type": "Ataque",
        "effect": "Após acertar, gire o molde da arma em 90°, 180° ou 270° e reposicione em até uma casa ortogonal antes do dano.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:precisao:6",
        "name": "Acerto Calculado",
        "tier": "Média",
        "points": 16,
        "type": "Ataque",
        "effect": "Após rolar os 2d6 comuns de um ataque físico, rerrole um deles e mantenha o novo resultado.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:precisao:7",
        "name": "Acerto Absoluto",
        "tier": "Forte",
        "points": 24,
        "type": "Ataque",
        "effect": "Repita os 2d6 comuns de um ataque físico que errou. Mantenha o novo resultado.",
        "limit": "1 por combate",
        "mana": 0
      },
      {
        "id": "marcial:precisao:8",
        "name": "Perfuração Exata",
        "tier": "Forte",
        "points": 17,
        "type": "Ataque",
        "effect": "Ignore 1 ponto de Guarda do alvo ao resolver este ataque físico.",
        "limit": "1 por combate",
        "mana": 0
      },
      {
        "id": "marcial:precisao:9",
        "name": "Golpe Cirúrgico",
        "tier": "Forte",
        "points": 20,
        "type": "Ataque",
        "effect": "Escolha até duas casas atingidas pelo molde da arma; cada uma recebe +1 dano, limitado aos PV disponíveis.",
        "limit": "1 por combate",
        "mana": 0
      }
    ]
  },
  {
    "id": "tatica",
    "name": "Tática",
    "description": "Controle, suporte e coordenação.",
    "color": "#c4a4e7",
    "symbol": "✧",
    "skills": [
      {
        "id": "marcial:tatica:0",
        "name": "Provocação",
        "tier": "Fraca",
        "points": 5,
        "type": "Ação",
        "effect": "Escolha um inimigo na mesma zona: ele recebe −1 no próximo teste de ataque contra outro aliado, até o fim do próximo turno dele.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:tatica:1",
        "name": "Ordem Rápida",
        "tier": "Fraca",
        "points": 4,
        "type": "Ação",
        "effect": "Um aliado na mesma zona recebe +1 no próximo teste de ataque até o fim do próximo turno dele.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:tatica:2",
        "name": "Leitura de Combate",
        "tier": "Fraca",
        "points": 5,
        "type": "Gatilho",
        "effect": "Receba +1 no seu teste de Iniciativa no começo do combate.",
        "limit": "1 por combate",
        "mana": 0
      },
      {
        "id": "marcial:tatica:3",
        "name": "Marcação",
        "tier": "Fraca",
        "points": 6,
        "type": "Ação",
        "effect": "Marque um inimigo na mesma zona. Ele recebe −1 Guarda contra ataques de seus aliados até o fim do seu próximo turno.",
        "limit": "3 por combate",
        "mana": 0
      },
      {
        "id": "marcial:tatica:4",
        "name": "Desarme",
        "tier": "Média",
        "points": 13,
        "type": "Ataque",
        "effect": "Ao acertar um ataque físico, o alvo fica sem usar a arma empunhada até o fim do próximo turno dele. Não afeta armas naturais nem impede outros ataques.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:tatica:5",
        "name": "Pressão Coordenada",
        "tier": "Média",
        "points": 10,
        "type": "Gatilho",
        "effect": "Ao acertar um alvo, o próximo aliado que o atacar recebe +1 no teste, até o fim do próximo turno do alvo.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:tatica:6",
        "name": "Trava de Movimento",
        "tier": "Média",
        "points": 14,
        "type": "Ataque",
        "effect": "Ao acertar um ataque físico, impeça o deslocamento voluntário do alvo no próximo turno dele.",
        "limit": "2 por combate",
        "mana": 0
      },
      {
        "id": "marcial:tatica:7",
        "name": "Comando Estratégico",
        "tier": "Forte",
        "points": 18,
        "type": "Ação",
        "effect": "Até dois aliados na mesma zona recebem +1 nos testes de ataque até o fim do próximo turno de cada um.",
        "limit": "1 por combate",
        "mana": 0
      },
      {
        "id": "marcial:tatica:8",
        "name": "Antecipação",
        "tier": "Forte",
        "points": 20,
        "type": "Gatilho",
        "effect": "Antes de rolar Iniciativa, escolha um inimigo: ele recebe −2 no teste de Iniciativa e −1 no primeiro teste de ataque do combate.",
        "limit": "1 por combate",
        "mana": 0
      },
      {
        "id": "marcial:tatica:9",
        "name": "Domínio de Campo",
        "tier": "Forte",
        "points": 23,
        "type": "Ação",
        "effect": "Escolha a sua zona ou uma adjacente. Inimigos que estiverem nela recebem −1 Guarda enquanto permanecerem na zona, até o início do seu próximo turno.",
        "limit": "1 por combate",
        "mana": 0
      }
    ]
  }
];
