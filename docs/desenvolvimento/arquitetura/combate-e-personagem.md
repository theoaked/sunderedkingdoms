# Combate e personagem

## Personagem sem classe

### Skills no `Stats` (`scripts/combat/stats.gd`)

- `SKILL_IDS` (ordem canônica: UI, perfis, save), `SKILL_INFO` (nome,
  `track` compatível com os `<track>_damage_pct` antigos, descrição),
  `MAGIC_SKILLS`/`PHYSICAL_SKILLS`, `SKILL_CAP = 100`,
  `CREATION_POINTS = 10`, `CREATION_MAX_PER_SKILL = 5`,
  `SKILL_POINTS_PER_LEVEL = 1`.
- API: `get_skill(id)`, `skill_mult(id)` (1 + 5%/pt), `defense_mult()`
  (2%/pt), `heal_mult(id)` (2,5%/pt), `skill_cap()`, `skill_points`,
  `spend_skill_point(id)`, `set_skills(values, free_points)`,
  `get_archetype()`, `resolve_skill(...)`; sinal `skills_changed`.
- Constantes de balanceamento (todas comentadas no arquivo):
  `SKILL_GROWTH` (vida/mana/vigor por ponto), `MANA_REGEN_PER_MAGIC_POINT`
  0,15 (teto 8), `STAMINA_REGEN_PER_PHYSICAL_POINT` 0,8 (teto 24),
  `SKILL_CRIT`/`SKILL_SPEED` com tetos. Para rebalancear, mude aqui e rode
  `tools/sim_balance_v9.gd`.
- **Itens**: `items.json` → `equip.skill` nas armas; `Equipment.weapon_skill()`
  devolve a skill da arma (`unarmed` sem arma). Nenhum item ou magia é preso a uma classe.
- **Magias**: campo `skill` — String, Array (usa a mais alta do player) ou
  `"weapon"` (a da arma). `skill_track` continua para os modificadores
  `<track>_damage_pct`.

### Arquétipos

`data/archetypes.json` (16): `name`, `description`, `profile` (pesos por
skill) e `chest_class`. `PlayerClassDB.closest_archetype(skills)` =
similaridade de cosseno entre o vetor de pontos e cada `profile`;
`GameState.set_archetype` guarda o id em `GameState.player_class` (nome
herdado). Mostrado na criação, na aba Skills (`SkillUI` lê `get_archetype()`
ou calcula o cosseno sozinho) e recalculado a cada mudança de skill.
Único efeito em jogo: `chest.gd` → `PlayerClassDB.chest_class`.

### Migração do save com classe (`scripts/globals/save_system.gd`)

`_migrate_v4` roda para saves ≤ 3: a classe antiga
vira pontos (`LEGACY_CLASS_SKILLS`), soma 1 ponto de skill **livre** por
nível já ganho, zera os ranks da árvore (pontos = nível − 1; as magias de
talento saem da barra pelo `sanitize_loadout`) e descarta o skill-up
antigo. `class` fica com o id antigo (também é um arquétipo; o load
recalcula). Consequência conhecida: o personagem migrado começa com a vida
das skills fixas até gastar os pontos livres.

## Roda de talentos e habilidades

### Dados

- `PerkSystem` lê `data/perks/wheel.json`, gerado por `tools/build_skill_wheel.py`. `SpellDB` lê
  `data/spells.json` **e** todos os `data/spells/*.json` (chaves somadas).
- `wheel.json`: `{nodes, links, rings, classes, labels}`. Um nó:
  `{name, kind: start|small|notable|active|keystone, type: active|passive, ring, area, pos, cost, origins,
  skill?, spell?, max_rank?, rank_scaling?, cooldown_perks?, traits?, effects?, price?, icon?}`.
- `links` são pares de nós sem direção. Comprar pede um vizinho já comprado e o anel aberto
  (`rings[].points` = total gasto na roda). Origem (`start`) não compra nem serve de passagem, salvo com
  `key_origin`.
- **Rótulos pt-BR dos efeitos** (`PerkSystem.describe_effects`):
  `EFFECT_LABELS` (chave → texto), `PERCENT_KEYS` (frações sem `_pct` no
  nome mostradas em %), `NEGATIVE_KEYS` (sinal de menos) e `FLAG_LABELS`
  (liga/desliga, só texto). **Toda chave nova de `effects` precisa de
  rótulo** — sem ele o jogador lê o id cru ("summon limit").
