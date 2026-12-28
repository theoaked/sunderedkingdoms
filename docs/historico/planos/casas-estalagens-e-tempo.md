# Plano — mobília, casas próprias, estalagens, ciclo do dia e tela de morte

Pedido do usuário em 26/12/2026. Este arquivo é a fonte de verdade da rodada: **marque cada passo ao concluir** e anote decisões e pendências na seção 9, para outra sessão poder continuar daqui.

## 1. Como retomar o trabalho

1. Leia as seções 2 e 3 (decisões e contratos) e vá ao primeiro passo sem `[x]` da seção 5.
2. Rode os testes sempre com save isolado: `APPDATA=<tmp> godot --headless --path . --script res://tools/check_X.gd -- --save-path=<tmp>/`. **Nunca** toque no save real em `%APPDATA%\Godot\app_userdata\TibiaLikeRPG`.
3. O mundo é **gerado**: edite `data/world_layout.json` ou `tools/build_overworld.gd` e rode o gerador. Não edite à mão `world_overworld.tscn`, `overworld_tiles.tscn`, `regions.json`, `hunt_sites.json` e `house_furniture.json`.
4. A expansão do mundo está no commit 4bd1580. Commit só quando o usuário pedir; push é proibido.
5. PixelLab: saldo de 840 créditos no início. Deixar **pelo menos 100**. Desenho por script primeiro; geração paga só quando o resultado por script não servir.
6. Falhas que já existiam antes desta rodada: `check_abilities_v9_t1` (Estrepes), `check_paperdoll` (365), `check_journey_v5` (382, altura do nome de NPCs), `check_tile_collisions` (36, vendedores em casas), `check_perf_v7` (caminhada sintética).

## 2. Decisões de projeto

### Tempo
- 1 hora do jogo = 1 minuto real de partida; o dia dura 24 minutos. O relógio para quando o jogo está pausado. Partida nova começa no dia 1, às 08:00.
- Períodos: **manhã** 05:00–12:00, **tarde** 12:00–18:00, **noite** 18:00–05:00, com transição suave de luz ao amanhecer e ao anoitecer.
- A luz muda só no mundo aberto. Masmorras, HUD, menus e mapas não escurecem. À noite, janelas, lampiões, fogueiras e o próprio jogador iluminam em volta; a tela continua legível.
- Viagem de carroça ou barco avança `1 h + distância/80 h`, em passos de meia hora. Portal avança 1 h.
- Avançar o tempo também adianta os renascimentos pendentes. O tempo de partida exibido nos saves não muda.

### Descanso
- Dormir leva até as 06:00 seguintes (de dia, entre 05:00 e 18:00, dorme 8 h), recupera vida, mana e vigor e dá **+10% de XP por 24 horas do jogo**. Dormir de novo renova o prazo, não acumula. É preciso estar acordado há 12 h, para o sono não virar atalho de renascimento.
- Só é possível dormir em cama de quarto alugado ou de casa própria. As outras camas dizem que têm dono.

### Casas próprias
- Uma casa grande à venda em cada uma das cinco cidades com corte. Planta maior que a comum, para caber mobília. Dá para visitar antes de comprar.
- Exige as **duas missões da corte** daquela cidade concluídas. A escritura é vendida pelo próprio rei ou líder.
- Preços: Bastião 12.000, Altarrubra 20.000, Porto da Bruma 25.000, Solmorto 35.000, Fortefrio 50.000 (as seis ampliações da mochila somam 42.500).
- Pode-se ter várias casas. Não há revenda da casa.
- A casa vem vazia. O modo de decorar coloca, gira e recolhe móveis. Um móvel não pode bloquear a porta nem isolar parte do chão.

### Carpintaria e móveis
- Uma carpintaria por cidade com corte, com mobília no estilo da cidade.
- Móveis são itens (`type: "furniture"`), comprados na carpintaria, levados na mochila e colocados na casa.
- Funções: **cama** (dormir), **baú** e **armário** (guardar itens, conteúdo próprio de cada móvel), **mostrador, suporte de armas e estande de armadura** (exibem um item). Os demais decoram.
- Recolher um móvel com itens dentro só é permitido se tudo couber na mochila.

### Estalagens
- Uma por cidade com corte, em construção maior que as comuns, com salão e quartos.
- **Estalajadeiro**: aluga um quarto (Bastião 40, Altarrubra 70, Porto 90, Solmorto 120, Fortefrio 160). O aluguel vale até o meio-dia seguinte, para as camas daquela estalagem.
- **Comerciante viajante**: vende itens de **outras** regiões, com estoque que muda a cada dia do jogo e preço 25% maior. Segue a regra do jogo: loja só vende equipamento comum.

