# Autoloads e sinais

## Lista de autoloads

Na ordem de `project.godot`:

| Autoload | Papel |
|---|---|
| `GameState` | Arquétipo, nome, aparência e flags da partida |
| `EventBus` | Sinais globais |
| `Mounts` | Catálogo, compra e montaria equipada |
| `ItemDB`, `MobDB`, `DialogueDB`, `ShopDB`, `QuestDB`, `SpellDB`, `PlayerClassDB` | Leitura dos dados em `data/` |
| `QuestLog` | Estado das missões do jogador |
| `Reputation` | Ranks nas cortes e guildas, calculados pelo `QuestLog` |
| `Story` | Condições de história, crônicas lidas e quem governa Altarrubra |
| `SaveSystem` | Salvar, carregar e migrar |
| `GameOptions` | Preferências compartilhadas entre partidas (`user://options.cfg`) |
| `PerkSystem` | Roda de talentos |
| `WorldManager` | Mapa atual, baús e chefes |
| `Grid` | Grade de tiles, ocupação e caminhos |
| `VFX` | Efeitos visuais, números de dano e tremor |
| `LegendaryRegistry` | Lendários únicos por save |
| `WorldRegions` | Regiões, tier de saque e aviso de perigo |
| `MapFog` | Névoa do mapa-múndi |
| `GameAudio` | Efeitos, interface e ambiente |
| `GameClock` | Hora do jogo e descanso |
| `Housing` | Casas, quartos e residência |

`Mounts`, `Story`, `GameClock` e `Housing` estão em
[Vida no mundo](vida-no-mundo.md) e
[História e missões](historia-e-missoes.md). Os demais, a seguir.

## Detalhes

