# Documentação

## Quero jogar

O [manual do jogador](manual/primeiros-passos.md), nesta ordem ou direto no assunto:

| Página | Assunto |
|---|---|
| [Primeiros passos](manual/primeiros-passos.md) | Criar personagem, começo do jogo, saves e opções |
| [Controles](manual/controles.md) | Teclado, mouse e controle |
| [Interface](manual/interface.md) | Tela de jogo, menu, minimapa e mapa-múndi |
| [Personagem](manual/personagem.md) | Skills, níveis e arquétipos |
| [Talentos e magias](manual/talentos-e-magias.md) | A roda de talentos e os ataques básicos |
| [Combate](manual/combate.md) | Movimento, dano, saque e morte |
| [Equipamento](manual/equipamento.md) | Mochila, armas, lendários e poções |
| [Mundo](manual/mundo.md) | Biomas, regiões, viagens, masmorras e baús |
| [Vida nas cidades](manual/cidades.md) | Serviços, descanso, casas, reputação e montarias |
| [Criaturas](manual/criaturas.md) | Bestiário |
| [Missões e história](manual/missoes.md) | Etapas, contratos e finais |
| [Solução de problemas](manual/solucao-de-problemas.md) | Dúvidas comuns |

O [catálogo](catalogo.html) é uma página gerada com todos os itens e habilidades. Abra o arquivo
no navegador.

## Quero desenvolver

| Página | Assunto |
|---|---|
| [Regras do jogo](regras/README.md) | Padrões de estética, lore, gameplay, som e processo |
| [Guia de arte do mundo](arte-mundo/README.md) | Vista reta, paletas das capitais e geração dos cenários |
| [Ambiente](desenvolvimento/ambiente.md) | Rodar, isolar o save, modo de teste, exportar e estrutura de pastas |
| [Como adicionar conteúdo](desenvolvimento/conteudo/README.md) | Receitas: itens, magias, criaturas, missões, mapas, arte |
| [Arquitetura](desenvolvimento/arquitetura/README.md) | Como o código funciona |
| [Testes](desenvolvimento/testes.md) | Checagens automáticas e roteiros manuais |
| [Pendências](desenvolvimento/pendencias.md) | O que falta e o que está em aberto |
| [Análise das mecânicas](analise-mecanicas/index.html) | O que está certo, errado e a melhorar, com um plano de mudanças. Abra no navegador |

## Lore

- [Livro da lore](lore/livro_da_lore.md): a história completa, com spoilers.
- [Nomes dos personagens](lore/nomes_personagens.md): ligação entre os nomes do livro e os do jogo.

## Histórico

O [histórico](historico/README.md) guarda o devlog, as notas das versões e as
[decisões e porquês](historico/decisoes.md) das rodadas já cumpridas. O devlog descreve o jogo **da época em que
foi escrito**; para o estado atual, use as páginas acima.

## Como manter

- **Um assunto, um lugar.** Regra do jogo vai no manual, padrão que toda mudança respeita em `regras/`, funcionamento do código na arquitetura e passo
  a passo nas receitas. As outras páginas só apontam para lá.
- **Descreva o estado atual**, sem "desde a v9" ou "antes era assim". A mudança e o motivo vão no
  [devlog](historico/devlog.md).
- **Página nova** entra neste índice.
- `catalogo.html` é gerado por `python tools/build_catalog.py`.
