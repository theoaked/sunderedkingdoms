# Pendências

O que se sabe que falta ou precisa de decisão. Ao resolver um item, apague a linha e registre no
[devlog](../historico/devlog.md).

## Decisões de jogo

- **Dificuldade dos chefes** das masmorras de bioma: a última simulação registrada mostrou que
  builds fortes no nível da faixa os derrubam depressa.
- **Builds frágeis**: assassino, arqueiro e mago puro dependem de poção contra chefes. Compare com
  `tools/sim_balance_v9.gd`.
- **Efeito do arquétipo nos baús**: manter, trocar pela skill mais alta ou tirar.
- **Magias sem ramo**: nada ensina Redemoinho, Pisão, Tiro Triplo, Flecha Sagrada, Grito de Guerra,
  Pele de Ferro nem a Chuva de Flechas básica. Continuam em `data/spells.json`.
- **Penalidade de morte**: hoje não há nenhuma.
- **Redistribuir skills**: hoje não é possível.

## Melhorias

- Jogar à mão as rotas críticas do mundo expandido e ajustar o balanceamento
  ([plano](../historico/planos/expansao-mundo-e-cacadas.md)).
- Opção de tremor de tela dentro do jogo (hoje só em `game/vfx/screen_shake`).
- Checagem única que confira todos os IDs citados entre os JSON.
- Um segundo corpo base no criador de personagem.
- Teste em um Steam Deck físico: leitura dos painéis, foco do controle e os três saves.
