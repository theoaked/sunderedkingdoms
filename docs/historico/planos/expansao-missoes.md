# Expansão das missões

Pedido (27/12/2026): expansão massiva das missões de todos os tipos (NPCs, guildas, reis), com mecânicas novas além de matar e coletar. Junto, o multiplicador de XP do menu passa a andar de 5% em 5%.

**Como retomar:** faça o primeiro passo sem `[x]`, marque ao terminar e anote no diário (seção 6). Regras fixas: nunca tocar no save real (`%APPDATA%\Godot\app_userdata\TibiaLikeRPG`), testar sempre numa cópia com `APPDATA` isolado e `--save-path` próprio, não dar push, PixelLab com pelo menos 100 créditos de sobra (preferir arte por código).

## 1. Ponto de partida

58 missões, todas de um objetivo só: 37 de matar, 20 de coletar e 1 de falar. Cada corte e cada guilda tem duas missões, que são também os dois postos de reputação. Comerciantes, estalajadeiros, cocheiros, carpinteiros e guardas não pedem nada.

## 2. Como fica uma missão

`data/quests.json` não muda de formato. As missões novas ficam em `data/quests/*.json` e podem ter **etapas**:

```json
"id": {
  "name": "", "description": "resumo no diário", "giver_npc_id": "", "return_to": "Nome, Cidade",
  "requires": "id ou lista", "min_level": 0,
  "offer": ["fala de quem pede"], "done": ["fala na entrega"],
  "steps": [ {"type": "...", "text": "linha do rastreador"} ],
  "reward": {"gold": 0, "xp": 0, "items": [], "by_choice": {"opcao": {"gold": 0}}}
}
```

| Etapa | O que o jogador faz | Campos |
|---|---|---|
| `kill` | derrota criaturas | `target` (id ou lista), `count`, `period` |
| `collect` | junta itens (só como última etapa) | `target`, `count` |
| `talk` | fala com alguém | `target`, `lines`, `item` |
| `deliver` | entrega itens ou ouro a alguém | `target`, `item`+`count` ou `gold`, `lines` |
| `choice` | decide; a decisão muda etapas e recompensa | `target`, `lines`, `options: [{id, label, reply}]` |
| `visit` | chega a um lugar | `cell`, `radius`, `map`, `period` |
| `use` | interage com pontos no mundo (acender, plantar, examinar, consertar) | `points: [{cell, kind, label, lines}]`, `verb`, `hold`, `ordered`, `period`, `map` |
| `defend` | segura um lugar contra ondas | `cell`, `radius`, `waves: [{mob, count}]` |
| `escort` | leva alguém vivo até um lugar | `npc`, `cell`, `to`, `radius`, `ambush: [{at, mob, count}]` |
| `bounty` | caça uma criatura única com nome próprio | `mob`, `name`, `cell`, `period`, `guards` |
| `event` | faz algo do mundo (dormir numa cama, viajar de carroça…) | `event`, `count` |

Campos de qualquer etapa: `if` (só existe se a decisão foi essa) e `limit` (minutos do jogo; estourou, a missão falha e recomeça dessa etapa falando com quem pediu). A escolta e a defesa também podem falhar e recomeçam no próprio lugar.

Repetíveis: **contratos do dia** nas guildas (três por cidade, sorteados por dia do jogo, sem repetir o mesmo no dia).

Reputação: cada corte e cada guilda passa de 2 para 6 missões, logo 6 postos. Os postos 1 e 2 seguem liberando os itens do intendente. Os postos 3 a 6 dão privilégios na cidade. A casa própria continua exigindo só as duas primeiras da corte.

## 3. Passos

- [x] **0. XP de 5% em 5%** no menu de opções, com testes.
- [x] **1. Motor**: etapas no `QuestLog`, `data/quests/`, save, falha e nova tentativa; `check_quest_steps`.
- [x] **2. Mundo**: pontos de missão, defesa, escolta, caça única, visita; arte dos pontos; marcadores no mapa e no minimapa.
- [x] **3. Conversa e diário**: oferta, etapa, decisão e entrega em qualquer NPC; diário por região com as etapas; prazo no HUD.
- [x] **4. Contratos do dia** nas cinco guildas.
- [x] **5. Reputação**: 6 postos, privilégios, aba Ranks.
- [x] **6. Conteúdo: cortes e guildas** (40 missões).
- [x] **7. Conteúdo: moradores das cidades** (≥ 45 missões).
- [x] **8. Conteúdo: vilas e estrada** (≥ 35 missões).
- [x] **9. Saga** que liga os cinco reinos, com final na cratera.
- [x] **10. Validação do conteúdo**: `check_quest_content` joga cada missão do começo ao fim e confere células alcançáveis, textos e recompensas.
- [x] **11. Integração**: suíte completa, desempenho, capturas vistas, README e docs, resumo para a manhã.

