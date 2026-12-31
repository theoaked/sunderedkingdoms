# Itens

## Item comum ou poção

1. Abra `data/items.json` e acrescente uma entrada (a chave é o `item_id`):
   ```json
   "elixir": {
     "name": "Elixir",
     "description": "Restaura 100 HP e 40 de mana.",
     "type": "potion",
     "value": 120,
     "stack": true,
     "use_effect": { "heal": 100, "mana": 40 }
   }
   ```
2. Campos:
   - `type`: `currency` (vai pra carteira), `potion`, `misc` (material),
     `quest` (não pode ser vendido), `weapon`/`armor`/`helmet`/`shield`.
   - `value`: base do preço de **venda** (loja paga `value × sell_price_ratio`,
     hoje 50%). Garanta que o preço de **compra** na loja seja maior que
     isso, senão o jogador lucra comprando e revendendo.
   - `stack`: `true` empilha até 99 por slot.
   - `use_effect` (opcional): `heal` (HP), `mana`, `stamina`, `invisible` (segundos;
     usa o efeito de Sumir, `scripts/abilities/invisibility.gd`). Clicar no item
     no inventário aplica e consome 1. (Magias novas vêm só da [roda de talentos](magias-e-talentos.md#talento-perk).)
3. (Opcional) ícone: `assets/sprites/items/elixir.png` (ver
   [Sprite estático](arte.md#adicionar-um-sprite-estático)).
4. Para o jogador conseguir o item: coloque numa loja
   ([NPC com loja](npcs-e-missoes.md#npc-com-loja)), no loot de um mob ([Mob](criaturas.md#mob-novo)),
   num [baú](mundo.md#baú-de-recompensa) ou como recompensa de quest.

## Item equipável

1. Em `data/items.json`, acrescente o bloco `equip`:
   ```json
   "steel_sword": {
     "name": "Espada de Aço",
     "description": "Bem balanceada.",
     "type": "weapon",
     "value": 300,
     "stack": false,
     "equip": { "slot": "weapon", "weapon_type": "sword", "skill": "blades", "attack": 10 }
   }
   ```
2. Campos de `equip`:
   - `slot` (obrigatório): `weapon`, `armor`, `helmet`, `shield` (na tela,
     `shield` é a **mão oposta**: escudo, foco mágico ou faca do dual wield)
     ou, `legs` (calças), `boots` (botas), `gloves` (luvas),
     `shoulders` (ombros) ou `belt` (cinto). Use o mesmo id no `type` do
     item (`"type": "boots"`) — é o que aparece no tooltip ("Botas") e na
     ordenação por tipo. Anéis usam `ring` (cabe um em cada um dos dois espaços). Calças, botas, luvas,
     ombros e cinto escalam com Defesa.
   - `weapon_type` (armas e mão oposta): id de `data/weapon_types.json`
     — `dagger`, `katana`, `sword`, `wand`, `spear`, `axe`, `longsword`,
     `staff`, `greataxe`, `warhammer`, `bow`, `shield`, `heavy_shield` ou
     `focus`. Decide mãos, velocidade e dano por golpe, crítico, alcance,
     atordoar e peso (ver [Tipo de arma novo](#tipo-de-arma-novo)).
     Sem o campo o tipo é deduzido (arco, cajado, espada ou escudo), mas a
     checagem `check_weapons_v11.gd` exige o campo em todo item novo.
   - `skill`: skill que escala o item (sem o campo, a `skill` do tipo).
   - `grants_spells` (focos): lista de ids de magia (`data/spells.json`
     / `data/spells/*.json`) que o item **ensina enquanto equipado** — entram
     nas magias conhecidas, vão para os slots livres da barra ao equipar e
     saem dela ao desequipar.
   - `move_speed_pct` (opcional): peso próprio do item, somado ao do
     tipo (ex.: `-0.03` = anda 3% mais devagar).
   - `attack`: soma no dano corpo a corpo (e nas magias da trilha `melee`).
   - `"ranged": true`: o `attack` passa a contar **só** para a trilha
     `ranged` (Disparo, Tiro Triplo, Flecha Sagrada, Chuva de Flechas) — use em arcos.
   - `defense`: cada 2 pontos reduzem 1 de dano recebido (mínimo 1).
   - `magic_power`: soma no dano e na cura das magias da trilha `magic`.
   - `classes`: ignorado. Itens antigos ainda têm o campo.
   - **Bônus que não são de `equip`** (velocidade das botas, crítico das
     luvas, vida/vigor do cinto…): ponha em `effects` como passivo —
     `"effects": [{"type": "passive", "mods": {"move_speed_pct": 0.04}}]`.
     As chaves são as de [efeitos possíveis](magias-e-talentos.md#efeitos-possíveis-passivos-e-buffs)
     (`move_speed_pct`, `crit_chance`, `max_hp`, `max_stamina`, `max_mana`,
     `hp_regen`…). Entram no Stats enquanto o item está equipado (sem
     acumular ao reequipar), aparecem no tooltip (◆), no resumo da linha da
     mochila e na comparação ▲/▼. **Não** repita `move_speed_pct` no
     `equip` de uma peça de roupa (ali ele é o peso de arma/escudo e
     somaria duas vezes).
3. Use `"stack": false` (equipamento não empilha — a troca de equipamento
   conta com isso).
4. **Aparência no personagem**: gere a camada do item e ligue em
   `data/appearance.json` → `items` → `"pl"` (ver as receitas
   [armadura/elmo](arte.md#armadura-ou-elmo-novo-pixellab) e
   [arma/escudo](arte.md#arma-ou-escudo-novo-pixellab_heldpy)). Sem
   isso o item funciona, só não aparece desenhado no player (o slot mostra
   a roupa padrão: túnica ou cabelo).
5. Coloque à venda (ex.: `blacksmith_shop` em `data/shops.json`), no loot de
   um mob ou num baú.
6. Teste: F5 → compre/pegue → `I` → passe o mouse (ou o foco) no item: o
   painel de detalhes mostra os stats e a comparação "▲/▼" com o que está
   equipado → clique no item → ele vai para o slot, o resumo "Ataque ·
   Distância · Defesa · Poder mágico" muda e o personagem troca de visual.

> Os bônus são lidos do JSON na hora; mudar o `attack` de um item já vale
> para quem está com ele equipado (inclusive em saves antigos).

### Slot de equipamento novo

Os slots ficam em `Equipment.SLOTS` (`scripts/inventory/equipment.gd`).
Para criar mais um (ex.: `cloak`):

1. Acrescente o id **no fim** de `SLOTS` (a ordem é a do save; save antigo
   carrega o slot novo vazio sozinho) e o rótulo em `SLOT_NAMES`.
2. Tudo que soma atributos já itera `SLOTS`: defesa, poder mágico, ataque,
   passivos (`ItemEffects.passive_mods`), magias de foco, LegendaryRegistry
   e o save. Nada mais a mudar ali.
3. UI: posição do botão em `DOLL_SLOTS` (`scenes/ui/inventory_panel.gd`;
   quadro útil 320×344, slot 56×56, rótulo 18 px acima); tipo na
   `TYPE_ORDER` (ordenação) e nome em `ItemDB.TYPE_NAMES`.
4. Boneco: o slot na `EQUIP_ORDER` de `scripts/visual/character_visual.gd`
   (desempate de camadas com o mesmo `z`); a arte vem do campo `pl` do item
   e, com o slot vazio, de `slot_defaults[<slot>]` da classe no
   `data/appearance.json`. O `z` de cada camada fica no manifesto da sheet
   (`assets/chars/<sheet>.json`): base 0, calças 10, botas 11,
   armadura/túnica 12, cabelo 13, elmo 14, cinto 15, luvas 16, ombreiras 17,
   arma/escudo 40 (e −1 atrás do corpo). Item com `pl` próprio tira do
   boneco a roupa padrão daquele slot, mesmo que ela esteja nas `layers`
   base da classe.
5. Itens do slot: `"equip": {"slot": "cloak", ...}` + `"type": "cloak"`.
6. Rode `tools/check_v12_slots.gd` (ajuste a lista de slots dela) e
   `tools/check_paperdoll.gd`.

### Tipo de arma novo

Os tipos ficam em `data/weapon_types.json` (lidos por
`scripts/inventory/weapon_types.gd`, classe `WeaponTypes`). Para criar um
tipo novo (ex.: `rapier`), acrescente em `types`:

```json
"rapier": { "name": "Florete", "slot": "weapon", "hands": 1, "cooldown": 0.48, "dps_mult": 0.95, "crit_chance": 0.1, "skill": "blades", "family": "blades" }
```

- `slot`: `weapon` (mão principal) ou `shield` (mão oposta).
- `hands`: 1 ou 2. Com 2, equipar devolve a mão oposta (e vice-versa).
- `offhand: true`: a arma também vai na mão oposta (dual wield), mas só
  com outra arma `offhand` na principal — hoje só a faca.
- `cooldown`: recarga do golpe (s). `dps_mult`: fator de dano por segundo.
  O **dano por golpe** = (golpe base + `attack`) × `cooldown` ÷
  `reference_cooldown` (0,6) × `dps_mult` — golpe base = `melee_damage` da
  base `adventurer` em `classes.json` (16); golpe lento = golpe maior; o DPS
  fica ≈ (16 + `attack`) ÷ 0,6 × `dps_mult`. Mantenha o `dps_mult` perto do da família
  (±15%; armas de 2 mãos ~+10%) e rode a simulação.
- `crit_chance` / `crit_mult`: crítico só no golpe (somado à chance do
  personagem; `crit_mult` troca o ×1,5 padrão).
- `reach`: tiles em linha à frente (lança = 2). Sem o campo = arco de 3.
- `stun_chance` / `stun_time`: chance de atordoar no golpe e duração.
- `melee: false`: não golpeia (arco — o golpe vira soco).
- `cooldown_mult` (mão oposta): multiplica a recarga do golpe (escudo
  pesado 1,1).
- `mods`: modificadores do Stats enquanto equipado (`move_speed_pct`
  negativo = peso; `damage_reduction_pct` = bloqueio).
- `skill`: skill padrão de itens do tipo sem `skill` própria.
- Rótulo/tooltip saem sozinhos do `name` e dos campos acima.
- **Arte**: a camada na mão vem do `pl` do item no `data/appearance.json`
  (receita a2). Faca na **mão oposta** usa `pl_off` do item ou, sem o
  campo, a sheet `plb_<id>_off` (`LpcAppearance.native_slot_layers`); sem
  nenhuma das duas, a mão oposta fica vazia no desenho.

Depois rode `tools/check_weapons_v11.gd` (dados, ordem faca < espada <
espada longa no golpe e o inverso na velocidade, simulação de DPS sem
alertas, regras de mão, focos, peso, save e UI).

## Descrição e raridade (tier) de item

O texto do tooltip e do painel de detalhes é montado por
`ItemDB.describe` (stats, classes, preço, uso) — você **não** escreve os
números. O que vem do `items.json`:

```json
"steel_sword": {
  "name": "Espada de Aço",
  "description": "Lâmina equilibrada da forja da cidade. Melhor que a de ferro, sem chegar ao machado.",
  "lore": "Dizem que o ferreiro a temperou no rio.",
  "tier": "rare",
  ...
}
```

- `description`: uma ou duas frases **úteis para decidir** (de onde vem,
  para quem serve, com o que comparar). Aparece em itálico no fim.
- `lore` (opcional): frase de sabor, aparece entre aspas depois da
  descrição.
- `rarity`: `common`, `uncommon`, `rare`, `epic` ou `legendary`. Muda
  a **cor do nome** (marrom-escuro, verde, azul, roxo, laranja) e o texto
  "· Raro". Os itens de variedade por bioma usam esse campo. O campo
  antigo `tier` (mesmos valores + `quest`) continua valendo (as katanas usam). **Sem nenhum dos dois**, a raridade sai do `value`: ≤ 50
  comum, ≤ 200 incomum, ≤ 500 raro, acima disso épico; `"type": "quest"` =
  missão.
- `biome` (opcional): `forest`, `plains`, `desert`, `snow` ou
  `cataclysm`. O tooltip mostra "Botas · Raro · Neve".
- **Lendário** **não** usa `tier`: é `"rarity": "legendary"` (ver
  [Item lendário](#item-lendário-efeitos--arte-por-código)), que sempre
  ganha a raridade "Lendário" (laranja `#c25400`).
- Cores e nomes ficam em `TIERS` (`scripts/globals/item_db.gd`). Para uma
  raridade nova, acrescente lá `"<id>": ["Nome", "#rrggbb"]` e use no
  JSON. As cores precisam ser legíveis no pergaminho (escuras).
- A comparação (▲ verde / ▼ vermelho) é automática para todo item com
  `equip`: compara com o item equipado **no mesmo slot**.

Teste: F5 → `I` (ou uma loja) → passe o mouse/foco no item.

## Variedade de itens por bioma

> ⚠️ **Não rode `build_items_v12.py`.** Ele regrava `data/items.json`, lojas, baús e saques como eram na criação e
> apaga itens feitos depois. Item novo: acrescente direto em `data/items.json` ou em um arquivo de `data/items/`,
> com loja, baú ou saque, e gere a arte com `python tools/build_item_variants.py <id>`. O texto abaixo explica os
> campos e a origem dos números dos itens atuais.

Os itens de variedade (armas de todos os tipos, mão oposta, armadura, elmo
calças, botas, luvas, ombros e cinto) saíram de UMA tabela em `tools/build_items_v12.py`.
Cada linha:

```python
I("glacial_greaves", "Grevas Glaciais", "legs:heavy", "snow", 4, "uncommon",
  V("plate_greaves", "GLACIAL", "GLACIAL"),
  "Grevas de placas azul-gelo, com o metal mais claro nas juntas.",
  fx=[P(max_hp=10)])
```

- `kind` = slot:subtipo — `w:<weapon_type>`, `sh:shield|heavy_shield|focus`,
  `armor:heavy|medium|robe`, `helmet:heavy|light|hat`,
  `legs:heavy|light|cloth`, `boots:heavy|light`, `gloves:heavy|light|silk`,
  `shoulders:heavy|light|mantle`, `belt`.
- tier 1–5 (= tier do loot da região) e raridade dão os atributos
  (tabelas `stats()`/`WATK`, com tetos abaixo dos lendários). `fx` soma
  efeitos: `P(**mods)` passivo, `EL(elemento, pct)`, `BURN`, `SLOW`,
  `LEECH`, `CHAIN` (elemental/on_hit só em raro/épico, leves).
- Focos: `skill=` e `grants=[magias]` (magias que existem, não básicas).
- Arte: `V(base, rampa, rampa_do_metal)` = variação por cor da base
  (ícone + camada do boneco); `N("cNN", base_da_camada, ...)` = ícone de
  forma nova do lote PixelLab de 2026-12-23 + camada de uma base parecida.
  As rampas ficam em `R` (uma por material/bioma).
- Distribuição automática: lojas do bioma (forja / geral / magia; comum de
  tier 1–2 também no vilarejo), baús das
  masmorras do bioma (épicos e alguns raros) e loot do tier com `"biome"`
  (só cai em região daquele bioma; peso somado ≤ 3 por bioma e tier).
  Em `data/shops.json`, lojas fora de Bastião podem ter equipamentos
  incomuns e raros. O filtro de `ShopDB` reserva épicos e lendários para loot.

A especificação da arte fica em `tools/item_variants.json`:
`python tools/build_item_variants.py <id>` faz a camada e o ícone de um
item. Depois rode `godot --headless --path . --import` (2×) e
`tools/check_v12_items.gd` (faixas, origem, arte, resumo por slot/bioma).

## Item lendário (efeitos + arte por código)

Lendário = item equipável comum + 3 campos. Ele é **único por save**
(`LegendaryRegistry`) e vem de chefes ou de baús especiais do **bioma** dele.
O personagem pode equipá-lo em qualquer nível.

1. Em `data/items.json` (id começando com `legend_` por convenção):
   ```json
   "legend_ember_fang": {
     "name": "Presa de Brasa",
     "description": "Uma lâmina que nunca esfria. Para cavaleiros.",
     "lore": "Encontrada no ninho de um dragão que ninguém viu.",
     "type": "weapon",
     "rarity": "legendary",
     "biome": "desert",
     "value": 4000,
     "stack": false,
     "equip": { "slot": "weapon", "weapon_type": "sword", "skill": "blades", "attack": 21 },
     "effects": [
       { "type": "elemental", "element": "fire", "pct": 0.25 },
       { "type": "on_hit", "kind": "burn", "element": "fire", "chance": 0.4, "dps": 5, "duration": 3.0 }
     ]
   }
   ```
   - `rarity: "legendary"` — nome/borda laranja, tooltip com efeitos e
     "Único", brilho no chão.
   - `biome`: `forest`, `desert`, `plains`, `snow` ou `cataclysm`. O loot
     de uma região sorteia só os lendários do `loot_biome` dela
     (`ItemDB.legendaries(biome)`). Só chefes de nível 60 ou mais e baús especiais dão lendário; os da Floresta, das
     Planícies e do Deserto entram no sorteio dos chefes desse nível.
   - `effects`: lista de blocos. **O esquema completo está no topo de
     `scripts/combat/item_effects.gd`**:

     | Bloco | Exemplo |
     |---|---|
     | dano elemental extra + cor | `{"type": "elemental", "element": "ice", "pct": 0.25}` |
     | queimadura/veneno (ignora defesa) | `{"type": "on_hit", "kind": "burn", "element": "poison", "chance": 0.35, "dps": 3, "duration": 4}` |
     | lentidão | `{"type": "on_hit", "kind": "slow", "chance": 0.5, "factor": 0.6, "duration": 2}` |
     | roubo de vida | `{"type": "on_hit", "kind": "lifesteal", "pct": 0.05}` |
     | corrente | `{"type": "on_hit", "kind": "chain", "chance": 0.3, "jumps": 2, "pct": 0.5, "radius": 96}` |
     | chance de crítico | `{"type": "on_hit", "kind": "crit", "chance": 0.06}` |
     | passivo | `{"type": "passive", "mods": {"hp_regen": 1.0, "damage_reduction_pct": 0.06}, "element": "holy"}` |

     Elementos: `fire`, `ice`, `lightning`, `poison`, `holy`, `shadow`.
     Chaves de `mods`: as mesmas dos talentos (`hp_regen`, `mana_regen`,
     `stamina_regen`, `move_speed_pct`, `max_hp`, `max_mana`,
     `max_stamina`, `crit_chance`, `melee_damage_pct`,
     `ranged_damage_pct`, `magic_damage_pct`, `defense`,
     `cost_reduction_pct`) + `damage_reduction_pct` (teto total 60%).
     `chance` é de 0 a 1; sem `chance` = sempre.
   - **Equilíbrio**: os lendários atuais ficam acima dos melhores itens
     comuns, e os do cataclismo no topo (ex.: espadas 18 → 28 de ataque).
     O `check_legendaries_v7.gd` confere isso.
2. **Arte por código (0 gerações)**:
   - **Arma ou escudo**: em `tools/pixellab_held.py`, acrescente em
     `LEGENDARY_HELD` a base (uma arma de `WEAPONS`) e os grupos de
     letras da grade com a rampa nova (escuro → claro):
     ```python
     "legend_ember_fang": {"base": "iron_sword", "groups": [
         ("ambwdkp", ["#3a0e08", "#a8340c", "#f07a1a", "#ffc050", "#fff4c8"])]},
     ```
     A mesma arte, só com as cores trocadas (letras fora dos grupos, como a
     empunhadura, ficam iguais à base).
   - **Armadura ou elmo**: não precisa do passo acima; a camada sai de um
     mapa de gradiente na sheet da base (campo `ramp` do passo seguinte).
   - Em `tools/build_legendaries.py`, acrescente em `LEGENDARIES`:
     ```python
     "legend_ember_fang": {"base": "iron_sword", "icon": ["#3a0e04", "#a8340c", "#f07a1a", "#ffc050", "#fff4c8"]},
     ```
     `base` = item cujo ícone/camada é recolorido; `icon` = rampa do
     ícone. Para armadura/elmo acrescente também `"ramp": [6 cores]` (e,
     se quiser, `"keep_dark": 14` — cores mais escuras que isso ficam,
     para manter contorno/sombra).
   - Rode (precisa do Pillow):
     ```powershell
     python tools/build_legendaries.py --preview C:/temp/prev_lendarios
     ```
     Gera `assets/sprites/items/<id>.png` (ícone com contorno laranja),
     `assets/chars/plb_<id>.png` (+ `_back.png` em armas/escudos) e
     `plb_<id>.json`. A pasta do `--preview` recebe prévias ampliadas
     (ícone ao lado da base + um quadro no corpo) — abra e confira. O
     script recusa rodar se algum lendário do `items.json` não tiver
     entrada em `LEGENDARIES`. Rodar de novo dá o mesmo resultado.
   - Em `data/appearance.json` → `items`: `"legend_ember_fang": {"pl":
     ["plb_legend_ember_fang"]}`.
   - `& $godot --headless --path . --import` (2× na primeira vez) para
     gerar os `.import`.
3. Registre a origem no `assets/CREDITS.md` (seção dos lendários).
4. Valide: `check_legendaries_v7.gd` (esquema, ícone, camada, efeitos,
   3 por bioma — se você passar de 3 num bioma, ajuste a checagem) e
   `check_paperdoll.gd` ([Validações](../testes.md)).
5. Use `check_v7_integration.gd` para testar os chefes e `check_progression.gd`
   para validar os baús. Em `data/chests.json`, use `"legendary": true` em
   um baú com `cell` de região hostil de nível mínimo 60 ou superior.
   O jogo escolhe um item ainda disponível ao abrir o baú.

### Efeito condicional de item (`while`, `strike`, `trigger`)

Vale para qualquer equipável, no mesmo campo `effects`. O texto do tooltip
sai dos dados. A lista completa de condições e resultados está no topo de
`scripts/combat/item_triggers.gd`.

| Quero… | Bloco |
|---|---|
| bônus enquanto algo vale | `{"type": "while", "hp_below": 0.5, "mods": {"healing_received_pct": 0.08}}` |
| mudar o próprio golpe | `{"type": "strike", "full_hp": true, "pct": 0.08}` |
| ganhar algo quando algo acontece | `{"type": "trigger", "on": "potion", "do": {"barrier": 28, "time": 4}, "cooldown": 30}` |

Regras que o sistema já garante: peças iguais disparam uma vez, tirar a peça
ou morrer limpa o que estava em curso, a recarga continua, e dano periódico,
corrente e repetição não contam como golpe direto. Um golpe novo no código
passa por `ItemEffects.deal_hit`; se ele se repete sozinho no tempo, mande
`{"direct": false}`. Cura por pulsos ou roubo de vida: `heal(valor, false)`.

### Peças dos postos 3 a 6 (cortes e guildas)

As 40 peças, as ofertas dos intendentes e a arte saem de
`tools/build_rank_gear.py`. Mude a tabela `G` lá, não o JSON:

```
cd tools
py -B build_rank_gear.py --preview <pasta>   # itens, ofertas, ícones, camadas e prévia
```

Depois importe os PNG novos e rode `check_rank_effects.gd` (provoca cada
efeito em jogo; a tabela `BOOK` do teste é a cópia do livro) e
`check_reputation.gd`.

## Tier de loot novo ou ajustado

`data/loot_tiers.json` tem o loot **extra** que cada região soma ao loot
fixo do mob. Para mudar o que cai numa faixa de áreas:

1. Em `tiers."<n>"` (1 a 5):
   ```json
   "2": {
     "gold": [2, 8],
     "rolls": 1,
     "item_chance": 0.15,
     "legendary_chance": 0.0008,
     "items": [
       { "item_id": "health_potion", "weight": 3 },
       { "item_id": "iron_sword", "weight": 1, "rare": true }
     ]
   }
   ```
   - `gold`: ouro extra (sempre cai), `[min, max]`.
   - `rolls` × `item_chance`: quantas tentativas de item e a chance de
     cada uma dar item; o item sai da lista `items` por **peso**.
   - `rare: true`: o peso desse item cresce quando o mob tem level acima
     do player (×`1 + (mult−1) × 3`).
   - `legendary_chance`: chance base de um lendário do bioma (antes dos
     multiplicadores de rank e de level).
2. `rank` (mesmo arquivo): multiplicadores por rank do mob — `gold`,
   `extra_rolls` e `legendary` (apenas o chefe tem chance de lendário, ×15).
3. `level_bonus`: `per_level` (0,05) e `max` (1,5) definem
   `mult = 1 + min(0,05 × (mob − player), 1,5)`; `rare_weight_scale` e
   `legendary_scale` dizem quanto isso pesa nos raros e no lendário.
4. **Tier novo (6+)**: o código limita a 1–5 (`WorldRegions.tier` e
   `_tier_cfg` fazem clamp). Para mais tiers, mude o `5` nesses dois
   lugares de `scripts/globals/world_regions.gd`.
5. Use o tier numa região (`"loot_tier": n`). Item novo na lista precisa
   existir no `items.json` (id desconhecido é ignorado sem erro — confira
   o nome).
6. Teste: `check_regions_v7.gd` (sorteia o loot milhares de vezes e
   confere ouro, itens e bônus de level). Se você mudou números que a
   checagem espera (ex.: chances), ajuste a checagem junto.
