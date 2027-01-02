# Guia de arte do mundo

O cenário de *Reinos Partidos* usa pixel art medieval de tons terrosos, com **grade ortogonal de 32 × 32 px e altura na vertical**, a mesma vista reta dos personagens. Use este guia para terrenos, vegetação, construções, móveis, veículos e objetos colocados no mapa.

Personagens, criaturas, montarias, equipamentos e ícones continuam com as [regras de arte próprias](../desenvolvimento/conteudo/arte.md). Um baú no chão segue este guia. A miniatura do mesmo baú no inventário segue as regras de ícones.

## Como desenhar o volume

1. **Marque a base.** Desenhe a área ocupada no chão com os lados paralelos aos eixos da tela. Uma célula é um quadrado, nunca um losango. Uma mesa de duas células por uma ocupa uma base de 64 × 32 px.
2. **Projete a altura.** O eixo `x` cresce para a direita, `y` para baixo e `z` para cima. Um ponto do modelo aparece em `(x, y - z)`: a altura só sobe, sem andar para o lado.
3. **Feche as faces.** Ligue os cantos correspondentes da base e do topo. Mostre o topo e a frente voltada ao sul. As laterais ficam ocultas. Arestas paralelas continuam paralelas, sem ponto de fuga.
4. **Mude a orientação no modelo.** Gire a peça no plano do chão antes de projetar. Ao virar um armário para oeste, mantenha câmera e luz no lugar. Espelhar o desenho pronto inverteria a luz e a sombra.

### Exemplo de uma caixa

Uma caixa de 24 × 20 px com 12 px de altura cabe na célula abaixo. As coordenadas indicam os quatro cantos em relação ao canto superior esquerdo da célula.

| Canto | Base, `z = 0` | Tampo, `z = 12` |
| --- | --- | --- |
| Noroeste | (4, 8) | (4, −4) |
| Nordeste | (28, 8) | (28, −4) |
| Sudeste | (28, 28) | (28, 16) |
| Sudoeste | (4, 28) | (4, 16) |

O tampo ultrapassa a célula em 4 px para cima, antes do contorno. Reserve essa margem no recorte e registre o deslocamento. Mantenha a base no lugar.

## Acabamento em pixels

| Elemento | Direção de arte |
| --- | --- |
| Silhueta | Contorno contínuo de 1 px em preto ou marrom escuro nas paredes e nos objetos interativos. A mobília usa `#241810`. Preserve os detalhes internos com tons do material. |
| Luz | Luz suave vinda do alto à esquerda. Em uma caixa do mesmo material, deixe o tampo mais claro e a frente em tom médio, com a borda direita mais escura. |
| Sombra | Apoie a sombra nos pés e estenda-a um pouco para baixo e à direita. Use manchas planas ou pontilhado. A sombra não ocupa células de colisão. |
| Textura | Use poucos tons por material. Indique veios, juntas e desgaste com grupos de pixels. Evite neon, degradês contínuos, desfoque e suavização de bordas. |
| Escala | Desenhe em resolução nativa, com coordenadas inteiras e filtro de vizinho mais próximo. Reserve espaço para o contorno e para todos os quadros da animação. |
| Entrega | Exporte o objeto isolado em PNG transparente, sem texto, marcadores ou interface. Se usar magenta `#FF00FF` como fundo de trabalho, remova-o antes de integrar o arquivo. |

## Cores das cinco capitais

Estas amostras vêm de [`PALETTES` no gerador de mobília](../../tools/build_furniture.py). Use-as como pontos de partida para combinar a peça com o ambiente. Os códigos indicam cores de base, antes das variações de luz e sombra.

| Cidade | Madeira | Tecido | Metal | Pedra |
| --- | --- | --- | --- | --- |
| Bastião | `#8F5530` | `#3D7A46` | `#D6A042` | `#8B8268` |
| Altarrubra | `#CF9A55` | `#B53A38` | `#9C7A58` | `#B39079` |
| Porto da Bruma | `#3F7391` | `#2B5A94` | `#E2AE48` | `#8796A0` |
| Solmorto | `#A84C2C` | `#1F918C` | `#F3B83C` | `#D6975A` |
| Fortefrio | `#5E4038` | `#5C9FD0` | `#77869C` | `#74819C` |

O mesmo móvel muda de material e acabamento sem perder a silhueta.

## Antes de integrar uma peça