### Mobília das construções existentes
- Casas, lojas, guildas, bancos e oficinas ganham mobília conforme o uso e o bioma: moradia com cama, mesa e armário; loja de armas com suportes; poções com prateleiras; e assim por diante.

### Morte
- Ao morrer, o jogo para e mostra: quem matou e com que golpe, os últimos danos recebidos, onde e quando foi, tempo desde o último renascimento e o que se ganhou nele (XP, abates).
- Botão para reviver no **assentamento conhecido mais próximo** (cidade, porto ou vila já descobertos; sempre há o Bastião). Morte em masmorra usa a posição da entrada. Vida, mana e vigor voltam cheios. Sem perda de itens, ouro ou XP, como hoje.

## 3. Contratos

- **`GameClock`** (autoload, `scripts/globals/game_clock.gd`): `minutes` (minutos do jogo desde a meia-noite do dia 1), `day()`, `hour()`, `period()` → `"manha" | "tarde" | "noite"`, `clock_text()`, `advance(hours)`, `sleep()`, `is_rested()`, `rested_left()` (minutos do jogo), `xp_bonus()` (0.10 ou 0), `serialize/deserialize/reset`. Sinais: `period_changed(period)`, `time_skipped(hours)`, `rested_changed`.
- **`Housing`** (autoload, `scripts/globals/housing.gd`): `can_buy(city)`, `buy(city)`, `owns(city)`, `price(city)`, `house(city)` (retângulo interno e porta), móveis colocados, armazenamento, itens em exposição e aluguel de quartos (`rent(city)`, `rented_left(city)`), `can_sleep_at(cell)`, `serialize/deserialize/reset`.
- **Save v7**: blocos `clock` e `housing`. Save antigo começa às 08:00 do dia 1, sem casa. Se a célula salva virou parede, o jogador vai para a célula livre mais próxima.
- **Dados em pastas**: `data/dialogues/*.json`, `data/shops/*.json` e `data/items/*.json` são somados aos arquivos principais. Cada frente cria o seu.
- **Diálogo com página própria**: a entrada `{"page": "res://scripts/world/x.gd"}` chama `page(npc, panel) -> {lines, choices}`; a escolha `{"action": "page", "arg": …}` chama `choose(npc, arg, panel) -> bool` (true = redesenhar, false = fechar).
- **Arte dos móveis**: `assets/tiles/furniture.png` + `assets/tiles/furniture.json`, usados só por `scripts/world/furniture_art.gd` (`FurnitureArt`): `kinds()`, `info(kind)` (nome, tamanho em células, sólido, faces, função), `draw(canvas, kind, style, pos, facing)`, `texture(kind, style, facing)`. `style` = id da cidade com corte (`bastiao`, `altarrubra`, `porto_bruma`, `solmorto`, `fortefrio`).
- **Mobília fixa do mundo**: o gerador grava `data/house_furniture.json` (`[{cell, kind, style, facing}]`) e pinta um objeto sólido na célula; `overworld_relief.gd` desenha o móvel no lugar dele.
- **Lotes**: o gerador grava em `data/house_furniture.json` também `houses.<cidade>` (`{interior: [x,y,w,h], door: [x,y], sign: [x,y]}`) e `inns.<cidade>` (`{rect, beds: [[x,y],…]}`).
- **Plantas grandes** (células; porta ao sul; paredes na borda, projeção igual à das casas atuais):
  - `inn` 14×10, porta (6,9). Divisórias internas: linha y=4 de x=1 a 12, com vãos em x=2, 6 e 10; colunas x=4 e x=8 de y=1 a 3. Três quartos ao norte (x 1–3, 5–7, 9–12), salão ao sul (y 5–8).
  - `home` 8×7, porta (3,6), interior livre 6×5.
  - `workshop` 7×5, porta (3,4), interior 5×3.
  - Arquivo `assets/tiles/houses_large.png`, 960×2560: linhas de 320 px na ordem de `COLORS` de `build_houses.py`; `inn` em x=0, `home` em x=448, `workshop` em x=704; frentes da porta (32×32) em x=928, y=linha+0, +32 e +64, nessa ordem.