- `Stats.get_mod(key)` aceita qualquer chave: passivo novo não mexe no
  `stats.gd`. Buff temporário: `add_timed_modifier`.

### Tipo de magia `"ability"`

`SpellCaster._cast_ability`: magia com `"type": "ability"` e `"script":
"res://scripts/abilities/<x>.gd"`; o script expõe
`static func cast(caster, spell, stats, dir, target)` (target = ponto
mirado, já com a mira travada). Flag `keeps_stealth: true` = lançar não
quebra a invisibilidade.

- **Áreas**: `area_burst.gd` (formas instantâneas) e `ground_zone.gd` (nó no
  mapa atual, grupo `ground_zone`; some na morte do dono e na troca de mapa).
  `area_art.gd` desenha as duas. `area_mods.gd` aplica as passivas de raio,
  duração, força e ritmo na cópia da magia devolvida por
  `PerkSystem.ranked_spell`; por isso valem para qualquer script que leia
  `radius`, `pulses`, `lifetime` ou `duration` de uma zona.

- **Técnicas físicas** (`ability_util.gd`: `power`, `mod`, `damage`, `enemies_in_*`,
  `front_cells`, `stun`/`slow`/`bleed`, `set_flag`, `move_to_cell`…):
  `invisibility.gd` (meta `v9_invisible`; hook no `Enemy._think` tira o
  aggro), `weapon_enchant.gd` (7 elementos, inclusive `blood`; entra no
  `item_effects.gd` junto dos efeitos dos itens), `traps.gd`,
  `movement.gd` (investida/rolamento/salto/piscar/passo sombrio na
  grade), `strike.gd` (frontal, giro, rajada, martelo, executor, pelas
  costas — meta `v9_backstab` —, sangramento, furto), `volley.gd`
  (disparo múltiplo/chuva), `shout.gd` (gritos, provocação — meta
  `v9_taunted`: o mob persegue fora do aggro —, auras, posturas),
  `counter.gd` (contra-ataque/aparar), `ability_effects.gd`.
- **Técnicas mágicas** (`arcane_util.gd`): `summon.gd` + `scripts/allies/ally.gd`
  (aliados com IA na grade, layer 7 "Ally"; `MAX_ALLIES = 4` no total;
  hooks: `enemy.gd` escolhe entre player e aliados, `projectile.gd` hostil
  acerta aliados), `transmutation.gd` (`CharacterVisual.morph/unmorph`:
  tint/escala ou sheet do mob alvo no Mimetismo), `portal.gd` +
  `scenes/ui/portal_picker.gd` + `portal_gate.gd` (portal de volta),
  `curse.gd`, `heal_area.gd`, `chain.gd`, `drain.gd`, `arcane_strike.gd`,
  `arcane_hooks.gd` (anexado ao player: escudo de mana, esquiva,
  ressurreição, mana/vida por abate, explosão em cadeia).
- Efeitos em `data/vfx.json`; ícones por
  `tools/build_icons_v9_t1.py` / `build_icons_v9_t2.py`.

### Interface

- `scenes/ui/skill_wheel.gd` desenha a roda (pan, zoom, foco por D-pad) e `scenes/ui/perk_tree.gd` é a aba em
  volta dela: detalhes, caminho, compra, busca, filtro e barra de magias.
- `scenes/ui/skills_tab.gd` (aba Skills) e `scenes/ui/skill_ui.gd`
  (`SkillUI`: nomes/cores/ícones das skills, leitura defensiva da API do
  `Stats`, arquétipo).
- `player.get_locked_target` usa `is_instance_valid` (alvo liberado sem
  morrer comparava igual a null e quebrava a crosshair).

## Fluxo de criação de personagem

1. `start_menu.tscn` abre `main.tscn` com o espaço de save escolhido. `main.gd::_ready` chama
   `WorldManager.attach_initial_map()` (deferred) e depois carrega o save ou, em partida nova, abre
   `class_select.tscn` (o nome é antigo: a tela é a **criação por pontos**).
