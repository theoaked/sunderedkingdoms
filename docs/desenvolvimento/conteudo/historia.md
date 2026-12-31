# Arquivos da história

Formato das crônicas, do elenco, das falas que mudam, dos mapas e das lutas dos finais. O código está
descrito em [História e missões](../arquitetura/historia-e-missoes.md). O que a história pode contar e como
escrever estão em [Regras da lore](../../regras/lore.md).

`<região>` = `bastiao`, `altarrubra`, `porto`, `solmorto`, `fortefrio` ou `mundo`.

## Condições (`Story.check`)

`scripts/globals/story.gd` traz a lista. Valem em: `condition` das opções de
diálogo, `when` de missão, crônica, elenco, variante, porta e objeto, `gate` da
entrada, e `if` de etapa. Lista = todas; `{"any": [...]}` = uma; `!x` nega.
`done:`, `active:`, `past:<missão>:<n>`, `at:<missão>:<n>`,
`choice:<missão>:<opção>`, `crown:regencia|rainha`, `lore:<id>`,
`rank:<facção>:<n>` e as antigas.

## Missões (`data/quests/*.json`)

Formato geral em [NPCs, missões e história](npcs-e-missoes.md). O que a história usa a mais:

- `when` na missão: só é oferecida se a condição vale.
- `if` numa etapa aceita também condição com `:` (decisões de **outras** missões).
- Etapa **`boss`**: `map`, `cell`, `mob`, `name`, `level`, `fight` (script).
- Etapa **`decide`**: decisão diante de um objeto. `lines`, `options: [{id, label,
  reply}]` e `cell`/`kind`/`verb`/`label`; ou cada opção com o próprio `cell`,
  `kind` e `lines` (dois objetos no mapa, um por decisão).
- `map` em qualquer etapa: id do mapa do final. `talk`/`choice`/`deliver` com
  `map` falam com alguém do elenco daquele mapa.
- Uma missão guarda **uma** decisão. Duas decisões = duas missões.

## Crônicas, pistas e lembranças (`data/lore/*.json`)

```json
"altar_velho": {"title": "O altar de três nomes", "category": "deuses", "place": "Vau Sereno",
  "cell": [383, -110], "kind": "tablet", "verb": "Ler", "lines": ["…"]}
```

- Com `cell` (e `map`): peça no mundo, losango azul até ser lida, relida quando
  quiser. `when` opcional esconde a peça até a condição valer.
- Sem `cell`, com `when`: chega sozinha quando a condição vale e abre como
  bilhete ao fim da conversa (`"show": false` = só aviso). É o caso de `pista`
  (`when: "done:court_bastiao_1"`) e `lembranca` (`when: "done:final_…"`; pode
  haver uma por decisão, com lista de condições).
- Categorias: `historia`, `deuses`, `costumes`, `estrada`, `tribos`, `pista`,
  `lembranca`. Tudo aparece em Diário → Crônicas.

## Elenco (`data/cast/*.json`)

```json
"lia": {"npc": "lia", "name": "Lia", "look": "trigal_camponesa", "dialogue": "lia_greet", "cell": [210, -100], "when": "crown:regencia"},
"beltrao": {"over": "court_altarrubra", "npc": "beltrao", "name": "Conde Beltrão", "look": "…", "dialogue": "beltrao_greet", "seat": [0, 1], "when": "crown:regencia"}
```

- Sem `over`: pessoa nova, criada e removida pela condição. `cell` aceita a letra
  de uma marca nos mapas dos finais. Ocupa a célula.
- Com `over`: quem já está na cena muda de papel (`npc`, `name`, `look`,
  `dialogue`, `shop`, `seat`) ou some (`"hide": true`).
- `look` = id em `data/appearance.json → npcs` ou em `data/appearance/<x>.json`
  (`{"npcs": {"id": {"native": true, "layers": ["pl_npc_…"]}}}`). Folhas: `assets/chars`.
- Nada disso exige rodar `build_overworld.gd`.

## Variantes de diálogo (`data/dialogue_variants/*.json`)

```json
"altarrubra_irma_greet": [
  {"when": "crown:regencia", "lines": ["…"]},
  {"when": "done:final_court_altarrubra", "more": ["…"], "ask": [{"label": "…", "action": "goto", "next": "…"}]}
]
```

A primeira variante válida com campos próprios (`lines`, `choices`…) troca a
página; `more` (linhas) e `ask` (opções) de todas as válidas se somam. Páginas
novas vão em `data/dialogues/lore_<região>.json`.