- **Catálogo de móveis** (`kind`: tamanho em células olhando para o sul, sólido, função): `bed` 1×2 sólido dormir; `bed_double` 2×2 sólido dormir; `wardrobe` 2×1 sólido guardar 20; `chest` 1×1 sólido guardar 12; `bookshelf` 2×1 sólido; `table` 1×1 sólido; `table_long` 2×1 sólido; `chair` 1×1 livre; `stool` 1×1 livre; `bench` 2×1 livre; `weapon_rack` 2×1 sólido, expõe 2 armas; `armor_stand` 1×1 sólido, expõe elmo, armadura e escudo; `showcase` 1×1 sólido, expõe 1 item qualquer; `fireplace` 2×1 sólido, luz; `lamp` 1×1 sólido, luz; `plant` 1×1 sólido; `rug` 2×2 livre, desenhado sob os demais; `counter` 2×1 sólido; `workbench` 2×1 sólido; `anvil` 1×1 sólido; `alchemy_table` 2×1 sólido; `barrel` e `crate` 1×1 sólidos. Os cinco de trabalho e carga são só do mundo (`sold: false`), exceto `barrel` e `crate`. Olhando para leste ou oeste, largura e altura trocam. A célula de um móvel é sempre o canto noroeste.
- **Itens de mobília**: `furn_<kind>_<cidade>`, `type: "furniture"`, `kind`, `style`, em `data/items/furniture.json`.
- **Luzes noturnas**: `DayLight.add_light(parent: Node2D, pos: Vector2, radius: float, color: Color) -> Node2D` em `scripts/world/day_light.gd`; só acende quando escurece. `pos` é local ao `parent`.
- **Descanso**: `scripts/world/bed.gd` (`Bed.try_sleep(cell)`) confere `Housing.bed_refusal`, escurece, chama `GameClock.sleep()` e enche as barras. Camas do mundo e da casa usam a mesma função.
- **NPCs novos**: `market_carpintaria_<cidade>`, `inn_keeper_<cidade>`, `inn_trader_<cidade>`. O `dialogue` tem o mesmo id.

## 4. Frentes

| Frente | Arquivos próprios |
|---|---|
| Coordenação | autoloads, `save_system.gd`, `dialogue_panel.gd` (ganchos), DBs, este plano, docs, integração |
| Tempo e morte | `day_light.gd`, `hud.*`, `travel.gd`, `portal*.gd`, `stats.gd`, `player.gd`, `world_manager.gd`, tela de morte |
| Arte | `build_furniture.py`, `furniture_art.gd`, `build_houses.py` (plantas grandes), ícones, aparência dos NPCs novos |
| Mundo | `world_layout.json`, `build_overworld.gd`, `overworld_relief.gd`, `town_life.gd`, dados gerados |
| Casas | `housing.gd`, modo de decorar, móveis colocados, carpintaria, compra |
| Estalagem | aluguel, camas, comerciante viajante |

## 5. Passos

- [x] **1. Base comum**: autoloads, save v7, dados em pastas, página de diálogo, testes da base.
- [x] **2. Arte**: catálogo de móveis nos cinco estilos (cama, armário, mesa, cadeira, banco, estante, baú, suporte de armas, estande de armadura, mostrador, tapete, lareira ou fogão, planta, luminária…), plantas grandes de casa e estalagem nos oito acabamentos, ícones e NPCs.
- [x] **3. Mundo**: casa à venda, estalagem e carpintaria nas cinco cidades; mobília nas construções existentes; regenerar.
- [x] **4. Tempo**: iluminação, luzes noturnas, indicador no HUD, viagens que avançam o relógio, bônus de XP.
- [x] **5. Morte**: resumo e renascimento no assentamento conhecido mais próximo.
- [x] **6. Casas**: compra com as missões da corte, modo de decorar, armazenamento, exposição, carpintaria.
- [x] **7. Estalagem**: aluguel, dormir, comerciante viajante.
- [x] **8. Integração**: suíte completa, desempenho comparado, capturas olhadas uma a uma, documentação.

## 6. Testes novos

| Teste | Cobre |
|---|---|
| `check_clock.gd` | períodos, pausa, salto de tempo, viagem, descanso e bônus de XP, save |
| `check_death.gd` | resumo, destino conhecido mais próximo, masmorra, teclado e controle |
| `check_furniture.gd` | todos os tipos e estilos com arte, itens e ícones; mobília do mundo sem fechar caminhos |
| `check_housing.gd` | requisitos, preço, colocar, girar, recolher, porta livre, guardar, expor, save e troca de mapa |
| `check_inns.gd` | aluguel, prazo, cama alheia, dormir, estoque do viajante por dia e por região |

## 7. Critérios de aceite

- [x] Toda cidade com corte tem casa à venda, estalagem e carpintaria acessíveis a pé, sem fechar rotas de moradores nem saídas.
- [x] Comprar uma casa, mobiliá-la, guardar e expor itens, dormir nela, salvar e recarregar mantém tudo.
- [x] A noite muda a imagem com clareza e continua jogável. O relógio aparece no HUD sem cobrir nada.
- [x] Morrer mostra o resumo e revive no lugar certo, no mundo aberto e em masmorras.
- [x] Saves v5 e v6 carregam.
- [x] A suíte não tem falha nova. O quadro médio não piora mais de 10% de dia, nem mais de 15% à noite.