2. `class_select.gd`: aparência + 10 pontos nas skills (máx. 5) +
   "Sugestão" (`PlayerClassDB.archetype_profile(id)`) → resultado ao vivo
   (`PlayerClassDB.closest_archetype`, cosseno) → "Começar aventura" emite
   `character_created(skills)` (e, por compatibilidade, `class_chosen`).
3. `main.gd::_on_character_created` → `Player.start_new_character(skills)`:
   aplica a base `adventurer` de `classes.json`, `Stats.set_skills`,
   `GameState.set_archetype` (`player_class` = arquétipo, informativo),
   `PerkSystem.reset_state()` e o **kit** (`skill_kits`: a skill mais alta
   dá `main` + `extra`, a segunda só `extra`). O prólogo passa antes da criação; depois dela vem a missão de abertura (bloco `start` do
   `world_layout.json`).
4. `PlayerClassDB` (autoload) lê `data/classes.json` (só a base) e
   `data/archetypes.json` (16 perfis: `name`, `description`, `profile`,
   `chest_class`). `chest_class(arquétipo)` decide a variante
   knight/mage/paladin do baú (`chest.gd`).

## Fluxo de level-up → talento

1. `Stats.add_xp` → `leveled_up(lv)` (uma vez por level) → Player relaya
   `EventBus.player_leveled_up`.
2. Ouvintes: `PerkSystem._on_player_leveled_up` → `points += POINTS_PER_LEVEL` (2);
   `Stats` soma `skill_points += SKILL_POINTS_PER_LEVEL` e emite
   `skills_changed`; e o **HUD** → faixa "Nível N" + selo de pontos
   (`TalentSeal`, deferred; número = talentos, bolinha azul = skills;
   só skills → abre a aba Skills). O
   jogo **não pausa** e nenhuma janela abre.
3. Clique no selo / `P` / Start → `CharacterMenu` na aba `talents`
   (`PerkTree`).
4. Comprar → `PerkSystem.buy(id)` → `apply_to_player()` (passivos →
   `Stats.set_modifiers`) e, se ativo, `SpellCaster.learn_spell`. Barra
   cheia → `spell_needs_slot` → a `PerkTree` abre em modo "escolher slot" e
   usa `SpellCaster.set_slot`.
5. Os pontos ficam guardados até serem gastos (o selo some com 0).
6. **Reset** (Mestre Arcano, ação `reset_perks`): `reset_with_gold()` →
   cobra ouro → `reset_tree()` devolve `spent_points()`, limpa ranks e volta a
   barra ao loadout base. A aba Talentos tem o mesmo reset (confirmação
   dupla).

## Fluxo de combate e magias

