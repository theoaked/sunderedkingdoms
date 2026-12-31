# Reinos Partidos

RPG 2D single-player visto de cima, inspirado em Tibia e feito em **Godot 4.6** (GDScript). Em inglês, o
jogo se chama *Sundered Kingdoms*; o projeto no Godot é `TibiaLikeRPG`.

Você cria um personagem sem classe fixa, explora um mundo contínuo de cinco biomas, desce em masmorras,
sobe na reputação de cortes e guildas e decide o destino de cinco reinos.

- **Personagem livre**: 10 skills e uma roda de talentos com 16 origens.
- **Mundo**: 5 cidades, 17 vilarejos, 13 masmorras, dia e noite, encontros nas estradas.
- **Conteúdo**: 252 missões, contratos diários, dez finais, 658 itens e 15 lendários únicos.
- **Vida fora do combate**: casa própria, tavernas, 25 montarias.
- **Teclado e mouse ou controle**, em português ou inglês.

## Jogar

Baixe o iniciador na [última release](https://github.com/theoaked/sunderedkingdoms/releases/latest),
`Sundered_Kingdoms.bat` (Windows) ou `Sundered_Kingdoms.sh` (Linux e Steam Deck), ponha numa pasta e
abra sempre por ele: ele baixa o jogo e cada versão nova. [Detalhes](docs/manual/primeiros-passos.md#instalar-e-atualizar).

## Como rodar o projeto

1. Baixe o [Godot 4.6 Standard](https://godotengine.org/download/windows/) (não a versão `.NET`) e
   extraia o zip. Não precisa instalar.
2. Abra o Godot, clique em **Import** e escolha o `project.godot` desta pasta.
3. Espere a primeira importação terminar e aperte **F5**.
4. Escolha **Novo jogo**.

Se algo der errado, veja os [problemas comuns](docs/desenvolvimento/ambiente.md#problemas-comuns).

## Controles básicos

| Ação | Teclado e mouse | Controle |
|---|---|---|
| Andar | `W A S D` | Analógico esquerdo |
| Atacar | Clique esquerdo | `RT` |
| Magias | `1` a `5` | `X` `Y` `LT` `LB` `RB` |
| Travar mira | `Tab` | `L3` |
| Interagir | `E` | `A` |
| Inventário | `I` | `Back` |
| Mapa | `M` | `R3` |
| Pausa, salvar e opções | `Esc` | Aba **Sistema** do menu |

[Lista completa](docs/manual/controles.md).

## Documentação

| Para… | Comece por |
|---|---|
| Aprender a jogar | [Primeiros passos](docs/manual/primeiros-passos.md) |
| Consultar uma regra, criatura ou item | [Índice do manual](docs/README.md#quero-jogar) |
| Preparar o ambiente de desenvolvimento | [Ambiente](docs/desenvolvimento/ambiente.md) |
| Criar itens, missões, criaturas ou mapas | [Como adicionar conteúdo](docs/desenvolvimento/conteudo/README.md) |
| Entender o código | [Arquitetura](docs/desenvolvimento/arquitetura/README.md) |
| Rodar as checagens | [Testes](docs/desenvolvimento/testes.md) |
| Conhecer os padrões do jogo | [Regras](docs/regras/README.md) |
| Ver o que falta | [Pendências](docs/desenvolvimento/pendencias.md) |
| Conhecer a história do mundo | [Livro da lore](docs/lore/livro_da_lore.md) (com spoilers) |

Índice geral: [docs/README.md](docs/README.md).

> ⚠️ Os testes usam a mesma pasta de saves do jogo. Antes de rodar algum, veja
> [como proteger o seu save](docs/desenvolvimento/testes.md#antes-de-rodar).

## Créditos

A arte é própria, feita no [PixelLab](https://pixellab.ai) e por código, com alguns sprites de reserva do
Dungeon Crawl Stone Soup (CC0). As fontes são SIL OFL 1.1. Nenhum asset vem do Tibia ou de outro jogo
comercial. Origem e licença de cada arquivo: [assets/CREDITS.md](assets/CREDITS.md).
