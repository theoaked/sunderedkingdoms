# Visual

## Personagens PixelLab

Toda a arte de personagem é própria, gerada no PixelLab e montada por
`tools/build_pixellab.py` ([receitas](../conteudo/arte.md)).

### Arquivos

- `assets/chars/<sheet_id>.png` — atlas: as animações empilhadas
  (`walk`, `slash`, `spellcast`, `shoot`, `hurt`), 4 linhas por animação
  (cima, esquerda, baixo, direita; `hurt` pode ter 1 linha só), quadros
  quadrados (32 px de arte num quadro de 40–76 px; o paper doll do player
  usa 64 px).
- `assets/chars/<sheet_id>.json` — manifesto **um por sheet** :
  ```json
  {"foot": 15.0,
   "layers": [{"texture": "res://assets/chars/plb_iron_sword.png", "z": 40,
               "anims": {"walk": [0, 0, 64, 9, 4], "slash": [0, 256, 64, 8, 4], "...": []}},
              {"texture": "res://assets/chars/plb_iron_sword_back.png", "z": -1, "anims": {}}]}
  ```
  `anims[anim] = [x, y, tamanho_do_quadro, colunas, linhas]`; `foot` =
  px do centro do quadro até a sola do pé (rotação sul). Sheet de arma ou
  escudo tem **duas camadas** (frente z 40, `_back` z −1).
- `data/appearance.json` — quem usa quais sheets (`"native": true`).

### NPCs com o corpo do jogador

`CharacterVisual` consulta `npc_outfit.gd` ao resolver a aparência. Em `data/npc_outfits.json`,
`looks` liga cada aparência à ficha padrão. `variants` diferencia atores que usam o mesmo visual de origem
por `aparência/npc_id` ou `aparência/@quest_id`. A ficha em `outfits` escolhe cores, cabelo, roupa e itens.
Os nomes traduzidos não participam da escolha. A escala vem da entrada original.

O corpo, os equipamentos e os punhos usam as animações do jogador. O shader `npc_dye` aplica as cores por peça.
O atlas de acessórios tem duas faixas por ficha, cada uma com quatro direções em células de 24 px.
`poses.json` guarda os deslocamentos do cabelo e do cinto em cada quadro. O visual mantém a montagem
sob demanda e só atualiza os sprites quando muda a pose. O retrato de reputação usa a mesma montagem em repouso.

Sem ficha, a aparência usa a folha antiga `assets/chars/pl_npc_*` (também em três inimigos: `final_escudo_palacio`,
`final_guarda_palacio` e `tesoureiro_odres`). Os interlocutores com aparência de criatura usam a base do jogador com
máscaras e acessórios.

### Correções por código (`tools/fix_sheets_v6.py`)

Retoques em sheets e ícones PixelLab **sem gerar nada**: lobo reduzido
(quadro 76 → 60 px, `foot` recalculado), esqueleto sem tom avermelhado,
Guerreiro Esqueleto com capa menos saturada e walk sul com passo, bote da
aranha, morcego legível de perfil, cabelo do player sem pixels brancos
soltos, 4 ícones de arco mais grossos e Escudo Arcano redesenhado.

- **Entrada sempre do histórico**: o script lê a sheet com
  `git show <SRC_REV>:assets/chars/<id>.png` (e o `.json`), com
  `SRC_REV = 3c14878` (sheets originais), e sobrescreve o arquivo
  em `assets/`. Rodar de novo dá o mesmo resultado (não acumula). O
  manifesto ganha `"v6_fix"` com o que foi feito.
- Uso: `python tools/fix_sheets_v6.py` (tudo) ou com ids (`wolf`,
  `skeleton`, `skeleton_warrior`, `spider`, `bat`, `icons`, `hair`).
- **Cuidado ao regenerar**: se um desses mobs for gerado de novo no
  PixelLab, tire o id do `FIXES` — senão o script volta a gravar a versão
  antiga corrigida por cima. O mesmo vale para o `plb_hair`: o `hair` lê o
  cabelo do `SRC_REV`; se o cabelo mudar de verdade no PixelLab, troque o
  `SRC_REV` (ou adapte o `fix_hair`) antes de rodar.

### Criador de personagem

Cores de pele, cabelo e roupa inicial **por troca de paleta**, sem arte nova, sobre um corpo único.

