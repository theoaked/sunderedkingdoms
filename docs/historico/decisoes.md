# Decisões e porquês

Resumo dos roadmaps e planos já cumpridos (rodadas v2 a v15, lore e planos de dezembro de 2026). Os arquivos
originais foram removidos em 31/12/2026: ficaram no histórico do git, até o commit `7eeb826`, em
`docs/historico/roadmaps/` e `docs/historico/planos/`.

Aqui ficam só as escolhas que ainda explicam por que o jogo é como é. O relato de cada rodada está no
[devlog](devlog.md), as regras que valem hoje em [regras](../regras/README.md) e o que falta em
[pendências](../desenvolvimento/pendencias.md). Quando o devlog citar `docs/roadmap_*.md` ou `docs/plano_*.md`,
é um desses arquivos.

## Rodadas

| Rodada | Data | Tema |
|---|---|---|
| v2 | 21/12 | Equipamento, magias, missões e primeira arte |
| v3 | 21/12 | Masmorras, árvore de talentos, animação por camadas |
| v4 | 21/12 | Grade de tiles, interface medieval, efeitos por dados |
| v5 | 22/12 | Arte própria com o PixelLab |
| v6 | 22/12 | Acabamento da arte e criador de personagem |
| v7 | 22 e 23/12 | Mundo grande, biomas, regiões com nível e lendários |
| v8 | 22/12 | Controles e interface |
| v9 | 22 e 23/12 | Personagem sem classe |
| v11, v12 | 23/12 | Tipos de arma; novos slots e muitos itens |
| v14 | 23/12 | Duas facas, soco, paladino, tela de talentos |
| v15 | até 26/12 | Mapa, menus, áudio, transformações e equipamentos |
| Mundo e caçadas | 26/12 | Mapa com o dobro da área, viagem, criaturas neutras |
| Casas e tempo | 26/12 | Relógio, descanso, casas, estalagens, tela de morte |
| Missões | 27/12 | Missões por etapas, em arquivos por lugar |
| Lore | 28/12 | Trono vazio, dez finais, crônicas |
| Mecânicas | 30 e 31/12 | [Plano de 30 passos](../analise-mecanicas/plano.html), roda única, sons reais |

As rodadas v10 e v13 não tiveram roadmap.

## Arte

- **Medieval sombrio e mais realista, sem perder o retrô.** O usuário achou a arte LPC da v3 infantil e
  desproporcional. A arte LPC saiu do projeto na v5.
- **32 px, vista de cima levemente inclinada, escala 1:1.** Ampliar ou reduzir um sprite no jogo distorce os pixels.
- **Um corpo base só**, com o equipamento em camadas. Era a condição para ter criador de personagem e item visível.
- **Pele, cabelo e roupa mudam por troca de paleta**, e não por folhas novas.
- **Código antes de geração paga.** Contornos, armas em ângulo, variantes de cor, efeitos e ícones saem de scripts.
- **O personagem tem perfil oeste próprio.** As criaturas espelham o leste.

## Personagem e itens

- **Sem classe fixa.** O jogador distribui skills; o arquétipo é só informativo. Nenhum item tem trava de classe.
- **Nenhum item exige nível.** Quem sobrevive a uma área alta pode sair com algo muito forte. É o prêmio por
  arriscar, inclusive passando sem lutar.
- **Skill cresce por ponto, não por uso.**
- **Lendário é único por partida** e vem de chefe forte ou baú marcado, nunca de loja.
- **Lojas iniciais só vendem comuns**, para o saque importar. As outras chegam a incomum e raro.

## Mundo

- **Um mundo contínuo gerado por script** a partir de `data/world_layout.json`. Editar a cena à mão se perde.
- **Estrada é segura, mato fundo é difícil.** O nível é o mínimo da faixa perto das estradas e sobe longe delas.
- **A área dobrou esticando as distâncias**, sem mexer na planta das cidades.
- **Espécies neutras ficam agressivas em masmorra**, para não esvaziar os encontros fechados.
- **Correção no fim do gerador, sem mudar a semente.** Mudar a semente troca de lugar tudo o que já foi testado.
- **O começo é em Lenhafria**: das vilas da floresta, é a que não tem lobos nem trolls no caminho do Bastião.

## Tempo, casas e descanso

- **1 hora do jogo dura 1 minuto.** O relógio para com o jogo pausado.
- **Dormir dá 10% a mais de XP por 24 horas do jogo**, multiplicado sobre a taxa. Exige 12 horas acordado, para a
  cama não virar atalho de renascimento de criaturas.
- **A casa pede as duas primeiras missões da corte** e custa caro: dá destino ao ouro do fim da progressão.
- **Morrer não tira nada**, e a tela de morte explica o que aconteceu. Mudar isso é decisão em aberto.

## Missões e história

- **Etapas, com a missão antiga tratada como uma etapa só.** Nenhum save precisou mudar.
- **Nenhuma missão trava.** Prazo, escolta ou defesa perdidos sempre permitem tentar de novo.
- **A decisão soma à recompensa.** A primeira versão substituía o valor e algumas escolhas pagavam menos sem querer.
- **Altarrubra começa sem rainha.** O posto máximo da corte vem com o fim do Trono vazio, e não por entregas.
- **O segredo do livro não aparece no jogo.** Veja [regras de lore](../regras/lore.md).
- **Condições num lugar só** (`Story.check`), em vez de cada sistema ter as suas.

## Interface

- **Painel aberto pausa o jogo.**
- **Subir de nível não abre janela**: uma faixa e um selo de pontos bastam.
- **O ataque padrão é um slot como os outros** e pode ser remapeado.

## Trabalho

- **Contrato antes do código.** Nas rodadas com vários agentes, IDs, donos de arquivos e interfaces foram fixados
  antes.
- **Um só mexe no gerador do mundo por vez.**
- **Save isolado em todo teste.** Um save real já se perdeu assim.
