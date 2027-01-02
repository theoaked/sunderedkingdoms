# Testes

As checagens ficam em `tools/` e rodam o jogo pelo terminal, sem abrir janela. Saem com código **0**
se tudo passou e **1** se algo falhou, com uma linha `FALHOU: <o quê>` por problema.

## Antes de rodar

> ⚠️ **Proteja o seu save.** O Godot usa a mesma pasta de saves para o jogo e para os testes. Em
> todo terminal de teste, aponte o `APPDATA` para uma pasta descartável **antes** de rodar o Godot.
> Vale só para aquele terminal.

```powershell
# Na pasta do projeto. Ajuste o caminho do Godot.
$godot = "C:\caminho\Godot_v4.6.2-stable_win64_console.exe"

$appdataReal = $env:APPDATA
$env:APPDATA = "$env:TEMP\tibialike_test_appdata"
$qa = "$env:TEMP\tibialike_qa"
New-Item -ItemType Directory -Force $env:APPDATA, $qa | Out-Null
```

Para voltar ao normal sem fechar o terminal: `$env:APPDATA = $appdataReal`.

## Rodar

```powershell
# Uma checagem: troque o nome do arquivo
& $godot --headless --path . --script res://tools/check_skills_v9.gd -- --save-path=$qa/
"código de saída: $LASTEXITCODE"

# Importar PNGs e sons novos, ou depois de clonar (na 1ª vez, rode duas vezes)
& $godot --headless --path . --import

# O jogo abre sem erro de script ou de JSON? Procure por ERROR na saída
& $godot --headless --path . --quit-after 120
```

- **Capturas de tela**: as checagens de interface e de mundo aceitam `--shots=<pasta>/` depois do
  `--`. Nesse caso, rode **sem** `--headless`.
- **`check_perf_v7`** e **`check_opening*`** exigem `--fixed-fps 60` antes do `--script`. Em `check_pending_v9` e
  `check_spell_release` a opção é recomendada.
- As checagens que jogam se recusam a rodar no save padrão.

## Qual rodar

Rode as da área que você mudou. Antes de dar uma rodada por terminada, acrescente
`check_tile_collisions`, `check_journey_v5` e `check_v9_integration`.

### Personagem, skills e talentos

| Checagem | Confere |
|---|---|
| `check_skills_v9` | Skills, fórmulas, criação, arquétipo, kit e migração do save com classe |
| `check_progression` | Progressão de nível e pontos |
| `check_skill_wheel` | Roda de talentos: dados, origem, anéis, caminho, pedras-chave, save e tela |
| `check_ui_v9` | Aba Skills, arquétipo e selo do HUD |
| `check_abilities_v9_t1`, `check_abilities_v9_t2` | Técnicas físicas e mágicas |
| `check_specializations`, `check_druid_forms` | Especializações e formas do Druida |
| `check_area_skills` | As 32 habilidades de área |
| `check_v10` | Transformações, dash e rolamento |
| `check_v14_punch` | Soco, martelo de uma mão e paladino |
| `check_spell_release` | Momento em que a magia sai na animação |
| `check_states` | Seis estados, seis reações, famílias e talentos ligados a eles |
| `check_ground` | Gelo, poça e choque no chão, nuvem que explode, áreas de fogo nos arbustos |
| `check_cast` | Conjuração da Faísca do Vento, corda puxada da Flecha Simples e do Disparo, corrida de quem é atingido de longe, sangramento da Maré de Ossos |
| `check_wheel_fit` | Auras com talentos, estados que cada técnica causa, Projétil Mágico que persegue, poderes das formas do Druida e fins de área |
| `check_fire_light` | Fogo que ilumina até a última brasa, efeitos de conjuração que acompanham quem lança |
| `check_ground_stain` | Áreas no chão sem contorno, do tamanho do raio e debaixo dos personagens. Em janela, mede a mancha desenhada |
| `check_progress` | Curva de níveis, garantia de lendário em mil sorteios e revelação |
| `check_v9_integration` | Cinco personagens jogando de verdade, com qualquer erro de script contando como falha |

### Itens e equipamento

| Checagem | Confere |
|---|---|
| `check_weapons_v11` | Tipos de arma, duas mãos, duas facas, focos e peso |
| `check_v12_slots`, `check_v12_items` | Os 11 espaços, magias de arco e itens por bioma |
| `check_rings` | Anéis, bônus e magias concedidas |
| `check_legendaries_v7`, `check_v7_integration` | Lendários: efeitos, sorteio, corpo, save e venda |
| `check_rank_effects` | As 40 peças dos postos 3 a 6 |
| `check_v13_potions` | Poções rápidas, barra de ação e poções de invisibilidade |

### Visual e áudio