- **Dados**: `data/character_options.json`.
  - `rules[sheet]`: quais pixels da sheet são recoloridos — faixa HSV
    (`hue` 0..1 e `hue_width` = metade da faixa, ≥ 0,5 ignora o matiz;
    `sat`/`val` = `[min, max]`) — e `src` = **cores-chave** da arte
    original, do escuro para o claro. Só 4 sheets têm regra: `plb_base`
    (pele), `plb_hair`, `plb_tunic`, `plb_pants`.
  - `options.skin|hair|outfit`: `[{id, name, swatch, ramps}]` (6 / 6 / 5).
    `ramps[sheet]` = rampa de destino, **mesmo número de cores** de `src`;
    sem rampa = cor original. `outfit` recolore túnica **e** calça.
  - `defaults`: `clara` / `castanho` / `linho` = arte original (rampas
    vazias → **sem shader**).
- **Shader** `assets/shaders/palette_swap.gdshader` (`canvas_item`): se o
  pixel cai na faixa HSV, ele é trocado pela rampa de acordo com a
  **luminância** (interpolando entre as cores-chave), então sombra continua
  sombra. Contorno, roupa de baixo e cinto ficam fora da faixa e não
  mudam. Até 8 cores-chave (`MAX_STOPS`).
- **`LpcAppearance.palette_material(part, app)`** devolve um
  `ShaderMaterial` cacheado por sheet + rampa, ou `null` (sheet sem regra
  ou cor original). O `CharacterVisual` aplica em cada `Sprite2D` no
  `_rebuild` e em `set_appearance`. Itens equipados e botas não têm regra
  → nunca mudam de cor.
- **⚠️ As faixas e cores-chave valem para as PNGs atuais** de `plb_base`,
  `plb_hair`, `plb_tunic` e `plb_pants`. Se alguma for regerada no
  PixelLab, refaça a análise das cores (faixa e `src`) e rode
  `tools/check_appearance_v6.gd`, que acusa vazamento (contorno/roupa de
  baixo/cinto mudando de cor). O check emula a conta do shader na CPU:
  mudou o shader, mude o check.
- **Tela** (`scenes/ui/class_select.gd`): painel "Aparência" com botões de
  cor por grupo, prévia animada (3×, anda e gira as 4 direções, `CheckButton` "Ver equipamento inicial") e o personagem montado com o kit. A prévia usa `_make_visual_holder` (um
  `Node2D` com `CharacterVisual` dentro de um `Control`). O
  `SpriteLookup.for_class` (sprite DCSS) virou só **reserva** do
  `CharacterVisual` sem sheets. Ao confirmar: `GameState.set_appearance` → `character_created`. Teclado/gamepad pelo foco
  do tema (`ui_accept`).
- **Fluxo**: `GameState.appearance` → save (`appearance`) → load (`set_appearance` antes do personagem). Morrer/respawnar mantém.


### Como o `LpcAppearance` carrega

Na primeira consulta (`_ensure`), lê **todos** os `.json` de
`assets/chars/` (`DirAccess.get_files_at`) e guarda cada um em `_parts`
com o **nome do arquivo** como id (`plb_iron_sword.json` → `plb_iron_sword`),
mais o `data/appearance.json`. `resolve(nomes, body)` troca cada nome pelas
camadas do manifesto (`{part, texture, z, anims, foot, order}`), pula nome
ou textura que não existe e ordena por `z` (empate: ordem pedida). Criar uma sheet nova é só gerar o par `.png`/`.json` e
importar.

### Como o `CharacterVisual` monta as camadas (`_rebuild`)

1. **Base**: `layers` da entrada (classe, NPC ou mob). No player:
   `plb_base`, `plb_pants`, `plb_boots`.
2. **Slots** do jogador e dos NPCs, na ordem de `EQUIP_ORDER`:
   `LpcAppearance.native_slot_layers(item_id, slot, slot_defaults)` →
   o `pl` do item equipado; se o slot estiver vazio ou o item não tiver
   `pl`, `slot_defaults[slot]` da classe (`armor` → `plb_tunic`, `helmet`
   → `plb_hair`); sem default, nada. (Elmo **troca** o cabelo, não vai por
   cima.)
3. **Ordem z** (do manifesto): arma/escudo de trás −1, corpo 0, calça 10,
   botas 11, armadura 12, cabelo 13, elmo 14, arma/escudo da frente 40.
