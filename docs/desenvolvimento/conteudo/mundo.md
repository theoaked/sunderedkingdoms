# Mundo e mapas

## Posicionar no centro do tile (NPC, spawner, baú)

Tudo anda numa grade de **32 px**. Cada coisa fixa no mapa
precisa ficar no **centro** de um tile, e só uma por tile.

**Fórmula**: centro (px) = `célula × 32 + 16`, em X e em Y.

| Célula | Centro (px) |
|---|---|
| 0 | 16 |
| 1 | 48 |
| 10 | 336 |
| −1 | −16 |
| −5 | −144 |

Para achar a célula de uma posição: `floor(px ÷ 32)`. Ex.: um NPC em
`(330, −150)` está na célula `(10, −5)` → centro `(336, −144)`.

**No editor** (jeito fácil): com a cena `world_<mapa>.tscn` aberta, ligue
o **snap** na barra de cima da viewport 2D (ícone de ímã *Use Grid Snap*,
ou `Shift+G`). Em *Configure Snap…* ponha **Grid Offset = 16, 16** e
**Grid Step = 32, 32**. Arrastando, o nó cai sempre num centro de tile.
Ou digite a posição no Inspector (*Transform → Position*).

O que acontece se errar:

- **NPC** e **spawner** se centralizam sozinhos ao rodar (`Grid.snap`),
  mas podem cair num tile diferente do que você imaginou (ex.: em cima de
  outro NPC).
- **Baú**, **escada** (`MapExit`), **erva no chão** e **spawn points**
  **não** se ajustam — ficam tortos na grade.
- Em qualquer caso o **checador acusa**: rode
  `check_tile_collisions` ([Validações](../testes.md)).
  Ele imprime, por exemplo:
  ```
  [res://scenes/world/world_overworld.tscn] PROBLEMA: Fisher em (330.0, -150.0) fora do centro do tile (sugestão: (336.0, -144.0))
  [res://scenes/world/world_overworld.tscn] PROBLEMA: Fisher e Guard no mesmo tile (10, -5)
  ```
  A sugestão já é o centro **andável** mais próximo (sem parede, sem
  casa). Copie para o Inspector e salve.

NPCs e baús são corpos sólidos: o tile deles fica **bloqueado** para
andar. Deixe pelo menos um tile livre na frente (o player interage nos 8
tiles em volta).

## Mundo grande (overworld)

O mundo (`scenes/world/world_overworld.tscn` + `overworld_tiles.tscn`,
993 × 661 células) **não é editado à mão**: ele é **gerado** por
`tools/build_overworld.gd` a partir de `data/world_layout.json`. Para
mudar o mundo, edite o JSON (ou o gerador) e rode o gerador de novo.

> ⚠️ O gerador **sobrescreve** `world_overworld.tscn`,
> `overworld_tiles.tscn` e as regiões do mapa `overworld` em
> `data/regions.json` (as da Cripta e da Caverna ficam). Pintura feita no
> editor nessas cenas se perde. Faça commit antes de rodar.

### Rodar o gerador

No PowerShell, na pasta do projeto (o `$godot` como em
[Validações](../testes.md)):

```powershell
& $godot --headless --path . --script res://tools/build_overworld.gd
& $godot --headless --path . --import
```

- Leva **~1 min**. É **determinístico**: o mesmo `world_layout.json` gera
  exatamente o mesmo mapa (`seed` no topo do JSON). Mudar a entrada pode
  mudar sorteios seguintes (decoração, posição de spawners) — veja o
  `git diff --stat`.
- A mata é aberta no fim (`_space_trees`): sobram pelo menos `TREE_GAP` células livres
  entre uma árvore e o próximo obstáculo natural. Só tira árvore; criaturas, estradas e
  construções não mudam. Para fechar ou abrir a floresta, mude `TREE_GAP`.
- 1ª execução sem `assets/tiles/biome_tiles.png`: o script cria um
  **placeholder** (cores chapadas), pede `--import` e sai; rode de novo.
- Opções (depois de `--`):
  - `--tileset` — regrava a source 1 (biomas) do `world_tileset.tres`, com
    a colisão lida de `assets/tiles/biome_tiles.json`;
  - `--placeholder` — regrava o PNG placeholder e sai (cuidado: apaga a
    arte real; volte com `git checkout -- assets/tiles/biome_tiles.png`);
  - `--preview=<pasta>` — salva um PNG do mapa inteiro (1 px por célula)
    e recortes 1:1 de uma cidade e de um vilarejo, para conferir sem abrir
    o jogo. Ex.: `... build_overworld.gd -- --preview=C:/temp/preview`.
- Depois: `check_overworld_v7.gd`, `check_tile_collisions.gd` e
  `check_regions_v7.gd` ([Validações](../testes.md)).

### O `world_layout.json`

Coordenadas em **células globais** (célula = 32 px; o centro do Bastião
é `0, 0`; x cresce para leste, y para o **sul** — norte é y negativo). O
mapa vai de x −175..817 e y −340..320 (`origin` + `size`).