- **Terrenos.** Desenhe o piso plano em 32 × 32 px. Um traço que sai por uma borda continua na oposta. Confira uma repetição de 3 × 3, depois alterne variantes e confira as transições com os biomas vizinhos. Procure linhas, cortes e faixas de contraste.
- **Casas e templos.** Confira a planta, cada soleira e as passagens nos dois sentidos. Preserve as dimensões e portas de `PLANS`, `CIVIC` e `CIVIC_PLANS`. A parede cabe na própria célula: confira se a de baixo não encobre os móveis.
- **Móveis e objetos.** Confira cada orientação e estado, incluindo baú aberto e fechado, luz acesa e apagada. Verifique se o ponto de interação, o brilho e os itens expostos acompanham a peça.
- **Vegetação e veículos.** Verifique o recorte no topo, a sombra junto ao chão e a ordem de desenho ao passar pelos dois lados. A copa, a vela e o toldo podem cobrir parte de outra célula sem bloquear a passagem.
- **Revisão final.** Compare a peça a 1× e no zoom do jogo. Confira o PNG e seus metadados juntos, execute os [testes pertinentes](#testes-no-godot-462) e registre a origem em [Créditos](../../assets/CREDITS.md).

## Contratos de desenho

Projete a altura pela regra [de estética](../regras/estetica.md). Uma célula mede 32 × 32. Os recortes de 64 × 64 acomodam vegetação e objetos com volume. Peças maiores usam recortes próprios. A borda transparente e a sombra não aumentam a colisão.

- `relics.json` associa cada chave a `[folha, x, y, largura, altura, dx, dy]`. Os deslocamentos partem do canto noroeste da célula. Cada folha contém 16 espaços de 80 × 80. O jogo desenha somente o recorte em tamanho nativo.
- Nos objetos de missão, `anchor` coincide com o centro da borda sul da célula. A luz admite deslocamento horizontal `x`, com zero como padrão. Nos móveis, os pontos de luz e de exposição usam a mesma projeção do modelo.
- Nos veículos, `pivot` fica no centro da borda sul da base física. A escolha de vaga reserva os acessos das missões. A distribuição dos objetos também preserva as paradas das rondas. As posições de decoração e de veículos podem mudar para manter o caminho livre.

## Encaixe no mapa

- Apoie o tronco no início da sombra. Sobre pedra, desenhe terra e grama sob a árvore antes de aplicar a sombra.
- Na mesma fileira, o cenário é desenhado de oeste para leste ([ordem de desenho](../desenvolvimento/arquitetura/visual.md#ordem-de-desenho-do-cenário)). Ele usa o pixel 30 para ordenar e os personagens usam o centro da célula. Teste a sobreposição à esquerda e depois caminhe para o sul. O personagem deve passar à frente do objeto na fileira seguinte.
- Cada trecho de parede bloqueia só a própria célula e é desenhado inteiro dentro dela, inclusive nas quinas. Teste as duas faixas da escada dos templos na entrada e na saída.
- Use as cores do calçamento nos blocos retangulares da fonte.
- As oito estátuas são o desenho original de `assets/tiles/src_sacred/Oito.png`, recortado em quadros de 64 × 64 px. O mesmo gerador endireita os palcos de Kaelor e dos Nove a partir de `src_sacred/`.

## Reconstrução

Na raiz do projeto, use Python com Pillow e NumPy. A sequência abaixo preserva os ícones e personagens. Para reconstruir também as folhas de casas, execute `python -B tools/build_houses.py`. Reimporte os recursos no Godot após a geração.

```powershell
python -B tools/build_relief.py
python -B tools/build_architecture.py
python -B tools/build_courts.py --world-only
python -B tools/build_furniture.py --world-only
python -B tools/build_world_props.py
python -B tools/world_stone.py
python -B tools/build_vehicles.py
python -B tools/check_world_art.py
```

O verificador grava `inventory.csv` e `repeats.png` em `.godot/worldqa/`. Ele confere os recortes de 600 quadros de mobília, 200 de missão, 64 relíquias e 11 veículos e acessórios. Também examina 62 amostras opacas e 210 máscaras de transição. Compara a diferença de cor na emenda com as diferenças internas para localizar saltos de contraste. A inspeção visual complementa essa medida.

## Testes no Godot 4.6.2

Os dez testes abaixo passaram com [dados temporários](../desenvolvimento/testes.md). As capturas usaram o renderizador de compatibilidade.

| Testes em `tools/` | Cobertura |
| --- | --- |
| `check_houses`, `check_town_buildings`, `check_town_models` | 136 casas, plantas, acessos, portas e estruturas urbanas |
| `check_housing`, `check_homes`, `check_furniture` | Residências, decoração, inventário, orientações, iluminação e pontos de exposição |
| `check_prop_layout` | 561 pontos, 118 estruturas e acesso às interações |
| `check_tile_collisions`, `check_overworld_v7` | Colisões em 14 mapas e integridade do mundo aberto |
| `check_travel_vehicles` | 729 verificações de posição, visibilidade, circulação, diálogo e viagem |

Alguns testes sem janela registraram um recurso ainda em uso ao sair. A execução detalhada de `check_furniture` identificou `scripts/audio/music.gd`. Nenhum arquivo de áudio foi alterado.
