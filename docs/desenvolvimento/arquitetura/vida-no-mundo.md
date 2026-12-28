# Vida no mundo

## Tempo, morte, casas e estalagens

- **`GameClock`** (autoload): `minutes` do jogo desde a meia-noite do dia 1, 1 por
  segundo de partida. `advance(horas)` é o único jeito de saltar: também adianta
  renascimentos e itens do mapa e emite `time_skipped`. `sleep()`, `is_rested()`
  e `xp_bonus()` cuidam do descanso; `Stats.reward_xp` multiplica por ele.
- **`DayLight`** (`scripts/world/day_light.gd`): véu multiplicativo sobre o
  overworld, com um mapa de luzes a 1/4 da resolução. Luz nova:
  `DayLight.add_light(pai, pos, raio, cor)`. Janelas, lareiras e poços vêm de
  `light_points(area)` do relevo.
- **`Housing`** (autoload): lotes (`data/house_furniture.json`), casas compradas,
  móveis, itens guardados e expostos, aluguel e `bed_refusal(cell)`, que decide
  onde se pode dormir. O que não puder voltar para a casa no load vai ao banco.
  `HouseWorld`/`HousePiece` criam os nós; `Grid.refresh_furniture()` atualiza a
  colisão sem reconstruir o mapa.
- **`FurnitureArt`** (`scripts/world/furniture_art.gd`): único leitor de
  `assets/tiles/furniture.json`. Serve à mobília fixa, à casa e aos ícones.
- **Bairro do sul e mobília fixa**: saem do gerador para
  `data/house_furniture.json`. O relevo desenha as plantas grandes de
  `houses_large.png` e cria os pontos "Dormir" só perto da tela.
- **Tavernas**: as 17 vilas têm a planta `tavern`, posta por `_plan_taverns` com a
  mesma busca de lote dos haras (`_find_lot`). `Housing.inn(id)` serve às
  estalagens e às tavernas (`Housing.inns()` lista todas).
- **Residência e `Recall`** (`scripts/world/recall.gd`, filho do player):
  `Housing.residence` guarda o assentamento e `Housing.recall_left` a recarga. O
  `Recall` cuida da concentração e das interrupções, e usa a travessia de
  `portal.gd`. O slot fica no fim da barra (`SpellBar._build_recall_slot`).
- **Morte**: `Player._on_died` abre `DeathScreen` (grupo `death_screen`).
  `revive()` usa `Respawn` para achar o assentamento conhecido mais próximo.
  `WorldManager.life` guarda tempo, XP e abates desde o último renascimento.
- **Dados em pastas**: `JsonDir` soma `data/items/*.json`, `data/shops/*.json` e
  `data/dialogues/*.json` aos arquivos principais; id repetido é erro.
- **Diálogo por código**: `{"page": "res://…gd"}` pede a página ao script
  (`page(npc)`) e devolve a escolha a `choose(npc, arg)`. Exemplo:
  `scripts/world/inn.gd`, que também monta o estoque do viajante.
- **Save**: blocos `clock` e `housing` (com `residence` e `recall_left`,
  opcionais), e `world.life`. Save anterior começa
  às 08:00 do dia 1, sem casa; quem ficaria dentro de uma parede nova vai para a
  célula livre mais próxima.

## Encontros ao acaso

- **`RoadEvents`** (`scripts/world/road_events.gd`, filho do `GameMap`, só no
  overworld) sorteia e conduz um encontro por vez. Acha a rua pelos tiles do
  chão em volta do player, sem célula fixa.
- **A cavalo**: `pace()` acelera o relógio na proporção da velocidade da montaria,
  o lugar é sempre à frente (`on_the_move`), e o `RoadAlly` que segue o jogador
  corre no passo dele quando fica para trás.
- **Dados**: pesos por período e falas em `data/road_events.json`. O
  comportamento fica em `road_event_kinds.gd` (base `road_event.gd`). Pessoas
  são `RoadActor` (NPC) ou `RoadAlly`; inimigos usam `event_enemy.gd`. As
  conversas usam a página `road_event`.
- **Falas que mudam com a história**: numa lista de `text`, um item pode ser
  `{"when": …, "text": …}`, com as condições de `scripts/globals/story.gd`
  (`tellings()`). Toda lista precisa de ao menos uma fala sem condição.
- **Moradores com costume próprio**: `town_life.gd` usa a página
  `folk_<papel>_<id do lugar>` quando ela existe (hoje em
  `data/dialogues/lore_mundo.json`) e `folk_<papel>` nos outros lugares.
- **Tipo novo**: cartão no JSON, classe em `make()` e roteiro `_ev_<id>` em
  `tools/check_road_events.gd`.
- **Save**: só o ritmo (`road_events: {wait, day, seen}`). O encontro em curso
  some ao carregar, viajar, dormir ou morrer.
- **Testes**: com `--script` o sorteio fica desligado (`RoadEvents.enabled`);
  eles chamam `start(id)`.

## Montarias

- **`Mounts`** (autoload, `scripts/globals/mounts.gd`): catálogo
  (`data/mounts.json`), montarias compradas, a equipada, compra e recompensa de
  missão. Sinal `changed`. Não sabe se o jogador está montado.
- **`Riding`** (`scripts/mounts/riding.gd`, filho do player): montar, desmontar
  e todas as recusas. `Riding.blocks(quem)` é a trava de combate, consultada em
  `player._primary_attack`, `SpellCaster.cast` e `cast_primary`; `start_dash`
  também recusa. `Stats.damaged` desmonta.
- **Cavaleiro sem arte própria** (`scripts/visual/rider_rig.gd`): o
  `CharacterVisual.mount(id)` esconde o rig a pé e o `RiderRig` redesenha as
  mesmas camadas em tiras. Tronco do quadro de conjuração (braços na rédea) e
  pernas da pose parada, dobradas ou abertas. Qualquer equipamento já serve;
  armas e escudo ficam de fora.
- **`MountSprite`** (`scripts/visual/mount_sprite.gd`): animal solto ou montado.
  `seat()` dá a posição da sela no quadro, vinda de `assets/mounts/mounts.json`.
- **Ordem de desenho**: visto de frente, cavalo e cervo cobrem o tronco
  (`behind`); nos outros casos o tronco fica na frente do animal.
- **Haras**: lote `stable` em `data/house_furniture.json`, animais e cercado em
  `scripts/world/stable_yard.gd`, tratador com a página
  `scripts/npcs/stable_keeper.gd` e painel `scenes/ui/stable_panel.gd`
  (`EventBus.stable_requested`). O bioma do assentamento decide o estoque.
- **Save**: `mounts: {owned, active}`. Sem a chave, começa vazio; as montarias de
  missões já concluídas são entregues em `sync_rewards()`. Carregar sempre
  deixa o jogador a pé.
- **Testes**: `tools/check_mounts.gd` e `tools/check_stables.gd`.
