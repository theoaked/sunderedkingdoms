# Mundo

## Grade de tiles

Personagens e criaturas andam sempre de tile em tile, como no Tibia. As peças:

### `Grid` (autoload, `scripts/world/grid.gd`)

- **Tamanho**: `TILE = 32`, alinhado ao TileMap. A célula `c` vai de
  `c × 32` a `c × 32 + 32`; o **centro** é `c × 32 + 16`.
  `world_to_cell(pos)`, `cell_to_world(cell)` (centro), `snap(pos)`
  (centro do tile que contém `pos`), `is_centered(pos)`,
  `cell_distance(a, b)` (Chebyshev: diagonal conta 1), `dir8(v)` (vetor →
  uma das 8 direções), `DIRS8` e `DIRS8_RING` (os 8 vizinhos; no `RING`,
  vizinhos consecutivos no array são vizinhos no anel — usado no arco do
  golpe).
- **Walkability (estática, cacheada por mapa)**: uma célula é andável se
  1) tem chão na camada `minimap_ground`; 2) **nenhuma** `TileMapLayer` do
  mapa tem polígono de colisão naquela célula (parede, árvore, água funda,
  fonte…); 3) não está coberta por um `StaticBody2D` da layer World (bit
  1) — paredes invisíveis, **NPCs e baús**. Um corpo estático só bloqueia
  se invadir mais de `STATIC_INSET` (4 px) o tile (bordas encostadas não
  contam). O cálculo roda uma vez por cena de mapa e fica em `_cache`
  (chave = caminho da cena). É refeito quando `EventBus.map_changed` chega
  ou o nó do mapa sai da árvore; `invalidate(true)` força (ex.: depois de
  mexer em paredes em runtime).
- **Ocupação (dinâmica)**: no máximo **1 criatura por célula**.
  `reserve(cell, who)` (falha se outro ocupa; libera a célula anterior de
  `who`), `release(cell, who)`, `release_all(who)`, `is_occupied(cell,
  except)`, `occupant(cell)`, `can_enter(cell, who)` (andável + livre),
  `can_step(from, dir, who)` (diagonal só com os dois ortogonais
  andáveis — não corta quina), `nearest_free(cell, who)` (anéis até 8).
  Nó liberado/na fila de deleção não ocupa nada; a ocupação é zerada ao
  trocar de mapa.
- **Pathfinding**: um `AStarGrid2D` por mapa (sólidos = não andáveis,
  `DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES`, heurística octile).
  `find_path(from, to, who)` marca as células ocupadas por **outras**
  criaturas como sólidas só durante a busca e desfaz depois; se o destino
  é sólido/ocupado (o próprio player), o caminho termina ao lado.
  `has_line_of_sight(a, b)` = Bresenham sem tile não andável no meio
  (criaturas não bloqueiam a visão).
- **Sem mapa** (cena de teste solta): tudo é andável e não há A* (o
  Enemy cai no passo guloso).

### `GridMover` (`scripts/world/grid_mover.gd`)

Um `RefCounted` que Player e Enemy criam (`GridMover.new(self)`) e chamam
no `_physics_process`:

```gdscript
if mover.needs_sync(): mover.sync()      # spawn, load, teleporte, troca de mapa
var left := mover.tick(delta)            # >= 0: terminou um passo agora
if not mover.moving: mover.try_step(dir, px_por_segundo)
velocity = mover.velocity()              # só pro Visual animar o walk
```

- `try_step` reserva o tile de destino **no início do passo** (por isso
  duas criaturas nunca entram no mesmo tile) e interpola a posição de
  centro a centro. Duração = `32 ÷ velocidade` (× `DIAGONAL_COST` 1,4 na
  diagonal).
- O tempo que sobrou do passo (`left`) é usado no passo seguinte —
  segurar a direção anda sem "soluço".
- `needs_sync()` detecta posição mudada por fora (load, `change_map`,
  respawn, leash, testes) ou reserva perdida; `sync()` centraliza no tile
  livre mais próximo e reserva. Teleporte no meio do passo abandona o
  passo.
- O `CharacterBody2D` **não usa `move_and_slide`**: a posição é
  escrita direto. A colisão continua existindo só para projéteis e áreas.

### Player e Enemy na grade

- **Player** (`player.gd`): `get_input_dir()` lê teclado/analógico
  (deadzone 0,3; analógico vira 8 direções com `Grid.dir8(v, 0.5)`, um
  pouco a favor do ortogonal). Bloqueado = só vira (`Visual.face`).
  Diagonal bloqueada tenta o ortogonal do eixo mais inclinado.
  Velocidade `get_move_speed()` = `speed × (1 + move_speed_pct)`.
  `current_cell`/`get_cell()` = tile lógico (o **destino** durante o
  passo), `signal stepped(cell)`, `grid_sync()` (chamado em
  `map_changed`, morte e load). O save grava o centro do tile lógico.
- **Golpe**: `melee_cells(aim)` = tile vizinho na direção da mira (8
  direções; mira nula = última direção andada) + os 2 vizinhos dele no
  anel. Acerta todo `enemy` cuja `Grid.cell_of` está nessa lista.
- **Interação**: `INTERACT_RANGE` = 48 px (1,5 tile: alcança os 8
  vizinhos, inclusive diagonal ≈ 45 px, mas não 2 tiles adiante).