| Checagem | Confere |
|---|---|
| `check_paperdoll`, `check_equipped_designs` | Camadas e modelos das peças equipadas |
| `check_weapons_art_v11`, `check_v12_art` | Ícones e sheets de armas e peças |
| `check_appearance_v6` | Criador de personagem |
| `check_npc_outfits` | Cobertura das fichas e variantes, escalas, caminhada, armas e ações. Com janela e `--shots=<pasta>`, captura as quatro direções e cinco cidades. Confira os arquivos gerados com `python -B tools/build_npc_outfits.py --check`. |
| `check_player_motion`, `check_v14_dualwield` | Animações de movimento e de duas facas |
| `check_audio`, `check_footsteps`, `check_enemy_sounds` | Sons do jogo, passos e criaturas |
| `check_music` | Faixas, troca por intensidade e volume próprio. Rode **sem** `--headless` e com saída de áudio |
| `check_impacts` | Material e arma no acerto, peso, crítico e golpe final |
| `check_impact_particles` | Partículas do acerto, sem abrir partida |
| `check_big_moments` | Momentos grandes: personagem, luz e chão, sem mudar regra |

### Interface e controles

| Checagem | Confere |
|---|---|
| `check_hud_v8` | Orbes, barra, selo e sobreposições |
| `check_menu_v8` | Menu com abas, inventário, loja e saque |
| `check_controls_v8` | Ataque padrão, mira travada e teclas repetidas |
| `check_swing` | Golpes com aviso, esquiva, esquiva perfeita e registro de luta, na Cripta |
| `check_basic_combo` | Sequência de quatro golpes do ataque básico, com o avanço e o som de cada um |
| `check_reach` | Golpes que alcançam: investida, salto e puxão |
| `check_pierce` | Golpes que atravessam o inimigo depois da esquiva perfeita |
| `check_click_move` | Andar com o mouse: cliques no chão, em pessoas e em inimigos |
| `check_save_menu`, `check_options` | Menu inicial, espaços de save e preferências |
| `check_i18n` | Sobras em português no jogo em inglês. Rode também `python tools/i18n.py check` |

### Mundo e criaturas

| Checagem | Confere |
|---|---|
| `check_tile_collisions` | Tudo no centro de um tile livre, em todos os mapas. Não usa `--save-path` |
| `check_overworld_v7`, `check_expansion` | Mundo gerado, acessos a pé e migração |
| `check_regions_v7` | Regiões, nível das criaturas, saque por tier e aviso |
| `check_city_roads` | Portões, estradas e salas de chefe |
| `check_draw_order` | Ordem de desenho, âncoras, móveis encobertos pela parede sul, estandartes, clique e masmorras |
| `check_entrances` | Toda porta atravessada sem deslocar o desenho, e toda saída de mapa sem gatilho duplo nem chegada presa |
| `check_houses`, `check_town_models`, `check_town_buildings`, `check_architecture` | Casas, cidades e bairro do sul |
| `check_city_paving` | Calçadas das construções, largura das avenidas e animação das tochas de masmorra |
| `check_dungeons_v7` | As 11 masmorras de bioma |
| `check_boss_patterns` | Os dois golpes de cada chefe. `--only=<id>` escolhe um; rode em partes |
| `check_squads` | Trios: papéis, proteção, canto e ordem de derrubar |
| `check_expedition` | Altares, campeão, aposta e nova tentativa |
| `check_boss_reward` | Baú do chefe: três peças, escolha e reabertura |
| `check_tools` | Gancho, lanterna e botas, e os lugares que abrem |
| `check_mobs_v7_n1`, `check_mobs_v7_n2`, `check_mobs_v7_v` | Criaturas de bioma e variantes |
| `check_hunt_sites`, `check_quest_areas` | Grupos e áreas de caça |
| `check_prop_layout` | Objetos de história e de missão cabem no lugar e não se sobrepõem |
| `check_travel_vehicles` | Carroças, trenós e barcos |
| `check_perf_v7`, `check_pending_v9` | Desempenho, carga, cache e placas |

### Cidades e vida no mundo

| Checagem | Confere |
|---|---|
| `check_cities_v7`, `check_markets` | NPCs, lojas e viagem |
| `check_cities_v8` | Planta das cidades, um vendedor por ofício, palácio livre, distâncias e saves do mapa menor |
| `check_reputation`, `check_regencia` | Ranks e o governo de Altarrubra |
| `check_clock`, `check_death` | Relógio, descanso e tela de morte |
| `check_housing`, `check_furniture`, `check_inns`, `check_homes` | Casas, móveis, estalagens, tavernas e Retorno |
| `check_mounts`, `check_stables` | Montarias e haras |
| `check_road_events` | Os 16 encontros ao acaso |
| `check_duna_workshop` | Oficina de Duna Partida e ampliação da mochila |

### Missões e história

