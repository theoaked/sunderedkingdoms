# NPCs, missões e história

## NPC com loja

1. **Loja** em `data/shops.json`:
   ```json
   "fisher_shop": {
     "name": "Peixaria",
     "sell_price_ratio": 0.5,
     "stock": [
       { "item_id": "small_health_potion", "price": 20 },
       { "item_id": "stamina_potion", "price": 35 }
     ]
   }
   ```
   Mantenha `price > value × sell_price_ratio` para não dar lucro de revenda.
2. **Diálogo** em `data/dialogues.json`:
   ```json
   "fisher_greet": {
     "lines": ["O rio está generoso hoje.", "Quer comprar algo?"],
     "choices": [
       { "label": "Mostre o que tem.", "action": "open_shop", "shop_id": "fisher_shop" },
       { "label": "Até mais.", "action": "close" }
     ]
   }
   ```
3. **No mapa**. A cidade está no mundo **gerado**
   (`world_overworld.tscn`), então o NPC entra **no gerador**, não na
   cena: em `tools/build_overworld.gd`, constante `TOWN_NODES`, copie o
   bloco de um NPC e ajuste:
   ```
   [node name="Fisher" parent="." instance=ExtResource("2_npc")]
   position = Vector2(336, -144)
   npc_id = "fisher"
   npc_name = "Pescador"
   dialogue_id = "fisher_greet"
   shop_id = "fisher_shop"
   ```
   - `npc_name` aparece acima dele; sem `shop_id` se não vende.
   - Posição num lugar livre **dentro dos muros**, **no centro de um
     tile** (`célula × 32 + 16` — ver [Centro do
     tile](mundo.md#posicionar-no-centro-do-tile-npc-spawner-baú)). O NPC bloqueia
     o tile dele: deixe espaço para o player chegar ao lado. Acrescente a
     mesma posição na lista de NPCs de `_compute_walk_and_reach` (o
     gerador usa essa lista para não pôr nada no tile dele).
   - Rode o gerador ([Rodar o gerador](mundo.md#rodar-o-gerador)). Numa dungeon
     (cena feita à mão), arraste `scenes/npcs/npc.tscn` para a raiz e
     preencha os mesmos campos no Inspector.
4. **Aparência**: sheet PixelLab + entrada `native` em `appearance.json`
   → `npcs` → `fisher` ([receita (b)](arte.md#mob-ou-npc-novo-pixellab));
   sem ela, usa
   `assets/sprites/npcs/fisher.png` ou o retângulo colorido.
5. Rode o `check_tile_collisions` e teste: F5, chegue perto, `E`.

Os ícones "!"/"?" sobre o NPC e o marcador de quest aparecem sozinhos
quando ele for `giver_npc_id` ou alvo de alguma quest.

## Quests

Missões novas vão em **`data/quests/<arquivo>.json`**, por etapas, e não precisam
de nada em `dialogues.json`. As antigas, de um objetivo só, ficam em
`data/quests.json` (formato mais abaixo).

### Missão por etapas

```json
"morning_scale": {
  "name": "A escala da manhã",
  "description": "Resumo que aparece na oferta e no diário.",
  "giver_npc_id": "bastiao_nilo",
  "return_to": "Sineiro Niles, Bastião do Carvalho",
  "requires": "bell_bats",
  "offer": ["Fala de quem pede."],
  "done": ["Fala ao entregar."],
  "again": ["Fala depois de uma falha (opcional)."],
  "steps": [ { "type": "use", "...": "..." } ],
  "reward": { "gold": 130, "xp": 290, "items": [{ "item_id": "ring_copper", "count": 1 }] }
}
```

| `type` | Campos |
|---|---|
| `kill` | `target` (mob), `count`, `also` (outros mobs que contam) |
| `collect` | `target` (item), `count`. Só como última etapa |
| `talk` | `target` (NPC), `target_name`, `ask` (texto da opção), `lines`, `reply` |
| `deliver` | como `talk`, com `item` + `count` ou `gold`, e `missing` (fala se faltar) |
| `choice` | como `talk`, com `options: [{id, label, reply}]` |
| `visit` | `cell`, `radius`, `lines` |
| `use` | `kind` (arte), `verb`, `points: [{cell, label, lines, ambush, mount}]` (`mount`: id de montaria; o animal fica parado ali e sai andando ao ser usado), `hold` (segundos), `ordered` + `wrong`, `keep` (fica no mundo depois) |
| `defend` | `cell`, `radius`, `waves: [[{mob, count}]]` |
| `escort` | `npc` (aparência), `name`, `cell`, `to`, `ambush: [{at: 0 a 1, mob, count}]` |
| `bounty` | `mob`, `name`, `cell`, `power` (vida), `guards` |
| `event` | `event`: `sleep`, `travel`, `chest`, `map`, `lock`, `loot`, `equip`, `potion`, `cast`, `learn`, `buy`, `sell` ou `quest` (concluir a missão `detail`; se quem pediu a etapa a oferece, a conversa já cai na oferta). Opcionais: `count`; `detail` (slot em `equip`, talento em `learn`, habilidade em `cast`); e o marcador, com `target` (NPC), `mob` (caça) ou `cell` |

- Qualquer etapa aceita `text` (objetivo no HUD), `map` (padrão `overworld`),
  `period` (`manha`, `tarde`, `noite`), `limit` (prazo em minutos do jogo) com
  `late` (motivo da falha) e `if` (só para quem tomou a decisão com esse `id`).
- Etapa `chase`: o fugitivo espera o jogador chegar perto e corre pelo caminho até o destino
  (`scripts/world/quest_chase.gd`); `ambush` põe criaturas no trajeto. Escapar recomeça a etapa.
- Etapa de evento `chest` aceita `detail` com o id do baú.
- `reward.tool` entrega uma ferramenta: `hook`, `lantern` ou `boots` (`scripts/world/tools.gd`).
- **Regra para missões novas**: no máximo metade das etapas em conversar ou usar. O modelo é
  `data/quests/ferramentas.json`.
- `reward.by_choice.<id>` **soma** ouro, XP e itens à recompensa base.
- `"ending": true` marca uma missão que termina num final. Ela e tudo que `requires`,
  `when` e as etapas `quest` pedem antes formam a história principal (`QuestDB.story_line`): "!" roxo e
  aviso no diário. `"ending": "star"` é a estrela caída, em ciano; o que ela divide com
  outro final fica roxo. Não marque as anteriores.
- `ordered`: o marcador aponta o próximo ponto; se todos cabem em 12 células de raio,
  mostra uma área só (`QuestTarget.PUZZLE_RADIUS`).
- `requires_choice: {quest, option}` abre a missão só para uma decisão.
- `offer`, `done`, `again`, `lines`, `missing` e `reply` são sempre **listas**.
- Missão de corte ou guilda também entra na lista `contracts` da sede em
  `data/dialogues.json`; cada uma vale um rank.
- `equip` e `learn` valem na hora se o jogador já cumpriu; `cast` também, se a
  barra estiver vazia.
- `{key:ação}` em `text`, falas e bilhetes vira o botão da ação
  (`{key:interact}` → `E · A`); `{key:move}` reúne as direções. Não use em
  `description`.
- `reveal: [[x, y], …]` abre a névoa do mapa ao longo desse caminho quando a
  etapa começa.
- `scenery: [{kind, cell}]` na missão põe peças no mundo até ela ser entregue.
- **Começo do jogo:** bloco `start` de `data/world_layout.json` (`cell`,
  `quest`, `title`, `lines`).
- **Trecho manso:** bloco `calm` do mesmo arquivo (regiões com nível próprio).
  Em `hunt_sites`, `late: true` com `mob` e `count` cria um grupo sem mudar o
  resto do mapa. Rode `tools/build_overworld.gd` depois.
- Artes de `kind`: ver `assets/tiles/quest_props.json`.
- Contratos do dia: fichas por cidade em `data/contracts.json`.

Depois rode `check_quest_content.gd -- --save-path=<pasta>/ --only=<id>`: ele joga
a missão e acusa célula bloqueada, NPC, item ou criatura que não existe.

Os textos foram escritos com os scripts de `docs/missoes_fontes/`, que encaixam
cada ponto em uma célula alcançável. O JSON é a fonte final.

### Missão de um objetivo só

Em `data/quests.json`. Estrutura comum:

```json
"quest_id": {
  "name": "Nome no tracker",
  "description": "Texto descritivo.",
  "giver_npc_id": "npc_que_da",
  "requires": "outra_quest",
  "marker_map": "crypt",
  "on_start": { "give_items": [{ "item_id": "...", "count": 1 }] },
  "objective": { "type": "kill | collect | talk", "target": "...", "count": 1 },
  "reward": { "gold": 100, "xp": 200, "items": [{ "item_id": "...", "count": 1 }] }
}
```

- `requires` (opcional): um `quest_id` ou um array (todas concluídas).
- `marker_map` (opcional): `map_id` onde o objetivo está (ver
  [Quest de dungeon](#quest-de-dungeon)).
- `on_start.give_items` (opcional): itens entregues ao aceitar.
- `reward.items` (opcional): se a mochila estiver cheia, caem no chão.

### Tipo `kill`

```json
"zombie_hunt": {
  "name": "Mortos que andam",
  "description": "Mate 5 zumbis no cemitério.",
  "giver_npc_id": "guard",
  "requires": "wolf_hunt",
  "objective": { "type": "kill", "target": "zombie", "count": 5 },
  "reward": { "gold": 200, "xp": 400 }
}
```
`target` = `mob_id`. Só conta abates feitos **depois** de aceitar.

### Tipo `collect`

```json
"silk_order": {
  "name": "Encomenda de seda",
  "description": "Traga 4 sedas de aranha.",
  "giver_npc_id": "merchant",
  "objective": { "type": "collect", "target": "spider_silk", "count": 4 },
  "reward": { "gold": 40, "xp": 80, "items": [{ "item_id": "health_potion", "count": 1 }] }
}
```
`target` = `item_id`. Progresso = **quantos o jogador tem na mochila
agora**. Na entrega os itens são removidos. Itens só de quest: use
`"type": "quest"` no item (não pode ser vendido).

### Tipo `talk` (levar recado/entrega)

```json
"package_delivery": {
  "name": "Pacote do Vendedor",
  "description": "Leve o pacote à Curandeira e volte.",
  "giver_npc_id": "merchant",
  "on_start": { "give_items": [{ "item_id": "sealed_package", "count": 1 }] },
  "objective": { "type": "talk", "target": "healer", "target_name": "Curandeira", "item": "sealed_package", "count": 1 },
  "reward": { "gold": 30, "xp": 60 }
}
```
- `target` = `npc_id` do alvo; `target_name` = nome no tracker.
- `item` (opcional): entregue (removido) ao falar com o alvo.
- O NPC alvo precisa de uma escolha `talk_quest_target` no diálogo (passo 3
  abaixo).

### Quest de dungeon

Igual a uma `kill` normal, com o chefe como alvo e `marker_map`:

```json
"crypt_warrior": {
  "name": "O Guerreiro da Cripta",
  "description": "Desça pela escada da cripta (noroeste da cidade) e derrote o Guerreiro Esqueleto.",
  "giver_npc_id": "guard",
  "requires": "wolf_hunt",
  "marker_map": "crypt",
  "objective": { "type": "kill", "target": "skeleton_warrior", "count": 1 },
  "reward": { "gold": 400, "xp": 900, "items": [{ "item_id": "health_potion", "count": 3 }] }
}
```

Como o marcador do minimapa decide (sem você programar nada):
- quest **ativa** e você **fora** do `marker_map` → aponta para o `MapExit`
  cujo `target_map` é o `marker_map` (a escada da dungeon);
- dentro do `marker_map` → aponta para o spawner do `target`;
- quest **completable** → aponta para o NPC que deu a quest (e, se você
  estiver na dungeon, para a saída rumo à cidade).

Sem `marker_map` funciona igual para alvos na cidade. Escreva na
`description` onde fica a entrada — ajuda quem não olha o minimapa.

### Pedidos simples de moradores

Para um único pedido de coleta ou abate, use `seamstress_thread` em
`data/quests.json` e `bastiao_lia_greet` em `data/dialogues.json` como modelo.
O campo `quest` na saudação aponta para a missão. O painel mostra `lines`
na oferta, acrescenta o botão de aceite, acompanha o progresso e mostra
`thanks` depois da entrega. Reserve esse formato para NPCs sem outras
ações após a entrega. Em `return_to`, informe o nome e o local do NPC
para o diário. Se o alvo estiver numa masmorra, indique seu ID em `marker_map`.

Em `data/world_layout.json`, use `npcs` e `at` para posições relativas a
um povoado ou `field_npcs` e `cell` para células absolutas do mundo.
Associe o ID à aparência, regenere o mapa e rode `tools/check_quests.gd`
com um diretório de save temporário.

### Diálogos da quest (passo a passo)

1. **No NPC que dá a quest**, na entrada raiz do diálogo, crie uma escolha
   para cada estado:
   ```json
   "merchant_greet": {
     "lines": ["Bem-vindo, aventureiro!"],
     "choices": [
       { "label": "Precisa de ajuda?", "action": "goto", "next": "merchant_pkg_locked",
         "condition": "quest_locked:package_delivery" },
       { "label": "Precisa de ajuda?", "action": "goto", "next": "merchant_pkg_offer",
         "condition": "quest_available:package_delivery" },
       { "label": "Sobre o pacote...", "action": "goto", "next": "merchant_pkg_progress",
         "condition": "quest_status:package_delivery:active" },
       { "label": "Entreguei o pacote.", "action": "goto", "next": "merchant_pkg_turn_in",
         "condition": "quest_status:package_delivery:completable" },
       { "label": "Até mais.", "action": "close" }
     ]
   },
   "merchant_pkg_offer": {
     "lines": ["Pode levar este pacote à Curandeira?"],
     "choices": [
       { "label": "Levo sim.", "action": "start_quest", "quest_id": "package_delivery", "next": "merchant_pkg_accepted" },
       { "label": "Agora não.", "action": "close" }
     ]
   },
   "merchant_pkg_turn_in": {
     "lines": ["Obrigado! Aqui está."],
     "choices": [
       { "label": "Receber recompensa.", "action": "turn_in_quest", "quest_id": "package_delivery", "next": "merchant_after" }
     ]
   }
   ```
   (Crie também `merchant_pkg_locked`, `_accepted`, `_progress` e
   `merchant_after` com `lines` e um `close`.)
2. Use `quest_available:<id>` (e não `quest_status:<id>:not_started`) quando
   a quest tem `requires`.
3. **Só para `talk`**: no diálogo do NPC alvo, acrescente:
   ```json
   { "label": "Trago um pacote do Vendedor.", "action": "talk_quest_target",
     "quest_id": "package_delivery", "next": "healer_package",
     "condition": "quest_status:package_delivery:active" }
   ```
4. Teste: F5 → aceite → veja o tracker e o marcador → cumpra → entregue.

## Condições e ações de diálogo

**Condições** (`condition` numa escolha; string ou array — no array **todas**
precisam ser verdadeiras):

| Condição | Verdadeira quando |
|---|---|
| `quest_status:<id>:not_started` / `active` / `completable` / `completed` | a quest está nesse estado |
| `quest_available:<id>` | não iniciada **e** requisitos cumpridos |
| `quest_locked:<id>` | não iniciada **e** requisitos **não** cumpridos |
| `has_item:<item_id>` ou `has_item:<item_id>:<n>` | o jogador tem pelo menos 1 (ou n) do item |
| `perks_spent` | o jogador tem algum talento comprado |

**Ações** (`action`):

| Ação | Campos | O que faz |
|---|---|---|
| `close` | — | fecha o diálogo |
| `goto` | `next` | mostra outra entrada |
| `open_shop` | `shop_id` (ou o `Shop Id` do NPC) | fecha o diálogo e abre a loja |
| `start_quest` | `quest_id`, `next` opcional | aceita a quest |
| `turn_in_quest` | `quest_id`, `next` opcional | entrega e dá a recompensa (fecha se falhar) |
| `talk_quest_target` | `quest_id`, `next` opcional | conta o objetivo `talk` com **este** NPC |
| `travel_menu` | — | abre a viagem do NPC (`travel_net`, `travel_stop`) |
| `ride` | `to` (parada), `cell` | carona de graça até a célula; use com `condition` |
| `reset_perks` | `next` opcional | cobra `max(100, level × 40)` de ouro e devolve todos os pontos de talento (fecha com aviso se não há talentos ou ouro) |

**Placeholders** em `lines` e `label`: `{reset_cost}` (preço do reset) e
`{perk_points}` (pontos livres) e `{player}` (nome do jogador). Exemplo real: diálogo `mage_trainer_*`.

Se nenhuma escolha passar no filtro, aparece um "Tchau." automático.
Condição com nome errado gera warning no console e é tratada como verdadeira.

## História: crônicas, elenco, variantes e finais

O formato completo de cada arquivo está no [roadmap da lore](../../historico/roadmaps/lore.md). Resumo:

| Quero… | Onde |
|---|---|
| um livro, placa ou objeto que conta algo | `data/lore/<x>.json`, com `cell`, `kind`, `title`, `category`, `lines` |
| uma pista que chega depois de uma missão | o mesmo, sem `cell`, com `"when": "done:<missão>"` |
| uma pessoa que só aparece às vezes | `data/cast/<x>.json`, com `cell` e `when` |
| alguém da cena com outro papel | `data/cast/<x>.json`, com `over: "<npc_id>"` |
| uma fala que muda com a história | `data/dialogue_variants/<x>.json` |
| uma masmorra de história | `data/finales/fin_<x>.json`, desenhada em texto |
| uma luta com mecânica própria | `scripts/finales/<x>.gd`, estende `FinaleFight`, na etapa `boss` |
| uma decisão diante de um objeto | etapa `decide` da missão |

- As condições (`when`, `gate`, `if`, `condition`) são as de `Story.check`, em
  `scripts/globals/story.gd`.
- Nada disso exige regerar o overworld. Rode `check_story` (acusa célula
  bloqueada, missão citada que não existe, arte ou tile desconhecido) e o
  `check_quest_content` do arquivo de missões.
- Peças novas para o mundo: copie o modelo de `tools/build_quest_props_lore.py`.
  Toda folha `assets/tiles/quest_props*.json` é lida sozinha.
- Criatura ou aparência nova também pode ir em `data/mobs/*.json` e
  `data/appearance/*.json`.
