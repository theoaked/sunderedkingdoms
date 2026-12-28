# História e missões

## Fluxo de diálogo e loja

1. `NPC.interact()` → `dialogue_requested(npc)` → `DialoguePanel` (pausa).
2. Mostra `lines` e as `choices` cuja `condition` passa (ou "Tchau." de
   segurança). Condições: `quest_status:<id>:<status>`,
   `quest_available:<id>`, `quest_locked:<id>`, `has_item:<item>[:<n>]`,
   **`perks_spent`** (tem algum talento comprado). Array = todas.
3. Ações: `close`, `goto`, `open_shop`, `start_quest`, `turn_in_quest`,
   `talk_quest_target`, `reset_perks`, `travel_menu` (menu de viagem do NPC com `travel_net`/`travel_stop`),
   `ride` (carona de graça da história, `Travel.ride`).
4. Placeholders em `lines`/`label`: **`{reset_cost}`**, **`{perk_points}`**, **`{player}`**.
5. ShopPanel: comprar/vender (venda = `value × sell_price_ratio`); lendário pede confirmação.

## Fluxo de quests

Estados `not_started` → `active` → `completable` → `completed`; várias
ativas ao mesmo tempo. Objetivos `kill` (por `enemy_id`), `collect`
(contagem atual da mochila; pode voltar para active) e `talk` (choice
`talk_quest_target` no NPC alvo; `item` opcional é entregue). Recompensa:
`gold`, `xp`, `items` (o que não cabe cai no chão). Loot com
`only_during_quest` só cai com a quest ativa.

### Etapas (`data/quests/*.json`)

`QuestDB.steps(id)` devolve sempre uma lista; a missão antiga vira uma lista de
uma etapa. `QuestLog` guarda `step`, `progress`, `done` (pontos usados), `choice`,
`deadline` e `failed`, e emite `step_changed`. Quem cumpre cada tipo:

| Tipo | Quem cumpre |
|---|---|
| `kill`, `collect`, `event` | `QuestLog`, pelos sinais do `EventBus` (`world_event`: `sleep`, `travel`, `chest`) |
| `talk`, `deliver`, `choice` | `QuestTalk` (`scripts/npcs/quest_talk.gd`), que soma as opções à conversa de qualquer NPC |
| `visit`, `use`, `defend`, `escort`, `bounty` | `QuestWorld` (`scripts/world/quest_world.gd`), um por `GameMap` |

`QuestWorld` refaz tudo a partir do `QuestLog` a cada `step_changed`. Por isso
trocar de mapa ou carregar só recomeça a luta ou a escolta em curso; os pontos
usados ficam. `QuestPoint` é o ponto de interação e `QuestEscort` estende o
aliado das invocações. A arte vem de `tools/build_quest_props.py`.

`Contracts` (`scripts/npcs/contracts.gd`) sorteia o quadro por cidade e dia e
registra o contrato aceito com `QuestDB.register`. A definição vai no save
(`def`), porque não existe em arquivo.

Campo novo opcional **`marker_map`** (`"crypt"`, `"cave"`): o objetivo está
naquele mapa — fora dele o marcador do minimapa aponta para a escada que
leva até lá. Não altera a lógica do QuestLog.

`event` também ouve `loot_requested`, `perk_purchased`, `equipment_changed` e
`spell_cast`. Mira, poção, mapa, compra e venda chegam por `world_event`.
`QuestLog._already` fecha a etapa que já está cumprida; `_reveal` abre a névoa.

**Partida nova:** com `start_slot == 0`, `main.gd` lê `start` do layout, chama
`Player.begin_at` antes da primeira leitura da névoa e, criado o personagem,
inicia a missão e mostra o bilhete 0,6 s depois. A cena aberta direto (`-1`) usa
o `PlayerSpawn` do Bastião; saves usam a própria posição.

**Renascer:** `Respawn` só considera lugares revelados em `MapFog`. Sem nenhum,
usa o Bastião.

## História no mundo

| Peça | Papel |
|---|---|
| `Story` (autoload) | Condições, crônicas lidas, quem governa Altarrubra. Emite `changed` uma vez por quadro quando missão, leitura ou save mudam algo. |
| `StoryWorld` | Um por `GameMap`. A cada `changed`, cria e remove elenco, troca papéis, põe crônicas, portas e objetos. |
| `FinaleMap` | Lê `data/finales/*.json` e monta o `GameMap` na hora. Também entrega regiões, entradas, material e som. |
| `FinaleFight` | Base das lutas: escudo, avisos no chão, objetos, reforços, fases. O `QuestWorld` cria, cancela e fecha a etapa. |

- **Elenco e grade**: a grade do overworld fica em cache, então o elenco não tem
  colisão física; `StoryWorld` informa as células a `Grid.set_story_solids`.
- **Papel trocado** (`over`): muda `npc_id`, nome, fala, loja e arte do NPC da
  cena. Missões e marcadores enxergam o papel atual.
- **Variantes**: `DialogueDB.get_dialogue` aplica as válidas; `base` devolve a
  página do arquivo (usada pela reputação, para não entrar em círculo).
- **Altarrubra**: `Story.has_queen()`. Antes de `trono_8`, regência. Save antigo
  que já serviu a rainha conta como trono restaurado (`legacy_crown`).
- **Save**: chave `story` = `{read, legacy_crown}`. O resto sai do `QuestLog`.