## Mapa de um final (`data/finales/<map_id>.json`)

Desenhado em texto e montado na hora (não há cena). Ver o exemplo completo em
`tools/check_story.gd` (`TEST_MAP`).

- `name`, `level: [min, max]`, `tier`, `loot_biome`, `ambience` (crypt, cave,
  roots, mine, fort, lighthouse, tomb, nest, glacier, abyss).
- `material`: um dos `MATERIALS` de `architecture.gd` (`dg_raizes`, `crypt`…). É
  ele que desenha parede e piso; o tile decide só se bloqueia. Parede = tile com
  `_wall`; água e lava (`deep_water`, `sea_deep_0`, `frozen_water`, `lava`) bloqueiam.
- `rows`: linhas do mesmo tamanho. `legend`: letra → tile ou lista de tiles.
  `objects`: letra → tile de objeto (`torch`, `crate`, `barrel`, `statue`…) sobre
  o piso. Letra fora das duas = marca, com o piso `floor` (padrão `.`).
  `S` = chegada, `X` = saída, `Z` = segunda saída (depois do chefe).
- `boss_room: [x, y, w, h]`: arena; a câmera enquadra. Mínimo 11×9 de piso livre.
- `spawners: [{at, mob, level}]`, `at` = letra ou célula.
- `gates: [{cells, kind: "gate"|"door", when}]`: bloqueiam até a condição valer.
- `props: [{cell, kind, when, done}]`: cenário; `done` mostra o 2º quadro.
- `entrance: {cell, back, gate, locked, prompt}`: escada no mundo aberto, no lugar
  que o livro indica. `gate` é a condição do convite; `locked` é o texto de quem
  chega cedo (o livro costuma ter um). Aparece no mapa-múndi como masmorra.
- Todo mapa: caminho principal claro, 5 a 8 ambientes com função na história,
  pelo menos 3 crônicas próprias, um abrigo antes da sala do chefe.

## Luta (`scripts/finales/<chefe>.gd`, estende `FinaleFight`)

Leia `scripts/finales/finale_fight.gd`: `phases`, `on_start`, `on_phase`,
`on_tick`, `on_exposed`, `shield`, `expose`, `stun`, `warn`, `summon`,
`add_point`/`rearm`, `move_boss`, formas `disc/ring/line/row/column`.

- A mecânica vem do livro. Todo golpe forte avisa antes com `warn` (0,8 s ou
  mais). Nada depende só de som ou só de cor.
- Dá para vencer sozinho, com corpo a corpo, arco ou magia. O escudo sempre tem
  uma saída que o jogador controla; nenhuma fase espera um tempo morto maior que 8 s.
- `auto_play(player)` resolve a mecânica para o teste, pelas mesmas ações do
  jogador (usar o ponto, ficar no lugar). Sem atalho que pule a mecânica.
- Chefe em `data/mobs/final_<região>.json` (`rank: "boss"`, use os chefes de
  nível parecido como régua) e aparência em `data/appearance/<região>.json` com
  as folhas que já existem; diferencie com `modulate`, `scale` e desenho no script.
- Depois da entrega o altar da sala revive a luta sem prêmio (já pronto).

## Final completo

Missão `final_…`: `requires` o 6º serviço (Corte de Altarrubra:
`when: {"any": ["done:trono_8", "done:court_altarrubra_6"]}`), quem convida é a
pessoa indicada no livro, etapas no mapa, chefe, decisão, `end_npc_id` de quem
recebe a volta. **Não** entra em `contracts` (não existe 7º posto). Cada decisão
muda uma cena na sede (variante ou elenco) e dá uma lembrança no diário.
Caminhos alternativos por decisões antigas (`if: "choice:…"`) sempre têm uma
rota padrão para quem nunca decidiu.

## O trono vazio

Missões `trono_1` a `trono_8`. `Story.has_queen()` vale quando `trono_8` está pronta para entregar. Enquanto é
falso, quem ocupa `court_altarrubra` é o regente, e as seis missões da corte (`when: "crown:rainha"`) não
aparecem. Entregar `trono_8` dá o posto 6 da corte (`Reputation.rank`).

## Conferir

- `check_story` valida os dados: célula bloqueada, missão citada que não existe, arte ou tile desconhecido.
- `check_quest_content_final_<região>` joga as missões. Missão com decisão roda uma vez por opção
  (`DECISIONS`). Para um arquivo novo, copie as duas linhas de outra variante.
- `check_trono_caminho` e `check_guarda_palacio` andam e lutam de verdade, sem os atalhos do teste acima.
