# Rodada da lore: contrato

Leva `docs/livro_da_lore.md` para o jogo. O livro é a fonte: falas, nomes,
preços, pistas e finais saem dele. Este arquivo diz **como** cada coisa entra no
jogo e **quem** mexe em quê.

## Regras de história

- **Segredo do autor (parte IV do livro).** Nenhum texto do jogo diz que o
  meteoro é Véridis, que existe um nono deus com esse nome ou o que é o Escólio
  Vazio. Só indícios: nove templos, nove matrizes, nomes raspados, cópias, contas
  que sobram um. Confira o apêndice "Cronologia" (memória pública × segredo).
- O Cataclismo foi há **centenas de anos**. Pedrabrasa tinha mil anos quando caiu.
- Onde o livro traz a fala pronta, use a fala do livro. Só encurte para caber.
- Pt-BR, frases curtas, específicas do lugar e da pessoa. Nada de resumo
  genérico de fantasia. Cada morador fala do que faz e do que perdeu.
- Decisões não têm lado certo. A volta (quem recebe a notícia) mostra a
  consequência com um objeto ou gesto, não com moral.
- Texto na tela: oferta e falas de etapa até 420 caracteres somados; crônica até
  700; nome de missão até 34.

## Peças da fundação

### Condições (`Story.check`)

`scripts/globals/story.gd` traz a lista. Valem em: `condition` das opções de
diálogo, `when` de missão, crônica, elenco, variante, porta e objeto, `gate` da
entrada, e `if` de etapa. Lista = todas; `{"any": [...]}` = uma; `!x` nega.
`done:`, `active:`, `past:<missão>:<n>`, `at:<missão>:<n>`,
`choice:<missão>:<opção>`, `crown:regencia|rainha`, `lore:<id>`,
`rank:<facção>:<n>` e as antigas.

### Missões (`data/quests/*.json`)

Formato em `docs/adding_content.md`. Novidades:

- `when` na missão: só é oferecida se a condição vale.
- `if` numa etapa aceita também condição com `:` (decisões de **outras** missões).
- Etapa **`boss`**: `map`, `cell`, `mob`, `name`, `level`, `fight` (script).
- Etapa **`decide`**: decisão diante de um objeto. `lines`, `options: [{id, label,
  reply}]` e `cell`/`kind`/`verb`/`label`; ou cada opção com o próprio `cell`,
  `kind` e `lines` (dois objetos no mapa, um por decisão).
- `map` em qualquer etapa: id do mapa do final. `talk`/`choice`/`deliver` com
  `map` falam com alguém do elenco daquele mapa.
- Uma missão guarda **uma** decisão. Duas decisões = duas missões.

### Crônicas, pistas e lembranças (`data/lore/*.json`)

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

### Elenco (`data/cast/*.json`)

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
- Não edite `world_overworld.tscn` nem rode `build_overworld.gd`.

### Variantes de diálogo (`data/dialogue_variants/*.json`)

```json
"altarrubra_irma_greet": [
  {"when": "crown:regencia", "lines": ["…"]},
  {"when": "done:final_court_altarrubra", "more": ["…"], "ask": [{"label": "…", "action": "goto", "next": "…"}]}
]
```

A primeira variante válida com campos próprios (`lines`, `choices`…) troca a
página; `more` (linhas) e `ask` (opções) de todas as válidas se somam. Páginas
novas vão em `data/dialogues/lore_<frente>.json`.

### Mapa de um final (`data/finales/<map_id>.json`)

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

### Luta (`scripts/finales/<chefe>.gd`, estende `FinaleFight`)

Leia `scripts/finales/finale_fight.gd`: `phases`, `on_start`, `on_phase`,
`on_tick`, `on_exposed`, `shield`, `expose`, `stun`, `warn`, `summon`,
`add_point`/`rearm`, `move_boss`, formas `disc/ring/line/row/column`.

- A mecânica vem do livro. Todo golpe forte avisa antes com `warn` (0,8 s ou
  mais). Nada depende só de som ou só de cor.
- Dá para vencer sozinho, com corpo a corpo, arco ou magia. O escudo sempre tem
  uma saída que o jogador controla; nenhuma fase espera um tempo morto maior que 8 s.
- `auto_play(player)` resolve a mecânica para o teste, pelas mesmas ações do
  jogador (usar o ponto, ficar no lugar). Sem atalho que pule a mecânica.
- Chefe em `data/mobs/final_<frente>.json` (`rank: "boss"`, use os chefes de
  nível parecido como régua) e aparência em `data/appearance/<frente>.json` com
  as folhas que já existem; diferencie com `modulate`, `scale` e desenho no script.
- Depois da entrega o altar da sala revive a luta sem prêmio (já pronto).