| Checagem | Confere |
|---|---|
| `check_quests`, `check_quest_steps` | Missões simples e casos difíceis das etapas |
| `check_quest_markers` | Marcador de todas as etapas, "!" da história principal e masmorras sem reposição por dois dias |
| `check_quest_content` | Joga todas as missões por etapas. `--only=<parte do id>` filtra |
| `check_quest_content_<arquivo>` | O mesmo, só para um arquivo de `data/quests/` |
| `check_contracts` | Todas as fichas de contratos |
| `check_quest_pickups` | Objetos que a missão manda recolher |
| `check_trono_caminho`, `check_guarda_palacio` | O trono vazio com caminhada e luta de verdade, sem os atalhos do `check_quest_content` |
| `check_story` | Condições, elenco, crônicas, variantes e finais |
| `check_opening` | O começo do jogo. `_mage`, `_monk` e `_archer` trocam o personagem; `_direto` vai à cidade sem missões |
| `check_launcher.py` | O iniciador de `launcher/`: `python tools/check_launcher.py`, sem Godot |
| `check_journey_v5` | Cidade, Cripta e Caverna, com chefes e save |

### Balanceamento

`sim_balance_v9` (9 builds contra criaturas e chefes) é a régua do jogo. Imprime uma tabela para você ler
e só sai com 1 se um limite de sanidade falhar. `sim_balance_v7` é mais antigo e mais simples: serve para
conferir se o cataclismo continua proibitivo abaixo da faixa
([como ler](conteudo/mundo.md#rodar-a-simulação-de-balanceamento)).

O `sim_balance_v9` mostra cada luta de dois jeitos: **parado**, que leva todos os golpes, e **atento**,
que esquiva. As taxas do atento (`ATENTO`, no começo do script) vêm do `lutas.csv`; atualize-as quando
houver lutas novas.

- As linhas `META:` são as metas do [plano](../analise-mecanicas/plano.html) ainda por cumprir. Só
  fazem o script sair com 1 se você passar `--metas`.
- `--bioma=forest` mostra criatura por criatura: tempo para derrubar e vida perdida em cada jeito de jogar.
  É a tabela para calibrar `data/mobs.json`.
- `--luta=cavaleiro,3,skeleton,6` mostra uma luta só: build, nível dela, criatura e nível da criatura.

### Dados e geradores

```powershell
python -X utf8 -B tools/build_skill_wheel.py --check
python -X utf8 tools/i18n.py check
```

`tools/build_unique_models.py --check` está quebrado: veja [Pendências](pendencias.md#ferramentas).

### Dados de apoio e bases

- `tools/fixtures/mundo_antes/`: o mundo antigo (`baseline.json`) e cinco saves de formato 5. São lidos por
  `check_expansion`, `check_duna_workshop` e `check_travel_vehicles`.
- `check_build.gd` não é uma checagem: é a base das que montam personagem. `check_menu_v8`, `check_save_menu` e
  `check_ground` também são estendidas por outras. Antes de apagar uma, procure `extends` com o nome dela.
- `preview_city.gd` e `preview_relics.gd` não conferem nada: gravam uma imagem de cidade ou de objetos.

## Testar jogando

Ligue o [modo de teste](ambiente.md#modo-de-teste) e use um
[save alternativo](ambiente.md#jogar-sem-mexer-no-seu-save).

| Área | Roteiro |
|---|---|
| Criação | Distribua os pontos e veja o arquétipo mudar. Teste **Sugestão** e **Limpar**. Confira o kit no inventário |
| Talentos | `F11` e `F10` dão pontos. Compre Sumir, Chamar Lobo, Mimetismo e Portal e use fora da cidade |
| Regiões | Com nível 1, entre na Câmara do Guardião, na Cripta: o aviso vermelho aparece. Suba com `F11` e volte: não aparece mais |
| Lendários | `F8` põe os 15 na mochila. Confira a cor do golpe e tente vender um |
| Mundo | Teleporte pelo mapa-múndi para cada bioma e passe o mouse nas criaturas |
| Masmorras | Teleporte para perto da [célula da entrada](../manual/mundo.md#masmorras), entre, vença o chefe, abra o baú e saia |
| Viagem | Visite duas cidades e use a carroça. No Porto da Bruma, use o barco |
| Arte | Equipe peças misturadas e ande perto de portas e árvores; ataque, conjure e atire |

## Escrever uma checagem nova

O arquivo (`extends SceneTree`) compila **antes** dos autoloads existirem. Citar uma classe com
`class_name` que usa autoloads, como `Stats` ou `Enemy`, dá erro de parse. Carregue em tempo de
execução:

```gdscript
var IE: Script = load("res://scripts/combat/item_effects.gd")
```

- Aborte se `SaveSystem.is_default_path()` for `true`.
- Se o teste mata o jogador, chame `get_first_node_in_group("death_screen").revive()`.
- Encontros ao acaso ficam desligados com `--script`. Chame `start(id)` para testar um.

## Avisos

- O import pode marcar `*.png.import` como modificados só por fim de linha. Confira com `git diff`
  antes de commitar.
- Problemas de `check_tile_collisions` no mundo se corrigem no gerador ou em
  `data/world_layout.json`, não na cena.