| Campo | O que é |
|---|---|
| `seed`, `size`, `origin`, `world_name` | semente, tamanho em células, célula do canto superior esquerdo, nome do mapa (toast) |
| `biomes.<id>` | `name`, `label` (célula do nome no mapa-múndi), `level` do bioma e `bands` (`road`/`wild`/`deep`; na cratera `pass`/`rim`/`core`) com `level [min,max]` e `tier` de cada faixa |
| `band_distance` | `road`: até N células da estrada (20); `wild`: até N (50); além = `deep` |
| `settlements` | `id`, `name` (placa e mapa-múndi), `type` (`city`, `port`, `ruin`, `village`), `biome`, `cell` (centro) |
| `stretch` | faixas esticadas do mapa antigo; os saves dependem delas, não mude |
| `camps` | acampamentos tribais: `id`, `name`, `biome`, `cell`, `level`, `tier`, `mob_pool` |
| `dungeons` | entradas reservadas: `id`, `name`, `biome`, `cell`, `map_id` (`dg_<id>`) |
| `roads` | pares de ids de assentamentos ligados por estrada (cidade–cidade = calçada) |
| `rivers` | polilinhas `[[x, y], …]` |
| `lakes` | `cell`, `r` (raio), `kind` (`lake`, `frozen`, `oasis`) |
| `crater` | `center`, `radius`, `ring` (espessura das montanhas), `core_radius`, `passes` (`id`, `name`, `dir` = direção a partir do centro) |
| `biome_mobs` | listas de `{mob_id, weight}` por chave `<bioma>_<faixa>`, `<bioma>_tribe`, `snow_ruin`, `cataclysm_pass/rim/core` |

**Lugares por bioma hoje** (para achar no JSON):

| Bioma | Cidades | Vilarejos | Acampamentos | Entradas |
|---|---|---|---|---|
| `forest` | `bastiao` | `musgo`, `corvos`, `lenhafria` | `presa_rubra`, `toco_podre`, `uivos` | `raizes`, `mina` |
| `plains` | `altarrubra`, `porto_bruma` (port) | `trigal`, `vau_sereno`, `moinho`, `ponte`, `cruz`, `campo_ossos` | — | `catacumbas`, `forte`, `farol` |
| `desert` | `solmorto` | `poco`, `oasis`, `duna`, `escorpiao`, `pedra_sol` | `chacais`, `lua_seca`, `cranio` | `tumba`, `ninho` |
| `snow` | `fortefrio`, `valgelo` (ruin) | `pinhal`, `nevasca`, `lareira` | — | `cripta_gelo`, `wyrm` |
| `cataclysm` | — | — | — | `coracao`, `abismo` |

### Ruas e calçadas

As cinco cidades muradas usam a planta de 85 × 74 células de `scripts/world/city_paving.gd`.
As avenidas reservam três células para a rua e uma para cada calçada. Nos vãos de duas
células entre prédios, as calçadas se encontram e formam uma passagem de pedestres.

Para reaplicar a pavimentação e ajustar os objetos na cena existente, execute
`tools/build_overworld.gd` com `--streets-only` depois de `--`, usando o ambiente de
teste e um save temporário. Rode `check_city_paving` e confira as artes com
`python -B tools/build_street_art.py --check`.

### Novo assentamento (cidade, vilarejo, porto)

1. Em `settlements`, acrescente (escolha uma `cell` **dentro do bioma**:
   neve no norte, deserto no sul, floresta no oeste, planícies no
   centro/leste — veja o `--preview` — e longe de outros lugares; uma
   cidade ocupa 85 × 74 células, um vilarejo ~23 × 19):
   ```json
   { "id": "brejo_negro", "name": "Brejo Negro", "type": "village", "biome": "forest", "cell": [-60, 20] }
   ```
   O gerador força chão firme do bioma declarado em volta, desenha muralha
   e casas (`city`/`port`/`ruin`) ou cerca e casas (`village`), cria a
   `SafeZone_<id>` (menos na `ruin`), a região segura `ow_safe_<id>`, a
   placa `Placa_<id>` e o nome no mapa-múndi.
2. Ligue-o por estrada em `roads`: `["bastiao", "brejo_negro"]` (sem
   estrada ele pode ficar inalcançável e a checagem acusa).
3. **Atualize a contagem esperada** em `tools/check_overworld_v7.gd` →
   `EXPECTED` (`"forest": [1, 4]` = 1 cidade, 4 vilarejos) — ela confere o
   número pedido no contrato.
4. Rode o gerador, o `--import` e as checagens. Teste: F5, `M` e vá até
   lá.

