# Componentes

Peças reutilizáveis que as cenas combinam. Cada uma cuida de um assunto e acha as vizinhas pelo nó
pai.

## Combate e personagem

- **`Stats`** (`scripts/combat/stats.gd`) — HP/Mana/Stamina/XP/level,
  defesa, skills e **modificadores**:
  - `MODIFIER_KEYS`: `melee_damage_pct`, `ranged_damage_pct`,
    `magic_damage_pct`, `crit_chance`, `defense`, `max_hp`, `max_mana`,
    `max_stamina`, `hp_regen`, `mana_regen`, `stamina_regen`,
    `cost_reduction_pct`, `move_speed_pct`.
  - `set_modifiers(mods)` (perks, substitui), `add_timed_modifier(mods,
    duration)` (buffs), `get_mod(key)` (perks + buffs ativos),
    `get_total_defense()`, `cost_multiplier()` (desconto máx. 60%).
  - `compute_damage(base, track, crit, skill)` soma os bônus da skill e de `<track>_damage_pct` e
    sorteia crítico (`crit_chance`, ×1,5; `last_hit_crit`).
  - Comprar +HP máximo também sobe o HP atual na mesma quantia.
  - Signals locais: `hp_changed`, `mana_changed`, `stamina_changed`,
    `xp_changed`, `damaged`, `healed`, `died`, `skill_changed`,
    `leveled_up`, `modifiers_changed`.

