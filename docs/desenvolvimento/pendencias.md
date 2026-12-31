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

## Falta o usuário validar

Passou nos testes automáticos ou no simulador, mas ninguém confirmou jogando ou ouvindo:

- a roda de talentos, as pedras-chave e as rotas curtas;
- as fases 2 a 5 do [plano de mecânicas](../analise-mecanicas/plano.html), cujas caixas são dele;
- o peso do arco (Flecha Simples e Disparo) e os talentos trocados por classe;
- as lutas dos dez finais e os itens com efeito ao acertar;
- todos os sons, ambientes e músicas;
- preços de casas, móveis e viagens, e quais criaturas são neutras;
- jogar com um controle de verdade.

## Balanceamento

Desvios conhecidos no simulador. Ajustar só com o ok do usuário:

- o cavaleiro leva cerca de 100 s por chefe (meta de 45 a 90);
- o necromante tem folga demais em 3 dos 11 chefes;
- a criatura comum da floresta cai em 2,7 s (meta de 3 a 6);
- o Selo de Brasas não tem `element: "fire"`, então não deixa ninguém queimando nem reage.

## Ferramentas

- `tools/build_equipped_models.py` e `tools/build_unique_models.py` param com `KeyError: 'mantle_bastiao'` em
  `tools/build_rear_gear.py`: ele só lê `data/items.json`, e as peças de reputação estão em `data/items/`. A arte
  em `assets/` está pronta; só não dá para regerar nem usar o `--check`.
- `tools/build_items_v12.py` e `tools/build_regional_gear.py` apagariam itens mais novos se rodados. Continuam porque
  outros scripts usam as tabelas deles.

## Melhorias

- Jogar à mão as rotas críticas do mundo expandido.
- Opção de tremor de tela dentro do jogo (hoje só em `game/vfx/screen_shake`).
- Checagem única que confira todos os IDs citados entre os JSON.
- Um segundo corpo base no criador de personagem.
- Teste em um Steam Deck físico: leitura dos painéis, foco do controle e os três saves.