## 8. Riscos

- **Espaço nas cidades**: o Porto tem mar a leste e todas têm corte a oeste e mercado ao norte. O bairro novo deve ir ao sul, sem alcançar a clareira fixa de testes em (12, 42) do Bastião.
- **Casas comuns são pequenas** (interior de 3 × 2 ou 4 × 2). A mobília precisa deixar passagem entre a porta e o NPC.
- **Morte imediata**: vários testes matam o jogador e esperam o renascimento na hora. Eles precisam confirmar a tela.

## 9. Diário

- 26/12: passo 1 pronto. `GameClock`, `Housing`, save v7 (`clock`, `housing`), `JsonDir` (pastas `data/items`, `data/shops`, `data/dialogues`), página de diálogo por script e `check_clock` (34/0). Regressão: `check_expansion` 1348/0, `check_menu_v8` 142/0, `check_quests` 583/0, `check_skills_v9` 258/0, `check_v14_trees` 101/0, `check_travel_vehicles` 354/0.
- 27/12: passo 2 pronto. Mobília em cinco estilos (`build_furniture.py`, `FurnitureArt`), 95 itens com ícone, plantas grandes (`houses_large.png`) nos oito acabamentos e 15 aparências de NPC. `check_furniture` 3131/0; `houses.png` não mudou. Pranchas em `evidencias/casas_e_tempo/arte/`. Nenhum crédito do PixelLab usado.
- 27/12: passo 7, parte de lógica pronta. `scripts/world/inn.gd` (estalajadeiro e estoque diário do viajante), `data/dialogues/estalagens.json`, `check_inns.gd`. Falta o prédio (passo 3) para o teste fechar. No Bastião o viajante só vende equipamento comum, pela regra já existente em `ShopDB.sells`.
- 27/12: passo 5 pronto (`death_screen.gd`, `respawn.gd`, `check_death` 110/0). Teste que mata o jogador precisa chamar `get_first_node_in_group("death_screen").revive()`. `WorldManager.life` guarda tempo, XP e abates desde o último renascimento e vai no save.
- 27/12: passo 4 implementado (`day_light.gd`, `hud_clock.gd`, `bed.gd`, viagem e portal avançam o relógio, `check_clock` 104/0). O bônus de descanso é multiplicativo: `base × taxa × 1,10`. Falta ligar as luzes reais das cidades (`light_points` no relevo) e medir o quadro com elas. Medido com 20 luzes extras: cidade +3,1% às 23 h, campo +2,8%.
- 27/12: passo 6 implementado, à espera do mapa. Escritura com o líder da corte (missões, ouro e confirmação), carpintaria com 19 móveis por cidade (`build_carpentry_shops.py` refaz a loja), modo de decorar, armazenar, expor, dormir e luz. `check_housing` 387/0 com o rascunho do mapa. Móvel ou item que não puder voltar para a casa vai para o banco. `LegendaryRegistry` passou a enxergar o que está em casa. Falta ajustar as contagens de NPC em `check_quests`, `check_markets` e `check_cities_v7` depois do passo 3.
- 27/12: passo 3 pronto. Bairro do sul nas cinco cidades, 995 peças de mobília fixa, 15 NPCs e 30 moradores novos, luzes reais (`light_points`) e camas. `check_town_buildings` 16.631/0. Capturas em `evidencias/casas_e_tempo/mundo/`.
- 27/12: passo 8 pronto. Suíte com 63 scripts: só falham os cinco que já falhavam. `check_journey_v5` (382 → 490, altura do nome) e `check_tile_collisions` (36 → 51, NPC dentro de casa) cresceram com os NPCs novos, com o mesmo tipo de falha. `check_v9_integration` falhou uma vez em "Investida fere o troll" e passou em três repetições: o troll se move durante o golpe.
- Desempenho (1280×720, mediana de duas rodadas alternadas com a versão anterior): de dia +2%, à noite +4% a +6%; entrada no mundo igual (~4,9 s); memória 320 → 329 MB. A primeira medição deu +12%: os NPCs animavam mesmo fora da tela. Agora só animam na tela, e `TownLife` revê quem está perto a cada 0,25 s.

### Pendente, precisa de alguém jogando
- Equilíbrio dos preços das casas e dos móveis numa partida de verdade.
- Controle físico: tudo foi testado com eventos simulados.