4. **Pé**: o `foot` da **primeira parte pedida** (o corpo base), não da
   camada de menor z (seria a `_back` da arma). O rig fica em
   `FOOT_Y − foot × escala`, arredondado para o pixel.
5. Uma `Sprite2D` por camada, com `region_rect` no quadro atual. Camada
   sem a animação atual mostra o quadro parado do `walk` (some só na
   `hurt`). `_clear_rig` remove os sprites velhos **na hora**
   (`remove_child` + `queue_free`): trocar 4 itens no mesmo frame (load do
   save) empilhava as camadas até o fim do frame.
6. **`visual_top()`**: o quadro é bem maior que a arte (lobo: quadro 76 px,
   bicho ~38), então o topo do quadro não serve como "cabeça". Para cada
   camada, `LpcAppearance.content_top(camada, "walk")` mede na imagem o
   pixel opaco mais alto de todos os quadros do walk (cache por textura);
   o maior vira `_content_top`, e `visual_top()` devolve o y no espaço do
   pai. A placa de nome (`scenes/ui/nameplate.gd`) usa isso + 3 px; sem
   sheet devolve `NAN` e a placa volta à regra antiga.

O `Corpse` (`corpse.gd`) segue as mesmas regras para mob native: escala 1
e pé do manifesto; textura = `corpse_texture` (último quadro da `hurt`).
Checagens: `tools/check_paperdoll.gd` (camadas, defaults, sincronia) e
`tools/check_journey_v5.gd` (jornada inteira) e `tools/check_appearance_v6.gd` (criador de personagem).

### O que o `build_pixellab.py` faz

- `python tools/build_pixellab.py <zip> <sheet_id>` → personagem inteiro
  numa sheet (NPC, mob, chefe).
- `python tools/build_pixellab.py --outfit <zip> plb` → corpo nu
  (`plb_base`) + uma sheet por item do outfit (`plb_<nome>`) + as armas e
  escudos desenhados por `tools/pixellab_held.py`, todas com o **mesmo**
  tamanho de quadro e o mesmo número de quadros.
- Animação reconhecida pelo nome (`walk`, `slash`, `cast` → `spellcast`,
  `shoot`, `death` → `hurt`; dígitos e `-<id>` no fim ignorados). O gerador
  preserva o perfil oeste quando disponível. Depois de recriar a base do
  jogador, rode `godot --headless --path . --script res://tools/build_west_profile.gd`
  para aplicar o desenho do braço, da manga e do cabelo à esquerda.
  Animação com nº ímpar de quadros perde o 1º (quadro de
  referência do PixelLab).
- **Alinhamento de pé**: o PixelLab às vezes gera a animação 1–3 px acima
  ou abaixo da pose parada; o script mede no corpo e aplica o mesmo
  deslocamento em todas as camadas.
