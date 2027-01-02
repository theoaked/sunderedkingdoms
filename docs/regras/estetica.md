# Estética

Fantasia medieval sombria, com proporções realistas e acabamento retrô em pixel art.
O [Guia de arte do mundo](../arte-mundo/README.md) traz a construção de volumes, as paletas
regionais e exemplos do cenário no jogo.

## Pixel e escala

- **Tile de 32 px.** Personagem cabe em 1 tile. Criatura grande tem perto de 40 px e chefe chega a 48.
- **Escala 1:1.** Não amplie nem reduza sprite no jogo: distorce os pixels. Tamanho errado se resolve na arte. Alguns
  chefes usam `scale` na aparência; não é o modelo a seguir.
- **Vista reta, igual para tudo.** A base é uma grade quadrada de 32 × 32 sem rotação, e a altura sobe na vertical:
  um ponto aparece em `(x, y - z)`. Veem-se o topo e a frente sul. Nada pende para o lado: nem parede, nem móvel, nem
  pessoa. Gire o modelo no plano do chão e mantenha a câmera fixa.
- **A parede cabe na própria célula.** Topo e frente somam 32 px, e a lateral é só o topo, estreito. Assim a parede de
  baixo nunca passa por cima do móvel encostado nela.
- **NPC usa o corpo e a postura do jogador.** Varie pele, cabelo, barba, traje e equipamentos em
  `data/npc_outfits.json`. Preserve as cores, os brasões regionais e a escala das crianças.