`type: "port"` põe cais no mar — o lugar precisa estar perto da costa
(leste ou sul). Para os moradores, veja
[NPC, loja e rota de viagem](#npc-loja-e-rota-de-viagem).

### Nova estrada, rio ou lago

- **Estrada**: acrescente um par em `roads` (`["moinho", "trigal"]`). O
  traçado é calculado (A* que não passa por mar nem montanha e evita
  água; onde cruza rio/lago vira ponte de madeira). A distância até a estrada decide a faixa de level, então uma
  estrada nova **baixa o level** dos arredores dela.
- **Rio**: uma polilinha nova em `rivers`. **Lago**: `{ "cell": [x, y],
  "r": 5, "kind": "lake" }` (`frozen` = gelo, `oasis` = água do deserto).
- Rode o gerador e as checagens (alcance a pé e spawners em tile livre).

### Mudar a dificuldade de um bioma

Em `biomes.<id>.bands`, mude `level` e `tier` de cada faixa; em
`band_distance`, a largura das faixas. Acampamentos têm `level`/`tier`
próprios em `camps`. A ruína (nv 58–68, tier 4) está no gerador
(`_write_regions`). Rode o gerador (as regiões são reescritas) e o
`check_regions_v7.gd`.

### Mudar os mobs de um bioma (`biome_mobs`)

O mob de cada spawner é **sorteado na geração** a partir de
`biome_mobs` e fica gravado na cena (`mob_id`), junto com a chave da
lista (`metadata/mob_pool`). Para trocar:

1. Edite a lista, ex. mais lobos nos ermos da floresta:
   ```json
   "forest_wild": [{ "mob_id": "wolf", "weight": 5 }, { "mob_id": "spider", "weight": 2 }]
   ```
   Só ids que existem em `data/mobs.json` e **não são chefe** (a checagem
   recusa chefe). O peso é relativo (5 de 7 ≈ 71%).
2. Rode o gerador — **sem isso nada muda no jogo** (o JSON só é lido na
   geração).
3. `check_overworld_v7.gd` confere que todo spawner tem um mob da lista
   do seu pool.

O **level** não vem daqui: vem da região onde o spawner está (faixa do
bioma). Mob novo de bioma: veja a receita logo abaixo.

### Colocar um mob num bioma (`biome_mobs` + `spawn_min`)

Exemplo: pôr a `swamp_spider` nas profundezas da Floresta.

1. **Escolha o pool** (a chave da lista): `<bioma>_road|wild|deep`
   (distância da estrada), `forest_tribe`/`desert_tribe` (acampamentos),
   `snow_ruin` (Valgelo), `cataclysm_pass|rim|core` (cratera). A faixa de
   level de cada um está em `biomes`/`camps` do layout (ou no [bestiário](../../manual/criaturas.md#biomas)).
   Escolha um pool cuja faixa combine com o `level` base do mob.
2. **Ponha na lista** com um peso (elites com peso menor):
   ```json
   "forest_deep": [
     { "mob_id": "wolf", "weight": 2 },
     { "mob_id": "swamp_spider", "weight": 2 },
     ...
   ]
   ```
   ⚠️ **A ordem conta junto com o peso**: a seed do gerador é fixa, então
   o mesmo número sorteado cai em outro mob se a ordem mudar. Em pool
   pequeno (poucos spawners), quem vem primeiro pode decidir quem aparece.
   Depois de gerar, confira quantos saíram:
   ```powershell
   (Select-String -Path scenes/world/world_overworld.tscn -Pattern 'mob_id = "swamp_spider"').Count
   ```
   Se saiu pouco, suba o peso ou mova o mob para cima na lista e gere de
   novo.
3. **Pool com poucos spawners?** Use `spawn_min` (mínimo de spawners por
   pool) no `world_layout.json`:
   ```json
   "spawn_min": { "cataclysm_core": 20, "cataclysm_pass": 9, "forest_deep": 32 }
   ```
   O gerador completa o que falta **depois** de todos os outros, com um
   RNG próprio (seed + 7) — os spawners que já existiam não mudam de
   lugar. Se não houver espaço, aparece o aviso
   `spawn_min: <pool> ficou com N de M`.
4. **Gere o mundo de novo** ([Rodar o gerador](#rodar-o-gerador)) — sem
   isso nada muda no jogo.
5. Rode `check_overworld_v7.gd`, `check_tile_collisions.gd` e a
   [simulação de balanceamento](#rodar-a-simulação-de-balanceamento)
   para ver se o mob cabe na faixa.
6. Teste jogando: modo de teste, **F12** (godmode) e teleporte com o
   **botão direito** no mapa-múndi.

### Rodar a simulação de balanceamento

A régua é o `sim_balance_v9.gd -- --bioma=<bioma>`, que joga com as regras atuais e mostra criatura por
criatura ([como usar](../testes.md#balanceamento)). O `sim_balance_v7.gd`, abaixo, usa um golpe fixo e nenhuma
esquiva: fica para a conferência do cataclismo.

Mostra, sem abrir o jogo, se cada mob de cada pool está forte ou fraco
demais para um player do mesmo level. Rode depois de mexer em
`mobs.json`, nos `mods` das variantes, em `biome_mobs` ou na fórmula do
`enemy.gd` (com `$godot` e `$qa` como em [Rodar as validações
headless](../testes.md), `APPDATA` isolado):

```powershell
& $godot --headless --path . --script res://tools/sim_balance_v7.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"
```

Saída: uma linha de **skill estimado** por level e uma tabela
`| pool | nv | mob | rank | HP | dano/cd | cav: … | mago: … |`. Em cada
lado: HP do player, golpe que ele leva, golpes para morrer, tempo para
morrer (s), tempo para matar o mob (s) e a **margem** (morrer ÷ matar).

- **Margem > 1**: o player vence 1 × 1 sem curar. Mobs normais devem
  ficar acima de 1 para o cavaleiro; elites podem ficar entre 0,5 e 1
  (pedem poção).
- No fim, o cataclismo contra cavaleiros **nv 55 e 65**: lá a ideia é
  **perder** (proibitivo abaixo da faixa).
- Alertas (`FALHOU: …`, sai com código 1): cavaleiro com margem < 1 num
  normal (< 0,5 num elite) do mesmo level; coração da cratera vencível na
  média por um nv 55; borda com todos os mobs vencíveis por um nv 55.
  Fim sem problema: `sim_balance_v7: 0 alerta(s)`.
- Para ajustar: `attack_damage`/`max_hp` no `mobs.json` (valem no
  `level` base). O mago sai mais frágil que o cavaleiro; no cataclismo
  isso é uma pendência conhecida.

### Novo bioma

Bioma **não** é só JSON: a posição de cada bioma está no código do
gerador. Passos:

1. `tools/build_overworld.gd`: acrescente o id em `BIOMES` e no `enum B`;
   em `_compute_terrain`, a regra de onde ele fica (hoje: `v < 125 + ruído`
   = neve, `v > 320` e `u < 430` = deserto, `u < 205` = floresta, resto =
   planícies, distância da cratera = cataclismo); em `_land_ground` os
   tiles do chão, em `_road_tile` os da estrada e em `_style` os de
   muralha/casa/rua.
2. `data/world_layout.json`: o bloco em `biomes` (nome, level, `bands`) e
   as listas `<bioma>_road/wild/deep` em `biome_mobs`.
3. Arte: tiles novos no atlas (ver [Trocar a arte dos
   biomas](#trocar-a-arte-dos-biomas-build_biome_tilespy)).
4. `scenes/ui/world_map.gd` → `BIOME_NAMES`; `tools/check_overworld_v7.gd`
   → `EXPECTED`; lendários do bioma, se houver (`"biome"` em `items.json`).
5. Rode o gerador e todas as checagens.

### Mudar a planta das cidades

As cinco cidades usam a mesma planta, no começo da seção "cidades" de
`tools/build_overworld.gd`, em células a partir do centro da praça:

1. **Mover ou trocar um prédio**: `LOTS` (`uso: [planta, canto noroeste, placa]`).
   A porta fica ao sul: deixe rua (`PAVED`) na frente dela.
2. **Planta nova**: `PLANS` no gerador, `CIVIC` em `tools/build_houses.py` e
   `CIVIC_PLANS` em `scripts/world/overworld_relief.gd`, com os mesmos números.
   Rode `python tools/build_houses.py` e o `--import`.
3. **Mobília**: `USE_WISH` e `USE_SET`, por uso.
4. **Moradores de passagem**: as rondas estão em `scripts/world/town_life.gd`.
   A ordem dá o id de cada um, citado no elenco: não a mude.
5. Rode o gerador, `check_cities_v8.gd`, `check_town_buildings.gd` e
   `check_quest_areas.gd`.

O salão da corte é `PALACE`. O piso vem de `courts_hall.png`, montado por
`tools/build_courts.py` com as peças de `courts.png`. Não ponha nada sólido no
meio dele: julgamentos e lutas acontecem ali.

Os arredores do Bastião (cemitério, brejo, clareiras) saem de
`scenes/world/town_tiles.tscn` pelos recortes de `TOWN_PATCHES`. Ervas, escadas
e pontos de criaturas estão em `TOWN_NODES` e `TOWN_SPAWNERS`.

### Abrir uma entrada de dungeon

O `MapExit` `Dungeon_<id>` abre
sozinho quando o `target_map` existe em `WorldManager.MAPS`, e o gerador
do overworld cria o ponto de volta `FromDungeon_<id>` uma célula ao sul da
escada. Para uma dungeon **nova** gerada, siga a receita abaixo; para uma
feita à mão, [Novo mapa ou dungeon](#novo-mapa-ou-dungeon) + registrar em
`MAPS` + uma entrada em `dungeons` do layout.

### Dungeon nova por bioma (gerador `build_dungeons_v7.gd`)

As 11 dungeons dos biomas são **geradas**: não edite `world_dg_<id>.tscn`
nem `dg_<id>_tiles.tscn` à mão (o gerador sobrescreve). Para criar uma
nova, ex. `gruta` na Floresta:

1. **Dados** em `data/world_layout.json` → `dungeons`:
   ```json
   {"id": "gruta", "name": "Gruta dos Ecos", "biome": "forest",
    "cell": [-60, 30], "map_id": "dg_gruta",
    "level": [8, 11], "deep_level": [10, 13], "tier": 2,
    "boss": "raiz_mae", "boss_level": 14, "boss_tier": 3,
    "mobs": [{"mob_id": "bat", "weight": 3}, {"mob_id": "spider", "weight": 2}]}
   ```
   `cell` = célula da escada no overworld (em chão andável, longe de
   cidade); `level`/`deep_level` = faixas das salas comuns/fundas.
2. **Tema** em `tools/build_dungeons_v7.gd` → `THEMES` (copie um parecido,
   ex. `"raizes"`, e troque `seed`, `grid`, tiles de chão/parede, poças,
   decoração).
3. **Chefe**: use um que existe (como acima) ou crie um em
   `tools/build_bosses_v7.py` → `BOSSES` (base, level, nome, cor, escala,
   aura, lacaio, loot) e rode `python tools/build_bosses_v7.py <id>`
   (grava a sheet `pl_mob_<id>` e as chaves em `mobs.json`/`appearance.json`;
   0 gerações). Para arte nova de verdade, ver [Receita (b)](arte.md#mob-ou-npc-novo-pixellab).
4. **Baú**: `data/chests.json` → `dg_gruta_reward` (copie um do mesmo
   tier; `items` para todos, `by_class` com `knight`/`mage`/`paladin`).
5. **Registrar**: `scripts/world/world_manager.gd` → `MAPS`
   (`"dg_gruta": "res://scenes/world/world_dg_gruta.tscn"`) e
   `tools/check_tile_collisions.gd` → `WORLDS`.
6. **Gerar** (PowerShell, `APPDATA` isolado):
   ```powershell
   & $godot --headless --path . --script res://tools/build_dungeons_v7.gd -- gruta
   & $godot --headless --path . --script res://tools/build_overworld.gd
   & $godot --headless --path . --import
   ```
   O 1º grava a dungeon e as regiões `dg_gruta*` em `regions.json`; o 2º
   abre a entrada no mundo (`Dungeon_gruta`) e cria o ponto de volta
   `FromDungeon_gruta`. Com `-- --preview=C:/temp/dg` o gerador salva um
   PNG de cada dungeon (1 px por célula) para conferir o formato.
7. **Checar**: `check_dungeons_v7.gd`, `check_tile_collisions.gd`,
   `check_overworld_v7.gd`. No jogo: teleporte até a célula, `E` na
   escada.

### NPC, loja e rota de viagem

**NPC numa cidade/vilarejo do mundo** (o Bastião continua no
`TOWN_NODES` do gerador):

1. `data/world_layout.json` → `npcs` (na corte e na guilda, `quartermaster` é o nome do
   intendente ao lado) → lista do assentamento (chave = id
   do `settlements`):
   ```json
   {"id": "trigal_padeira", "name": "Padeira Rose", "at": [3, -2],
    "dialogue": "trigal_padeira_greet", "shop": "trigal_padaria"}
   ```
   `at` = célula relativa ao centro do lugar (se não for andável, o
   gerador usa a livre mais perto dentro da zona segura e avisa no log).
2. **Aparência**: `data/appearance.json` → `npcs.trigal_padeira` — copie
   a entrada de um NPC do mesmo bioma (ela aponta para uma sheet
   `pl_npc_<papel>_<bioma>`). Para uma variante de cor nova, acrescente
   em `tools/build_npcs_v7.py` e rode `python tools/build_npcs_v7.py
   <variante>` (0 gerações).
3. **Diálogo**: `data/dialogues.json` → `trigal_padeira_greet` (com a
   escolha `{"label": "Mostre o que tem.", "action": "open_shop", "shop_id": "trigal_padaria"}` se
   tiver loja — ver [Condições e ações](npcs-e-missoes.md#condições-e-ações-de-diálogo)).
4. **Loja**: `data/shops.json` → `trigal_padaria` (ver [NPC com
   loja](npcs-e-missoes.md#npc-com-loja)).
5. Rode `build_overworld.gd` + `check_cities_v7.gd` +
   `check_tile_collisions.gd`.

**Rota de viagem** (bloco `travel` do `world_layout.json`):

- **Parada nova numa rede existente**: ponha o id do assentamento em
  `cart.stops` (ou `boat.stops`), o nome em `names` e um NPC com
  `"travel": "cart"` (ou `"boat"`) na lista `npcs` daquele lugar — o
  gerador põe as metas `travel_net`/`travel_stop` nele. O diálogo precisa
  da escolha `{"action": "travel_menu"}`.
- **Desembarque fora de cidade**: acrescente em `landings` (`id`, `name`,
  `biome`, `near` = célula aproximada na praia, `npc`) e o id em
  `boat.stops`; o gerador acha a célula andável na costa e põe o
  barqueiro e uma placa. `always_open` = destinos que não precisam ter
  sido visitados.
- **Preço**: `base + distância × per_cell` (arredondado a 5).
- Rode `build_overworld.gd`, `check_cities_v7.gd` e
  `check_overworld_v7.gd` (conta as placas dos desembarques).

### Regerar o overworld com as transições de bioma

As bordas entre biomas são duas camadas (`BlendEdges`, `BlendCorners`)
pintadas pelo `build_overworld.gd` com os tiles de `biome_blend.png`
(source 2 do TileSet). Se mudar a arte dos biomas (`build_biome_tiles.py`)
ou a máscara/prioridade das bordas (`tools/build_biome_blend.py`), refaça
**nesta ordem**:

```powershell
python tools/build_biome_blend.py                                   # 1) tiles de mistura (PNG + JSON)
& $godot --headless --path . --import                               # 2) o Godot importa o PNG novo
& $godot --headless --path . --script res://tools/build_overworld.gd  # 3) mundo + camadas de transição
& $godot --headless --path . --script res://tools/check_pending_v9.gd -- --save-path=$qa/
& $godot --headless --path . --script res://tools/check_overworld_v7.gd -- --save-path=$qa/
```

- Sem o passo 2 o gerador não acha a textura nova. Prioridade (quem
  "invade" quem): neve > gelo > deserto > terra rachada > mata fechada >
  floresta > planície — está no `build_biome_blend.py`.
- O gerador sobrescreve `world_overworld.tscn`, `overworld_tiles.tscn` e
  as regiões do mundo; chão, objetos, walkability e spawners não mudam
  com as transições (as camadas não têm colisão).
- A 1ª abertura do jogo depois de regerar refaz o cache em `user://cache/`
  (~0,85 s em vez de ~0,4 s). Normal.
- **Nunca** procure tiles do overworld nos nós da cena em runtime sem
  ignorar o grupo `tile_chunk` (pedaços do `TileStreamer`); leia das
  camadas mestras `Ground`/`Objects` (desligadas, mas com todos os dados).

### Trocar a arte dos biomas (`build_biome_tiles.py`)

`assets/tiles/biome_tiles.png` (8 × 9 tiles de 32 px, **source 1** do
TileSet) é montado por `tools/build_biome_tiles.py` a partir das fontes
PixelLab em `assets/tiles/src_biomes/` (com `.gdignore`): 15 tilesets
`ts_<nome>.png/.json` (`create_topdown_tileset` standard; usa só os tiles
"cheios") e 64 candidatos de objetos `objects/a_NN.png` (1 lote
`create_1_direction_object`). Mesmo método do atlas principal — ver [Trocar a arte dos
tiles](#trocar-a-arte-dos-tiles-pixellab-build_tiles_v6py).

```powershell
python tools/build_biome_tiles.py
& $godot --headless --path . --import
```

- O **layout é fixo** (`assets/tiles/biome_tiles.json`: nome →
  `[coluna, linha, colisão]`); o script confere que todo nome foi
  produzido. Trocar a arte **não** exige rodar o gerador do mundo (ele
  pinta por nome/coordenada).
- Terreno: gere um tileset standard (1 geração), salve como
  `src_biomes/ts_<nome>.png` + `.json` e aponte em `TERRAINS`
  (`"desert_sand": ("desert_cracked", "lower")` — o PixelLab às vezes troca
  `lower`/`upper`; confira olhando o PNG).
- Objeto: gere um lote (≈ 10 gerações, até 64 candidatos), salve em
  `src_biomes/objects/` e aponte o nome para o candidato em `OBJECTS`.
  Objetos têm fundo **transparente** e vão na camada `Objects` do mapa,
  por cima do chão.
- Tile novo (nome que não existe): o atlas 8 × 9 está **cheio** (72
  nomes do contrato). Aumente `rows` no `biome_tiles.json`, acrescente o
  nome na linha nova (`[coluna, linha, colisão]`, colisão
  `full`/`obj`/vazio), produza a imagem no script, rode
  `build_overworld.gd -- --tileset` (recria a source 1 com a colisão) e
  use o nome no gerador.
- Registre os ids PixelLab em `assets/CREDITS.md` → "Tiles de bioma".

## Novo mapa ou dungeon

Exemplo: uma dungeon `mine` (Mina). Todo mapa é uma cena
`scenes/world/world_<map_id>.tscn` com `game_map.gd` na raiz.

1. **Tiles** — duas opções:
   - **Gerar** (recomendado para dungeon): em `tools/build_dungeons.gd`,
     copie a entrada `crypt` de `DUNGEONS` com a chave `mine`: `scene`
     (`res://scenes/world/mine_tiles.tscn`), `root_name` (`MineTiles`),
     `size` (células), `seed`, `room_shape` (`rect` ou `ellipse`), `floor`
     e `wall` (`[[tiles], [pesos]]`, ver [Pesos dos tiles](#pesos-dos-tiles-de-uma-dungeon)),
     `torch_chance`, `corner_decor`,
     `rooms` (`[canto_min, canto_max]` em células; a 1ª é a entrada e a
     última a do chefe) e `corridors` (polilinhas, 3 tiles de largura).
     Rode:
     ```powershell
     & $godot --headless --path . --script res://tools/build_dungeons.gd -- mine
     ```
     O gerador põe o `Ground` no grupo **`minimap_ground`** sozinho.
   - **Pintar à mão**: crie uma cena com um `Node2D` e duas `TileMapLayer`
     (`Ground` e `Objects`) usando `assets/tiles/world_tileset.tres`.
     Selecione `Ground` → aba **Node → Groups** → adicione
     `minimap_ground` (sem isso o minimapa fica vazio e a câmera sem limite).
2. **Cena do mapa**: *Scene → New Scene* → `Node2D` chamado `WorldMine`.
   - Inspector → Script: `res://scripts/world/game_map.gd`. Preencha
     `Map Id` = `mine`, `Display Name` = `Mina`, `Is Dungeon` = ligado
     (morrer lá leva à cidade).
   - Instancie `mine_tiles.tscn` como filho.
   - **Spawn points**: `Marker2D` filhos, cada um no grupo **`spawn_point`**
     (Node → Groups). O nome do nó é o id: crie pelo menos `PlayerSpawn`
     (perto da entrada). Centro de uma célula em px = `célula × 32 + 16`.
   - **Saída**: um `Area2D` com o script `res://scripts/world/map_exit.gd`
     (não precisa de CollisionShape — ele cria). `Target Map` = `overworld`,
     `Target Spawn` = `FromMine`, `Prompt` = `E para sair`,
     `Stairs Style` = `up`. O grupo `map_exit` é adicionado pelo script.
   - Spawners (seção [Spawner](criaturas.md#colocar-o-mob-no-mapa-spawner)), chefe e
     baú.
   - Salve como `scenes/world/world_mine.tscn`.
3. **Registre o mapa** (pequena mudança de código):
   - `scripts/world/world_manager.gd` → `MAPS`:
     `"mine": "res://scenes/world/world_mine.tscn",`
   - `tools/check_tile_collisions.gd` → `WORLDS`: acrescente o caminho.
4. **Entrada no mundo**: o overworld é gerado, então a entrada vai no
   **`data/world_layout.json`** → `dungeons` (`{ "id": "mine", "name":
   "Mina", "biome": "forest", "cell": [x, y], "map_id": "mine" }`) e o
   ponto de volta `FromMine` (`Marker2D`, grupo `spawn_point`) no gerador
   — passo a passo em [Abrir uma entrada de
   dungeon](#abrir-uma-entrada-de-dungeon). (Entrada dentro do
   Bastião: acrescente o `Area2D` com `map_exit.gd` e o `Marker2D` em
   `TOWN_NODES`, como a `CryptEntrance`/`FromCrypt`.) Fora de `SafeZone`.
5. Rode o checador de colisões e teste: F5 → vá até a escada → `E`.
6. Quests lá dentro: use `"marker_map": "mine"`.

## Baú de recompensa

1. Em `data/chests.json`:
   ```json
   "mine_reward": {
     "name": "Baú da Mina",
     "gold": 300,
     "items": [{ "item_id": "health_potion", "count": 3 }],
     "by_class": {
       "knight": [{ "item_id": "steel_sword", "count": 1 }],
       "mage": [{ "item_id": "arcane_staff", "count": 1 }],
       "paladin": [{ "item_id": "elven_bow", "count": 1 }]
     }
   }
   ```
   Todos recebem `gold` + `items`; `by_class` acrescenta itens conforme o `chest_class` do
   arquétipo (`data/archetypes.json`).
2. No mapa, instancie `scenes/world/chest.tscn`, preencha `Chest Id` =
   `mine_reward` e posicione **no centro de um tile** (o baú não se ajusta
   sozinho — ver [Centro do tile](#posicionar-no-centro-do-tile-npc-spawner-baú)).
   Salve e rode o checador.
3. Abre **uma vez por save** (`opened_chests`). Para testar de novo, apague
   o save.

Os baús `*_reward`, na sala do chefe, passam por `scripts/world/boss_reward.gd`: as peças de equipamento viram uma
escolha entre três, e o baú volta a abrir a cada morte do chefe. Basta listar peças de tipos variados.

## Ritmo da masmorra e ferramentas

Dois arquivos são **medidos nos mapas prontos**. Rode os geradores de novo se refizer as masmorras ou o mundo:

| Arquivo | Gerador | O que guarda |
|---|---|---|
| `data/dungeon_pace.json` | `tools/build_dungeon_pace.gd` | Altares, campeão e criaturas que saem da entrada e do descanso |
| `data/tool_spots.json` | `tools/build_tool_spots.gd` | Mourões, jangadas, paredes rachadas e baús na lava |

O conteúdo dos baús `tool_*` fica em `data/chests.json`.

## Editar o mapa de tiles no editor

Cada mapa tem uma cena de tiles com 2 camadas (`TileMapLayer`):
`crypt_tiles.tscn`, `cave_tiles.tscn` e (fonte do Bastião)
`town_tiles.tscn`.

> ⚠️ **Não pinte o `overworld_tiles.tscn`** (o mundo): ele é
> gerado e o próximo `build_overworld.gd` apaga a pintura. Mude o mundo
> pelo [gerador](#mundo-grande-overworld). Pintar o
> `town_tiles.tscn` funciona, mas só aparece no jogo depois de rodar o
> `build_overworld.gd` (ele copia a cidade).

- **`Ground`** — chão (grama, terra, pedra, piso de dungeon), água, muralha
  e paredes;
- **`Objects`** — por cima do chão (árvores, arbustos, fonte, estátuas,
  caixas, tochas, lápides).

A colisão já vem do TileSet: paredes, muralha, água funda, árvores, fonte,
estátuas, caixas, tocos e baús bloqueiam; grama, chão, água rasa, arbustos,
porta aberta e tocha não.

> ⚠️ **Não rode os geradores depois de editar à mão.**
> `tools/build_town_tiles.gd` sobrescreve `town_tiles.tscn` (e o TileSet,
> se passar `-- --tileset`); `tools/build_dungeons.gd` sobrescreve
> `crypt_tiles.tscn`/`cave_tiles.tscn`. Depois da primeira edição manual, a
> cena é a fonte da verdade. Faça um commit antes de editar.

Passo a passo:

1. No **FileSystem**, dê duplo clique na cena de tiles.
2. No painel **Scene**, clique em `Ground` ou `Objects`.
3. No rodapé abre o painel **TileMap**; na aba **Tiles** clique no tile.
4. Ferramentas: **Paint** (`D`), **Line** (`L`), **Rect** (`R`),
   **Bucket** (`B`), **Picker** (`P`), **Eraser** (`E` ou botão direito).
5. Roda do mouse = zoom; botão do meio (ou espaço + arrastar) = mover a vista.
6. Regras práticas:
   - Chão sempre em `Ground`; objetos em `Objects`.
   - Não feche a muralha sem saída e não pinte tile sólido em cima de NPC,
     spawner, baú, escada ou spawn point.
   - Os portões da cidade são ao norte, sul e leste; a `SafeZone` cobre o
     interior dos muros (`size` 1280×704, hoje em `TOWN_NODES` do
     `build_overworld.gd`). Se mudar a muralha, ajuste o `size` dela lá.
   - **Por onde se anda** sai destes tiles: tile com colisão (em
     qualquer camada) ou sem chão em `Ground` = bloqueado para player e
     mobs. Uma passagem precisa ter **1 tile inteiro** livre. Dois tiles que só se
     tocam pela quina não formam passagem: ninguém anda na diagonal.
7. **Ctrl+S**.
8. Para ver NPCs/spawners junto, abra `world_<mapa>.tscn` e mova os nós
   **nessa** cena, não na de tiles.
9. Rode o checador e o jogo. Para ver colisões no jogo: **Debug → Visible
   Collision Shapes** antes do F5.

## Trocar a arte dos tiles (PixelLab, `build_tiles_v6.py`)

O atlas `assets/tiles/world_tiles.png` (8×6 tiles de 32 px) é
**arte PixelLab** montada por `tools/build_tiles_v6.py` a partir das fontes
baixadas em `assets/tiles/src_v6/` (a pasta tem `.gdignore`: o Godot não
importa nada dali). O layout (nome do tile → coluna/linha) **não muda**,
então trocar a arte não exige repintar mapas nem refazer colisão.

| Fonte em `src_v6/` | O que é | Custo no PixelLab |
|---|---|---|
| `ts_<nome>.png` + `ts_<nome>.json` | tileset Wang `create_topdown_tileset`, modo **standard**, 32 px, sem transição — o script só usa os 2 tiles "cheios" (todo-`lower` e todo-`upper`) | **1 geração por tileset** (2 terrenos) |
| `objects/frame_NN.png` | 64 candidatos 32×32 de **um** `create_1_direction_object` (vista top-down) | ≈ 10 por lote |

Remontar o atlas (Python + Pillow; não precisa de rede):

```powershell
python tools/build_tiles_v6.py
& $godot --headless --path . --import
```

É determinístico (semente fixa): sem mudar nada, sai o mesmo PNG.

**Trocar a arte de um terreno** (ex.: grama mais variada):

1. No PixelLab, gere um tileset com `create_topdown_tileset` modo
   **standard** (1 geração; confira com `estimate=true`), 32 px, sem
   transição, com os dois terrenos em `lower_description` e
   `upper_description` (descreva o estilo: medieval sombrio, sem copiar
   outro jogo).
2. Baixe o PNG e o JSON de metadados do tileset (`get_topdown_tileset`
   mostra os links) e salve por cima dos antigos com o mesmo nome, ex.:
   `assets/tiles/src_v6/ts_grass_dirt.png` e `.json`. (Nome novo? Use
   `ts_<nome>` e aponte para ele em `TERRAINS`.)
3. Em `tools/build_tiles_v6.py`:
   - `TERRAINS`: `"grass": ("grass_dirt", "upper")` = o terreno `grass`
     vem do tile todo-`upper` desse tileset. **O PixelLab às vezes troca
     lower/upper** — olhe o PNG e corrija o lado aqui.
   - Em `build()`, `grade(..., sat=, val=, warm=)` ajusta saturação,
     brilho e um leve desvio de cor para casar com o resto; as variações
     `_1`/`_2` são detalhes pintados no meio do tile (`tufts`, `pebbles`,
     `cracks`, `moss`, `ripples`), sem mexer nas bordas — assim tudo
     continua emendando.
4. Rode o script, importe e olhe no jogo (F5). Rode o
   `check_tile_collisions.gd` (não deve mudar nada).
5. Registre o id do tileset novo em `assets/CREDITS.md` (seção "Tiles do
   mapa") e faça commit das fontes junto com o atlas.

**Trocar um objeto** (árvore, baú, porta…): gere um lote
`create_1_direction_object` (vista top-down, 32 px, ≈ 10 gerações, até 64
candidatos — junte vários objetos num lote), salve os candidatos em
`src_v6/objects/frame_NN.png` e aponte o tile para o índice escolhido em
`OBJECTS` (ex.: `"chest": 37`). `SHADOW` diz quais objetos ganham sombra
no chão.

**Acrescentar um tile novo** (nome que ainda não existe): há 4 posições
livres na última linha do atlas (colunas 4–7 da linha 5). Precisa:
1. criar a imagem em `build()` e pôr o nome no `LAYOUT` do
   `build_tiles_v6.py`;
2. o mesmo nome e coordenada em `TILES` de `tools/build_town_tiles.gd`
   (com o tipo de colisão: `"full"`, `"obj"` ou nenhum) e, se for usado em
   dungeon, em `T` de `tools/build_dungeons.gd`;
3. recriar o TileSet: `& $godot --headless --path . --script res://tools/build_town_tiles.gd -- --tileset`.
   ⚠️ Esse comando **também regrava** `scenes/world/town_tiles.tscn`; se
   você editou a cidade à mão, desfaça só a cena depois:
   `git checkout -- scenes/world/town_tiles.tscn`.
4. Esse TileSet novo sai **só com a source 0**: rode em
   seguida `& $godot --headless --path . --script res://tools/build_overworld.gd -- --tileset`
   para recolocar a source 1 (biomas) — sem ela o mundo fica sem chão
   fora do Bastião.

Ressalvas conhecidas: tiles standard saem em vista **high top-down**
(os personagens são low top-down); não há transição entre terrenos (as
bordas são retas) nem autotile de parede; o `door_open` das casas mostra a
pedra da muralha. Ver o devlog.

## Pesos dos tiles de uma dungeon

As dungeons (`tools/build_dungeons.gd`, dicionário `DUNGEONS`) sorteiam o
chão e a parede de cada célula por **pesos**:

```gdscript
"floor": [["crypt_floor_0", "crypt_floor_1"], [3, 1]],
"wall": [["crypt_wall_0", "brick_gray_0", "brick_gray_1"], [6, 1.75, 0.25]],
```

- Cada tile sai com chance `peso ÷ soma dos pesos`. Ex.: a parede da
  Cripta é `crypt_wall_0` 75%, `brick_gray_0` ~22% e o nicho com caveira
  `brick_gray_1` ~3%.
- O sorteio gasta **um número aleatório por célula** seja qual for o
  peso. Então **mudar só os pesos mantém o mapa** (salas, corredores,
  tochas, colisão): só troca qual tile de parede/chão aparece em cada
  célula. Mudar `seed`, `rooms` ou `corridors` gera outro mapa.
- Caverna: `"floor": [["dirt_0", "dirt_1", "limestone"], [8, 3, 1]]` — o
  `limestone` no chão da caverna parece parede; para
  tirá-lo, baixe o peso dele para 0.

Depois de mudar, regenere a dungeon e confira:

```powershell
& $godot --headless --path . --script res://tools/build_dungeons.gd -- crypt
& $godot --headless --path . --script res://tools/check_tile_collisions.gd
```

⚠️ Isso **sobrescreve** `scenes/world/crypt_tiles.tscn` (perde edições
feitas à mão no editor). Faça commit antes; `git diff --stat` deve mostrar
só a cena da dungeon.