- **Armas** (`pixellab_held.py`): pixel art em texto
  "apontando para cima", **sem contorno**, com o ponto de empunhadura `G`.
  Em cada quadro é girada em **16 direções** (passos de 22,5°) e **só
  depois** ganha o contorno escuro de 1 px (`outline`, cor `OUTLINE`) —
  assim o contorno sai limpo em qualquer ângulo. Colada na mão medida em
  `tools/pixellab_hands.json` (ombro/cotovelo/pulso por quadro, do
  `estimate_skeleton`; quadro sem medida = média dos vizinhos ou rotação
  deslocada pelo bbox). Mão direita atrás do corpo no norte; mão esquerda
  (arco, escudo) atrás no norte e no leste (`BACK_DIRS`).
  Depois de gerar as variantes, `python tools/build_equipped_models.py`
  também executa `tools/build_unique_models.py`. Este último desenha
  os modelos específicos de cada formato de ícone, mantendo os encaixes
  e as paletas regionais. Os elmos especiais têm grades próprias para a
  nuca. A etapa final em `tools/build_rear_gear.py` desenha as outras
  peças de costas, usando a cintura e a cabeça para seguir o movimento.
  A face interna dos escudos fica em `plb_<id>_back.png`. Essa etapa
  só modifica as linhas norte e preserva a última linha de dano, inclusive
  nos atlas sem disparo. `python tools/build_unique_models.py --check`
  (hoje quebrado, veja [Pendências](../pendencias.md#ferramentas))
  compara as silhuetas frontais e detecta costas vazias, idênticas à
  frente ou espelhadas em roupas, elmos e escudos.
  `tools/check_equipped_designs.gd` valida os atlas no Godot e exercita
  os equipamentos em quatro direções. Com janela e `--shots=<pasta>/`,
  salva uma prévia dos conjuntos.
  Em jogo, `scripts/visual/held_pose.gd` posiciona os itens de acordo com
  o pulso em cada quadro, recorta a mão sobre o cabo e inverte a ordem das
  camadas no oeste. `bow_release_point` fornece a origem visual da flecha
  sem mudar a linha de colisão. Testes em `tools/check_player_motion.gd`.
  - **Ângulo** (`plan_angles`): andar/parado = ângulo fixo por direção
    (`KINDS[kind].idle`); no golpe/conjuração (`follow`) segue o
    antebraço, suavizado (média circular com os vizinhos, peso 1-2-1) e
    com **histerese** (`HYSTERESIS` = 14°: mudança menor mantém o ângulo
    anterior). O 1º quadro do `slash` leste/oeste fica no meio do caminho
    entre a pose parada e o quadro 1, passando pela frente. Na morte, do
    quadro `DEATH_DROP_FRAME` em diante a arma fica deitada.
  - **Arco**: a grade é só a madeira (vista leste, barriga à direita); a
    **corda** é desenhada à parte (`_draw_string`, cor `s` da paleta) entre
    as pontas (1ª e última linha). No `shoot`, se a mão direita estiver do
    lado da corda, ela vira um V até a mão (até `STRING_MAX_PULL` = 9 px);
    senão fica reta. No tiro para o norte com os braços erguidos o arco
    inclina `BOW_NORTH_CANT` (−35°) e desloca 2 px para a esquerda.
  - **Escudo**: `art` (frente/sul), `back` (costas/norte) e `side` (vista
    **3/4**, leste: aro + face), encostado na frente do peito pelo
    contorno do corpo em cada quadro (`_body_front`,
    `SHIELD_SIDE_OVERLAP`).
  - **Retoques sem gerar** (`fix_worn_items`, antes de montar): gorro de
    couro sem as abas que pareciam cabelo, manto sombrio sem capuz (pastas
    `items/<item>-v6`, o original do ZIP fica intacto) e
    `fix_bare_shoot_north` (apaga o risco acima da cabeça no `shoot` norte
    do corpo nu, `plb_base`).
- **Depois do `--outfit`**: rode `python tools/fix_sheets_v6.py hair` (o
  build remonta o `plb_hair` sem a limpeza dos pixels brancos soltos).

## Sprites estáticos

- **Escala global**: `appearance.json → defaults.scale.static_div` (28)
  vale para sprites estáticos de mob (ver CharacterVisual → Escala). O
  `defaults.scale.lpc` ainda existe no arquivo, mas só afeta entradas
  **não** native — e hoje não há nenhuma.
- **Convenção de caminho** (`SpriteLookup`):

| Entidade | Caminho | Função |
|---|---|---|
| Mob (fallback sem sheet) | `assets/sprites/mobs/<mob_id>.png` | `for_mob` / `for_mob_fallback` |
| Item (ícone PixelLab, 32×32) | `assets/sprites/items/<item_id>.png` | `for_item` |
| Classe (só reserva) | `assets/sprites/player/<class_id>.png` | `for_class` |
| NPC (fallback sem sheet) | `assets/sprites/npcs/<npc_id>.png` | `for_npc` |
| Projétil | `assets/sprites/fx/<id>.png` (aponta para +X) | `for_fx` |
| Ícone de magia (PixelLab, 32×32) | `assets/sprites/spells/<spell_id>.png` | `for_spell` |
| Corpo | (derivado) | `for_corpse` |

Arquivo ausente → `null` → quem chama mantém o placeholder. Filtro Nearest
(pixel art) é o padrão do projeto.

## TileMaps

- Atlas `assets/tiles/world_tiles.png` (8×6 tiles de 32 px, arte PixelLab) e TileSet compartilhado `assets/tiles/world_tileset.tres` (1
  physics layer em World; custom data `name`, usada pelo minimapa).
- **O atlas é montado por `tools/build_tiles_v6.py`** a partir de
  `assets/tiles/src_v6/` (fontes PixelLab baixadas: `ts_<nome>.png/.json`
  de 7 tilesets `create_topdown_tileset` standard e `objects/frame_NN.png`
  de 1 lote `create_1_direction_object`; a pasta tem `.gdignore`, o Godot
  não importa). Do tileset só se usam os tiles "cheios" (4 cantos iguais);
  `TERRAINS` diz qual lado (`lower`/`upper`) é qual terreno (o PixelLab às
  vezes troca), `OBJECTS` qual candidato vira qual objeto, e as variações
  `_1`/`_2`, flores, parede de casa, nicho com caveira, portas e sombras são
  feitas por código no meio do tile (bordas intactas → emendam). Semente
  fixa: determinístico, sem rede. O `LAYOUT` (nome → coluna/linha) é **o
  mesmo** de `TILES` em `tools/build_town_tiles.gd` e de `T` em
  `tools/build_dungeons.gd` — trocar a arte não exige repintar mapas nem
  refazer colisão. O `tools/build_assets.py` **não gera** o atlas nem os ícones (só sprites DCSS de reserva e projéteis).
- Cidade + arredores: `town_tiles.tscn`, gerada por
  `tools/build_town_tiles.gd` (cidade murada no centro — interior x −19..18,
  y −10..9 em células —, portões N/S/L, estrada em anel, floresta com
  clareiras; bloco de células −50..49 × −40..39). **Rodar de novo
  sobrescreve** a cena. Ela não é um mapa jogável: é a **fonte** do Bastião, copiada pelo `build_overworld.gd` — mudou a
  cidade, rode o `build_overworld.gd` depois. `build_town_tiles.gd --
  --tileset` recria o TileSet **só com a source 0**: rode em seguida
  `build_overworld.gd -- --tileset` para pôr a source 1 de volta.
- Overworld: `overworld_tiles.tscn` (~9,8 MB), gerada por
  `tools/build_overworld.gd` (ver [Mundo
  grande](mundo.md#mundo-grande-overworld)); usa as duas sources do
  TileSet. Atlas dos biomas `assets/tiles/biome_tiles.png` (8 × 9, layout
  fixo em `biome_tiles.json`), montado por `tools/build_biome_tiles.py` a
  partir de `assets/tiles/src_biomes/` (15 tilesets standard + 1 lote de
  objetos; mesmo método do `build_tiles_v6.py`).
- Dungeons: `crypt_tiles.tscn` e `cave_tiles.tscn`, geradas por
  `tools/build_dungeons.gd` (salas + corredores escavados num bloco de
  parede; Cripta com salas retangulares, Caverna com salas elípticas).
  `floor`/`wall` de cada dungeon são `[[tiles], [pesos]]`; o `_pick` gasta
  **1 `randf` por célula** seja qual for o peso, então mudar só os pesos
  troca qual tile sai em cada célula mas mantém salas, tochas e colisão. Mudar `seed`, salas ou corredores
  muda o mapa.
- `Ground` de cada TileMap está no grupo `minimap_ground`.
- `tools/check_tile_collisions.gd` confere **todos os mapas**: NPC/spawner/
  item/baú/escada/spawn point em cima de tile sólido, spawner dentro de
  `SafeZone`, ponto **fora do centro do tile** (`célula × 32
  + 16`; sugere o centro andável mais próximo) ou **dois pontos no mesmo
  tile**. Sai com código 1 se achar problema.
- A walkability do `Grid` é calculada a partir **destes mesmos tiles**
  (camada com colisão = não andável). Pintar/apagar uma parede no editor
  muda por onde player e mobs andam, sem outro passo.

Passo a passo: [Mundo e mapas](../conteudo/mundo.md).

## Ordem de desenho do cenário

Tudo em `scripts/world/depth_order.gd`, no mundo aberto e nas masmorras. A altura sobe na vertical, como se a câmera
estivesse ao sul, então o que está ao norte é desenhado antes.

| Passo | Regra | Onde |
|---|---|---|
| 1 | Chão por `z_index`: tiles, piso e tapetes, marcas e avisos. Sempre negativo | `_floor` (relevo), `_base` (masmorra) |
| 2 | De pé, z 0: fileira de cima para baixo | `Depth.sort_y`, ordenação por Y do Godot |
| 3 | Na fileira: coluna da esquerda para a direita | `Depth.key` dentro do trecho; 1/512 px por coluna entre nós |
| 4 | Na célula: parede, o que pende dela (+0,1), objeto | `Depth.Layer` |

- **Trecho** (`Depth.runs`): colunas vizinhas da mesma fileira viram um nó. Nos vãos entram os nós que não são do relevo:
  móvel do jogador, objeto de missão, baú, chama, veículo. Todos usam `sort_y` da célula e descontam a diferença no desenho.
- **Criatura** ordena pelo centro da célula (16) e o cenário pelo pé (30). Na mesma fileira o cenário vem depois. Se a arma
  ou o corpo largo de uma criatura passar para a célula a oeste, o objeto de lá cobre essa ponta.
- **Móvel de duas fileiras** sai em duas faixas (`FurnitureArt.band`), uma em cada fileira.
- **Parede** não sai da própria célula. Na casa são 10 px de topo e 22 de frente (`BEAM` em
  `tools/build_houses.py`); na muralha, na masmorra e no penhasco,
  12 e 20. A lateral mostra só o topo, no meio da célula. Por isso a parede sul não encobre móvel nenhum, e a checagem
  cobra zero casos.
- **Masmorra e penhasco** (`Architecture.draw_mass`): a célula escolhe o desenho pelos quatro vizinhos, e os cantos de
  dentro entram por cima.
- **Porta** (`OverworldRelief.entrances`): cada entrada guarda a célula em que se pisa (`tile`), a largura, a direção para
  fora (`normal`), a área da construção (`rect`) e a mudança de andar (`floor_delta`, hoje sempre 0). O vão pintado
  na arte é a própria célula, com a soleira e os lampiões, e o personagem nunca sai do lugar na travessia. Não há viga
  por cima, porque as paredes são cortadas. Na parede lateral, vista só de topo, quem mostra a passagem é o degrau, o
  tapete e a folha aberta (`side_door` em `tools/build_houses.py`).
- **Templo**: tapete, altar e medalhões ficam no eixo das células 5 e 6, e o tapete tem exatamente dois tiles. A arte sai
  de `tools/build_temples.py`, a partir de `assets/tiles/src_sacred/temples/`. Não edite `sacred/<cidade>.png` à mão.
- **Dentro de casa** vale pela área lógica da construção (`Riding.indoors`). Não há telhado para esconder.
- **Âncora**: a base opaca termina no canto sudeste da célula. O recorte tem margem para sombra, então o deslocamento vem
  dos metadados de cada peça, e não do tamanho da imagem.
- **Clique e colisão** usam só a célula da base (`Grid.world_to_cell`). A parte alta da arte não recebe clique.

Checagem: `tools/check_draw_order.gd`.

## Efeitos visuais

Tudo em `scripts/vfx/` + `data/vfx.json` + `assets/vfx/`. **Só visual**:
nada aqui muda dano, custo, recarga ou posição física de ninguém, e
efeito inexistente **não faz nada** (nunca quebra).

### API do autoload `VFX`

| Função | O que faz |
|---|---|
| `spawn(effect_id, pos, params = {})` | cria o efeito `effects.<id>` do `vfx.json` em `pos`. `params`: `radius` (área), `dir` (mira), `target` (nó seguido: aura/status/cura), `duration`, `mods` (o Dictionary do buff). Id vazio/desconhecido → `null` |
| `spell_vfx(spell, fase)` | id do efeito da fase de uma magia (campo `vfx` do `spells.json`) |
| `projectile_vfx(fx_id)` | trail/impact padrão de projéteis de **mob** (`projectiles.<fx_id>`) |
| `attach_trail(id, node)` / `detach_trail(node)` | rastro de partículas que segue o projétil; ao sumir, as partículas terminam o voo no lugar |
| `damage_number(pos, amount, kind)` | número flutuante: `normal` (branco), `crit` (amarelo, maior, "N!"), `heal` (verde "+N"), `player_hit` (vermelho) |
| `screen_shake(strength, duration)` | tremor da câmera (soma tremores até um teto de 8 px) |
| `mark_hit_crit(target, crit)` | o próximo número desse alvo usa este crítico |

### Tipos de efeito (`data/vfx.json`)

- **Efeito comum** (`effects.<id>` com `parts`) → `vfx_effect.gd`: um
  `Node2D` que monta as partes e se libera quando a última termina. Cada
  parte tem `kind` e `delay` opcional. Kinds desenhados no `_draw`:
  `ring`, `sigil` (círculo mágico), `cracks`, `swirl`, `crystals`,
  `pillar`, `shadow`, `faller` (objeto que cai — meteoro, flechas); com
  nó filho: `flash` (sprite aditivo), `particles` (`CPUParticles2D`); de
  ação: `shake` (tremor) e `spawn` (outro efeito — ex.: a parte "no chão"
  de um efeito "por cima"). O formato de cada kind está no `_doc` do topo
  do `vfx.json` e as chaves de partículas em `VFX.make_particles`.
- **`type: "trail"`**: bloco de partículas contínuo + `glow` opcional,
  preso ao projétil.
- **`type: "aura"` / `"status"`** → `vfx_aura.gd`: filho do alvo; anel
  no chão atrás do personagem e um filho `Front` (z +1) com partículas,
  `bubble`, `halo`, `orbit`; `tint` muda o `modulate` do `Visual` do alvo
  enquanto dura (azulado na lentidão, metálico na Pele de Ferro). Cor ou
  transparência temporária do `Visual` passa sempre por
  `scripts/visual/visual_tint.gd` (`put`/`drop`, uma camada por efeito):
  guardar a cor anterior e devolvê-la depois prende a de outro efeito. Some
  quando `duration` acaba, quando o `Stats` do alvo não tem mais aquele
  modificador temporizado (`mods`: buff expirou ou foi limpo na morte)
  ou, com `persistent` (fúria do chefe), quando o alvo sai do grupo
  `enemy`. Lançar de novo **renova** em vez de empilhar.

### Camadas, limites e limpeza

- **`layer: "top"`** (padrão): filho do Main, por cima dos personagens
  (`z_index` 5; números 20). **`layer: "ground"`**: dentro do `World`
  (mapa atual), logo depois das camadas de tile — por baixo dos
  personagens (círculos mágicos, rachaduras, sombra do meteoro).
- **Limites**: `MAX_ACTIVE` = 140 efeitos ao mesmo tempo (acima disso,
  novos são ignorados — melhor perder uma faísca que travar) e
  `MAX_NUMBERS` = 40 números (o mais antigo sai). Partículas por bloco
  limitadas a 64.
- **Momentos grandes** (`scripts/vfx/big_moment.gd`, campo `moment` do efeito): todo efeito grande novo diz o que
  deixa em três lugares. Vale para técnica de recarga longa, golpe pesado de criatura grande e morte de chefe; o
  golpe comum fica de fora, para o grande continuar grande.

  | Lugar | O que acontece | Campos |
  |---|---|---|
  | Personagem | é empurrado, fica com a cor do golpe por 2 s, e o corpo guarda a marca. O jogador perto se firma | `push`, `scar` (`BigMoment.SCARS`) |
  | Luz | clarão que tinge tudo em volta, a qualquer hora e nas masmorras (`moment_light.gd`) | `light`, `strength`, `reach` (× raio), `time` |
  | Chão | marca nas cores do piso, por vários segundos (`ground_mark.gd`). Água não guarda marca | `mark` (`GroundMark.KINDS`), `life`, `cracks`, `radius` |

  Com `mark: burn` a luz fica até a última brasa apagar; `params.fire` (nó com `left`) a mantém inteira enquanto arde.
  `replaces` lista os `spawn` do efeito que a marca substitui. As zonas de recarga longa usam `BigMoment.ZONES`, pelo
  tema. No máximo 16 marcas; a mais antiga sai. Os avisos de golpe ficam sempre por cima delas. Nada aqui muda dano
  nem tempo. Animação segue os três tempos: preparar, bater, recuperar (`gather` e `brace` no `CharacterVisual`).
  `F7` no modo de teste mostra os três principais, e `Shift+F7` desliga a regra para comparar.
- **Área no chão não tem contorno** (`scripts/vfx/ground_stain.gd`): `Stain.under(nó, tema, forma)` uma vez e
  `paint(raio, cor)` a cada quadro. A borda irregular mostra até onde a área vai, debaixo dos personagens. Formas:
  círculo, leque, faixa e onda de choque. Já usam: `area_art.gd`, `ground_zone.gd`, `sigil.gd` e os `ring` de
  `vfx.json` com `radius_mult` e `width` de 2 ou mais. Linha fina só em aviso de golpe.
- **Grupo `vfx`**: todo efeito, número e rastro solto entra nele; o
  `WorldManager` libera o grupo na troca de mapa. Efeitos com atraso
  conferem `map_serial()` e não nascem no mapa novo.
- Texturas de partícula: nome curto (`soft`, `glow`, `ring`, `spark`,
  `star`, `plus`, `shard`, `smoke`, `rock` → `assets/vfx/<nome>.png`) ou
  caminho `res://`. São brancas com alfa; a cor vem do efeito.

### Onde cada fase da magia é disparada

| Fase (`vfx.<fase>`) | Quem chama | Onde |
|---|---|---|
| `cast` | `SpellCaster.cast` | no conjurador (todas as magias) |
| `trail` / `impact` | `Projectile` | rastro no voo; impacto ao acertar ou bater em parede (some no fim do alcance sem impacto) |
| `status` | `Projectile` (acerto com `slow`) e `SpellCaster._cast_area` (alvos com `slow`) | no alvo, pela duração da lentidão |
| `self` | `SpellCaster._cast_self_heal` | no conjurador |
| `area` | `SpellCaster._cast_area` | no centro da área, com `radius`; sem ele → `AreaFX` |
| `aura` | `SpellCaster._cast_buff` | no conjurador, com `duration` e `mods`; sem ele → `AreaFX` |

Outros: `BossBehavior` (`boss_enrage`, `boss_summon`), mortes
(`death_puff`, `boss_death`), acertos (`hit_spark`, `hit_crit`,
`hit_player`).

### Fluxo dano → número

1. `VFX._ready` liga `SceneTree.node_added`: todo `Stats` que entra na
   árvore tem `damaged`, `healed` e `died` conectados. **O `stats.gd` não
   sabe que o VFX existe**.
2. `damaged(amount, source)`:
   - alvo no grupo `player` → número `player_hit` + `hit_player`;
   - senão, crítico? Primeiro a meta `_vfx_crit` do alvo (projéteis: o
     dano foi sorteado **no lançamento**, então o `Projectile` chama
     `mark_hit_crit` antes do `take_damage`); senão `last_hit_crit` do
     `Stats` de quem bateu (golpe melee e magias de área sorteiam na
     hora). → número `crit`/`normal`, `hit_crit`/`hit_spark`, e no crítico
     `screen_shake(1.5, 0.12)`.
   - "Tranco": o nó `Visual` do alvo é empurrado 3 px para longe da
     origem e volta (o corpo e o tile não mudam).
3. `healed(amount)` → número `heal` (só se curou de fato: HP cheio não
   emite).
4. `died` → `death_puff` ou, se o mob tem bloco `boss`, `boss_death`.
5. Posição (`_number_pos` / `_number_height` em `scripts/vfx/vfx.gd`):
   - Com sheet, o número nasce acima do **topo real da arte**
     (`Visual.visual_top()`, já cacheado) — chefes de 48 px tinham o
     número no meio do corpo. Folga: `NUMBER_HEAD_GAP` (4 px) no player;
     em inimigo, que tem placa de nome por cima do mundo, `NUMBER_PLATE_GAP`
     (18 px) e `NUMBER_BOSS_PLATE_GAP` (23 px, chefe — placa maior), para o
     número não nascer escondido atrás da placa. O tranco em curso do
     `Visual` é descontado (o número não pula junto). Sem sheet
     (`visual_top()` = `NAN`): `NUMBER_HEIGHT` fixo (20 px), que também é
     a altura mínima.
   - Números seguidos no mesmo alvo (< 0,35 s, `NUMBER_STACK_TIME`) sobem
     em degraus de 7 px e alternam ±7 px de lado. Números largos ainda podem se encostar.
6. `damage_number.gd`: fonte padrão do Godot (não a do tema, para os
   números ficarem limpos), rasterizada no dobro e com escala 0,5 — com
   o zoom 2 da câmera o texto sai 1:1 e nítido.

### Tremor de tela

`screen_shake` mexe no `offset` da `Camera2D` atual e restaura no fim
(também na troca de mapa). Desligar: `VFX.screen_shake_enabled = false`
em código, ou a configuração de projeto `game/vfx/screen_shake = false`
(não existe no `project.godot` por padrão; sem ela vale `true`).