- **Enemy**: ver [Enemy](componentes.md#combate-e-personagem).
- **Por quê "destino durante o passo"?** A IA, o golpe e o save precisam
  de um tile só. Usar o destino (já reservado) evita que o player
  "escape" de um golpe no meio do passo ou que um mob ataque o tile que
  ele acabou de deixar.

### Escala e posições no mapa

- Personagens ~1 tile (ver CharacterVisual → Escala). Colisões: player
  20×22, mobs ≤ 26 px, NPC círculo de raio 14 (cabem no tile).
- **Pontos fixos no centro do tile**: NPC e `EnemySpawner` se
  centralizam sozinhos (`Grid.snap` no `_ready`); Player/Enemy via
  `GridMover.sync`. Baú, `MapExit`, `ItemPickup` e spawn points **não**
  se ajustam em runtime — por isso o `tools/check_tile_collisions.gd`
  exige que **todos** esses pontos estejam em `célula × 32 + 16` e que
  dois deles não dividam o mesmo tile (ver [TileMaps](visual.md#tilemaps)).

## Troca de mapa

1. Player entra na área de um `MapExit` → prompt; `E`/`A` → `activate()` →
   `WorldManager.change_map(target_map, target_spawn)`.
2. Fade-out (0,25 s) → espera um `physics_frame` (fora do flush de física,
   onde liberar corpos é seguro).
3. `_swap_map`: remove nós soltos no Main (projéteis/FX do player) e
   corpos, libera o `World` antigo inteiro (mobs, corpos, drops e projéteis
   inimigos moram nele), instancia o novo como `World` na mesma posição da
   árvore, posiciona o player no `Marker2D` do grupo `spawn_point` com o nome
   pedido (fallback `PlayerSpawn`), zera a velocidade, ajusta os limites da
   câmera (`GameMap.get_world_rect()`), toast com `display_name` e
   `EventBus.map_changed(map_id)` — que faz o `Grid` recalcular o mapa
   (walkability/A*; ocupação zerada) e o Player chamar `grid_sync()`
   (centraliza no tile livre mais próximo do spawn point e reserva).
4. Fade-in. O mapa é recriado: os mobs renascem ao entrar de novo, menos os
   que têm prazo em `pending_respawns`. Nas masmorras (`is_dungeon`) o prazo é
   de dois dias do jogo, vale para o chefe e só é conferido na montagem do mapa.
5. Morte e renascimento: ver [Vida no mundo](vida-no-mundo.md).
6. `MapExit` cujo `target_map` não está em
   `WorldManager.MAPS` (`has_map` falso) desenha grades e só mostra o
   toast "Em breve: …" . Ids antigos passam por `MAP_ALIASES` (`town` → `overworld`).
7. Custo da troca para o overworld: ver [Carga do overworld](#carga-do-overworld-placas-e-transições).

## Regiões e level dos mobs

### `data/regions.json`

Lista `regions`, cada uma:

| Campo | O quê |
|---|---|
| `id`, `name` | id e nome pt-BR (aparece no aviso) |
| `map` | `map_id` do `WorldManager` (`overworld`, `crypt`, `cave`) |
| `biome` | `forest`, `desert`, `plains`, `snow`, `cataclysm` ou `dungeon` |
| `loot_biome` | só para `dungeon`: de qual bioma saem os lendários (padrão `forest`) |
| `level` | `[min, max]` — o spawner sorteia o level do mob nessa faixa |
| `loot_tier` | 1–5 (ver `data/loot_tiers.json`) |
| `priority` | maior vence quando retângulos se sobrepõem; empate = a que vem antes no arquivo |
| `safe` | `true` = zona segura: sem aviso, mob no level base, sem loot de tier |
| `rects` | `[[x, y, largura, altura], …]` em **células** (32 px, `Grid.world_to_cell`); vazio/ausente = **o mapa inteiro** (região de fundo) |

Padrão usado nas dungeons: uma região "de fundo" com `rects: []` e
`priority: 0`, e sub-regiões com `priority` 10 (e 20 para a sala do
chefe). No **overworld** (56 regiões, **geradas** pelo
`build_overworld.gd` — ver [Mundo grande](#mundo-grande-overworld))
não há região sem `rects`: o fundo é bioma × faixa em retângulos. Regiões
atuais:

| Mapa | Fundo | Sub-regiões |
|---|---|---|
| `overworld` (56) | 14 regiões `ow_<bioma>_<faixa>` (priority 0): faixa `road`/`wild`/`deep` pela distância da estrada; na cratera `rim`/`core` | priority 100: `town_walls` (Bastião) + 21 `ow_safe_<id>` (safe); 50: `ow_ruin_valgelo` 58–68; 20: 6 `ow_camp_<id>`; 15: 2 `ow_pass_<id>` 70–76; 10: as 8 clareiras do Bastião (`town_*`); 8: `ow_lenhafria*` 1–2; 5: `town_outskirts` 1–3 (bloco da cidade) |
| `crypt` (dungeon/floresta, nv 5–14) | Cripta 5–7 (tier 2) | Profundezas 7–9 (tier 2), Câmara do Guardião 12–14 (tier 3) |
| `cave` (dungeon/floresta, nv 12–22) | Caverna 12–13 (tier 3) | Salão dos Orcs 13–15, Galerias do Nordeste 14–15, Toca do Troll 15–16 (tier 3), Santuário do Necromante 20–22 (tier 4) |

### Autoload `WorldRegions`

- Consulta: `region_at(map_id, cell)` (`{}` = nenhuma),
  `region_at_world(map_id, pos)`, `region_of_node(node)` (usa o mapa do
  nó), `current_region()`, `get_region(id)`.
- Leitura de uma região: `level_range(r) -> Vector2i` (x = min, y = max),
  `biome(r)`, `loot_biome(r)` (em `dungeon`, o declarado), `tier(r)`
  (clamp 1–5), `is_safe(r)`.
- Sorteios: `roll_level(r, rng)` (uniforme na faixa),
  `roll_tier_loot(tier, rank, mob_level, player_level, rng)` →
  `[{item_id, count}]` (ouro como `gold_coin`),
  `legendary_chance(...)`, `roll_legendary(r, rank, mob_level,
  player_level, rng)` → id ou `""`, `legendary_pool(biome)` (do bioma,
  sem os já encontrados), `mark_legendary_found(id)`,
  `level_bonus_mult(mob_level, player_level)`.
- O contrato com o `LegendaryRegistry`/`ItemDB` é feito por
  `has_method`/`get_node_or_null`: sem eles, nada cai e nada quebra.
- Signals: `region_entered(region)`, `danger_warning(region,
  player_level)`.
- **Aviso de perigo**: `_process` checa a região do player a cada
  `POLL_INTERVAL` (0,25 s); ao **mudar** de região emite
  `region_entered` e `check_danger`: se não é `safe` e `min − level do
  player ≥ DANGER_LEVEL_GAP` (4), mostra o texto vermelho
  (`DANGER_COLOR`) num `CanvasLayer` próprio por `WARNING_SHOW_TIME`
  (3,5 s). A mesma região só avisa de novo após `WARNING_COOLDOWN` (60 s).
  `warning_text()` serve para testes.
- **Índice espacial**: `region_at` não percorre a lista. `rebuild_index()` separa as regiões por mapa e, dentro do mapa,
  em **baldes de 16 × 16 células** (`BUCKET`); cada balde guarda só os
  retângulos que encostam nele, já na ordem de prioridade (`rank` =
  posição em `regions`, ordenada por `priority` desc. e ordem do arquivo).
  A consulta olha 1 balde + a 1ª região "mapa inteiro" do mapa. Resultado
  **idêntico** à busca antiga, que ficou como `region_at_linear()` (o
  `check_perf_v7` compara as duas). `set_regions(list)` troca as regiões
  (testes, mapa sintético) e reindexa; `reload()` relê o JSON;
  `rebuild_index()` é chamado sozinho quando a Array muda de tamanho ou é
  trocada (mexeu dentro dela à mão? chame você).

### Level do mob (`scripts/enemies/enemy.gd`)

A fórmula e a explicação estão no **topo do `enemy.gd`**:

```
f(L)   = 1 + 0,04·(L−1) + 0,002·(L−1)²      (f(1) = 1)
razão  = f(level) / f(level_base)
HP, dano, XP × razão      defesa × √razão
velocidade × clamp(1 + 0,003·(level − base), 0,9, 1,15)
cooldown de ataque, alcance e aggro não mudam
```

`f(L)`: 1 → 1,00 · 5 → 1,19 · 10 → 1,52 · 20 → 2,48 · 30 → 3,84 · 60 →
10,32 · 100 → 24,56. Nos níveis baixos cresce ~5%/level (parecido com o HP
do player, que sobe linear), então luta "do mesmo level" fica parelha; o
termo quadrático faz um mob nv 60 matar um player nv 10 em poucos golpes.

Exemplo (HP / dano / XP; valores conferidos pelo `check_regions_v7.gd`):

| Mob (level base) | nv 1 | nv 10 | nv 30 | nv 60 | nv 100 |
|---|---|---|---|---|---|
| Rato (1) | 30 / 4 / 25 | 46 / 6 / 38 | 115 / 15 / 96 | 310 / 41 / 258 | 737 / 98 / 614 |
| Troll (8) | 181 / 13 / 160 | 276 / 20 / 243 | 697 / 50 / 613 | 1873 / 135 / 1648 | 4456 / 321 / 3921 |
| Necromante (21) | 538 / 8 / 769 | 820 / 12 / 1171 | 2069 / 30 / 2955 | 5558 / 79 / 7940 | 13226 / 189 / 18894 |

**Regra**: o `level` do `mobs.json` é **o level em que aqueles stats valem**.

Qual level o mob usa (`Enemy._resolve_level`):

1. pré-setado pelo `EnemySpawner` (`last_level = roll_spawn_level()`:
   `fixed_level` > 0, senão sorteio na região; fora de região ou em zona
   segura = level base). O tempo de respawn (`get_respawn_delay`) usa esse `last_level`;
2. sem level pré-setado (lacaio de chefe, mob posto à mão): o level base
   **puxado para dentro** da faixa da região (clamp);
3. fora de qualquer região: level base.

Helpers estáticos: `Enemy.level_factor(lv)`, `level_ratio(lv, base)`,
`speed_mult(lv, base)`, `stats_at_level(mob_id, lv)` (previsão para
UI/testes). A placa (`nameplate.gd`) mostra o `level` real do nó.

**Itens sem level requerido**: nada no código exige level ou classe para equipar.

## Loot por tier e lendários

`data/loot_tiers.json`, **somado** ao loot fixo do mob:

- `tiers."1".."5"`: `gold [min,max]` (sempre cai), `rolls` (tentativas
  de item), `item_chance` (por tentativa), `legendary_chance` (base) e
  `items` (`{item_id, weight, rare?, count?}`, sorteio por peso).
  Base de lendário: 0,0003 · 0,0008 · 0,002 · 0,004 · 0,012.
- Apenas `boss` de nível 60 ou mais participa do sorteio de lendários (×15).
  `late_legendary_pool` soma aos do bioma os da Floresta, das Planícies e do
  Deserto, que não têm chefe desse nível. Chefes dão ouro
  ×6 e mais dois sorteios de itens. Elites dão ouro ×2,5 e mais um sorteio.
- Em `data/chests.json`, `cell` posiciona um baú no mapa aberto antes de
  construir o Grid. O campo `legendary` habilita um lendário em área hostil
  de nível mínimo `WorldRegions.LEGENDARY_MIN_LEVEL` (60). O registro de itens únicos é
  compartilhado com os chefes. A mochila precisa comportar o lote inteiro.
- `level_bonus`: `mult = 1 + min(0,05 × diferença, 1,5)` (diferença =
  level do mob − do player, só positiva). Ouro e `item_chance` × `mult`
  (`item_chance` no máximo 0,95); peso dos `rare` × `1 + (mult−1) × 3`;
  chance de lendário × `1 + (mult−1) × 2`.

Chance final de lendário = `base do tier × rank × bônus de lendário`
(clamp 0–1), sorteado só da lista `late_legendary_pool(loot_biome)`.

## Mundo grande (overworld)

### Visão geral

```
data/world_layout.json ──► tools/build_overworld.gd (headless, ~8 s, seed fixa)
scenes/world/town_tiles.tscn ─┘   │
assets/tiles/biome_tiles.json ────┤
                                  ├─► scenes/world/overworld_tiles.tscn  (Ground + Objects)
                                  ├─► scenes/world/world_overworld.tscn  (nós: Bastião,
                                  │      zonas seguras, placas, entradas, spawners)
                                  ├─► data/regions.json  (só as regiões do overworld)
                                  └─► assets/tiles/world_tileset.tres  (source 1; só se faltar
                                         ou com --tileset)
```

- **Mapa**: id `overworld`, 993 × 661 células (32 px), origem na célula
  `(-175, -340)` (`size`/`origin` do layout). Já foi 600 × 450 (saves até a
  versão 5) e 900 × 600 (até a 7): `scripts/world/geography.gd`, com
  `data/geography_v5.json` e `data/geography_v7.json`, converte posição e
  névoa (`SaveSystem._move_world`). As fronteiras de bioma e costa são
  calculadas na grade `REF_SIZE` e escaladas.
- **`stretch`** (layout): quanto cada faixa do mapa de 900 × 600 foi esticada
  para as cidades crescerem sem se aproximarem. `WorldStretch`
  (`scripts/world/world_stretch.gd`) converte nos dois sentidos. O terreno é
  sorteado nas coordenadas antigas, então rios, costa e biomas são os mesmos.
  A migração do save também usa: não mude os valores.
- Cripta e Caverna continuam mapas à parte.
- **Determinístico**: o mesmo `world_layout.json` gera exatamente o mesmo
  mapa (`seed` do layout alimenta o `RandomNumberGenerator` e 4
  `FastNoiseLite`). Mudar a entrada pode mudar sorteios seguintes
  (decoração, spawners) — confira o diff.
- **Cidades** (`_plan_town`): as cinco usam a mesma planta, relativa ao centro da
  praça. `CITY_RECT` é a muralha, `PALACE` a corte, `LOTS` um prédio por uso,
  `PLANS` as plantas, `PAVED` as ruas. O que sobra é jardim. Os prédios saem em
  `data/house_furniture.json` (`buildings`, com `use` e `stand`), e
  `overworld_relief.gd` os desenha com `houses_civic.png`.
- **Arredores do Bastião**: cemitério, brejo, acampamentos e clareiras vêm de
  `town_tiles.tscn` em pedaços (`TOWN_PATCHES`), afastados da muralha nova. Os
  nós da cidade (ervas, escadas, `SafeZone`) estão em `TOWN_NODES` e
  `TOWN_SPAWNERS` do gerador.
- **Pontos das histórias** (`_index_story_cells`): o gerador lê as células de
  missões, lore, elenco, contratos e finais e não põe árvore, móvel nem haras
  em cima delas.
- **Portões e anel** (`_ring_roads`, no fim de `_expand_south`): cada cidade
  murada ganha os portões de `GATES` além dos centrais, e uma estrada em anel
  (faixas 2 e 3 a partir do muro) liga todos eles às estradas que chegam.
  `_link_villages` faz o mesmo com a cerca das vilas, e `_move_river` afasta o
  rio da muralha de Altarrubra. Tudo depois dos sorteios: o resto do mundo não
  sai do lugar. Checagem: `tools/check_city_roads.gd`.
- **Etapas do gerador** (`_run`): tabela de tiles (source 0 = `world_tiles.png`,
  source 1 = biomas, por nome) → `_compute_terrain` (bioma por posição +
  ruído: neve no norte, deserto no sul, floresta no oeste, planícies no
  resto, cratera por distância do centro; mar a leste e sul, montanhas na
  borda, rios e lagos do layout) → `_plan_structures` (Bastião, cidades com muralha/casas/poço/barracas, porto com cais, ruína,
  vilarejos com cerca, acampamentos com tendas/totem/fogueira, entradas
  de dungeon) → `_build_roads` (A* com custo por terreno; ponte sobre
  água) → `_compute_road_distance` (BFS) → pintura → `_decorate` →
  `_reserve_points` (acesso a baús e NPCs de campo) → `_place_landmarks`
  (clareiras, lavouras, caravanas, lagos rasos) → andabilidade + alcance (BFS a partir do spawn) → `_place_spawners` →
  regiões → cenas.
- **Faixas por distância da estrada** (`band_distance`): ≤ 20 células =
  `road`, ≤ 50 = `wild`, além = `deep`; cada bioma declara level e tier de
  cada faixa. Cratera: `pass`/`rim`/`core`.
- **Atlas**: `biome_tiles.png` é a **source 1** do TileSet
  `world_tileset.tres` (a source 0 é `world_tiles.png`); a
  colisão de cada tile vem de `assets/tiles/biome_tiles.json` (`full` =
  tile inteiro, `obj` = caixa menor). O gerador pinta **por nome**, então
  trocar a arte não exige gerar de novo. Objetos com fundo transparente
  (árvores, cactos, tendas…) vão na camada `Objects`, por cima do chão.
- **Placeholder**: se `biome_tiles.png` não existe, a 1ª execução grava um
  atlas de cores chapadas no mesmo layout (`PH_COLORS`) e pede
  `godot --headless --path . --import`; rodando de novo, gera o mapa.
- **Opções** (depois de `--`): `--tileset` (regrava a source 1),
  `--placeholder` (regrava o PNG placeholder e sai), `--preview=<pasta>`
  (PNG do mapa inteiro 1 px/célula + recortes 1:1 de uma cidade e de um
  vilarejo).
- **Saída da cena**: os nós do Bastião; `SafeZone_<id>` por
  cidade/vilarejo (ruína não); `Dungeon_<id>` (`MapExit` com
  `target_map = <map_id>` do layout, `target_spawn = PlayerSpawn`, prompt
  `E: <nome>`); `Placa_<id>` (`Label`, grupo `place_sign`, z 20, texto
  claro com contorno, metadata `place_id`/`place_kind`); 1087 spawners `Spawn_<pool>_NNN` (sorteio por chunk, `spawn_min` e grupos de caça) com `mob_id` sorteado de `biome_mobs` e `metadata/mob_pool` (a chave
  da lista). Ver [Mobs por bioma](#mobs-por-bioma).
- **Pool de mob por lugar** (`_pool_at`): dentro de acampamento = o
  `mob_pool` dele (`<bioma>_tribe`); na ruína = `snow_ruin`; nas passagens
  da cratera = `cataclysm_pass`; senão `<bioma>_<faixa>` do chunk.
- **Regiões geradas** (`_write_regions`): reescreve só as do overworld e
  migra as do antigo mapa `town` (ids `town_*`, que ficam); Cripta e
  Caverna são mantidas como estão. Prioridades: cidades/vilarejos `safe`
  100, ruína 50, acampamentos 20, passagens 15, clareiras do Bastião 10,
  arredores do Bastião 5, fundo bioma × faixa 0 (retângulos de chunks de
  10 células fundidos).
- **Checagem**: `tools/check_overworld_v7.gd` (layout do contrato,
  tamanho, atlas 8 × 9 e colisões do JSON, BFS do spawn até toda
  cidade/vilarejo/acampamento/entrada e Cripta/Caverna, cratera com 1–2
  passagens, regiões cobrindo todo tile andável, spawners em tile livre e
  da lista certa, placas, descer/voltar das dungeons e save antigo migrado).

### Spawners dormentes (`enemy_spawner.gd`)

Em mapa cujo maior lado passa de `DORMANT_MIN_MAP_CELLS` (160 células —
só o overworld) o spawner só mantém mob vivo com o player a até
`active_radius` (40) células, distância de Chebyshev. Longe disso fica
**dormente**: não instancia; se o player passa de `active_radius +
despawn_margin` (48), o mob **fora de combate** (vida cheia, sem estar
voltando ao spawn) é recolhido em silêncio (sem loot/XP/timer) e renasce
na hora quando o player volta. Timer de respawn que vence com o spawner
dormente fica **pendente** até o player chegar. A checagem roda 2×/s por
spawner (Timer com fase aleatória). Mapas pequenos (dungeons) ficam
sempre ativos. `EnemySpawner.dormancy_enabled = false` (estático) desliga
tudo — usado em testes.

### Grade (`grid.gd`, caminho rápido)

`_build_static` agora tenta `_fast_walk`: quando todas as camadas usam
tiles de 32 px sem escala/rotação e com deslocamento múltiplo de 32,
varre só as **células usadas** de cada camada e guarda "tem colisão?"
por tipo de tile (cache), em vez de consultar N camadas em cada célula do
retângulo; os sólidos do A* são marcados com `PackedByteArray.find(0)`.
Mesmo resultado, ~3× mais rápido num mapa de 600 × 450. Fora do padrão, volta ao
laço antigo.

### MapRender, minimapa e mapa-múndi

- **`MapRender`** (`scenes/ui/map_render.gd`, `RefCounted` estático):
  pré-render do mapa inteiro com **1 pixel por célula** e a **cor média**
  do tile (média dos pixels do atlas pesada pelo alfa, saturação ×1,25).
  O `Ground` (grupo `minimap_ground`) pinta a base; as `TileMapLayer`
  irmãs (`Objects`) misturam por cima pela cobertura do tile. Sem a imagem
  do atlas, cai nas cores por categoria (`Minimap.classify_tile`). Cache
  **estático compartilhado** (`get_map(ground, key)`) — o overworld é
  renderizado uma vez por sessão; `clear_cache()`.
- **Minimapa**: a cada frame desenha só o recorte visível da imagem
  (`draw_texture_rect_region`) e só os mobs dentro da moldura. No modo BIG
  aplica a névoa do `MapFog` e esconde saídas/mobs na névoa.
- **Mapa-múndi** (`WorldMap`, `CanvasLayer`, pausa via `UIPause`): mapa
  atual inteiro do `MapRender`, névoa (`MapFog.fog_image`), nome da região
  de cada bioma (`world_layout.json` → `biomes`, na célula `label`), cidades/vilarejos/acampamentos/entradas do layout **só se já
  visitados**, saídas, marcadores de quest e player. Zoom 1–16 (×1,5 por
  passo; roda ×1,2 no ponto do cursor), pan 700 px/s, centralizar,
  arrastar. A partir de `DETAIL_SCALE` px por célula os selos dos lugares
  viram um ícone por serviço. Abre/fecha pela ação `world_map` (M / R3); fecha também com
  `ui_cancel`.

- **`MapIcons`** (`scenes/ui/map_icons.gd`, estático): folha
  `assets/ui/map_icons.png`, nomes da legenda, `service_of(npc)` (o que o NPC
  é no mapa, "" = não aparece), `points(...)` (serviços e missões à vista) e
  `overview(...)` (selos por lugar). Os dois mapas usam o mesmo desenho. O
  mapa-múndi calcula os pontos ao abrir, porque o jogo fica pausado.

- **`MapPin`** (`scripts/world/map_pin.gd`, estático): o marcador do jogador, um
  só, como mapa + célula. `WorldMap.mark(ponto)` põe ou tira; os dois mapas o
  desenham; save em `map_pin` (opcional).

### MapFog (névoa)

Autoload `MapFog` (`scripts/globals/map_fog.gd`). O mapa é dividido em
quadradinhos de `CELL` = 4 × 4 células; a cada `POLL` (0,2 s), se o
player mudou de célula, os quadradinhos num raio de `REVEAL_RADIUS` (14
células) viram "visitados" (1 byte cada; o overworld dá 225 × 150 ≈ 34 mil bytes antes de comprimir). API: `reveal`, `is_revealed`,
`revealed_ratio`, `fog_image(map_id, origin, size)`, `reset`,
`serialize`/`deserialize` (formato no [Save](save.md); deflate +
base64). Signal `revealed(map_id)`. O `SaveSystem` grava em `map_fog`.

### Desempenho

`check_perf_v7.gd` mede num mapa sintético de 600 × 450, com 400 spawners e ~330 regiões. **Só roda
com `--fixed-fps 60`**: cada frame vale 1/60 s de jogo; sem isso, a caminhada de ponta a ponta não
termina no limite de frames. Os tempos de carga estão na próxima seção.

## Carga do overworld, placas e transições

- **Streaming de tiles** (`scripts/world/tile_streamer.gd`): no overworld
  as `TileMapLayer` mestras (`Ground`, `Objects`) ficam com `enabled =
  false` (só dados — Grid, MapRender, minimapa e checagens leem delas) e
  o `TileStreamer` cria pedaços `CHUNK = 32` células perto do player
  (`RADIUS = 2` chunks; anel `SYNC_RADIUS = 1` no mesmo frame; o resto com
  orçamento `BUDGET_US = 4000` por frame; saem além de `KEEP = 3`). Pedaços
  no grupo `tile_chunk` (Grid/MapRender ignoram), mesma colisão (projéteis
  batem). **Ao procurar tiles por nome na cena, ignore o grupo
  `tile_chunk`.**
- **WorldManager**: PackedScene do overworld carregada em **thread** no
  boot (`ResourceLoader.load_threaded_request`) e mantida em memória
  durante as dungeons; streaming ligado no `node_added`; tempos da troca
  em `last_swap_ms`.
- **Cache em disco** (`user://cache/`): `Grid` guarda a parte dos tiles da
  walkability (`user://cache/grid`, um arquivo por mapa com assinatura) e
  o `MapRender` a imagem do mapa grande. Assinatura diferente = refaz.
- **Números** (headless): 1º frame do boot ~0,4 s (0,85 s a frio). A volta de masmorra leva **~0,75 s**: ~0,15 s para o motor instanciar o mapa de
  tiles, ~0,2 s no 1º frame dele e o resto entre spawners e NPCs.
- **O que não se refaz na volta**: as vagas das carroças e dos barcos ficam em
  `TravelVehicles._found` enquanto o terreno e as células reservadas forem os
  mesmos; a arte de cada NPC do mapa só é montada quando ele chega perto da
  tela (`CharacterVisual.wake()`). Código que lê `_layers` ou `_has_lpc` de um
  NPC distante chama `wake()` antes. Gente dos eventos de estrada nasce
  montada.
- **Placas** (`scenes/ui/nameplate_layer.gd`): empilha para cima as que
  colidem (prioridade alvo travado > hover > chefe > mais perto), esconde
  além de 3 andares.
- **Aviso de perigo**: `WorldRegions` some com fade de 0,2 s ao entrar em
  região `safe` (ou sem perigo).
- **Transições de bioma**: `tools/build_biome_blend.py` gera 210 tiles de
  mistura (borda ondulada + pontilhado) → `assets/tiles/biome_blend.png`
  (+ `.json`), **source 2** do TileSet. O `build_overworld.gd` pinta duas
  camadas sem colisão entre o chão e os objetos, `BlendEdges` e
  `BlendCorners`, pela prioridade neve > gelo > deserto > terra rachada >
  mata fechada > floresta > planície. Pipeline: `build_biome_blend.py` →
  `--import` → `build_overworld.gd`.

- Checagem: `tools/check_pending_v9.gd`.

## Expansão do mundo

- **Grupos de caça**: o gerador marca os spawners com `metadata/hunt_site` e
  grava `data/hunt_sites.json`. `QuestTarget` (`scenes/ui/quest_target.gd`)
  indexa os spawners por espécie uma vez por mapa e resolve o destino para os
  dois mapas (`find_target`, `tracked_markers`). Centro e raio saem dos pontos
  de origem. Pontos sem marca são agrupados por proximidade, um grupo por
  consulta, para aceitar a missão não travar o quadro.
- **Veículos de viagem**: `scripts/world/travel_vehicles.gd` cria, ao carregar
  o overworld, uma carroça ou um barco para cada NPC com `travel_net`,
  `travel_stop` e `arrive_cell`. A vaga é calculada, não vem da cena.
- **Neutralidade**: `Enemy.node_is_calm(n)` é a consulta para qualquer mira
  automática nova. `provoke()` acorda o indivíduo; o spawner chama
  `calm_down()` quando ele volta para casa. Só vale no overworld.
- **Save antigo**: `Geography` converte posição e névoa uma vez. Masmorras não mudam.

## Mobs por bioma

As 28 criaturas de bioma ficam em `data/mobs.json` (+ `appearance.json` `native` e um
material novo cada em `items.json`): 16 **variantes por código** e 12
**mobs novos PixelLab**. Nenhum sistema novo no jogo — mob de bioma é um
mob comum (`enemy.tscn` + `mob_id`), com o level da região e o loot por
tier de sempre. Esta seção explica a **produção** (scripts em `tools/`) e a **distribuição** no mapa (gerador).

### Variantes por código (`tools/build_variants_v7.py`)

```
git show 0564d68:assets/chars/pl_mob_<base>.png/.json ─┐
git show 0564d68:assets/sprites/items/<mat base>.png ──┤
                         VARIANTS (no script) ─────────┴─► build_variants_v7.py
     ├─► assets/chars/pl_mob_<variante>.png/.json   (sheet recolorida)
     ├─► assets/sprites/items/<material>.png        (ícone recolorido)
     └─► data/mobs.json, appearance.json, items.json (só as chaves das variantes)
```

- **Entrada sempre do git** (`SRC_REV = "0564d68"`, de antes das variantes): rodar de novo dá o mesmo resultado,
  igual ao `fix_sheets_v6.py`.
- **Recolor por grupos**: cada cor única da sheet cai num grupo (pelagem,
  osso, pele, armadura…) por faixas HSV; a cor é trocada por uma **rampa**
  de destino indexada pela **luminância** da cor original. Sombreamento e
  contorno (quase preto, fora dos grupos) ficam iguais; a silhueta não
  muda. "Brilho" (brasas, olhos acesos) = rampa que sobe para cores
  saturadas — é só cor, não há emissão de luz. Slime de Gelo: miolo com
  alfa 205.
- **Stats** (`--no-data` desliga a escrita): os do mob base escalados pela
  fórmula de level do `enemy.gd` até o `level` da variante (meio da faixa
  do bioma: `BIOME_LEVEL` = floresta 10, planícies 22, deserto 37, neve 55,
  cataclismo 85) e depois multiplicados por `mods` (`hp`, `dmg`, `xp`,
  `speed`; `defense` é somada). É no `mods` que se ajusta o balanceamento
  de uma variante. Escreve só as chaves das variantes, sem
  reformatar o resto dos JSON.
- **Opções**: ids (`python tools/build_variants_v7.py snow_wolf jackal`),
  `--no-data` (só imagens), `--preview=<pasta>` (prévias ampliadas base ×
  variante).
- **Checagem**: `tools/check_mobs_v7_v.gd` (mesmo layout/silhueta da base
  com cores diferentes, nasce, anda, ataca, morre, cadáver, loot).

### Criaturas de bioma feitas no PixelLab

Mesma receita dos outros personagens (`create_character` + `animate_character`, ZIP →
`tools/build_pixellab.py` → `assets/chars/pl_mob_<id>.png/.json`); walk
pelo template `walking`, ataque (`slash`/`cast`) e morte em pixminimax,
sul/norte/leste com oeste espelhado. Extras:

- **`tools/build_mobs_v7_n2.py`** (segundo lote): `icons` grava os 6 ícones de
  material por mapa de gradiente sobre ícones antigos (lidos do git); `fix`
  retoca as sheets dos 6 mobs **depois** do `build_pixellab.py` (quadros de
  magia cortados remapeados em `FRAME_MAPS`, manchas soltas removidas,
  Espectro translúcido). O manifesto ganha `"v7_n2_fix"` e uma sheet que já
  tem a marca é pulada — para refazer, rode o `build_pixellab.py` de novo
  antes. Os IDs no PixelLab estão em `PIXELLAB_IDS`.
- **`tools/build_mobs_v7_n1_icons.py`** (primeiro lote): os 6 ícones de material (recolor/pintura sobre `orc_tusk`, `bone`, `troll_hide`; a bolsa é
  desenhada). Determinístico.
- **Projéteis dos conjuradores**: Xamã Presa-Rubra usa `fx: fire_bolt` com
  cor vermelha; Espectro Gélido `fx: ice_lance` (no `data/vfx.json`,
  `projectiles.ice_lance` = rastro `ice_trail` + impacto `ice_shatter_small`); Horror do Vazio `fx: dark_bolt`.
- **Checagens**: `tools/check_mobs_v7_n1.gd` e `check_mobs_v7_n2.gd`
  (dados, spawner com `fixed_level`, animações nas 4 direções, placa com
  level, ataque/projétil no player, morte, cadáver 1:1, loot).

### Pools, ordem e `spawn_min` (gerador)

- O gerador (`tools/build_overworld.gd`) sorteia o mob de cada spawner na
  lista `biome_mobs[<pool>]` (`_add_spawner`: soma dos pesos, `r =
  randf() × total`, percorre a lista **na ordem** subtraindo os pesos).
  Como a seed é fixa, os números sorteados são sempre os mesmos e **a
  ordem da lista também conta**: trocar a ordem faz o mesmo número cair em
  outro mob. Com poucos spawners num pool isso decide quem aparece. Mudar peso/ordem não mexe nas posições, mas pode mudar os mobs
  sorteados depois no mesmo RNG.
- **`spawn_min`** (`{pool: mínimo}` no `world_layout.json`; hoje
  `cataclysm_core` 20, `cataclysm_pass` 9, `forest_deep` 32): sub-regiões
  pequenas recebem poucos spawners pelo sorteio por chunk.
  `_reinforce_spawners()` roda **depois** de todos os outros e completa o
  mínimo em células andáveis e alcançáveis do pool, com um **RNG próprio**
  (`seed + 7`) — assim mudar o mínimo não mexe em posição, nome ou mob dos
  spawners anteriores. Se não couber, `push_warning("spawn_min: …")`.
- Acampamentos e a ruína são preenchidos primeiro, em posições
  fixas dentro da estrutura (pools `<bioma>_tribe` e `snow_ruin`), e
  ficam fora do sorteio por chunk.

### Simulação de balanceamento (`tools/sim_balance_v7.gd`)

Não é checagem de regressão: imprime, para cada pool de `biome_mobs` no
**meio da faixa**, uma linha por mob com HP, dano/cooldown e a luta 1 × 1
contra um **cavaleiro** e um **mago** do mesmo level, com equipamento
típico da faixa (`GEAR`) e skill estimado (abates necessários por level),
usando as funções do jogo (`Enemy.stats_at_level`, `Stats.mitigate`,
`compute_damage`, `PlayerClassDB`). Modelo: sem poção/cura/crítico;
cavaleiro 1 golpe a cada 0,6 s, mago `fire_bolt` a cada 1,0 s.

- **margem** = tempo para o player morrer ÷ tempo para matar o mob (> 1: o
  player vence sem curar).
- Depois, o cataclismo contra cavaleiros nv 55 e 65 (margem média, pior e
  tempo para morrer contra 2 mobs).
- **Alertas** (sai com 1): margem do cavaleiro < 1,0 num mob normal (< 0,5
  num elite) no mesmo level; coração da cratera vencível na média por um
  nv 55; borda com **todos** os mobs vencíveis por um nv 55.
- Referência: os normais não passam o DPS dos elites, e os elites do cataclismo deixam ~6 golpes ao
  cavaleiro do mesmo level.

## Dungeons por bioma

- **Dados**: `data/world_layout.json` → `dungeons` (id, name, biome,
  `cell` da entrada no overworld, `map_id` = `dg_<id>`, `level`,
  `deep_level`, `tier`, `boss`, `boss_level`, `boss_tier`, `mobs` com
  pesos).
- **Gerador**: `tools/build_dungeons_v7.gd` (determinístico; `THEMES` por
  bioma = tiles de chão/parede/decoração/poças): grade de salas, árvore +
  laços, sala do chefe no fundo; grava `scenes/world/dg_<id>_tiles.tscn`,
  `scenes/world/world_dg_<id>.tscn` e as regiões `dg_<id>*` em
  `data/regions.json`. `WorldManager.MAPS` registra os 11 mapas.
- **Chefes**: `tools/build_bosses_v7.py` (`BOSSES` = base, level, cor,
  escala, aura, lacaio, loot; `MODS` = multiplicadores sobre o mob base
  escalado pelo rank: chefe ~4× a vida de um normal do mesmo level). Lê
  a sheet base do git em `SRC_REV` (reprodutível); grava
  `assets/chars/pl_mob_<chefe>.png/.json` e atualiza só as chaves dos
  chefes em `mobs.json`/`appearance.json`. O Wyrm Branco tem sheet
  PixelLab própria (`build_pixellab.py`); o script só põe os dados.
- **Câmera**: nas masmorras o `WorldManager` solta os limites da câmera
  (`CAMERA_MARGIN`) e o nó `BossCamera` (`scripts/world/boss_camera.gd`) leva o
  centro da tela ao centro da região `*_boss` enquanto o player está nela. Só
  mexe em `Camera2D.position`; o tremor usa `offset`.
- **Baús**: `data/chests.json` → `dg_<id>_reward` (tier → ouro/itens;
  `by_class` knight/mage/paladin).
- **Overworld**: o gerador abre as entradas (`Dungeon_<id>` sem "em
  breve") e cria o ponto de volta `FromDungeon_<id>` na frente de cada uma.
- Checagem: `tools/check_dungeons_v7.gd`; `check_tile_collisions.gd`
  inclui os mapas novos (14 no total).

## Cidades, NPCs e viagem

- **NPCs**: `world_layout.json` → `npcs` (chave = id do assentamento;
  cada NPC: `id`, `name`, `at` relativo ao centro, `dialogue`, `shop?`,
  `travel?`). O `build_overworld.gd` instancia `npc.tscn` (se `at` não for
  andável, usa a célula livre mais próxima dentro da zona segura e avisa).
  Os do Bastião continuam no `TOWN_NODES` do gerador. Aparência em
  `appearance.json` → `npcs.<id>`; 18 sheets por recolor por bioma
  (`tools/build_npcs_v7.py`). Diálogos em `dialogues.json`, lojas em
  `shops.json` (12 novas).
- **Viagem**: `scripts/world/travel.gd` + bloco `travel` (`cart` e `boat`:
  `base`, `per_cell`, `stops`, `always_open`; `landings` = desembarques
  com NPC e placa; `names`). NPC de viagem tem metas `travel_net` e
  `travel_stop`; a escolha `{"action": "travel_menu"}` do diálogo abre o
  menu no `DialoguePanel`. Preço = `base + distância_em_células ×
  per_cell` (múltiplo de 5); destinos = paradas visitadas (`MapFog`) +
  `always_open`. Chegada com fade e `Grid.nearest_free` ao lado do NPC da
  parada.
- **Venda de lendário**: `shop_panel.gd` abre uma confirmação
  (`pending_legendary()`, `confirm_legendary_sale(bool)` para testes).
- **F8**: `main.gd::debug_grant_legendaries` (só com `DebugMode.enabled()`).
- Checagem: `tools/check_cities_v7.gd`.