- **`GameState`** (`scripts/globals/game_state.gd`)
  `player_class` (o arquétipo atual; vazio = partida nova → criação de personagem) e `quest_flags`
  (`set_flag`/`get_flag`, emite `flag_changed`). `appearance` =
  `{skin, hair, outfit}` (ids de `data/character_options.json`, sempre
  completa — começa no padrão); `set_appearance(app)` normaliza
  (`LpcAppearance.normalize_appearance`) e emite
  `appearance_changed(appearance)`, que o `CharacterVisual` do player
  escuta para recolorir na hora. Ver [Criador de
  personagem](visual.md#criador-de-personagem).

- **`EventBus`** (`scripts/globals/event_bus.gd`) — lista central de signals
  globais (tabela completa abaixo).

- **`ItemDB`** (`scripts/globals/item_db.gd`) — carrega `data/items.json`.
  `get_item(id)`, `has_item`, `all_ids`, e helpers de equipamento:
  `get_equip(id)`, `is_equipable` e
  `equip_summary(id)` (resumo curto de uma linha).
  Texto rico para a UI (BBCode de `RichTextLabel`, cores
  pensadas para o fundo de pergaminho):
  - `describe(item_id, class_id = "", sell_ratio = 0.5) -> String`: nome na
    cor da raridade, tipo · raridade, stats, efeito
    de uso, preço de venda, `description` e `lore` (opcional).
  - `tier(item_id)` / `tier_color(item_id)`: campo opcional `tier`
    (`common`/`uncommon`/`rare`/`epic`/`quest`); sem ele, `quest` para itens
    de missão e o resto pelo `value` (≤ 50, ≤ 200, ≤ 500, acima). Tabela
    `TIERS` = nome + cor.
  - `equip_stats(item_id)` → `{Ataque, Distância, Defesa, Poder mágico}`
    (arma `ranged` conta em Distância, igual ao `Equipment.get_attack`).
  - `compare_with_equipped(item_id, equipment) -> Array` →
    `[{label, delta, current, value}]`, uma linha por stat que o novo **ou**
    o equipado no mesmo slot tenham; `delta = novo − atual`; slot vazio
    compara com 0; vazio se não for equipável ou `equipment` for `null`.
    No slot `weapon`, Ataque e Distância dão lugar a uma linha "Ataque por
    segundo" (float, uma casa).
  - `attack_per_second(item_id) -> float`: dano por golpe ÷ recarga da arma
    sozinha; arco usa a `arrow_basic`; `""` = mãos vazias.
  - `compare_bbcode(item_id, equipment)`: o bloco "Comparado com: X" +
    `▲ +N` verde / `▼ -N` vermelho / `= (igual)`; "Equipado." se for o
    próprio item.
  - `sell_price(item_id, ratio)`, `describe_use_effect(effect)`.
  Lendários: `is_legendary(id)` (`"rarity":
  "legendary"`), `legendaries(biome = "")` (ids do bioma na ordem do
  `items.json`; `""` = todos — é daqui que o loot sorteia), `get_effects(id)`
  (lista `effects`, vazia se não tiver), `BIOMES`, `BIOME_NAMES`,
  `LEGENDARY_COLOR` (laranja da borda/brilho). `tier()` devolve
  `"legendary"` para eles (entrada nova em `TIERS`), e o `describe` acrescenta
  o bioma, as linhas de efeito (`ItemEffects.describe_lines`) e "Único".

- **`MobDB`** (`scripts/globals/mob_db.gd`) — carrega `data/mobs.json`.
  `get_mob(id)` devolve **tudo** do mob (stats, `level`, `rank`, `ranged`,
  `defense`, `boss`, `visual`, `loot`); `get_loot(id)` atalho para o loot.
  `Enemy._apply_mob_config()` sobrescreve os `@export` da cena com o JSON.

- **`DialogueDB`** (`scripts/globals/dialogue_db.gd`) — `data/dialogues.json`.
- **`ShopDB`** (`scripts/globals/shop_db.gd`) — `data/shops.json`.
- **`QuestDB`** (`scripts/globals/quest_db.gd`) — `data/quests.json` e `data/quests/*.json`.
  `get_quest(id)` → `{name, description, giver_npc_id, requires?,
  marker_map?, on_start?, objective, reward}`.
- **`QuestLog`** (`scripts/globals/quest_log.gd`) — estado das quests do
  player (ver [Fluxo de quests](historia-e-missoes.md#fluxo-de-quests)).
- **`SpellDB`** (`scripts/globals/spell_db.gd`) — `data/spells.json`.
  `get_spell(id)`, `has_spell`. `type` ∈ `{projectile, self_heal, area, buff, melee, ability}`.
- **`PlayerClassDB`** (`scripts/globals/player_class_db.gd`) — `data/classes.json` (a base `adventurer`) e `data/archetypes.json`. `get_class_def(id)`,
  `closest_archetype(skills)`. (Não se chama `ClassDB` porque
  esse nome já é um singleton nativo do Godot.)
- **`SaveSystem`** (`scripts/globals/save_system.gd`) — lê/escreve
  `user://save_slot_<n>.json` e os automáticos (ver [Save / Load](save.md)).

- **`PerkSystem`** (`scripts/globals/perk_system.gd`).
  Roda de talentos (`data/perks/wheel.json`), origem, pontos livres e ranks comprados.
  - Dados: `get_nodes()`, `get_perk(id)`, `neighbors(id)`, `links()`, `rings()`, `start_of(classe)`,
    `spell_perk(magia)`.
  - Estado: `origin`, `ranks` (perk_id → rank), `points`; `get_rank`, `max_rank`, `perk_cost`,
    `spent_points`. `set_origin(classe)` só vale sem pontos gastos.
  - Regras: `buy_block_reason(id)` (texto do motivo ou `""`), `can_buy`, `ring_open`,
    `is_unlocked` (ligação + anel, ignorando pontos), `available_perks()`.
  - Caminho: `path_to(id)` devolve o mais barato até um nó; `path_cost`, `path_block_reason`, `buy_path`.
  - `buy(id)`: gasta pontos, soma 1 rank, reaplica passivos e, se ativo,
    ensina a magia (`SpellCaster.learn_spell`; barra cheia → signal local
    `spell_needs_slot(spell_id)` para a tela pedir o slot).
  - `known_spells()` reúne as habilidades iniciais, as aprendidas na roda
    e as concedidas pelos equipamentos, incluindo os dois espaços de anéis.
  - `compute_modifiers()` soma os efeitos gerais das passivas por rank.
    `apply_to_player()` recalcula os modificadores de `Stats` ao comprar,
    carregar ou redefinir os talentos.
  - `rank_mods_for()` consulta `cooldown_perks` da ativa e aplica `technique_cooldown_pct` apenas a ela.
    Com todos comprados, a recarga some. O bônus global de equipamento multiplica o resto, com piso de 30%
    do tempo original. Menu e lançamento usam o mesmo cálculo.
  - Reset: `reset_cost()` = `max(100, level × 40)`, `reset_tree()` (mantém a origem),
    `reset_with_gold()` (ação de diálogo `reset_perks`), `reset_state()`
    (partida nova / `apply_class`).
  - Cada `EventBus.player_leveled_up` concede dois pontos.
  - Signals locais: `points_changed`, `perks_changed`, `spell_needs_slot`.
  - `serialize()` / `deserialize(data, level)` (ver Save).

- **`WorldManager`** (`scripts/world/world_manager.gd`).
  Troca o mapa atual (nó `World` dentro de `main.tscn`) mantendo Player,
  HUD e painéis, e guarda o estado do mundo que vai no save.
  - `MAPS`: `overworld`, `crypt`, `cave` e as 11 `dg_<id>` → `scenes/world/world_<id>.tscn`. As
    masmorras dos finais vêm de `FinaleMap`.
    `MAP_ALIASES = {"town": "overworld"}` —
    `resolve_map_id()` traduz o id antigo (saves e saídas antigas);
    `has_map(id)` diz se o mapa existe (o `MapExit` usa para saber se a entrada abre). `DEFAULT_MAP = "overworld"`.
  - `change_map(map_id, spawn_name)` — com fade (assíncrono, seguro dentro
    de `body_entered`); `load_map_now(map_id, spawn_name)` — sem fade
    (load do save); `attach_initial_map()` (boot); `get_current_map()`,
    `current_map_id`, `is_changing()`.
  - Baús: `get_chest(id)`, `get_chest_items(id, class)`, `is_chest_opened`,
    `mark_chest_opened` (lê `data/chests.json`).
  - Chefes: `register_boss_kill(mob_id)` (toast + `boss_defeated`),
    `boss_kills(mob_id)`.
  - Morte do player: ver [Vida no mundo](vida-no-mundo.md).
  - `serialize()` / `deserialize()` / `reset()`.
  - Na troca de mapa também limpa o grupo `vfx` (efeitos soltos no Main).

- **`Grid`** (`scripts/world/grid.gd`). A grade de tiles
  estilo Tibia (detalhes em [Grade de tiles](mundo.md#grade-de-tiles)):
  conversão célula ↔ mundo, walkability por mapa, ocupação (1 criatura
  por tile), A* e linha de visão.

- **`VFX`** (`scripts/vfx/vfx.gd`). Efeitos visuais
  data-driven (`data/vfx.json`), números de dano e tremor de tela
  (detalhes em [Efeitos visuais](visual.md#efeitos-visuais)). Depende do
  `EventBus`, `SpellDB` e `MobDB`. `mark_hit_element(alvo,
  elemento)` pinta o próximo número/faísca com a cor do elemento e
  `mark_hit_dot(alvo)` marca o tique de queimadura.

- **`LegendaryRegistry`** (`scripts/globals/legendary_registry.gd`). Lendários são **únicos por save**.
  - `is_found(id)`, `mark_found(id)` (idempotente; só aceita lendário do
    `items.json`; emite o signal local `legendary_found(id)`),
    `release(id)` (devolve ao sorteio — não faz nada se o player tem o
    item no inventário ou equipado), `available(biome)` (do bioma, ainda
    não encontrados), `found_ids()`, `reset()`.
  - `serialize()` → `[ids]`, **sem** os lendários que ainda estão num
    corpo não saqueado (grupo `corpse`, `Corpse.legendary_ids()`), salvo se
    o player também tiver um; `deserialize(data)` — `null`/ausente = nenhum,
    ids que sumiram do `items.json` são descartados.
  - Ouve `EventBus.item_picked_up` (pegar um lendário marca, por garantia,
    e mostra o toast "Item lendário: X!") e `EventBus.equipment_changed`
    → `refresh_player_passives()`: recalcula
    `ItemEffects.passive_mods(player)` e chama
    `Stats.set_equip_modifiers`.

- **`MapFog`** (`scripts/globals/map_fog.gd`).
  Névoa do mapa-múndi: lembra quais áreas de cada mapa o jogador já viu.
  Detalhes em [MapFog](mundo.md#mapfog-névoa).

- **`WorldRegions`** (`scripts/globals/world_regions.gd`) — regiões (`data/regions.json`), loot por tier
  (`data/loot_tiers.json`) e aviso de região perigosa. Ver [Regiões e level
  dos mobs](mundo.md#regiões-e-level-dos-mobs).

- **`GameAudio`** (`scripts/globals/game_audio.gd`) conecta os eventos do
  jogo e de `WorldRegions` aos canais Efeitos, Interface e Ambiente.
  `GameAudio.at()` posiciona efeitos no mundo e limita repetições em área.
  `SPELLS` agrupa as habilidades por som e `DUNGEONS` indica o ambiente
  de cada mapa. Os volumes ficam em `GameOptions`. O sinal `gait_frame` do
  personagem aciona `player_footsteps.gd` nos quadros de contato com a superfície.
  - **Origem**: só gravações reais, CC0 ou domínio público, listadas em
    `assets/audio/SOURCES.md`. As receitas ficam em `tools/build_sounds.py`
    (efeitos) e `tools/build_ambience.py` (ambientes), com a mesa de edição em
    `tools/sound_kit.py`. Requerem NumPy, SciPy e SoundFile.
  - **Tomadas**: `nome.wav`, `nome_v2.wav`... `takes()` as encontra e o sorteio
    nunca repete a última. Para acrescentar uma, basta o arquivo com o número seguinte.
  - **Acerto**: `impact()` toca o material do alvo e a arma. Somam-se
    `impact_weight` (machado, maça, martelo e o quarto golpe da sequência),
    `impact_crit` (`critical()`, chamado por `VFX`) e `impact_kill`
    (`finishing_blow()`, chamado por `Enemy`).
  - **Mixagem**: limitador na saída, ambiente que abaixa durante a luta e eco
    por masmorra (`ROOMS`), que não alcança a interface.
  `enemy_voice.gd` limita sobreposições por criatura e por família.
  Valide com `tools/check_audio.gd`, `tools/check_footsteps.gd` e
  `tools/check_enemy_sounds.gd` usando uma pasta de save temporária.

`ItemEffects` (`scripts/combat/item_effects.gd`), `SpriteLookup`
(`scripts/globals/sprite_lookup.gd`), `LpcAppearance`
(`scripts/visual/lpc_appearance.gd`), `QuestTarget`
(`scenes/ui/quest_target.gd`), `UIFocus` (`scenes/ui/ui_focus.gd`),
`UIPause` (`scenes/ui/ui_pause.gd`), `ItemInfo` (`scenes/ui/item_info.gd`)
e `GridMover` (`scripts/world/grid_mover.gd`, este instanciável) **não**
são autoloads: são classes (`extends RefCounted` + `class_name`) chamadas
como `SpriteLookup.for_mob("rat")` ou `GridMover.new(self)`.

## Signals do EventBus

| Signal | Quem emite | Quem escuta |
|---|---|---|
| `player_damaged(amount, source)` | Player (relay de `Stats.damaged`) | GameAudio |
| `player_died()` | Player | WorldManager (cancela troca de mapa), GameAudio |
| `enemy_killed(enemy, xp_reward)` | Enemy ao morrer | Player (XP), QuestLog (kill), EnemySpawner (chefe) |
| `item_picked_up(item_id, amount)` | ItemPickup | — |
| `flag_changed(key, value)` | GameState | — |
| `dialogue_requested(npc)` | `NPC.interact()` | DialoguePanel |
| `dialogue_closed()` | DialoguePanel | — |
| `shop_requested(shop_id)` | DialoguePanel (`open_shop`) | ShopPanel |
| `shop_closed()` | ShopPanel | — |
| `quest_started` / `quest_progress` / `quest_completable` / `quest_completed` | QuestLog | HUD (tracker) |
| `spell_cast(spell_id, caster)` | SpellCaster | Projectile (sprite do FX e o `vfx` da magia → rastro) |
| `skill_changed(track, level)` | Player (relay de `Stats.skill_changed`) | — (o Player também mostra toast) |
| `game_saved()` / `game_loaded()` | main.gd | HUD (toast, tracker) |
| `class_applied(class_id)` | `Player.apply_class` | SpellBar, CharacterVisual (aparência da classe) |
| `inventory_changed()` | Player (relay de `Inventory.changed`) | QuestLog (quests `collect`) |
| `equipment_changed(slot, item_id)` | Equipment | — (UI e Visual usam o signal local `Equipment.changed`) |
| `spell_learned(spell_id)` | `SpellCaster.learn_spell` | — |
| `loadout_changed()` | SpellCaster (inclusive `set_primary`), PerkSystem, `Player.apply_class` | SpellBar (redesenha também o slot do ataque padrão), PerkTree |
| `player_leveled_up(level)` | Player (relay de `Stats.leveled_up`) | PerkSystem (+2 pontos), HUD (faixa "Nível N" + selo de pontos) |
| `toast_requested(message)` | qualquer sistema | HUD (mensagem no topo) |
| `perk_purchased(perk_id, rank)` | `PerkSystem.buy` | — (gancho) |
| `perk_tree_requested(place_spell_id)` | HUD (`open_talents`, só se não houver CharacterMenu — fallback) | PerkTree (abre; com id = modo "escolher slot") |
| `loot_requested(corpse)` | `Corpse.interact()` | LootPanel |
| `loot_closed()` | LootPanel | — |
| `map_changed(map_id)` | WorldManager (depois de posicionar o player) | Minimapa (troca o fundo), `Grid` (recalcula walkability/ocupação), Player (`grid_sync`: centraliza e reserva o tile), `VFX` (descarta efeitos atrasados, solta a câmera) |
| `chest_opened(chest_id, items)` | `Chest.open()` | — (gancho) |
| `boss_defeated(mob_id, map_id)` | `WorldManager.register_boss_kill` | — (gancho) |

Os números de dano não usam signal global: escutam os signals **locais** de cada `Stats`
(`damaged`/`healed`/`died`) e Player/Enemy têm o signal local
`stepped(cell)` (fim de cada passo na grade). **Regra**: quando uma mecânica nova
precisar avisar outras, declare o signal no `event_bus.gd` com um comentário
de quem emite e quem escuta, e acrescente aqui.