- **`SpellCaster`** (`scripts/combat/spell_caster.gd`) — barra de 5 slots, 6 com
  `bar_slots` (`loadout`, `open_slots()`). `cast(slot)`, `learn_spell(id, silent)` (primeiro
  slot vazio), `set_slot(slot, id)` (troca se já estava em outro slot),
  `swap_slots(a, b)`, `effective_cost(spell)`. Despacha por `type`:
  `projectile` (com `count`/`spread_deg`/`fx` opcionais), `self_heal`,
  `area` (com `at_aim` opcional), `buff`. A direção vem de
  `dono.get_aim_direction()` e o ponto de `dono.get_aim_point(range)`.
  **Só o SpellCaster dispara a animação de magia** (`_play_visual`:
  `play_shoot` para projétil `ranged`, `play_attack` para trilha `melee`,
  `play_cast` no resto), com a direção da mira.
  - **ataque padrão (`primary`)**: um slot à parte, disparado pela
    ação `attack` (clique esquerdo / RT). Guarda um `spell_id`; vazio = padrão da base. API: `get_primary()` (valida: se a escolha deixou de
    estar nas opções — reset da roda, troca de classe — volta para
    `class_default_primary(classe)`, que lê `primary_attack` do
    `classes.json`, com `melee_strike` de reserva), `set_primary(id)`
    (false se não está nas opções; emite `loadout_changed`),
    `primary_options()` (magias com `"basic": true` que a classe pode
    aprender + `PerkSystem.known_spells()`), `get_primary_spell()`,
    `primary_is_melee()`, `get_primary_cooldown()` e `cast_primary()`.
    Se o primário também está na barra, usa o cooldown daquele slot; senão
    um cooldown próprio (`_primary_cd`). Magia `"type": "melee"` (o Golpe)
    **não** é lançada aqui: `cast_primary` devolve false e o player faz o
    golpe de sempre (`_try_attack`). O lançamento comum foi extraído para
    `_cast_spell(id)` (devolve o cooldown ou -1), usado por `cast(slot)`
    e `cast_primary()`. `serialize()` grava `primary`; save sem o campo fica
    com o padrão da classe (o `apply_class` zera `primary` antes do load).
  - **`gear_scale`** (opcional, padrão 1): fração do bônus do
    equipamento (poder mágico ou ataque da trilha) que entra no dano, para
    os ataques básicos não escalarem como magias.
  - **`"type": "ability"`**: magia com lógica própria em
    `"script": "res://scripts/abilities/<nome>.gd"`, que expõe
    `static func cast(caster, spell, stats, dir, target)`. Ver a [receita](../conteudo/magias-e-talentos.md#habilidade-nova-com-script-type-ability).

- **`Equipment`** (`scripts/inventory/equipment.gd`) — 11 slots (`SLOTS`: `weapon`, `armor`, `helmet`, `shield`, `legs`, `boots`, `gloves`, `shoulders`,
  `belt`, `ring`, `ring2`), guarda só o `item_id`; bônus lidos do
  ItemDB na hora. Signal local `changed` (InventoryPanel e Visual ouvem).

- **`Inventory`** (`scripts/inventory/inventory.gd`) — 20 a 80 espaços, mais 20 da mochila especial, e carteira.
  `bag_upgrades` registra as compras de 10 espaços no save. A ausência
  do campo equivale a zero compras. Use `slots.size()` como capacidade.
  `use_item`: tem `equip` → Equipment; `heal`/`mana`/`stamina` → Stats.

- **`Enemy`** (`scripts/enemies/enemy.gd`) — IA na grade: parado
  fora do `aggro_range` (px); senão `_think()` decide, **só quando está
  parado no centro de um tile**:
  - **melee**: alvo num dos 8 tiles vizinhos (`Grid.cell_distance ≤ 1`) →
    ataca em cooldown; senão dá um passo do caminho A*
    (`_advance_toward`). O `attack_range` não é usado pelos mobs melee.
  - **ranged** (bloco `ranged`): a ≤ `attack_range` px **e** com
    `Grid.has_line_of_sight` → atira; se o alvo estiver a menos de
    `RANGED_MIN_TILES` (4) e o ataque em recarga, recua um tile
    (`_step_away`, preferindo tiles com linha de visão); sem visão, anda.
  - Caminho: `Grid.find_path` recalculado quando o alvo muda de tile, a
    cada `PATH_REFRESH_STEPS` (4) passos ou quando o próximo passo é
    bloqueado; sem caminho, espera `REPATH_FAIL_WAIT` (0,35 s) antes de
    tentar de novo (não roda A* todo frame). Sem mapa: passo guloso.
  - Velocidade = `move_speed × slow` px/s (÷ 32 = tiles/s);
    `apply_slow(factor, duration)`.
  - `get_cell()`, `current_cell`, `is_moving()`, `signal stepped(cell)`,
    `return_tick(delta, home, speed_mult)` (leash) e `grid_teleport(pos)`.
  - Morte: libera o tile na hora (`Grid.release_all`); ver
    [Fluxo de morte → corpo → loot](combate-e-personagem.md#fluxo-de-morte--corpo--loot).
    `roll_loot()` é público (testes).

- **`Corpse`** (`scripts/combat/corpse.gd`) — `mob_id` + `loot`
  (`[{item_id, count}]`). Grupos `interactable` e `corpse`. `interact()` →
  `EventBus.loot_requested(self)`; `take(index, inventory)`,
  `take_all(inventory)`, `is_empty()`, `get_interact_label()` ("Saquear
  Rato"). Some após `LIFETIME` (60 s) ou `EMPTY_LINGER` (10 s) depois de
  vazio. Textura: `SpriteLookup.for_corpse(mob_id)`.

- **`Projectile`** — equipe do player (layer 5, acerta `enemy`) ou hostil
  (`hostile = true`, layer 6, acerta `player`); `slow_*`, `bonus_vs`,
  `fx_id`; some em parede/`TileMapLayer`/alcance. **Continua livre** (não anda pela grade). `vfx` (o bloco `vfx` da magia; vazio = padrão
  `projectiles.<fx_id>` do `vfx.json`) e `crit` (o crítico foi sorteado no
  lançamento — repassado ao número de dano por `VFX.mark_hit_crit`). Ao
  sumir chama `_finish(impact)`: efeito de impacto + solta o rastro.

- **`AreaFX`** — anel simples de área/buff. Só aparece como
  **fallback**, quando a magia não tem `vfx.area`/`vfx.aura` (ou o id não
  existe no `vfx.json`).
- **`MeleeFX`** — arco do golpe que varre de um lado ao outro. No player o
  ângulo é arredondado para múltiplos de 45° (cobre exatamente os 3 tiles
  de `melee_cells`).

- **`NPC`** (`scripts/npcs/npc.gd`) — `npc_id`, `npc_name`, `dialogue_id`,
  `shop_id`. Grupos `npc` e `interactable`. `interact()` →
  `dialogue_requested`.

- **`ItemPickup`** — item no chão (ervas); pego ao encostar.

## Visual

- **`CharacterVisual`** (`scripts/visual/character_visual.gd`) — nó filho
  **`Visual`** de player/enemy/npc. Descobre sozinho o tipo do pai
  (`enemy_id` → mob, `npc_id` → NPC, senão player). Dois modos:
  - **Sheets PixelLab (`native`)**: várias `Sprite2D` (corpo, calça,
    botas, armadura, cabelo/elmo, arma, escudo…) recortando os atlas de
    `assets/chars/`. Um único relógio dirige todas as camadas (ficam
    sincronizadas). Animações: `walk` (parado = quadro 0), `slash`,
    `spellcast`, `shoot`, `hurt` (também é a morte). 4 direções. Detalhes
    em [Personagens PixelLab](visual.md#personagens-pixellab).
  - **Procedural** (fallback): sprite estático do `SpriteLookup` animado
    por código (balanço ao andar, investida, pulso no cast, flash, tombar na
    morte). Sem sprite nenhum, o `Body` (ColorRect) do pai continua visível.
  - API: `set_motion(velocity)`, `play_attack(dir)`,
    `play_cast(dir)`, `play_shoot(dir)`, `play_hurt()`, `play_death()` →
    `signal death_finished`, `set_class(class_id)`,
    `set_equipment(equipped)`, `face(dir)`, `visual_top()` (topo
    real da arte, usado pela placa de nome e pelos números de dano) e `set_appearance(app)` (só troca o material das camadas,
    sem remontar o rig nem reiniciar a animação).
  - No player ouve `class_applied` e `Equipment.changed` e remonta as
    camadas (slots na ordem `armor`, `helmet`, `shield`, `weapon`). Ataque
    native é sempre `slash` (o cajado também); `play_shoot` usa `shoot` se
    a sheet tiver a animação **e** (no player) houver arco equipado — senão
    `spellcast`. Mob atirador (Goblin Arqueiro) usa o `shoot` da própria
    sheet.
  - Por padrão lê `velocity` do pai todo frame (`auto_motion`). Na grade
    o pai copia `GridMover.velocity()` para o `velocity`, então o walk
    continua tocando durante o passo.
  - **Escala**: todo personagem cabe ~1 tile (chefes/troll ≤ ~1,5). Sheet
    native é desenhada **1:1** (o tamanho vem da arte; o `scale` da
    entrada multiplica, mas distorce os pixels). Sprite estático de mob
    usa `static_scale_for_mob(mob_id)` = maior lado do `visual.body_size`
    ÷ `defaults.scale.static_div` (28), entre 0,7 e 1,4. O pé fica em
    `FOOT_Y` = 12 px abaixo do centro do tile (o tile vai até +16). O
    `Corpse` usa as mesmas regras (corpo do mesmo tamanho do mob vivo).

- **`LpcAppearance`** (`scripts/visual/lpc_appearance.gd`) — cache
  estático das sheets e do `data/appearance.json` (o nome é da época em que a arte era LPC; ver [Personagens PixelLab](visual.md#personagens-pixellab)).
  `entry(section, id)` com seções `classes`, `items`, `npcs`, `mobs`,
  `defaults`; `mob_entry(mob_id)` com fallback por pedaço do id
  (`skeleton_archer` → `skeleton`); `native_slot_layers(item_id, slot,
  defaults)`; `resolve(nomes, body)` → camadas ordenadas por `z`;
  `content_top(camada, anim)` (topo opaco medido na imagem, cacheado);
  `corpse_texture(mob_id)` = último quadro da `hurt` de todas as camadas.
  Sheet inexistente é ignorada. Também carrega
  `data/character_options.json` — `appearance_options(grupo)`,
  `default_appearance()`, `normalize_appearance(app)`,
  `palette_material(part, app)` (ver [Criador de
  personagem](visual.md#criador-de-personagem)).

- **`SpriteLookup`** — ícones e sprites estáticos: `for_mob_fallback(id)` (mesmo fallback por pedaço do id) e
  `for_corpse(mob_id)` (sheet caída → sprite estático deitado e
  escurecido → mancha genérica; nunca `null`).

## HUD

- **`NameplateLayer`** (`scenes/ui/nameplate_layer.gd`) — `Control` dentro
  do HUD. Observa `SceneTree.node_added` e, para cada nó do grupo `enemy`,
  cria uma `Nameplate` **em runtime** (nenhuma edição em enemy.tscn/enemy.gd).
  Também desenha "!"/"?" sobre NPCs (`npc_quest_icon(npc_id)`; roxo ou
  ciano conforme `npc_story(npc_id)`) e expõe
  `get_engaged_boss()` (chefe perto/ferido → barra do chefe).
- **`Nameplate`** (`scenes/ui/nameplate.gd`) — nome + "Nv X" + vida + rank,
  em espaço de tela (texto nítido com o zoom da câmera). Cor por diferença
  de level (≤ −5 cinza, −4..−2 verde, −1..+1 amarelo, +2..+3 laranja,
  ≥ +4 vermelho). Elite: estrela/moldura prateada; boss: dourada dupla +
  nome maior. Visível se ferido, a ≤ 180 px, com mouse em cima, ou sempre
  (boss). Alvo da mira travada (grupo `target_locked`) fica sempre
  visível, com moldura laranja na barra e setas ao lado do nome
  (`is_locked()`).
- **`Minimap`** (`scenes/ui/minimap.gd`) — fundo gerado do `TileMapLayer`
  no grupo `minimap_ground` (1 px por tile; a **cor média** do tile via [`MapRender`](mundo.md#maprender-minimapa-e-mapa-múndi), com
  fallback para a cor pela custom data `name` do TileSet; cache por mapa).
  Pontos: player, NPCs (`npc`), inimigos (`enemy`, cor por rank), saídas
  (`map_exit`) e marcadores de quest. Modos MINI → BIG → HIDDEN
  (`toggle_minimap`); no BIG, névoa do `MapFog`. `big_rect`
  (Rect2 em coordenadas da tela do HUD) define onde fica o modo BIG; o HUD
  calcula (`compute_big_map_rect`) o maior retângulo no meio da tela que
  não encosta em nada de `HUD.reserved_rects()` e recalcula quando a
  janela ou algum elemento muda de tamanho. Vazio = `BIG_SIZE` centralizado.
- **`WorldMap`** (`scenes/ui/world_map.gd/.tscn`, instanciado no
  `hud.tscn`) — mapa-múndi (ação `world_map`). É a aba `map` do [CharacterMenu](interface.md#menu-de-personagem);
  zoom do controle no analógico direito (`STICK_ZOOM_PER_SEC`).
  Ver [MapRender, minimapa e mapa-múndi](mundo.md#maprender-minimapa-e-mapa-múndi).
- **`Crosshair`** (`scenes/ui/crosshair.gd`) — `process_mode = ALWAYS`:
  com o jogo rodando esconde o cursor do sistema e desenha a mira; com a
  árvore **pausada** (qualquer painel via `UIPause`, mapa-múndi) some e
  devolve o cursor (`Input.MOUSE_MODE_VISIBLE`) para clicar na UI. Com mira travada fica em cima do alvo, maior e
  laranja.
- **`QuestTarget`** (`scenes/ui/quest_target.gd`) — resolve para onde aponta
  o marcador de cada quest ativa: `completable` → NPC `giver_npc_id`;
  `talk` → NPC alvo; `kill` → spawner mais próximo do mob (ou mob vivo);
  `collect` → item no chão ou spawner de mob que dropa o item; alvo em
  outro mapa (`marker_map`) → `MapExit` cujo `target_map` leva até lá; alvo
  inexistente fora da cidade → saída para `overworld` (`HOME_MAP`).
- **HUD** (`scenes/ui/hud.gd`) — tracker (cor de cada quest = cor do
  marcador), toast, barra do chefe (`_update_boss_bar`), alterna o minimapa.
  - `HPOrb` / `ManaOrb` (`scenes/ui/hud_orb.gd`): desenham 3 texturas
    (`orb_back`, `orb_fill_hp`/`orb_fill_mana`, `orb_frame`, geradas por
    `tools/build_ui_textures.py` → `hud_v8()`); o líquido é recortado de
    cima conforme `set_values(cur, max, texto)`. Arco opcional
    (`arc_side`, `set_arc`) — o orbe de vida usa para o **vigor**. Número
    pequeno no orbe; texto completo no `tooltip_text`.
  - `XPLine` (`scenes/ui/hud_xp_line.gd`): linha fina na base,
    desenhada em código; a área de mouse é um pouco mais alta para o
    tooltip.
  - `LevelBadge` (número do nível), `Gold` (moeda `hud_coin` + número).
  - **Level-up sem janela**: ouve `EventBus.player_leveled_up` →
    `LevelBanner` ("Nível N" + os pontos ganhos, tween que some
    em ~3 s, não pausa) e `_refresh_talent_seal` com `call_deferred` (o
    PerkSystem pode ainda não ter somado o ponto, depende da ordem dos
    ouvintes). `TalentSeal` (TextureButton `talent_seal`) aparece com
    `PerkSystem.points > 0`, pulsa em `_process` e chama `open_talents()`
    → `CharacterMenu.open_tab("talents")` (fallback:
    `perk_tree_requested`). Ouve também `PerkSystem.points_changed` e
    `class_applied`.
  - `reserved_rects()` / `compute_big_map_rect()` / `relayout_big_map()`:
    ver Minimap acima.
  - `_style_tooltips()`: copia `TooltipPanel`/`TooltipLabel` do tema
    principal para o tema do HUD (que não tinha tooltip).
  - Os orbes e a `XPLine` têm `mouse_filter = IGNORE`: clicar em cima deles ataca. O resumo dos
    números fica no tooltip do `LevelBadge`.

## Mundo

- **`GameMap`** (`scripts/world/game_map.gd`) — raiz de cada mapa:
  `map_id`, `display_name` (toast na troca), `is_dungeon`.
  `get_ground()`, `get_world_rect()` (limites da câmera),
  `get_spawn_point(name)`.
- **`MapExit`** (`scripts/world/map_exit.gd`) — `Area2D` (layer
  Interactable, mask Player), grupos `map_exit` e `interactable`.
  `target_map`, `target_spawn`, `prompt`, `auto_trigger`, `stairs_style`
  (`down`/`up`/`none` — desenha a escada por código), `area_size`. Com o
  player dentro mostra o prompt; `interact()` → `activate()` →
  `WorldManager.change_map`.
- **`SafeZone`** (`scripts/world/safe_zone.gd`) — retângulo sem física
  (`size`, centro = posição), grupo `safe_zone`; `contains(point)`.
- **`EnemySpawner`** (`scripts/world/enemy_spawner.gd`) — mantém 1 mob
  vivo. `respawn_delay < 0` = automático pelo rank/level (normal 20 a
  40 s; elite 60 s; boss 600 s). Em masmorra, `DUNGEON_RESPAWN` (dois dias do
  jogo) para todos, chefe incluído, e nunca com o player dentro. O prazo conta da morte e
  fica em `WorldManager.pending_respawns` (chave `mapa:mob@x,y`, relógio
  `play_time`), por isso vale entre mapas e vai no save. Ao renascer, o mob
  aparece a pelo menos `RESPAWN_CLEARANCE` células do player ou espera.
  `availability()` informa `alive`/`ready`/`waiting` sem instanciar nada. **Leash**: se
  o mob passar de `leash_range` (360 px) do spawner ou entrar numa
  `SafeZone`, o spawner desliga a física dele e chama `Enemy.return_tick`
  todo frame, que anda **pela grade** até o tile do spawner (para ao lado
  se o tile de casa estiver ocupado) e cura. Se não chegar a tempo
  (`max(4 s, distância ÷ velocidade de volta × 1,8)`), teleporta para o
  tile livre mais perto de casa. O spawner se centraliza no tile
  (`Grid.snap`) e o mob nasce já no centro (ou no tile livre mais
  próximo). Pendura `BossBehavior` se o mob tiver bloco `boss`. Chefe
  morto → `WorldManager.register_boss_kill`.
- **`BossBehavior`** (`scripts/world/boss_behavior.gd`) — nó filho do chefe.
  Fúria (`enrage_below`, `enrage_speed_mult`, `enrage_cooldown_mult`) e
  invocação (`summon`: `mob_id`, `count`, `interval`, `max_alive`, `range`).
  Só mexe em propriedades públicas do Enemy; não altera a IA. Cada
  lacaio nasce num **tile livre** em volta do chefe (anéis de raio 1 e 2) e
  o tile já é reservado antes do `add_child` (senão dois lacaios
  disputariam o mesmo); efeitos `boss_enrage` e `boss_summon`.
- **`Chest`** (`scripts/world/chest.gd`) — `chest_id`, grupos `chest` e
  `interactable`. `open()` dá os itens de `WorldManager.get_chest_items`
  (o que não cabe cai no chão), marca como aberto e emite `chest_opened`.
  Sprite = tile "chest" do atlas (escurece quando vazio).

## UI de sistemas

- **`LootPanel`** (`scenes/ui/loot_panel.*`) — abre em `loot_requested`,
  pausa; "Pegar" por item, "Pegar tudo", "Fechar" (B/Esc/E). Painel de
  detalhes ao lado e foco preservado ao pegar (`UIFocus.remember/restore`).

- **`PerkTree`** (`scenes/ui/perk_tree.*`) — aba da roda (P/Start).
  A roda é o controle `skill_wheel.gd`; em volta ficam painel de detalhes, caminho, busca e barra de
  magias no rodapé (trocar slots / colocar magia conhecida). É a aba
  `talents` do CharacterMenu; botão "Ataque: …" abre o AttackPicker;
  `tab_cancel()` sai do modo "escolher slot".
- **`AttackPicker`** (`scenes/ui/attack_picker.gd`, sem `.tscn`) —
  CanvasLayer (layer 12) criado pelo player em `_spawn_ui`, grupo
  `attack_picker`. `open_picker()` lista `SpellCaster.primary_options()`;
  escolher = `set_primary` + toast. Pausa via UIPause e pode abrir por
  cima do menu (devolve o foco ao fechar). Quem abre: clique no
  `PrimarySlot` da `SpellBar` e o botão da PerkTree.
- **`SpellBar`** (`scenes/ui/spell_bar.gd`) — barra de magias do HUD. O 1º filho é sempre o `PrimarySlot` (ataque padrão, moldura dourada,
  legenda `[Clique · RT]`, clique abre o AttackPicker), seguido dos 5
  slots do `loadout`. Só aparece com o personagem criado.
- **`UIFocus`** (`scenes/ui/ui_focus.gd`) — helpers de foco para gamepad
  (`focus_first`, `find_first`, `focus_index`, `grab_deferred`,
  `is_joypad`, `remember`/`restore`; ver [Interface](interface.md)). O estilo dos painéis
  vem do tema global.