## 4. Decisões

- `objective` continua existindo: nas missões por etapas é a primeira etapa, e a atual vem de `QuestLog.objective(id)`.
- Células escritas no JSON já são livres e alcançáveis; o teste do passo 10 garante.
- Nada de missão que trave: falhar sempre permite tentar de novo, e item de missão não pode ser perdido de vez.
- Saves v5 a v7 continuam carregando; as etapas entram no bloco `quests`.

## 5. Critérios de aceite

- [x] Todo tipo de etapa funciona jogando, salva no meio e recarrega.
- [x] Toda missão nova pode ser concluída (teste automático).
- [x] Toda corte e guilda tem 6 missões; toda cidade e vila tem missão nova.
- [x] A suíte não tem falha nova.
- [x] O quadro médio não piora mais que 5%.

## 6. Diário
- 27/12 02h: passo 0 pronto (5% a 1000%, segurar o botão repete, `check_options` sem falha). Motor, mundo, conversas, contratos e reputação escritos (`quest_log.gd`, `quest_db.gd`, `scripts/npcs/quest_talk.gd`, `scripts/npcs/contracts.gd`, `scripts/world/quest_{world,point,escort}.gd`, `reputation.gd`) e arte dos pontos pronta (`tools/build_quest_props.py`, 20 tipos). Falta testar cada tipo de etapa e escrever `data/contracts.json` e `data/quests/*.json`.
- 27/12 (pausa por limite de uso): `data/contracts.json` pronto (5 cidades × 5 tipos × 2 ou 3 fichas) e `data/quests/bastiao.json` com 23 missões (corte 3–6, guilda 3–6, 15 moradores). Novos testes `tools/check_quest_content.gd` (joga cada missão pela conversa e pelos pontos; 857 ok, 0 falha) e `tools/check_contracts.gd` (595 ok, 0 falha). `check_markets`, `check_reputation`, `check_quests` e `check_options` sem falha.
  - **Continuar por:** `altarrubra.json`, `porto_bruma.json`, `solmorto.json`, `fortefrio.json` (corte 3–6 e guilda 3–6 em cada, mais moradores), depois vilas/estrada e a saga. Modelo em `docs/missoes_fontes/bastiao.py` (usa `lib.py`; as máscaras de células alcançáveis ficam na pasta temporária da sessão, ajustar `MASKS`). O JSON é a fonte final.
  - **Interface pendente:** etapas e abandono no diário (`quest_log_tab.gd`), 6 postos na aba Ranks (`ranks_tab.gd`), prazo correndo no HUD (`hud.gd`), listas `contracts` em `data/dialogues.json`.
  - **Ainda sem teste:** falha e nova tentativa, morte do escoltado, abandonar a defesa, salvar no meio da etapa (`check_quest_steps`). Missões dos passos 1 a 5 seguem sem `[x]` por isso.
- Depois de cada `sync.sh`, rodar `--import` na cópia de teste: a sincronização apaga `quest_props.png.import` e os pontos ficam sem arte. No projeto real, a importação acontece ao abrir o editor.
- 27/12 03h15: passos 1 a 10 prontos. 155 missões novas: Bastião 23, Altarrubra, Porto da Bruma, Solmorto e Fortefrio 16 cada, `vilas.json` 57 (vilas, estrada e 6 consequências de decisões) e `saga.json` 11 (nove capítulos e dois finais; cada partida joga dez). Todas jogadas do começo ao fim por `check_quest_content_*` (um por arquivo, em paralelo), casos difíceis em `check_quest_steps` (67 ok). Diário com etapas, decisão, lugares e abandono de contrato; aba Ranks com 6 postos; prazo corre no HUD. Recompensa de decisão agora soma ao valor base. Falta o passo 11.
- 27/12: passo 11 pronto. Suíte completa (73 scripts): só as falhas que já existem no commit `ade5f58` (`check_abilities_v9_t1` 1, `check_journey_v5` 613, `check_paperdoll` 365, `check_perf_v7` 1, `check_tile_collisions`). Com `evidencias/` na cópia de teste, os que leem partidas antigas passam: `check_expansion` 1349/0, `check_travel_vehicles` 354/0, `check_duna_workshop` 142/0. Quadro médio de 3,03 ms para 2,82 ms. `check_inns`, `check_housing`, `check_progression` e `check_duna_workshop` passaram a ignorar a opção "Missão: ..." ao contar escolhas. Capturas em `evidencias/expansao_missoes/`. Projeto real importado. Sem commit.