1. `attack` (segurado) → `Player._primary_attack()`: se o ataque
   padrão é `melee` (Golpe) → `_try_attack()` respeitando o cooldown; senão
   `SpellCaster.cast_primary()` (segue como o passo 2). Ignora se o
   mouse está sobre UI. `_try_attack()`: Gasta stamina × `cost_multiplier`, toca `MeleeFX` e
   `Visual.play_attack(mira)`, e acerta cada `enemy` cujo tile está
   em `melee_cells(mira)`. O acerto
   passa por `ItemEffects.deal_hit(player, alvo, dano)` em vez de
   `Stats.take_damage` direto (ver [Efeitos de
   itens](#efeitos-de-itens-itemeffects)); o arco do `MeleeFX` pega a
   cor do elemento (`ItemEffects.attack_color`).
2. `cast_N` → `SpellCaster.cast(N−1)`: valida slot/cooldown/recurso, registra
   skill, despacha por `type`:
   - `projectile`: `count` projéteis espalhados em `spread_deg`, sprite `fx`
     (ou o id da magia), `slow`, `bonus_vs`;
   - `self_heal`: `heal(amount + magic_power)`;
   - `area`: centro no player ou, com `at_aim`, no ponto mirado (até
     `range`); dano em todos os `enemy` a ≤ `radius` + `slow` opcional + `AreaFX`
     (crítico sorteado e marcado **por alvo** e dano via
     `ItemEffects.deal_hit`, então lendários valem nas magias de área);
   - `buff`: `Stats.add_timed_modifier(buff sem duration, duration)` + toast.
3. Anima o `Visual` com a direção da mira, `VFX.spawn(vfx.cast)` no
   conjurador e emite `spell_cast`. Os outros efeitos (rastro, impacto,
   área, aura, status) estão em [Efeitos visuais](visual.md#efeitos-visuais).
4. Todo `take_damage`/`heal` vira número flutuante sozinho (VFX observa os
   `Stats`).

## Fórmulas de combate

| O quê | Fórmula | Onde |
|---|---|---|
| Golpe melee do player | `compute_damage(melee_damage (16, adventurer) + Equipment.get_attack("melee"), "melee", crit, skill_da_arma)` (sem arma = `unarmed`) | `player.gd::_try_attack` |
| `compute_damage(base, track, crit, skill)` | `round(base × (skill_mult(skill) + mod[track_damage_pct] + mod[skill_damage_pct]) × (1,5 se crítico))`: os bônus **somam**. Sem `skill` explícita, a skill não entra (habilidades multiplicam por fora) | `Stats.compute_damage` |
| `skill_mult(id)` | `1 + pontos × 0,05` (teto 100 pontos = ×6) | `Stats.skill_mult` |
| Defesa da skill | defesa do equipamento × `1 + pontos(defense) × 0,02` | `Stats.defense_mult` / `get_total_defense` |
| Cura | `(amount + magic_power) × heal_mult(skill)`; `heal_mult = 1 + pontos × 0,025` | `SpellCaster._cast_self_heal`, `heal_area.gd` |
| Dano de magia | `compute_damage(damage + bônus, trilha, crit, skill)`; bônus = `magic_power` (trilha `magic`) ou `get_attack(trilha)`; `skill` = campo da magia (String; Array = a mais alta; `"weapon"` = a da arma) | `SpellCaster._spell_damage` / `_spell_skill` |
| Habilidade `ability` | `ability_util.damage(...)`: base (+ arma) × `power(stats, spell)` (= `skill_mult` da skill da magia) × modificadores próprios | `scripts/abilities/ability_util.gd` |
| Atributos por skill | `max_hp = base + (nível − 1) × por_nível + Σ pontos × SKILL_GROWTH[id].hp (+ mods)`; idem mana/vigor | `Stats._recompute_max_stats` |
| Regeneração por skill | mana `+0,15/s` por ponto mágico (teto +8); vigor `+0,8/s` por ponto físico (teto +24) | `Stats` |
| Crítico/velocidade por skill | crítico `0,2%/pt` Lâminas + `0,5%/pt` Furtividade (teto 25%); velocidade `0,3%/pt` Furtividade (teto 15%) | `Stats.get_mod` |
| Custo (magia e golpe) | `cost × (1 − min(cost_reduction_pct, 0,6))` | `Stats.cost_multiplier` |
| `bonus_vs` | dano do projétil × multiplicador do `enemy_id` atingido | `Projectile` |
| Defesa | `defense` (equipamento/mob) + `mod[defense]` (perks/buffs); dano = `max(1, dano − floor(defesa × 0,5))` | `Stats.mitigate` |
| Resistência | depois da defesa: `max(1, round(dano × (1 − clamp(mod[damage_reduction_pct], 0, 0,6))))` (`MAX_DAMAGE_REDUCTION`) | `Stats.mitigate` |
| Dano elemental | `dano + round(dano × soma dos pct elementais equipados)` | `ItemEffects.deal_hit` |
| Queimadura/veneno | a cada 1 s: `max(1, round(dps)) + floor(defesa do alvo × 0,5)` (compensa a defesa = ignora armadura) | `ItemEffects.Burn.tick` |
| Level do mob | `f(L) = 1 + 0,04(L−1) + 0,002(L−1)²`; razão = `f(level)/f(base)`; HP/dano/XP × razão, defesa × √razão, velocidade × `clamp(1 + 0,003(level − base), 0,9, 1,15)` | `Enemy.level_ratio` / `_apply_mob_config` |
| Bônus de level no loot | `1 + min(0,05 × max(0, mob − player), 1,5)` | `WorldRegions.level_bonus_mult` |
| Velocidade do player | `speed × (1 + mod[move_speed_pct])` px/s (mín. 10%); ÷ 32 = tiles/s | `Player.get_move_speed` |
| Duração de um passo | `32 ÷ velocidade` (× 1,4 na diagonal) | `GridMover.try_step` |
| Alcance melee | tile mirado + 2 vizinhos (mobs: 8 vizinhos) | `Player.melee_cells`, `Enemy._think` |
| Skills | só sobem por pontos (+1 por nível) | `Stats.spend_skill_point` |
| XP para subir | `level × 100` | `Stats.xp_to_next_level` |
| Máximos | base `adventurer` + crescimento por level + skills (`SKILL_GROWTH`) + `mod[max_*]` | `Stats._recompute_max_stats` |
| Respawn automático | normal `clamp(20 + (level − 1) × 20/59, 20, 40)` (level real do último mob); elite 60; boss 600; qualquer um em masmorra 2880 (dois dias do jogo), só ao entrar de novo | `EnemySpawner.get_respawn_delay` |
| Reset da roda | `max(100, level × 40)` de ouro | `PerkSystem.reset_cost` |

## Travar mira

Tudo em `scenes/player/player.gd` (ação `target_lock`, Tab / L3).

- `cycle_target_lock()`: sem alvo, trava no inimigo de
  `lock_candidates()` mais perto do **ponto de mira livre**
  (`_free_aim_point`: mouse ou 150 px à frente do analógico/movimento);
  com alvo, marca o atual como visitado (`_lock_visited`) e vai para o
  mais perto ainda não visitado; sem nenhum, `release_target_lock()`.
- `lock_candidates()`: grupo `enemy`, vivo (`Stats.is_dead`), até
  `LOCK_RANGE` (320 px = 10 tiles) e **na tela** (`_on_screen`, rect
  visível da viewport).
- `_update_target_lock()` (todo `_physics_process`): solta se o alvo
  morreu/sumiu, passou de `LOCK_BREAK_RANGE` (416 px ≈ 13 tiles) ou saiu
  da tela. `apply_class` e a morte do player também soltam.
- Com alvo, `get_aim_direction()`/`get_aim_point(range)` apontam para ele
  — então ataque padrão, magias (inclusive "no ponto mirado") e golpe vão
  nele sem mudar nada no SpellCaster.
- **Indicadores**: `TargetMarker` (`scripts/combat/target_marker.gd`,
  Node2D filho do inimigo — some junto com ele — com cantoneiras
  pulsando e seta; tamanho pelo `visual_top` do `CharacterVisual` ou pelo
  `body_size` do `mobs.json`); o inimigo entra no grupo `target_locked`
  (a `Nameplate` lê); a `Crosshair` lê `player.get_locked_target()`.
- API: `get_locked_target()`, `cycle_target_lock()`,
  `release_target_lock()`, `lock_candidates()`.

## Efeitos de itens (ItemEffects)

`scripts/combat/item_effects.gd` (`class_name ItemEffects`, só funções
estáticas). O **esquema completo** do campo `effects` está documentado no
topo do arquivo. Resumo:

| Bloco | Faz |
|---|---|
| `{"type": "elemental", "element", "pct"}` | dano extra (% do acerto) + cor do golpe/projétil/número |
| `{"type": "on_hit", "kind": "burn", "element", "chance", "dps", "duration"}` | queimadura/veneno (nó filho `ItemBurn` no alvo; renova; ignora defesa) |
| `{"type": "on_hit", "kind": "slow", "chance", "factor", "duration"}` | lentidão (`apply_slow` do alvo) |
| `{"type": "on_hit", "kind": "lifesteal", "pct"}` | cura o atacante em % do dano causado (com HP cheio não cura) |
| `{"type": "on_hit", "kind": "chain", "chance", "jumps", "pct", "radius"}` | corrente para até `jumps` inimigos vivos no raio, `pct` do dano, sem novos efeitos |
| `{"type": "on_hit", "kind": "crit", "chance"}` | vira o modificador `crit_chance` (passivo) |
| `{"type": "passive", "mods": {...}, "element"?}` | modificadores do `Stats` enquanto equipado (mesmas chaves dos perks + `damage_reduction_pct`); `element` = só a cor |

Elementos (`ELEMENTS`): `fire`, `ice`, `lightning`, `poison`, `holy`,
`shadow` — cada um com nome, cor no mundo, cor na UI, faísca (`hit_*`) e
status (`burn_*`, `frost_slow`, `shock`) em `data/vfx.json`.

**Fluxo de dano com ItemEffects**:

```
melee (player.gd) ─┐
Projectile (player)├─► ItemEffects.deal_hit(atacante, alvo, dano)
SpellCaster (área) ┘      ├─ efeitos = equipped_effects(atacante) (Equipment)
                          ├─ total = dano + dano × pct elemental
                          ├─ VFX.mark_hit_element(alvo, elemento)
                          ├─ alvo.Stats.take_damage(total)  ← defesa/resistência
                          └─ on_hit: burn / slow (não em alvo já morto),
                             lifesteal, chain
```

Projéteis **hostis** continuam com `take_damage` direto. Passivos não
passam por aqui: `LegendaryRegistry` → `ItemEffects.passive_mods(player)`
→ `Stats.set_equip_modifiers(mods)` — um canal **separado** dos perks
(`_perk_mods`, que o `PerkSystem` substitui inteiro); `get_mod` soma perks
+ equipamento + buffs. `damage_reduction_pct` entra no `Stats.mitigate`
depois da defesa, com teto `MAX_DAMAGE_REDUCTION` (0,6).
`ItemEffects.force_procs = true` (testes) faz todo efeito com `chance`
acontecer.

Visual: `MeleeFX` e `Projectile` usam `attack_color(atacante)`;
`item_button.gd` desenha nome e borda laranja; `item_pickup.gd` põe
brilho e faíscas no lendário do chão. Arte por código:
`tools/build_legendaries.py` (ícone = ícone da base com mapa de
gradiente + contorno laranja; camada do paper doll = sheet da base com
troca exata de paleta, paletas em `pixellab_held.LEGENDARY_HELD`, ou
rampa por luminância para armaduras/elmos).

**Testes com `--script` e `class_name`**: num `extends SceneTree` rodado
com `--script`, o arquivo compila **antes** dos autoloads existirem. Por isso as checagens carregam `ItemEffects`, `Stats` e `enemy.gd` com
`load("res://…")` em runtime, em vez de usar o `class_name` direto (que
dá erro de parse por citar autoloads).

## Fluxo de morte → corpo → loot

1. `Stats` do mob zera → `died` → `Enemy._on_died()`.
2. **Rola o loot primeiro** (`roll_loot`: `chance`, `only_during_quest`) —
   precisa ver a quest ainda `active`, porque o próprio abate pode completá-la.
   `_add_region_loot` soma o loot do tier da região
   (`WorldRegions.roll_tier_loot`) e, para chefes, talvez um lendário
   (`roll_legendary`); se cair, chama `mark_legendary_found` **na hora**
   (o lendário já está "fora do sorteio" enquanto espera no corpo). Fora
   de região ou em zona segura não soma nada.
3. Emite `enemy_killed` (XP, quests `kill`, chefe no spawner).
4. Sai do grupo `enemy`, **libera o tile** (corpo no chão não bloqueia),
   desliga colisão, `Visual.play_death()` (o VFX solta `death_puff`); termina
   o passo em andamento e espera `death_finished` (ou 2 s de garantia).
5. `_finish_death`: instancia `Corpse` (`mob_id`, `loot`) **no centro do
   tile lógico** do mob, **no mapa** (pai do mob) → `queue_free` do mob →
   o spawner arma o respawn.
6. Player interage (E/A/clique) → `Corpse.interact()` →
   `EventBus.loot_requested(corpse)` → `LootPanel` (pausa) → `take`/`take_all`
   → ouro na carteira, resto na mochila; o que não cabe fica no corpo.
7. Corpo vazio escurece e some em 10 s; cheio some em 60 s; com lendário
 em **300 s** (`LEGENDARY_LIFETIME`).
8. **Ciclo de vida do lendário**: `mark_found` ao cair no corpo →
   o player pega (`item_picked_up` marca de novo, idempotente) **ou** o
   corpo sai da árvore (tempo, troca de mapa) com o lendário dentro →
   `Corpse._exit_tree` → `LegendaryRegistry.release(id)` → volta ao
   sorteio. O save ignora lendário que ainda está num corpo. Vendido na
   loja continua `found` (não volta).

**Por quê corpos?** Além do estilo Tibia, evitam pegar itens sem querer e saque escondido debaixo de
outras criaturas.

## Andar com o mouse

`ClickMove` (`scripts/player/click_move.gd`, filho do player) só decide; quem anda e ataca
continua sendo o `player.gd`:

- `press(ponto)` escolhe entre inimigo, interactable e chão. `next_dir()` dá a direção do
  próximo passo ao `_grid_move`; `tick()` devolve true quando o ataque padrão deve sair.
- Vale só com `GameOptions.click_move` e o mouse como último dispositivo. WASD, controle,
  teleporte e morte chamam `cancel()`.
- O caminho usa um `AStarGrid2D` do tamanho do trecho (até 40 células), não o do `Grid`: um
  destino impossível no overworld faria a busca varrer o mapa todo.
- O alvo clicado usa a trava de mira (`_set_lock_target`) ao entrar em `LOCK_RANGE`.

## Golpes com aviso e esquiva

- `EnemySwing` (`scripts/enemies/enemy_swing.gd`) existe só na criatura com `swing`; o `MobDB` troca
  o nome do estilo pelo bloco de `data/swings.json`. Enquanto
  `busy()`, o `enemy.gd` não pensa nem anda. No fim da preparação ele chama `swing_hit`, que aplica
  o dano e emite `EventBus.enemy_swung`.
- `GroundWarnings` (`scripts/combat/ground_warnings.gd`) desenha e conta os avisos no chão, para as
  criaturas e para os finais. `time_left(tree, celula)` diz quanto falta para o golpe cair ali.
- `Dodge` (`scripts/player/dodge.gd`, filho do player) usa o `start_dash`. A esquiva é perfeita se,
  ao começar, faltarem até 0,2 s (a duração do rolamento) para o golpe mais próximo contra o jogador. O bônus entra em
  `ItemEffects.deal_hit`, só em golpe direto. Ao começar, chama `shake` nas criaturas: o golpe leve em
  preparação contra o jogador erra.
- A pausa da esquiva perfeita mexe em `Engine.time_scale`. A opção **Tremor e pausa nos golpes**
  (`GameOptions.impact`) desliga a pausa e todo tremor de câmera.
- Magia com `"after_perfect": true` reage à esquiva perfeita: `Dodge` zera a recarga dela, o
  `SpellCaster` tira o custo enquanto `Dodge.ready()` valer e a `SpellBar` acende o slot. O script
  `Player._follow_perfect` troca o golpe padrão corpo a corpo pelo
  contragolpe equipado (`SpellCaster.get_counter`, salvo em `spells.counter`). O script
  `scripts/abilities/pierce.gd` usa isso para atravessar o alvo; `bleed`, `burn` e `mark_back` dizem o
  efeito extra. Uma variante para outra árvore é só dado novo em `data/spells/`.
- `FightLog` (`scripts/combat/fight_log.gd`) só é criado no modo de teste.

## Estados, reações e famílias

- `States` (`scripts/combat/states.gd`, nó filho criado na primeira vez) guarda os seis estados de uma criatura ou do
  jogador. Todo efeito novo entra por `States.apply`; não crie outro nó de queimadura ou veneno.
- `ItemEffects.deal_hit` chama `before` (família, marca e talentos mudam o dano) e `after` (reage e deixa o estado).
  Golpe de criatura no jogador passa por `mob_hit`.
- Elemento vindo só do encantamento da arma: a resistência corta o que ele soma, nunca o golpe inteiro.

## Expedição, altares e nova tentativa

- `DungeonPace` (`scripts/world/dungeon_pace.gd`) prepara a masmorra antes dos spawners e guarda a aposta na flag
  `expedicao`. `Altar` acende por proximidade e abre a escolha.
- A tela de morte chama `DungeonPace.retry`: criaturas em luta voltam para casa com a vida cheia, e as mortas continuam
  mortas.

## Música

- `scripts/audio/music.gd`, filho do `GameAudio`, escolhe entre a faixa do lugar, `combat` e `boss`. A luta começa com
  uma criatura em combate por perto e acaba 5 s depois da última. Só existe com saída de áudio.
- Lugar novo: `PLACES` liga o ambiente à faixa; o que não estiver lá usa `dungeon`.
- As faixas são escritas em notas em `tools/build_music.py`. Origem em `assets/audio/SOURCES.md`.
