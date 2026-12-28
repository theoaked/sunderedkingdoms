# Magias e talentos

## Magia nova

1. Abra `data/spells.json` e escolha o `type`.

   **Projétil** (`projectile`):
   ```json
   "poison_dart": {
     "name": "Dardo Venenoso",
     "type": "projectile",
     "resource": "stamina",
     "cost": 18,
     "damage": 15,
     "speed": 380,
     "range": 360,
     "cooldown": 1.0,
     "skill_track": "ranged",
     "color": [0.4, 0.9, 0.3],
     "classes": ["paladin"]
   }
   ```
   Opcionais do projétil:
   - `"count": 3` + `"spread_deg": 14` — dispara `count` projéteis em leque,
     separados por `spread_deg` graus (ex.: Tiro Triplo).
   - `"fx": "arrow_shot"` — usa o sprite de outro id
     (`assets/sprites/fx/<fx>.png`) em vez de `fx/<spell_id>.png`.
   - `"slow": { "factor": 0.5, "duration": 2.5 }` — deixa o alvo mais lento
     (0.5 = metade da velocidade) por N segundos.
   - `"bonus_vs": { "skeleton": 2.0 }` — multiplica o dano contra esses `mob_id`.

   **Cura própria** (`self_heal`):
   ```json
   "regen": {
     "name": "Regeneração", "type": "self_heal",
     "resource": "mana", "cost": 30, "amount": 50, "cooldown": 2.0,
     "skill_track": "magic", "color": [0.4, 1.0, 0.6],
     "classes": ["paladin"]
   }
   ```
   A cura final é `amount + poder mágico do equipamento`.

   **Área** (`area`) — por padrão em volta do player:
   ```json
   "thunder_stomp": {
     "name": "Trovão", "type": "area",
     "resource": "stamina", "cost": 30, "damage": 18, "radius": 90,
     "cooldown": 3.0, "skill_track": "melee", "color": [0.8, 0.6, 0.3],
     "slow": { "factor": 0.6, "duration": 1.5 },
     "classes": ["knight"]
   }
   ```
   Com **`"at_aim": true`** + `"range": 260`, o centro da área é o **ponto
   mirado** (cursor, limitado a `range` px; no gamepad, 150 px na direção da
   mira) — ex.: Meteoro e Chuva de Flechas. Acerta todos os mobs a até
   `radius` px (o raio é em px, **não** em tiles: 32 px = 1 tile) e mostra
   o efeito `vfx.area` (sem ele, um anel simples). `slow` é opcional.

   **Buff temporário** (`buff`):
   ```json
   "war_hymn": {
     "name": "Hino de Guerra", "type": "buff",
     "resource": "mana", "cost": 30, "cooldown": 20.0,
     "skill_track": "magic", "color": [1.0, 0.9, 0.5],
     "buff": { "duration": 10.0, "melee_damage_pct": 0.15, "defense": 4 }
   }
   ```
   O bloco `buff` tem `duration` (s) e qualquer chave de modificador
   ([lista na seção de talentos](#efeitos-possíveis-passivos-e-buffs)). Os
   valores somam enquanto o buff dura; um toast "Nome (Ns)" avisa.

2. Campos comuns:
   - `resource`: `mana` ou `stamina`; `cost`; `cooldown` (segundos).
     Talentos de `cost_reduction_pct` reduzem o custo.
   - `skill_track`: `magic`, `ranged` ou `melee`. Define qual skill aumenta o
     dano, qual bônus de equipamento entra (`magic` → poder mágico;
     `ranged` → ataque de arco; `melee` → ataque corpo a corpo), qual
     `<trilha>_damage_pct` dos talentos vale e qual animação toca
     (`ranged`+projétil = atirar, `melee` = golpe, resto = conjurar).
   - `color`: `[r, g, b]` de 0 a 1 — cor do projétil/anel quando não há sprite.
   - `skill`: skill que escala a magia (String; Array = a mais alta; `"weapon"` = a da arma).
   - `classes`: ignorado. Magias antigas ainda têm o campo.
   - `vfx` (opcional, mas recomendado): efeitos visuais por fase, ids de
     `data/vfx.json` — ex.: `"vfx": {"cast": "fire_cast", "trail":
     "fire_trail", "impact": "fire_explosion"}`. Ver [Efeito visual
     novo](#efeito-visual-novo-vfx). Sem `vfx`, a magia funciona igual,
     só com o anel/sprite simples.
   - `gear_scale` (opcional, padrão `1.0`): quanto do bônus do
     equipamento (poder mágico ou ataque da trilha) entra no dano. `0.5` =
     metade. Use em ataques fracos/baratos para não escalarem como as
     magias de verdade (Faísca do Vento usa `0.5`, Flecha Simples `0.6`).
   - `basic` (opcional): `true` = é um **ataque básico** — aparece no
     seletor do [ataque padrão](#ataque-padrão-novo) mesmo sem ser aprendido por talento. Ver abaixo.
   - `requires_weapon` (opcional): lista de tipos de arma
     (`data/weapon_types.json`) que precisam estar na **mão principal** —
     ex.: `"requires_weapon": ["bow"]` em toda magia que dispara flecha.
     Sem a arma a magia fica indisponível: some da barra (o id continua no
     slot e ela volta ao reequipar), do seletor de ataque padrão e de
     "fora da barra"; a tecla só avisa "Precisa de um arco equipado.". Um
     ataque padrão assim vira o Golpe enquanto a arma não volta. Magia
     nova de flecha **tem** de ter o campo — `tools/check_v12_slots.gd`
     reclama de magia com visual de flecha (`fx`/`vfx` com "arrow") sem
     ele. Regra no código: `SpellCaster.weapon_ok` / `is_spell_available`.
3. **Como o jogador ganha a magia** (uma das duas):
   - **Inicial**: em `data/classes.json`, ponha o id em `skill_kits.<skill>.main.spells`. Só vale para partida nova.
   - **Talento ativo**: crie um nó `active` com `"spell": "<spell_id>"` num ramo (ver [Talento](#talento-perk)). É o caminho padrão.
4. (Opcional) arte:
   - sprite do projétil: `assets/sprites/fx/<spell_id>.png` (desenhado
     apontando para a **direita**);
   - ícone da barra: `assets/sprites/spells/<spell_id>.png` (sem ele, a barra
     usa o sprite do `fx`).
5. Teste: F5 → compre o talento (P) → aperte a tecla/botão do slot.

> Dá para pôr magias novas num arquivo próprio em
> `data/spells/<nome>.json` (mesmo formato do `spells.json`; o `SpellDB`
> soma todos). E `"type": "ability"` + `"script":
> "res://scripts/abilities/<nome>.gd"` roda uma lógica própria — ver
> [Habilidade nova com script](#habilidade-nova-com-script-type-ability).

### Ataque padrão novo

O ataque padrão é o que sai no clique esquerdo / `RT`. Qualquer magia que
o jogador conhece pode ser escolhida no seletor; os **ataques básicos**
aparecem mesmo sem talento. Para criar um:

1. Em `data/spells.json`, uma magia comum com `"basic": true` (e, de
   preferência, custo baixo/zero e `gear_scale` < 1):
   ```json
   "stone_throw": {
     "name": "Pedrada",
     "type": "projectile",
     "basic": true,
     "resource": "stamina",
     "cost": 2,
     "damage": 6,
     "gear_scale": 0.4,
     "speed": 360,
     "range": 220,
     "cooldown": 0.5,
     "skill_track": "ranged",
     "color": [0.6, 0.55, 0.5]
   }
   ```
   `"type": "melee"` (o Golpe, `melee_strike`) é especial: não lança nada, o player
   faz o golpe corpo a corpo de sempre (dano/custo de `melee_damage` e `attack_stamina_cost` da base).
2. Para ser o **padrão de um kit**, em `data/classes.json` ponha o id em
   `skill_kits.<skill>.main.primary`. Sem ele vale o `primary_attack` da base (`melee_strike`). Saves antigos sem ataque
   escolhido pegam esse padrão; saves que já escolheram outro mantêm.
3. Ícone da barra: `assets/sprites/spells/<id>.png` (alguns básicos são desenhados por `tools/build_icons_v8.py`). Efeitos: `vfx` como
   qualquer magia.
4. Teste: F5, clique no 1º slot (dourado) da barra → escolha → segure o
   clique. Rode o `check_controls_v8.gd`.

## Efeito visual novo (VFX)

Os efeitos ficam em `data/vfx.json` (biblioteca) e as magias apontam para
eles pelo campo `vfx` do `data/spells.json`. É só visual: errar aqui
nunca muda dano nem quebra o jogo (id inexistente = nada aparece).

### 1. Reaproveitar um efeito que já existe

O jeito mais rápido. Na magia, preencha as fases que fazem sentido:

| Fase | Para qual `type` | Quando aparece |
|---|---|---|
| `cast` | todas | no conjurador, ao lançar |
| `trail` | `projectile` | rastro que segue o projétil |
| `impact` | `projectile` | onde o projétil acerta (ou bate na parede) |
| `area` | `area` | no centro da área (recebe o `radius` da magia) |
| `self` | `self_heal` | no conjurador, depois da cura |
| `aura` | `buff` | presa ao conjurador **enquanto o buff durar** |
| `status` | com `slow` | presa em cada alvo lento, pela duração do `slow` |

```json
"poison_dart": {
  ...
  "vfx": {"cast": "bow_cast", "trail": "arrow_trail", "impact": "arrow_impact"}
}
```

Ids prontos (veja `data/vfx.json`): conjuração `arcane_cast`, `fire_cast`,
`ice_cast`, `holy_cast`, `heal_cast`, `great_heal_cast`, `bow_cast`,
`battle_cry_cast`, `iron_skin_cast`; rastros `arcane_trail`, `fire_trail`,
`ice_trail`, `holy_trail`, `arrow_trail`, `dark_trail`; impactos
`arcane_impact`, `fire_explosion`, `fire_explosion_small`, `ice_shatter`,
`holy_impact`, `arrow_impact`, `dark_impact`; áreas `whirlwind`,
`frost_nova`, `ground_slam`, `meteor`, `arrow_rain`; cura `heal_glow`,
`great_heal_glow`; auras `battle_cry_aura`, `iron_skin_aura`,
`arcane_shield_aura`, `blessing_aura`; status `frost_slow`, `daze`.

### 2. Criar um efeito novo

Exemplo: um impacto venenoso verde. Em `data/vfx.json` → `effects`,
copie um parecido (ex.: `arcane_impact`) e mude o nome e as cores:

```json
"poison_impact": {
  "parts": [
    {"kind": "flash", "size": 26, "color": [0.4, 1.0, 0.3, 0.6], "time": 0.2},
    {"kind": "particles", "texture": "smoke", "amount": 10, "life": 0.5,
     "speed": [10, 30], "scale": [0.3, 0.5], "color": [0.3, 0.8, 0.2, 0.8]},
    {"kind": "ring", "radius": 12, "from": 0.2, "color": [0.4, 1.0, 0.3, 0.8], "width": 2, "time": 0.3}
  ]
}
```

- **`parts`**: lista de pedaços; cada um tem `kind` e, opcional, `delay`
  (s) para começar depois. O efeito some sozinho quando o último termina.
- **Kinds mais usados**: `flash` (brilho: `size`, `color`, `time`),
  `particles` (partículas — chaves no comentário de `VFX.make_particles`
  em `scripts/vfx/vfx.gd`: `texture`, `amount` até 64, `life`, `speed`
  `[min,max]`, `spread` em graus, `direction` (`"up"`, `"down"`,
  `"param"` = direção da mira, ou `[x,y]`), `gravity`, `scale`, `color`,
  `color_end`, `additive`, `emission` `point/circle/ring/rect`…), `ring`
  (anel que cresce: `radius` ou `radius_mult` × raio da magia, `from`,
  `width`, `fill`, `ellipse`), `sigil` (círculo mágico girando), `shake`
  (`strength` em px, `time`) e `spawn` (`id` de outro efeito, `offset`).
  Os demais (`cracks`, `swirl`, `crystals`, `pillar`, `shadow`, `faller`)
  estão descritos no `_doc` do topo do arquivo.
- **`layer`**: `"top"` (padrão, por cima dos personagens) ou `"ground"`
  (no chão, por baixo deles — use para círculos e marcas). Um efeito
  "top" pode puxar uma parte "ground" com `{"kind": "spawn", "id": ...}`.
- **Efeito de área** escala com a magia usando `radius_mult` (ex.:
  `"radius_mult": 1.0` = exatamente o `radius` da magia).
- **Texturas**: `soft`, `glow`, `ring`, `spark`, `star`, `plus`, `shard`,
  `smoke`, `rock` (`assets/vfx/`, brancas — a cor vem do `color`) ou um
  caminho `res://...png`.
- **Cores** `[r, g, b, a]` de 0 a 1. `"additive": true` deixa brilhante
  (bom para fogo/magia; ruim para fumaça).
- **Aura/status** (preso ao personagem): `"type": "aura"` (ou
  `"status"`) com `color` e blocos opcionais `ring`, `bubble`, `halo`,
  `orbit`, `particles` e `tint` (cor que tinge o personagem). Copie
  `blessing_aura` ou `frost_slow` como base.
- **Rastro**: `"type": "trail"` com as chaves de partículas direto no
  efeito + `glow` opcional (`arcane_trail` de base).
- Depois ligue na magia: `"vfx": {"impact": "poison_impact"}`.
- **Projétil de mob** (sem magia): em `vfx.json` → `projectiles`, use a
  chave do `ranged.fx` do mob: `"poison_spit": {"trail": "...",
  "impact": "poison_impact"}`.

### 3. Testar

1. Valide o JSON ([Validações](../testes.md), passo 4).
2. F5, lance a magia. Erros de digitação no **id** não dão erro nenhum —
   o efeito simplesmente não aparece; confira o nome nos dois arquivos.
3. Ajuste fino: mude números, salve o `.json` e rode F5 de novo (o JSON
   é lido ao iniciar).

> Limites: no máximo 140 efeitos e 40 números ao mesmo tempo; acima
> disso, efeitos novos são ignorados. Efeitos pesados (muitas partículas
> × muitos alvos) podem bater nesse teto em lutas grandes.
>
> Textura de partícula nova: desenhe em `tools/build_vfx_textures.py`
> (ou salve um PNG branco com alfa em `assets/vfx/`), rode
> `python tools/build_vfx_textures.py`, importe no Godot e registre em
> `assets/CREDITS.md`.

## Árvore livre: ramos, habilidades e arquétipos

Não há classe: os talentos ficam em **ramos** (um por
arquétipo) em `data/perks/physical.json` e `data/perks/arcane.json`, e as
habilidades em `data/spells/physical.json` e `data/spells/arcane.json`. O
jogo lê **todos** os `.json` dessas pastas e soma as chaves — dá para
criar um arquivo seu (ex.: `data/perks/meus.json`) sem mexer nos outros.
A receita [Talento (perk)](#talento-perk)
abaixo continua valendo para os campos de cada nó.

### Habilidade nova com script (`"type": "ability"`)

Use quando a mecânica não existe nos tipos prontos (`projectile`, `aoe`,
`buff`, `self_heal`…). Exemplo: "Grito Gélido" que deixa lentos os mobs
em volta.

1. **Script** `scripts/abilities/frost_shout.gd` (GDScript com **tabs**):
   ```gdscript
   extends RefCounted
   ## Grito Gélido: lentidão em volta do conjurador.
   const U := preload("res://scripts/abilities/ability_util.gd")

   static func cast(caster: Node, spell: Dictionary, stats: Stats, _dir: Vector2, _target: Vector2) -> void:
       var origin := (caster as Node2D).global_position
       var radius := float(spell.get("radius", 96.0))
       var dur := float(spell.get("duration", 3.0)) + U.mod(stats, "frost_shout_duration")
       for e in U.enemies_in_radius(caster.get_tree(), origin, radius):
           U.hit(caster, stats, e, U.damage(caster, spell, stats))
           U.slow(e, float(spell.get("slow", 0.5)), dur)
       VFX.spawn("frost_nova", origin)
       U.toast(spell, dur)
   ```
   (no arquivo real, a indentação é com tab). `U.power(stats, spell)` =
   `skill_mult` da skill da magia; `U.mod(stats, "chave")` lê um
   modificador de passivo (0 se não houver). Veja os prontos em
   `scripts/abilities/` antes — quase sempre um deles já faz o que você
   quer só com outros números no JSON (`strike.gd`, `volley.gd`,
   `shout.gd`, `traps.gd`, `summon.gd`, `transmutation.gd`…).
2. **Magia** em `data/spells/physical.json` (ou `arcane.json`):
   ```json
   "frost_shout": {
       "name": "Grito Gélido",
       "description": "Grito que causa 10 de dano e deixa os inimigos em 3 tiles 50% mais lentos por 3 s. Escala com Defesa.",
       "type": "ability",
       "script": "res://scripts/abilities/frost_shout.gd",
       "skill": "defense",
       "skill_track": "melee",
       "resource": "stamina",
       "cost": 25,
       "cooldown": 12,
       "damage": 10,
       "radius": 96,
       "duration": 3,
       "slow": 0.5,
       "vfx": {"cast": "ice_cast"}
   }
   ```
   `skill` = skill que escala (String; Array = a mais alta; `"weapon"` = a
   da arma). `keeps_stealth: true` se não deve quebrar a invisibilidade.
   Ícone: `assets/sprites/spells/<id>.png` (32×32; gere por código como
   `tools/build_icons_v9_t1.py`).
3. **Nó ativo** no ramo (ver abaixo) com `"spell": "frost_shout"`.
4. **Rótulo de efeito**: se um passivo usar uma **chave nova** (aqui
   `frost_shout_duration`), acrescente em `scripts/globals/perk_system.gd`
   → `EFFECT_LABELS` (`"frost_shout_duration": "s de Grito Gélido"`). Se
   for fração sem `_pct` no nome, ponha também em `PERCENT_KEYS`; se for
   liga/desliga, em `FLAG_LABELS`; se reduz algo, em `NEGATIVE_KEYS`.
   **Sem rótulo, a árvore mostra o id cru.** `Stats.get_mod` já aceita
   qualquer chave — não precisa mexer no `stats.gd`.
5. **Teste**: modo de teste ligado, save alternativo, F5, F10 (pontos),
   aba Talentos → busca "Grito" → compre → use na barra contra mobs. Rode
   `check_abilities_v9_t1.gd` / `_t2.gd` e `check_v9_integration.gd` (o
   último falha com qualquer erro de script).

### Área ou efeito no chão (sem script novo)

As 32 áreas da árvore saem de `tools/build_area_skills.py`. Para mudar um
número, um texto ou uma passiva, edite esse arquivo e rode
`python tools/build_perks_v14.py`. Ele reescreve
`data/spells/area_skills.json` e os nós em `data/perks/`. Não edite esses
arquivos à mão: a próxima geração desfaz a mudança.

- `burst(...)` usa `scripts/abilities/area_burst.gd`. O campo `shape` define a
  forma: `circle` (com `waves`), `cone` (`angle`), `line` (`width`) ou
  `scatter` (`count`, `hit_radius`). `at_aim: true` leva o centro à mira.
- `zone(...)` usa `scripts/abilities/ground_zone.gd`: `duration`, `every`
  (segundos entre pulsos) e, se quiser, `follow`, `seek`, `targets`, `slow`,
  `dot`, `heal`, `drain`, `guard`, `restore` e `ramp`. O topo de cada script
  explica os campos.
- `theme` escolhe o desenho. Os 16 temas são funções de
  `tools/build_area_art.py`, que gera o atlas `assets/vfx/area_props.png` e os
  ícones. Tema novo: acrescente a função, o nome em `THEMES` **no fim** e o
  mesmo nome em `scripts/abilities/area_art.gd`.
- Ponha o id em `GameAudio.SPELLS` para escolher o som.

Magias suas em outro JSON também podem usar esses scripts. Uma magia com
`radius` já recebe as passivas de raio; `scripts/abilities/area_mods.gd`
aplica todas elas logo depois do rank, antes de chamar o script.

Rode `check_area_skills.gd` (com `--shots=<pasta>` e janela, uma captura de
cada habilidade) e `sim_balance_v9.gd`, que compara o dano por segundo com o
das áreas antigas da mesma skill.

### Ramo novo na árvore

1. Escolha um id (de preferência o de um arquétipo; ramo sem arquétipo
   também funciona) e crie o bloco num `data/perks/*.json`:
   ```json
   "frost_warden": {
       "branches": ["Guardião Gélido"],
       "skill": "defense",
       "nodes": {
           "fw_cold_skin": {"name": "Pele Fria", "description": "+1 de defesa e +5 HP por rank.",
               "type": "passive", "skill": "defense", "effects": {"defense": 1, "max_hp": 5},
               "max_rank": 3, "cost": 1, "col": 0, "row": 0},
           "fw_frost_shout": {"name": "Grito Gélido", "description": "…",
               "type": "active", "spell": "frost_shout", "skill": "defense",
               "max_rank": 1, "cost": 1, "col": 0, "row": 1,
               "requires": ["fw_cold_skin"], "min_level": 3}
       }
   }
   ```
2. `branches[0]` = nome mostrado na lista; `skill` do ramo = ícone/cor e
   filtro; `skill` de cada nó = "Escala com". `col`/`row` = posição no
   grafo (ramos longos viram 2 colunas sozinhos). `requires` só vale
   dentro do ramo.
3. Teste como acima e rode `check_ui_v9.gd` (árvore, busca, filtro).

### Arquétipo novo

1. Em `data/archetypes.json`, acrescente:
   ```json
   "frost_warden": {"name": "Guardião Gélido",
       "description": "Tanque que congela quem chega perto.",
       "profile": {"defense": 5, "elemental": 3, "heavy": 2},
       "chest_class": "knight"}
   ```
   `profile` = pesos por skill (só a proporção importa: cosseno);
   `chest_class` = variante do baú (`knight`, `mage` ou `paladin`).
2. Ele aparece sozinho na lista **Sugestão** da criação e no cálculo do
   arquétipo (criação e aba Skills). Perfis parecidos demais com um
   existente "roubam" jogadores dele — confira com algumas distribuições.
3. Rode `check_skills_v9.gd` (arquétipo, criação).
4. Kit inicial é por **skill**, não por arquétipo: `data/classes.json` →
   `adventurer.skill_kits.<skill>` (`main`: `weapon`, `primary`, `spells`;
   `extra`: `equipment`, `items`).

### Ajustar as fórmulas das skills

Tudo em `scripts/combat/stats.gd` (constantes comentadas):
`SKILL_DAMAGE_PER_POINT`, `SKILL_DEFENSE_PER_POINT`,
`SKILL_HEAL_PER_POINT`, `SKILL_GROWTH`, `MANA_REGEN_PER_MAGIC_POINT`,
`SKILL_CAP`, `CREATION_POINTS`… Depois rode `tools/sim_balance_v9.gd`
(9 builds contra todos os pools e chefes; alerta se uma build ficar inútil
ou trivial) e `check_skills_v9.gd`.

## Talento (perk)

Os talentos ficam nos **ramos** de `data/perks/*.json` (ver
[Árvore livre](#árvore-livre-ramos-habilidades-e-arquétipos)).

> Os ramos do jogo são gerados por `tools/build_perks_v14.py`. Para mudar um deles, edite o gerador;
> um arquivo seu em `data/perks/` não é tocado.

**Passivo** (bônus permanente):
```json
"k_thick_hide": {
  "name": "Couro Grosso",
  "description": "Aumenta o HP máximo e a defesa.",
  "type": "passive",
  "effects": { "max_hp": 10, "defense": 1 },
  "max_rank": 3, "cost": 1,
  "requires": ["k_toughness"], "min_level": 4,
  "col": 1, "row": 2
}
```

**Ativo** (ensina uma magia de `spells.json`):
```json
"k_thunder_stomp": {
  "name": "Trovão",
  "description": "Golpeia o chão e atordoa os inimigos.",
  "type": "active",
  "spell": "thunder_stomp",
  "max_rank": 1, "cost": 1,
  "requires": ["k_thick_hide"], "min_level": 6,
  "col": 1, "row": 3
}
```

Campos:
- `name`, `description`: texto da árvore/modal.
- `type`: `passive` (soma `effects` × rank) ou `active` (concede `spell`).
  Ativo deve ter `max_rank: 1`.
- `max_rank` (padrão 1): quantas vezes dá pra comprar; cada rank soma os
  `effects` de novo.
- `cost` (padrão 1): pontos por rank. Lembre: o jogador ganha 2 pontos por level (no level 10, 18 pontos no total).
- `requires` (opcional): lista de `perk_id` que precisam ter **rank ≥ 1**.
  Vira uma linha ligando os nós na árvore.
- `min_level` (opcional): level mínimo.
- `col`, `row`: posição na tela.
- `skill`: skill que o nó escala/mostra em "Escala com".
- Qualquer personagem aprende qualquer magia.

### Efeitos possíveis (passivos e buffs)

| Chave | Exemplo | Efeito |
|---|---|---|
| `melee_damage_pct` | `0.05` | +5% de dano corpo a corpo (golpe e magias `melee`) |
| `ranged_damage_pct` | `0.05` | +5% de dano à distância |
| `magic_damage_pct` | `0.05` | +5% de dano mágico |
| `crit_chance` | `0.04` | 4% de chance de crítico (×1,5) em qualquer dano do player |
| `defense` | `2` | +2 de defesa |
| `max_hp` / `max_mana` / `max_stamina` | `20` | +20 no máximo (o atual sobe junto) |
| `hp_regen` / `mana_regen` / `stamina_regen` | `1.0` | +1 por segundo |
| `cost_reduction_pct` | `0.1` | −10% no custo de magias e do golpe (teto: −60% somando tudo) |
| `move_speed_pct` | `0.05` | +5% de velocidade de movimento |
| `area_radius_pct` | `0.05` | +5% de raio em toda habilidade em área (teto +60%) |
| `zone_duration_pct` | `0.1` | +10% de tempo dos efeitos no chão, selos e estrepes (teto +75%) |
| `zone_power_pct` | `0.06` | +6% de dano e cura dos efeitos no chão e selos (teto +60%) |
| `zone_rate_pct` | `0.05` | pulsos 5% mais rápidos, no mesmo tempo total (teto +40%) |

Os ramos usam também chaves próprias (`stealth_duration`,
`summon_limit`, `curse_power`, `self_resurrect`…; lista com o texto de
cada uma em `PerkSystem.EFFECT_LABELS`/`FLAG_LABELS`). `Stats.get_mod(key)` aceita **qualquer** chave: para um efeito novo, leia-o
com `stats.get_mod("chave")` (ou `U.mod(stats, "chave")` numa habilidade)
onde fizer sentido e **dê um rótulo** em `PerkSystem.EFFECT_LABELS` (e
`PERCENT_KEYS`/`FLAG_LABELS`/`NEGATIVE_KEYS` se for o caso) — sem rótulo
ela aparece crua no texto da árvore.

Teste: com o [modo de teste](../ambiente.md#modo-de-teste), F5, suba de level
ou abra a árvore com `P`, compre e confira o efeito/toast.

## Ajustar a base do personagem e os kits

**Não há classes**: `data/classes.json` tem só a base
`adventurer` — `stats` (`max_hp`, `max_mana`, `max_stamina`,
`mana_regen_per_sec`, `stamina_regen_per_sec`), `stats_per_level`,
`melee_damage`, `attack_stamina_cost`, `loadout` (5 posições),
`primary_attack` (padrão do [ataque padrão](#ataque-padrão-novo)),
`known_spells`, `starting_inventory` — e os **kits por skill**
(`skill_kits.<skill>`: `main` = `weapon`, `primary`, `spells`; `extra` =
`equipment` `{slot: item_id}` e `items`). A skill mais alta da criação dá
`main` + `extra`; a segunda só `extra`.

- "Classe nova" = [arquétipo novo](#arquétipo-novo) (só nome e
  perfil) + [ramo novo](#ramo-novo-na-árvore) (as habilidades).
- A aparência do player continua em `data/appearance.json` → `classes`
  (a entrada `knight` é o boneco de todos).
- Rode `check_skills_v9.gd` ao mexer aqui.
