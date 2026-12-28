# Casas e montarias

## Mobília, casas e estalagens

- **Móvel novo**: desenhe em `tools/build_furniture.py`, dê nome e preço em
  `tools/furniture_items.py` e rode `python tools/build_furniture.py`, depois
  `python tools/build_carpentry_shops.py` e `--import`. O móvel ganha arte nos
  cinco estilos, itens `furn_<kind>_<cidade>`, ícones e lugar na loja. Confira
  com `check_furniture.gd`.
- **Prédios das cidades**: veja [Mudar a planta das cidades](mundo.md#mudar-a-planta-das-cidades).
- **Plantas grandes** (casa à venda, haras, taverna):
  `tools/build_houses.py`, com a coluna repetida em `LARGE_PLANS` de
  `overworld_relief.gd`.
- **Mobília das construções**: em `tools/build_overworld.gd`, `INN_SETS` e
  `INN_HALL` montam a estalagem, `USE_WISH` e `USE_SET` os outros prédios das
  cidades e `HOME_WISH` as casas comuns. Rode o gerador e `check_town_buildings.gd`. Não edite
  `data/house_furniture.json` à mão.
- **Taverna de vilarejo**: entrada em `taverns` (`data/world_layout.json`) com a
  placa, a diária, o estalajadeiro e o cocheiro. Faltam ainda: a vila em
  `travel.cart.stops` e `travel.names`; as aparências em `data/appearance.json`;
  a página em `data/dialogues/estalagens.json`; a saudação em `WELCOME`
  (`scripts/world/inn.gd`); a fala do cocheiro em `data/dialogues/cocheiros.json`.
  O gerador escolhe o lote sozinho (constantes `TAVERN_*`, mobília em
  `TAVERN_SETS`). Confira com `check_homes.gd`.
- **Retorno à residência**: `CHANNEL` e `COOLDOWN` em `scripts/world/recall.gd`.
- **Ícone de mapa novo**: desenho em `tools/build_map_icons.py` (`ORDER`), a mesma
  posição em `MapIcons.NAMES` (`scenes/ui/map_icons.gd`), que também é a legenda,
  e a regra em `MapIcons.service_of`. Rode `python tools/build_map_icons.py` e
  `--import`.
- **Preços**: casas em `Housing.PRICES`, quartos em `Housing.RENTS`.
- **Viajante**: `GEAR_COUNT`, `GOODS_COUNT` e `MARKUP` em `scripts/world/inn.gd`.
  O estoque sai do que os mercados das outras cidades vendem.
- **Hora e luz**: duração do dia, períodos e bônus em
  `scripts/globals/game_clock.gd`; cores em `scripts/world/day_light.gd`.
- **Mover um grupo de caça** sem refazer o sorteio do mundo: `moved_to` no
  layout.
- **Teste que mata o jogador**: chame
  `get_first_node_in_group("death_screen").revive()`.

## Montarias e haras

- **Nova pelagem de uma espécie que já existe**: acrescente uma linha em `LOOKS`
  (`tools/build_mounts.py`) com as cores do pelo e da manta, rode
  `python tools/build_mounts.py` e `--import`. Depois crie a ficha com o mesmo id
  em `data/mounts.json`: `price` e `biomes` para vender, ou `quest` e `gift`
  (fala de quem entrega) para ser recompensa. Nada mais precisa mudar.
- **Espécie nova**: arte em `assets/mounts/src/<especie>.png` (células de 80 px;
  linhas passo sul/leste/norte e galope sul/leste/norte; coluna 0 parada e oito
  quadros), entrada em `SPECIES` com a sela da pose parada, o flanco e `behind`,
  e em `species` de `data/mounts.json` com o som (`gait_<nome>`).
- **Ajustar o cavaleiro**: `seat` em `SPECIES` move o quadril; as dobras da perna
  são as tabelas `LEG_SIDE` e `LEG_FRONT` de `scripts/visual/rider_rig.gd`.
- **Haras novo**: entrada em `stables` (`data/world_layout.json`), fala em
  `data/dialogues/haras.json` e aparência em `data/appearance.json`; depois rode
  `tools/build_overworld.gd`, que escolhe o lote sozinho (constantes
  `STABLE_*`). O que ele vende sai do bioma do lugar.
- **Animais à mostra** em cada bioma: `HERD` em `scripts/world/stable_yard.gd`.
- Confira com `check_mounts.gd --shots=<pasta>`, que mostra o cavaleiro em todas
  as direções e espécies.