### Final completo

Missão `final_…`: `requires` o 6º serviço (Corte de Altarrubra:
`when: {"any": ["done:trono_8", "done:court_altarrubra_6"]}`), quem convida é a
pessoa indicada no livro, etapas no mapa, chefe, decisão, `end_npc_id` de quem
recebe a volta. **Não** entra em `contracts` (não existe 7º posto). Cada decisão
muda uma cena na sede (variante ou elenco) e dá uma lembrança no diário.
Caminhos alternativos por decisões antigas (`if: "choice:…"`) sempre têm uma
rota padrão para quem nunca decidiu.

| Final | Missão | Mapa | Frente |
|---|---|---|---|
| A Estrada de Dentro (cap. 33) | `final_court_bastiao` | `fin_estrada_dentro` | bastiao |
| O Canil das Vozes (35) | `final_guilda_bastiao` | `fin_canil_vozes` | bastiao |
| A Sala do Segundo Prato (37) | `final_court_altarrubra` | `fin_segundo_prato` | altarrubra |
| Os Fornos da Fome (39) | `final_guilda_altarrubra` | `fin_fornos_fome` | altarrubra |
| O Tribunal da Baixa-Mar (41) | `final_court_porto_bruma` | `fin_baixa_mar` | porto |
| A Enfermaria à Deriva (43) | `final_guilda_porto_bruma` | `fin_enfermaria` | porto |
| A Chancelaria Submersa (45) | `final_court_solmorto` | `fin_chancelaria` | solmorto |
| A Casa dos Odres Vazios (47) | `final_guilda_solmorto` | `fin_odres` | solmorto |
| A Hora sob Valgelo (49) | `final_court_fortefrio` | `fin_hora_valgelo` | fortefrio |
| A Garganta do Eco (51) | `final_guilda_fortefrio` | `fin_garganta_eco` | fortefrio |

## O trono vazio (frente altarrubra)

Missões `trono_1` … `trono_8` (capítulos 23 a 30). `Story.has_queen()` é
verdadeiro quando `trono_8` está pronta para entregar, ou em save antigo que já
serviu a rainha. Enquanto é falso, `court_altarrubra` é o Conde Beltrão e as seis
missões da corte (`when: "crown:rainha"`) não aparecem. Entregar `trono_8` dá o
posto 6 (`Reputation.rank`). `trono_8` termina com `end_npc_id: court_altarrubra`.

## Quem mexe em quê

`<f>` = bastiao, altarrubra, porto, solmorto, fortefrio, mundo, itens.

- **Cada frente cria** só arquivos com o próprio nome: `data/quests/final_<f>.json`
  (altarrubra também `trono.json`), `data/lore/<f>.json`, `data/lore/pistas_<f>.json`,
  `data/cast/<f>.json`, `data/dialogues/lore_<f>.json`, `data/dialogue_variants/<f>.json`,
  `data/finales/fin_*.json` da tabela, `data/mobs/final_<f>.json`,
  `data/appearance/<f>.json`, `data/items/lore_<f>.json`, `scripts/finales/*.gd`,
  `tools/check_quest_content_final_<f>.gd`.
- **Pode editar**, só nas entradas da sua cidade: `data/quests/<cidade>.json`,
  `data/quests.json`, `data/dialogues.json`, `data/dialogues/*.json`.
- **Não edite** a fundação (`story.gd`, `story_world.gd`, `finale_map.gd`,
  `finale_fight.gd`, `quest_world.gd`, `quest_log.gd`, `dialogue_panel.gd`,
  `check_quest_content.gd`, `check_story.gd`). Defeito nela: corrija o mínimo,
  num commit separado chamado `fundação: …`, e diga no relatório.
- Vilas: floresta (Musgo, Corvos, Lenhafria) = bastiao; Trigal e Moinho =
  altarrubra; litoral, Farol e Abismo do mar = porto; deserto = solmorto; neve =
  fortefrio; Vau Sereno, Ponte Quebrada, Cruz das Viúvas, Campo de Ossos, tribos,
  Cratera, estradas, saga e prólogo = mundo.
- Ids começam pela frente (`bastiao_…`) ou pelo nome da pessoa.

## Testes

`check_story` valida os dados novos. `check_quest_content_final_<f>.gd` (duas
linhas, copie de outra variante) joga as missões. Missão com decisão roda uma vez
por opção (`DECISIONS`).

- Nunca toque no save real: rode pelo script de testes, que isola `APPDATA`.
- Rode só o que a mudança atinge, em paralelo, no máximo 2 Godot por vez.
- PixelLab: nenhuma geração. Arte nova = código (`tools/build_quest_props_lore.py`
  é o modelo; folha extra em `tools/build_quest_props_<f>.py`).