- **Portas: o vão é a célula em que se pisa** (1 tile, 2 no templo). Não desloque o personagem para caber na arte.
- **Ordem de desenho: fileira, depois coluna, depois camada.** Não use `z_index` para resolver sobreposição no cenário:
  use [depth_order.gd](../desenvolvimento/arquitetura/visual.md#ordem-de-desenho-do-cenário).
- Use contorno preto ou marrom escuro de 1 px, luz do alto à esquerda e sombra curta
  para baixo e à direita. Preserve tons de madeira, pedra, musgo e ferro. Use cores
  discretas e pontilhado, sem suavizar bordas. Confira os pisos em mosaicos de 3 × 3.
- Guarde o deslocamento da arte em pixels inteiros. O topo de móvel, árvore e
  estátua pode passar da célula para cima. Preserve a base física, as portas e os pontos de interação ao mudar
  o recorte. Veja a [verificação dos atlas](../arte-mundo/README.md).
- **Contorno escuro de 1 px** em personagens, armas e ícones. Em arma girada, o contorno entra
  **depois** da rotação (16 direções).
- **Um corpo base só** para o jogador (`plb_*`), com o equipamento em camadas. O jogador tem perfil oeste próprio; as
  criaturas espelham o leste.
- **Troca de cor por paleta** (shader) só em pele, cabelo, túnica e calça.

## Origem da arte

- Arte própria: PixelLab ou scripts em `tools/`. Reservas antigas vêm do Dungeon Crawl Stone Soup (CC0).
- **Nada de jogo comercial**, e nenhum pedido que mande copiar um. Registre a origem em `assets/CREDITS.md`.
- Tente primeiro código, shader e as ferramentas grátis do PixelLab. Custos e lições em
  [Arte](../desenvolvimento/conteudo/arte.md#custos-e-lições-leia-antes-de-gastar).
- **Prédios cívicos e cortes.** Preserve medidas e portas de `PLANS`, `CIVIC` e
  `CIVIC_PLANS`. O gerador de cortes aceita `--world-only` para reconstruir apenas o cenário.
- Cada cidade tem estilo próprio: `bastiao`, `altarrubra`, `porto_bruma`, `solmorto` e `fortefrio`. Casas, móveis, veículos
  e templos seguem esse estilo.

## Animação

- **Três tempos: preparar, bater, recuperar.** O corpo mostra o golpe antes de ele sair (`gather` e `brace` em
  `CharacterVisual`).
- Em golpe grande, quem é atingido recua e guarda a cor do golpe. Para tingir por um tempo, use `VisualTint.put` e `drop`.
  Escrever `modulate` direto briga com os outros efeitos.
- Segurar o botão repete o mesmo gesto, no mesmo ritmo.

## Efeitos

- **Efeito é só visual.** Dano, tempo e área ficam na regra. Efeito comum se descreve em `data/vfx.json`.
- **O desenho mostra a área de verdade.** Mudar a arte não muda o raio, e mudar o raio põe mais elementos, sem esticar
  os que existem.
- **Área no chão não tem contorno.** Use `scripts/vfx/ground_stain.gd`: `Stain.under(nó, tema, forma)` uma vez e `paint(raio, cor)` a cada
  quadro. A mancha é transparente, com borda irregular conforme o tema, e fica **debaixo** dos personagens.
- **Linha fina só em aviso de golpe**, que é vermelho e fica por cima das marcas. Os selos mantêm as oito pontas.
- **Poucas chamas, e baixas.** Três ou quatro línguas de fogo por foco. O chão queimado tem de aparecer.
- **Fogo ilumina até apagar.** A luz é da própria marca (`GroundMark.glow`) e cai junto com a última brasa.
- **Efeito de conjuração acompanha quem lança** (`follow`). Exceções: chão rachado e poeira de impulso, que ficam onde
  nasceram.
- **Técnicas parecidas precisam parecer diferentes.** O Disparo não pode lembrar uma Flecha Simples.

### Momentos grandes

Só para técnica de recarga longa, golpe pesado de criatura grande e morte de chefe. Deixam marca em **três lugares**:
personagem, luz e chão (`scripts/vfx/big_moment.gd`). O golpe comum fica de fora, para o grande continuar grande.
Água não guarda marca. O aspecto final dos momentos ainda está **não validado jogando**.

### Camadas e limites

| Camada | O que vai nela |
|---|---|
| Chão (`layer: "ground"`) | Manchas, marcas, círculos e avisos, sob os personagens |
| Véu da noite (z 2) e nomes (z 3) | `DayLight` |
| Clarões (z 4) | `MomentLight` |
| Topo (`layer: "top"`, z 5) | Efeitos sobre os personagens |
| Números (z 20) | Dano e cura |

No máximo 140 efeitos, 40 números, 64 partículas por bloco, 16 marcas no chão e 16 clarões. Cheio, o jogo descarta o
menos importante. Não aumente os limites para caber um efeito: simplifique o efeito.

## Luz

- O dia muda de cor só no mundo aberto. À noite o véu é azulado, e a tela continua legível.
- Janela, lampião, fogueira, jogador e projétil iluminam em volta.
- Clarão de momento grande vale a qualquer hora, inclusive em masmorra.

## Cor

- **Elemento e estado** têm cor fixa em `KINDS` (`scripts/combat/states.gd`): fogo laranja, gelo ciano, água azul,
  veneno verde, sangue vermelho, marca lilás.
- **Estilo de conjuração** em `PALETTE` (`scripts/vfx/spell_release.gd`). A cor da magia (`color`) tem prioridade.
- **Aviso de perigo** é sempre o vermelho de `ground_warnings.gd` (`COLOR`).
- **Missão**: roxo para a história principal, ciano para a estrela caída, amarelo para o resto.

Cor nunca é a única pista: some forma, movimento ou texto.

## Interface

- Pergaminho e madeira nos painéis; madeira escura translúcida na tela de jogo. Os temas são gerados por
  `tools/build_ui_theme.gd`.
- Jersey 10 em múltiplos de 10 px; Jacquard 24 só em título.
- Tudo funciona no teclado, no mouse e no controle, com foco sempre visível.
- Ícones de 32×32. Placa colorida para serviço, desenho solto para lugar.

Detalhes técnicos: [Visual](../desenvolvimento/arquitetura/visual.md) e [Interface](../desenvolvimento/arquitetura/interface.md).
