# Arquitetura

Como o código está organizado e por quê. Comece por esta página; as outras detalham um sistema
cada.

| Página | Assunto |
|---|---|
| [Autoloads e sinais](autoloads-e-sinais.md) | Serviços globais e a comunicação entre sistemas |
| [Componentes](componentes.md) | Peças reutilizáveis de combate, HUD, mundo e painéis |
| [Combate e personagem](combate-e-personagem.md) | Skills, roda de talentos, magias, fórmulas, efeitos de itens, morte e saque |
| [Mundo](mundo.md) | Grade, mapas, regiões, geração do mundo, masmorras, cidades e viagem |
| [História e missões](historia-e-missoes.md) | Diálogos, missões, crônicas e finais |
| [Vida no mundo](vida-no-mundo.md) | Relógio, morte, casas, encontros e montarias |
| [Interface](interface.md) | Pausa, foco, tema, menu com abas, entrada e idioma |
| [Visual](visual.md) | Personagens em camadas, efeitos, sprites e TileMaps |
| [Save](save.md) | Formato, ordem de carga e migrações |

## Princípios

1. **Dados separados de lógica**: mobs, itens, magias, talentos, arquétipos,
   quests, diálogos, lojas, baús e aparência vivem em JSON dentro de `data/`.
   Adicionar conteúdo novo quase nunca exige mexer em código.
2. **Comunicação via EventBus**: sistemas (combate, inventário, quests, UI,
   mundo) se comunicam por *signals* num autoload global, não por referências
   diretas. O QuestLog não conhece o Player, a HUD não conhece o SpellCaster,
   o LootPanel não conhece o Enemy etc.
3. **Autoloads como singletons**: estado global e serviços ficam em
   `scripts/globals/` (e o `WorldManager` em `scripts/world/`) e são
   acessíveis de qualquer cena.
4. **Componentes como nós-filhos**: o Player é um `CharacterBody2D` com
   filhos `Stats`, `Inventory`, `Equipment`, `SpellCaster`, `MeleeFX`,
   `Visual`. Cada componente acha os irmãos via
   `get_parent().get_node_or_null(...)`.
5. **Arte separada de gameplay**: o `CharacterVisual` (nó `Visual`) só
   desenha e anima. A lógica (enemy.gd, npc.gd, player.gd) chama métodos
   opcionais nele (`_visual_call`) e funciona igual sem ele.
6. **Interfaces por grupo + duck typing**: em vez de herança, "coisas com que
   o player interage" entram no grupo `interactable` e expõem `interact()`
   (ver [Interface interactable](#interface-interactable)). Placas de inimigo
   e minimapa descobrem mobs pelo grupo `enemy`. Assim, um tipo novo de objeto não exige mudar os outros.

## Cenas

- **`scenes/ui/start_menu.tscn`** — cena principal do projeto: menu inicial, idioma e os três
  espaços de save. Dela se abre a partida.
- **`scenes/main.tscn`** + `main.gd` — a partida: `World` (o mapa atual, começa como
  `world_overworld`), `Player`, `HUD`, `InventoryPanel`,
  `DialoguePanel`, `ShopPanel`. O Player instancia em runtime, ao lado dele,
  `LootPanel`, `PerkTreePanel` e `AttackPicker`. O `main.gd` carrega o save escolhido no
  menu ou abre a criação de personagem, chama
  `WorldManager.attach_initial_map()` e trata F5/F9. Também o
  [modo de teste](../ambiente.md#modo-de-teste) (`data/debug.json`).
- **`scenes/player/player.tscn`** — `CharacterBody2D` (layer 2, mask 1) com
  `Sprite2D` (legado, escondido pelo Visual), `Visual` (CharacterVisual),
  colisão (20×22, cabe no tile), `Camera2D` (zoom 2; limites ajustados ao
  mapa pelo WorldManager), `Stats`, `Inventory`, `SpellCaster`, `MeleeFX`,
  `Equipment`. Lógica em `player.gd`. O golpe usa `melee_cells`, sem área de colisão.
- **`scenes/enemies/enemy.tscn`** — `CharacterBody2D` genérico (layer 3,
  mask 1): `Body` (ColorRect placeholder), `Visual`, colisão, `Stats`,
  `HPBar` (invisível — a Nameplate substitui), `MeleeFX`. Vira qualquer mob
  via `enemy_id`. A colisão é limitada a 26 px (cabe no tile) e só
  serve para projéteis/áreas — quem decide por onde o mob anda é o `Grid`.
- **`scenes/npcs/npc.tscn`** — `StaticBody2D` (layer 1): `Body`, `Visual`,
  colisão, `NameLabel`. No `_ready` o NPC se centraliza no tile
  (`Grid.snap`) e, por ser corpo estático, bloqueia aquele tile. O
  `NameLabel` (e o rótulo do baú em `chest.tscn`) tem **cor clara e
  contorno próprios** (override na cena): o `Label` do tema global
  usa tinta escura, pensada para pergaminho, e sumia em cima do mapa.
  Rótulo novo desenhado no mundo precisa do mesmo override.
- **`scenes/combat/corpse.tscn`** — `Node2D` com `Sprite` (script `corpse.gd`).
- **`scenes/combat/projectile.tscn`** — `Area2D` (script `projectile.gd`).
- **Mapas** (`scenes/world/world_<map_id>.tscn`, raiz com `game_map.gd`):
  - `world_overworld.tscn` (**gerada** por
    `tools/build_overworld.gd` — não edite à mão) — `OverworldTiles`; os nós do Bastião (`SafeZone` dos muros, spawn points `PlayerSpawn`, `FromCrypt` e `FromCave`, saídas `CryptEntrance` e `CaveEntrance`, NPCs, ervas e spawners das clareiras); `SafeZone_<id>` de cada cidade e vilarejo; `Dungeon_<id>` (entradas de masmorra); `Placa_<id>`
    (`Label` no grupo `place_sign`, metadata `place_id`/`place_kind`) e os spawners, com `metadata/mob_pool`.
  - `world_crypt.tscn` / `world_cave.tscn` — `CryptTiles`/`CaveTiles`,
    `PlayerSpawn`, `ExitToTown` (entrada; aponta para
    `overworld`/`FromCrypt` ou `FromCave`), `ExitBossRoom` (atalho de
    volta depois do chefe), spawners, `BossSpawn` e `RewardChest`.
  - `world_dg_<id>.tscn` — as 11 masmorras de bioma, **geradas** por
    `tools/build_dungeons_v7.gd`. As dos finais são desenhadas em texto, em `data/finales/`.
- **TileMaps**: `overworld_tiles.tscn` (~9,8 MB), `crypt_tiles.tscn`,
  `cave_tiles.tscn` — cada um com `Ground` (no grupo `minimap_ground`) e
  `Objects`. `town_tiles.tscn` continua no projeto só como **fonte** da
  cidade copiada para o overworld.
- **`scenes/world/chest.tscn`** (`StaticBody2D` + `Sprite2D` + `Label`),
  `enemy_spawner.tscn`, `item_pickup.tscn`.
- **UI** (`scenes/ui/`): `hud.tscn` (`HPOrb`, `ManaOrb`, `XPLine`,
  `LevelBadge`, `Gold`, `TalentSeal`, `LevelBanner`; e `Nameplates`,
  `Minimap`, `QuestTracker`, `BossBar`, `SpellBar`, `Crosshair`, `Toast`,
  `CharacterMenu`), `character_menu`, `inventory_panel`,
  `dialogue_panel`, `shop_panel`, `loot_panel`, `perk_tree`, `world_map`,
  `class_select`; sem `.tscn`: `attack_picker.gd`, `skills_tab.gd`,
  `quest_log_tab.gd`. Painéis que pausam o jogo
  usam `process_mode = ALWAYS` e pausam pelo `UIPause`
  (ver [Interface](interface.md#ui-pausa-foco-tema-e-descrições)). O tema global
  vem do `project.godot` (`gui/theme/custom`); o HUD usa um tema próprio
  no nó `HUD/Root`.

## Interface `interactable`

Tudo com que o player interage (NPC, corpo, baú, escada) segue o mesmo
contrato, verificado por duck typing em `Player._try_interact()`:

| Membro | Obrigatório | Para quê |
|---|---|---|
| nó `Node2D` no grupo `"interactable"` | sim | o player procura nesse grupo |
| `interact(player: Node)` | sim | o que acontece ao interagir |
| `can_interact(player: Node) -> bool` | não | `false` = ignorado (ex.: MapExit só com o player dentro da área) |
| `interact_range: float` | não | alcance (padrão 48 px = 1,5 tile, os 8 vizinhos; baú 52, MapExit 64) |
| `get_interact_label() -> String` | não | texto de prompt ("Falar com Ferreiro", "Saquear Rato") |

- `E` / botão `A` → `_try_interact()` escolhe **o mais próximo** dentro do
  alcance (sem física; só 1 alvo, mesmo com vários sobrepostos).
- **Clique esquerdo** → `_try_click_interact()`: interactable a ≤ 22 px do
  ponto clicado e a ≤ 80 px do player. Se achou, o clique não vira golpe
  até soltar o botão (`_suppress_attack`).
- **Por quê**: com a decisão no player, dois alvos próximos nunca reagem juntos, e uma cena nova
  vira "interagível" só entrando no grupo.

## Camadas de física

| Layer | Valor do bit | Nome | Uso |
|---|---|---|---|
| 1 | 1 | World | Paredes, NPCs, baús, tiles com colisão |
| 2 | 2 | Player | Player |
| 3 | 4 | Enemy | Inimigos |
| 4 | 8 | Interactable | Itens no chão, MapExit |
| 5 | 16 | PlayerProjectile | Projéteis do player |
| 6 | 32 | EnemyProjectile | Projéteis de mobs à distância |
| 7 | 64 | Ally | Invocações do player |

No código, `collision_layer`/`collision_mask` usam o **valor do bit**.
