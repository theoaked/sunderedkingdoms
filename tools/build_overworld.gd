extends SceneTree
const Sacred := preload("res://scripts/world/sacred_layout.gd")
## Gerador do OVERWORLD (v7 parte 2, Agente G). Determinístico (seed fixa
## em data/world_layout.json): rodar de novo com o mesmo layout gera
## exatamente o mesmo mapa.
##
## Gera / atualiza:
##   - scenes/world/overworld_tiles.tscn   (Ground + Objects, 900 x 600)
##   - scenes/world/world_overworld.tscn   (mapa `overworld`: NPCs e nós da
##     cidade da v6, placas, zonas seguras, entradas de dungeon, spawners e,
##     desde a v7 parte 5, os NPCs das cidades/vilarejos novos e os
##     cocheiros/barqueiros da viagem rápida — `npcs` e `travel` do layout)
##   - data/regions.json                   (regiões do overworld; Cripta e
##     Caverna ficam como estão)
##   - data/hunt_sites.json                (grupos de caça das missões de
##     abate: `hunt_sites` do layout + espécie/quantidade de quests.json)
##   - data/house_furniture.json           (mobília fixa, plantas grandes e lotes
##     das casas à venda, estalagens e tavernas; ver `_furnish`)
##   - assets/tiles/world_tileset.tres      (source 1 = biome_tiles.png, com
##     colisão lida de assets/tiles/biome_tiles.json; só se ainda não existir
##     ou com `--tileset`)
##   - assets/tiles/biome_tiles.png         (PLACEHOLDER de cores chapadas,
##     só se o arquivo não existir ou com `--placeholder`; o Agente B
##     substitui pela arte real no mesmo layout)
##
## Rodar (na raiz do projeto):
##   godot --headless --path . --script res://tools/build_overworld.gd
##   (1ª vez sem biome_tiles.png: o script cria o placeholder e pede
##    `godot --headless --path . --import`; depois rode de novo)
## Opções (depois de `--`): --tileset (regrava a source 1), --placeholder
## (regrava o PNG placeholder e sai), --preview=<pasta> (PNG do mapa inteiro
## 1 px por célula + recortes 1:1 de uma cidade e de um vilarejo).
## --streets-only aplica apenas a pavimentação na cena existente.
##
## Entrada: data/world_layout.json (biomas, assentamentos, acampamentos,
## entradas de dungeon, estradas, rios, lagos, cratera, biome_mobs, npcs,
## travel). Os NPCs são colocados DEPOIS dos spawners e não mexem no
## terreno, nas regiões nem nos spawners (só acrescentam nós e placas).
## A cidade da Floresta é a cidade da v6: as células de
## scenes/world/town_tiles.tscn (tools/build_town_tiles.gd) são copiadas
## SEM deslocamento (centro em 0,0), menos a borda de 3 células, que vira
## floresta do overworld; 4 corredores (N, S, L, O) ligam o anel da cidade
## às estradas. Assim posições salvas no mapa antigo `town` valem iguais no
## `overworld` (migração do save = só trocar o map_id).
##
## ATENÇÃO: sobrescreve as cenas acima (pinturas à mão no editor se perdem).

const LAYOUT_PATH := "res://data/world_layout.json"
const BIOME_JSON := "res://assets/tiles/biome_tiles.json"
const BIOME_PNG := "res://assets/tiles/biome_tiles.png"
const WORLD_PNG := "res://assets/tiles/world_tiles.png"
const TILESET_PATH := "res://assets/tiles/world_tileset.tres"
const TOWN_TILES := "res://scenes/world/town_tiles.tscn"
const TOWN_BUILDER := "res://tools/build_town_tiles.gd"
const TILES_SCENE := "res://scenes/world/overworld_tiles.tscn"
const WORLD_SCENE := "res://scenes/world/world_overworld.tscn"
const REGIONS_PATH := "res://data/regions.json"
const QUESTS_PATH := "res://data/quests.json"
const HUNT_SITES_PATH := "res://data/hunt_sites.json"
const FURNITURE_PATH := "res://data/house_furniture.json"
const TILE := 32
const BIOME_SOURCE := 1

## Arredores do Bastião (células globais): mata mansa do começo do jogo.
const TOWN_MIN := Vector2i(-70, -60)
const TOWN_MAX := Vector2i(70, 52)

## Tamanhos (meia largura/altura, sem contar o centro).
const RUIN_HALF := Vector2i(17, 14)
const VILLAGE_HALF := Vector2i(11, 9)
const VILLAGE_WING := 4
const CAMP_R := 7
const DUNGEON_R := 3

enum T { LAND, SEA_DEEP, SEA_SHALLOW, BEACH, MOUNTAIN, WATER, BANK, CRATER, LAVA, PASS, CRATER_WALL }
const BIOMES := ["forest", "plains", "desert", "snow", "cataclysm"]
enum B { FOREST, PLAINS, DESERT, SNOW, CATACLYSM }

## Região de chunk (células) para as regiões por bioma/faixa.
const REGION_CHUNK := 10
## Chunk dos spawners espalhados e chance por faixa.
const SPAWN_CHUNK := 21
const SPAWN_CHANCE := {"road": 0.5, "wild": 0.75, "deep": 0.85, "pass": 1.0, "rim": 0.95, "core": 1.0}
const SPAWN_MIN_DIST := 6
## Distância mínima (células) entre spawner e cidade/vilarejo/entrada.
const SPAWN_KEEPOUT := 10
## Portão norte do Bastião: nenhum ponto de surgimento de criatura agressiva
## a menos disto. Um mob vai no máximo a 22,5 células do ponto dele
## (EnemySpawner: leash_range 360 px × LEASH_MULT 2).
const NORTH_GATE := Vector2i(0, -38)
const GATE_CLEAR := 24
## Escadas da Cripta e da Caverna (iguais às de TOWN_NODES).
const CRYPT_CELL := Vector2i(-40, -47)
const CAVE_CELL := Vector2i(63, -48)
## Folga em volta dos desembarques do barco.
const LANDING_KEEPOUT := 12
## Folga entre uma clareira do layout e os pontos de surgimento.
const CLEARING_KEEPOUT := 4
## Grupos de caça: distância mínima à estrada e espaçamentos tentados, do
## mais folgado ao mínimo (comum / elite / acampamento e ruína).
const HUNT_ROAD_GAP := 4
const HUNT_GAPS := [9, 8, 7, 6]
const HUNT_GAPS_ELITE := [20, 18, 16, 14]
const HUNT_GAPS_INNER := [7, 6, 5, 4]

const OBJ_NAMES := ["desert_rock", "cactus_0", "cactus_1", "palm_tree", "desert_skull", "snow_rock",
	"ice_crystal", "pine_snow_0", "pine_snow_1", "crystal_glow", "meteor_rock", "tall_tree_0",
	"tall_tree_1", "tribal_tent", "tribal_totem", "campfire", "well", "market_stall", "signpost",
	"barrel", "fence_h", "fence_v"]

## Cores do placeholder (e base das cores da prévia). Nome -> cor.
const PH_COLORS := {
	"plains_grass_0": Color(0.36, 0.52, 0.25), "plains_grass_1": Color(0.33, 0.49, 0.23),
	"plains_grass_2": Color(0.39, 0.55, 0.28), "plains_flowers": Color(0.38, 0.53, 0.26),
	"road_cobble_0": Color(0.52, 0.50, 0.46), "road_cobble_1": Color(0.48, 0.46, 0.42),
	"road_dirt_0": Color(0.50, 0.40, 0.27), "road_dirt_1": Color(0.47, 0.37, 0.25),
	"sand_0": Color(0.80, 0.72, 0.52), "sand_1": Color(0.77, 0.69, 0.49), "beach_sand": Color(0.84, 0.77, 0.58),
	"sea_shallow": Color(0.30, 0.55, 0.70), "sea_deep_0": Color(0.10, 0.24, 0.45), "sea_deep_1": Color(0.11, 0.26, 0.48),
	"dock_wood_0": Color(0.45, 0.32, 0.20), "dock_wood_1": Color(0.42, 0.30, 0.18),
	"desert_sand_0": Color(0.85, 0.65, 0.40), "desert_sand_1": Color(0.82, 0.62, 0.37),
	"desert_sand_2": Color(0.88, 0.68, 0.43), "dune_ridge": Color(0.75, 0.55, 0.32),
	"desert_rock": Color(0.50, 0.38, 0.28), "cracked_earth": Color(0.62, 0.45, 0.30),
	"oasis_water": Color(0.18, 0.45, 0.50), "sandstone_floor": Color(0.78, 0.64, 0.45),
	"sandstone_wall_0": Color(0.62, 0.48, 0.32), "sandstone_wall_1": Color(0.58, 0.45, 0.30),
	"adobe_wall_0": Color(0.66, 0.46, 0.33), "adobe_wall_1": Color(0.62, 0.43, 0.31),
	"cactus_0": Color(0.25, 0.50, 0.25), "cactus_1": Color(0.22, 0.46, 0.22), "palm_tree": Color(0.20, 0.45, 0.18),
	"desert_skull": Color(0.92, 0.90, 0.82),
	"snow_0": Color(0.90, 0.92, 0.95), "snow_1": Color(0.86, 0.89, 0.93), "snow_2": Color(0.93, 0.94, 0.97),
	"ice_0": Color(0.70, 0.82, 0.90), "frozen_water": Color(0.45, 0.62, 0.78), "snow_path": Color(0.75, 0.74, 0.72),
	"snow_rock": Color(0.52, 0.55, 0.60), "ice_crystal": Color(0.60, 0.85, 0.95),
	"snow_stone_wall_0": Color(0.50, 0.52, 0.56), "snow_stone_wall_1": Color(0.46, 0.48, 0.52),
	"timber_wall_0": Color(0.40, 0.28, 0.18), "timber_wall_1": Color(0.37, 0.26, 0.16),
	"pine_snow_0": Color(0.14, 0.32, 0.22), "pine_snow_1": Color(0.12, 0.29, 0.20),
	"ruin_wall_0": Color(0.42, 0.42, 0.42), "ruin_wall_1": Color(0.38, 0.38, 0.38),
	"scorched_earth_0": Color(0.28, 0.20, 0.17), "scorched_earth_1": Color(0.25, 0.18, 0.15),
	"ash_0": Color(0.36, 0.34, 0.33), "obsidian_0": Color(0.15, 0.12, 0.16), "obsidian_wall": Color(0.08, 0.06, 0.10),
	"lava": Color(0.90, 0.35, 0.08), "crystal_glow": Color(0.65, 0.30, 0.85), "meteor_rock": Color(0.30, 0.22, 0.22),
	"forest_floor_0": Color(0.24, 0.33, 0.17), "forest_floor_1": Color(0.22, 0.30, 0.15),
	"tall_tree_0": Color(0.10, 0.25, 0.10), "tall_tree_1": Color(0.12, 0.28, 0.10),
	"tribal_tent": Color(0.55, 0.35, 0.22), "tribal_totem": Color(0.45, 0.25, 0.15), "campfire": Color(0.95, 0.55, 0.15),
	"mountain_wall": Color(0.30, 0.28, 0.27),
	"well": Color(0.45, 0.45, 0.50), "market_stall": Color(0.60, 0.30, 0.25), "signpost": Color(0.55, 0.40, 0.25),
	"barrel": Color(0.45, 0.30, 0.18), "fence_h": Color(0.48, 0.35, 0.22), "fence_v": Color(0.48, 0.35, 0.22),
	"house_roof_0": Color(0.50, 0.22, 0.18), "house_roof_1": Color(0.42, 0.20, 0.17),
}

## Nós da cidade da v6 (eram do world_town.tscn), mesmas posições: o mapa
## antigo `town` está colado em 0,0. ExtResources: 1_enemy, 2_npc,
## 3_spawner, 4_pickup, 6_safe, 7_exit.
const TOWN_NODES := """
[node name="SafeZone" type="Node2D" parent="."]
script = ExtResource("6_safe")
position = Vector2(-112, -32)
size = Vector2(2720, 2368)

[node name="PlayerSpawn" type="Marker2D" parent="." groups=["spawn_point"]]
position = Vector2(-16, -16)

[node name="FromCrypt" type="Marker2D" parent="." groups=["spawn_point"]]
position = Vector2(-1264, -1424)

[node name="FromCave" type="Marker2D" parent="." groups=["spawn_point"]]
position = Vector2(2032, -1456)

[node name="CryptEntrance" type="Area2D" parent="."]
position = Vector2(-1264, -1488)
script = ExtResource("7_exit")
target_map = "crypt"
target_spawn = "PlayerSpawn"
prompt = "E para descer à Cripta"

[node name="CaveEntrance" type="Area2D" parent="."]
position = Vector2(2032, -1520)
script = ExtResource("7_exit")
target_map = "cave"
target_spawn = "PlayerSpawn"
prompt = "E para entrar na Caverna"

[node name="HerbPickup1" parent="." instance=ExtResource("4_pickup")]
position = Vector2(-1936, 944)
item_id = "healing_herb"
count = 1

[node name="HerbPickup2" parent="." instance=ExtResource("4_pickup")]
position = Vector2(752, 1296)
item_id = "healing_herb"
count = 1

[node name="HerbPickup3" parent="." instance=ExtResource("4_pickup")]
position = Vector2(-2032, 368)
item_id = "healing_herb"
count = 1

[node name="HerbPickup4" parent="." instance=ExtResource("4_pickup")]
position = Vector2(-1776, 944)
item_id = "healing_herb"
count = 1
"""

## Spawners da cidade da v6: [nome, posição px, mob_id]. Os citados em
## `nodes` de um grupo de caça trocam de posição (`_town_moved`).
const TOWN_SPAWNERS := [
	["RatSpawn1", Vector2(-368, 1296), "rat"], ["RatSpawn2", Vector2(688, 1296), "rat"],
	["RatSpawn3", Vector2(624, 1296), "rat"], ["SlimeSpawn1", Vector2(-1904, 848), "slime"],
	["SlimeSpawn2", Vector2(-1776, 912), "slime"], ["BatSpawn1", Vector2(-1840, 784), "bat"],
	["WolfSpawn1", Vector2(-720, -1840), "wolf"], ["WolfSpawn2", Vector2(656, -1584), "wolf"],
	["SpiderSpawn1", Vector2(1200, -2192), "spider"], ["SpiderSpawn2", Vector2(-1808, -528), "spider"],
	["SpiderSpawn3", Vector2(-2064, 432), "spider"], ["SpiderSpawn4", Vector2(1584, 848), "spider"],
	["SkeletonSpawn1", Vector2(-1360, -1456), "skeleton"], ["SkeletonSpawn2", Vector2(-1168, -1520), "skeleton"],
	["BatSpawn2", Vector2(-1328, -1552), "bat"], ["GoblinSpawn1", Vector2(1552, -1488), "goblin"],
	["GoblinSpawn2", Vector2(1616, -1232), "goblin"], ["GoblinArcherSpawn", Vector2(1648, -1360), "goblin_archer"],
	["GoblinSpawn3", Vector2(1712, 912), "goblin"], ["TrollSpawn", Vector2(1776, -464), "troll"],
	["OrcSpawn", Vector2(1680, -560), "orc"],
]

## Os limites de bioma, costa e montanha foram desenhados numa grade de
## REF_SIZE células; o terreno converte cada célula para ela, então o mapa
## pode crescer sem redesenhar as fronteiras.
const REF_SIZE := Vector2(600, 450)

var W := 900
var H := 600
var ORIGIN := Vector2i(-165, -307)

var _layout: Dictionary
var _rng := RandomNumberGenerator.new()
var _n_warp := FastNoiseLite.new()
var _n_detail := FastNoiseLite.new()
var _n_cluster := FastNoiseLite.new()
var _n_lava := FastNoiseLite.new()

# Tabela de tiles: código (índice) -> nome / source / coords / colisão.
var _names: Array[String] = []
var _src: PackedInt32Array = PackedInt32Array()
var _atlas: Array[Vector2i] = []
var _colt: PackedByteArray = PackedByteArray()  # 0 livre, 1 full, 2 obj
var _code_of: Dictionary = {}
var _code_by_src: Dictionary = {}

# Grades (índice = v * W + u).
var _biome := PackedByteArray()
var _terr := PackedByteArray()
var _ground := PackedInt32Array()
var _obj := PackedInt32Array()
var _road := PackedByteArray()      # 1 estrada, 2 trilha
var _foot := PackedByteArray()      # 1 estrutura (bloqueia estrada), 2 estrutura passável
var _keepout := PackedByteArray()   # 1 = sem spawner genérico
var _road_dist := PackedInt32Array()
var _walk := PackedByteArray()
var _reach := PackedByteArray()

## Plano de estruturas: célula global -> [ground_code, obj_code] (-1 = não mexe).
var _plan: Dictionary = {}
var _settle: Dictionary = {}        # id -> settlement dict (+ "half")
var _signs: Array = []              # {id, name, cell, kind}
var _safe_zones: Array = []         # {id, rect: Rect2i}
var _exits: Array = []              # {id, name, cell, map_id}
var _spawners: Array = []           # {name, cell, mob_id, pool}
var _spawn_cells: Dictionary = {}
var _chest_cells: Array[Vector2i] = []
var _hunts: Array = []              # {site, mob_id, count, points}
var _town_moved: Dictionary = {}    # nó da cidade -> {cell, site}
var _camp_spawn: Array = []         # [cell, pool]
var _ruin_spawn: Array = []
var _passes: Array = []             # {id, name, a: Vector2i, b: Vector2i, rect: Rect2i}
var _astar: AStarGrid2D
## v7 parte 5: NPCs novos {node, npc_id, name, dialogue, shop, cell, place,
## travel_net, travel_stop, arrive} e células já ocupadas por NPC.
var _npcs: Array = []
var _npc_cells: Dictionary = {}

var _done := false
var _t0 := 0

func _process(_delta: float) -> bool:
	# 1º frame (não no _init): autoloads registrados, scripts compilam.
	if not _done:
		_done = true
		quit(_run())
	return false

func _run() -> int:
	_t0 = Time.get_ticks_msec()
	var args := OS.get_cmdline_user_args()
	var force_ph := "--placeholder" in args
	if force_ph or not FileAccess.file_exists(BIOME_PNG):
		_make_placeholder()
		print("Placeholder gravado em %s. Rode `godot --headless --path . --import` e depois este script de novo." % BIOME_PNG)
		return 0
	if not ResourceLoader.exists(BIOME_PNG):
		push_error("%s existe mas não foi importado: rode `godot --headless --path . --import`." % BIOME_PNG)
		return 1
	_layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	if _layout == null or _layout.is_empty():
		push_error("Layout inválido: %s" % LAYOUT_PATH)
		return 1
	W = int(_layout["size"][0])
	H = int(_layout["size"][1])
	ORIGIN = Vector2i(int(_layout["origin"][0]), int(_layout["origin"][1]))
	if "--streets-only" in args:
		_build_tile_table()
		var tiles := (load(TILES_SCENE) as PackedScene).instantiate()
		_finish_streets(tiles.get_node("Ground"), tiles.get_node("Objects"))
		return _save_tiles(tiles)
	var seed_v := int(_layout.get("seed", 20261222))
	_rng.seed = seed_v
	for i in 4:
		var n: FastNoiseLite = [_n_warp, _n_detail, _n_cluster, _n_lava][i]
		n.seed = seed_v + i * 101
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_warp.frequency = 0.012
	_n_warp.fractal_octaves = 3
	_n_detail.frequency = 0.08
	_n_cluster.frequency = 0.05
	_n_lava.frequency = 0.07

	var err := _ensure_tileset("--tileset" in args)
	if err != OK:
		return 1
	_ensure_blend_source()
	_build_tile_table()
	_alloc()
	_step("tabelas")
	_compute_terrain()
	_step("terreno")
	_plan_structures()
	_step("estruturas")
	_build_roads()
	_step("estradas")
	_compute_road_distance()
	_paint_base()
	_paint_roads()
	_apply_plan()
	_decorate()
	_reserve_points(3)
	_place_landmarks()
	_reserve_points(1)
	_step("pintura")
	_expand_districts()
	_index_story_cells()
	_open_clearings()
	_compute_walk_and_reach()
	_step("bairros e alcance")
	# Os grupos de caça escolhem o lugar antes da fauna sorteada.
	_place_hunts()
	_place_spawners()
	_place_hunts(true)
	_step("spawners (%d)" % _spawners.size())
	# Vêm depois dos sorteios: o resto do mundo não sai do lugar.
	_expand_south()
	_step("bairro do sul e mobília")
	_space_trees()
	_place_sacred_sites()
	_step("árvores espaçadas")
	_compute_blend()
	_place_npcs()
	_step("npcs (%d)" % _npcs.size())
	err = _write_regions()
	if err != OK:
		return 1
	err = _write_furniture()
	if err != OK:
		return 1
	err = _write_hunt_sites()
	if err != OK:
		return 1
	err = _write_tiles_scene()
	if err != OK:
		return 1
	err = _write_world_scene()
	if err != OK:
		return 1
	_step("cenas")
	for a in args:
		if a.begins_with("--preview="):
			_write_previews(a.substr("--preview=".length()))
	_step("fim")
	return 0

func _step(what: String) -> void:
	print("[build_overworld] %s: %d ms" % [what, Time.get_ticks_msec() - _t0])

# ===================================================================== tiles

func _ensure_tileset(force: bool) -> int:
	var ts: TileSet = load(TILESET_PATH)
	if ts == null:
		push_error("TileSet não encontrado: %s (rode build_town_tiles.gd -- --tileset)" % TILESET_PATH)
		return FAILED
	if ts.has_source(BIOME_SOURCE) and not force:
		return OK
	if ts.has_source(BIOME_SOURCE):
		ts.remove_source(BIOME_SOURCE)
	var bj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BIOME_JSON))
	var src := TileSetAtlasSource.new()
	src.texture = load(BIOME_PNG)
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, BIOME_SOURCE)
	var h := TILE / 2.0
	var tiles: Dictionary = bj["tiles"]
	for tile_name: String in tiles:
		var e: Array = tiles[tile_name]
		var coords := Vector2i(int(e[0]), int(e[1]))
		src.create_tile(coords)
		var data := src.get_tile_data(coords, 0)
		data.set_custom_data("name", tile_name)
		var col := String(e[2])
		if col == "full":
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]))
		elif col == "obj":
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-11, -8), Vector2(11, -8), Vector2(11, 14), Vector2(-11, 14)]))
	var err := ResourceSaver.save(ts, TILESET_PATH)
	if err != OK:
		push_error("Falha ao salvar TileSet: %d" % err)
		return err
	print("TileSet: source %d (biome_tiles) gravada com %d tiles." % [BIOME_SOURCE, tiles.size()])
	return OK

func _build_tile_table() -> void:
	var town_script: Script = load(TOWN_BUILDER)
	var town_tiles: Dictionary = town_script.get_script_constant_map()["TILES"]
	for tile_name: String in town_tiles:
		var col := String(town_tiles[tile_name][1])
		_add_tile(tile_name, 0, town_tiles[tile_name][0], col)
	var bj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BIOME_JSON))
	var tiles: Dictionary = bj["tiles"]
	for tile_name: String in tiles:
		var e: Array = tiles[tile_name]
		_add_tile(tile_name, BIOME_SOURCE, Vector2i(int(e[0]), int(e[1])), String(e[2]))

func _add_tile(tile_name: String, source: int, coords: Vector2i, col: String) -> void:
	var code := _names.size()
	_names.append(tile_name)
	_src.append(source)
	_atlas.append(coords)
	_colt.append(1 if col == "full" else (2 if col == "obj" else 0))
	_code_of[tile_name] = code
	_code_by_src["%d:%d:%d" % [source, coords.x, coords.y]] = code

func _c(tile_name: String) -> int:
	if not _code_of.has(tile_name):
		push_error("tile desconhecido: %s" % tile_name)
		return -1
	return int(_code_of[tile_name])

## Sorteio ponderado de nome de tile -> código.
func _pick(names: Array, weights: Array) -> int:
	var total := 0.0
	for w in weights:
		total += float(w)
	var r := _rng.randf() * total
	for i in names.size():
		r -= float(weights[i])
		if r <= 0.0:
			return _c(names[i])
	return _c(names[-1])

# ===================================================================== grades

func _alloc() -> void:
	var n := W * H
	_biome.resize(n)
	_terr.resize(n)
	_ground.resize(n)
	_ground.fill(-1)
	_obj.resize(n)
	_obj.fill(-1)
	_road.resize(n)
	_foot.resize(n)
	_keepout.resize(n)
	_road_dist.resize(n)
	_walk.resize(n)
	_reach.resize(n)

func _in(g: Vector2i) -> bool:
	var u := g.x - ORIGIN.x
	var v := g.y - ORIGIN.y
	return u >= 0 and v >= 0 and u < W and v < H

func _idx(g: Vector2i) -> int:
	return (g.y - ORIGIN.y) * W + (g.x - ORIGIN.x)

func _cell(i: int) -> Vector2i:
	return Vector2i(i % W, i / W) + ORIGIN

func _in_town(g: Vector2i) -> bool:
	return g.x >= TOWN_MIN.x and g.x <= TOWN_MAX.x and g.y >= TOWN_MIN.y and g.y <= TOWN_MAX.y

func _v2(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

func _settlement_half(s: Dictionary) -> Vector2i:
	match String(s["type"]):
		"city", "port":
			return CITY_RECT.size / 2
		"ruin":
			return RUIN_HALF
	return VILLAGE_HALF

# ===================================================================== terreno

const STRETCH_STEP := 4

func _compute_terrain() -> void:
	var crater: Dictionary = _layout["crater"]
	var cc := _v2(crater["center"])
	var cr := float(crater["radius"])
	var ring := float(crater["ring"])
	var pass_dirs: Array = []
	for p: Dictionary in crater["passes"]:
		pass_dirs.append(Vector2(float(p["dir"][0]), float(p["dir"][1])).normalized())
	var rivers: Array = _layout.get("rivers", [])
	var lakes: Array = _layout.get("lakes", [])
	# As fronteiras foram desenhadas num mapa de 900 x 600. WorldStretch diz de
	# que ponto daquele desenho veio cada célula.
	var sx := 900.0 / REF_SIZE.x
	var sy := 600.0 / REF_SIZE.y
	var river_mult := (sx + sy) / 2.0
	# A conta exata só a cada STRETCH_STEP células; no meio, interpola.
	var columns := W / STRETCH_STEP + 2
	var origin := PackedVector2Array()
	for cv in H / STRETCH_STEP + 2:
		for cu in columns:
			origin.append(WorldStretch.to_base(Vector2(cu, cv) * STRETCH_STEP + Vector2(ORIGIN)) - Vector2(-165, -307))
	for v in H:
		for u in W:
			var g := Vector2i(u, v) + ORIGIN
			var i := v * W + u
			# Coordenadas na grade de referência (fronteiras proporcionais).
			var cu := u / STRETCH_STEP
			var cv := v / STRETCH_STEP
			var fu := float(u % STRETCH_STEP) / STRETCH_STEP
			var k := cv * columns + cu
			var at := origin[k].lerp(origin[k + 1], fu).lerp(origin[k + columns].lerp(origin[k + columns + 1], fu), float(v % STRETCH_STEP) / STRETCH_STEP)
			var ru := at.x / sx
			var rv := at.y / sy
			var nw := _n_warp.get_noise_2d(ru, rv)
			var nw2 := _n_warp.get_noise_2d(ru + 1000, rv + 500)
			# --- bioma (bordas orgânicas)
			var b: int = B.PLAINS
			var dcr := Vector2(g - cc).length() + _n_detail.get_noise_2d(u, v) * 2.0
			if dcr < cr + ring:
				b = B.CATACLYSM
			elif rv < 125 + nw * 26.0:
				b = B.SNOW
			elif rv > 320 + nw2 * 24.0 and ru < 430 + nw * 20.0:
				b = B.DESERT
			elif ru < 205 + nw2 * 26.0:
				b = B.FOREST
			_biome[i] = b
			# --- terreno
			var t: int = T.LAND
			var east := 572.0 + _n_warp.get_noise_1d(rv * 1.7) * 12.0
			var south := 427.0 + _n_warp.get_noise_1d(ru * 1.7 + 3000.0) * 10.0
			var dsea := minf((east - ru) * sx, (south - rv) * sy)
			if dsea < -3.0:
				t = T.SEA_DEEP
			elif dsea < 0.0:
				t = T.SEA_SHALLOW
			elif dsea < 4.0:
				t = T.BEACH
			if u < 2 + absf(nw) * 4.0 or v < 2 + absf(nw2) * 4.0:
				t = T.MOUNTAIN
			if b == B.CATACLYSM:
				if dcr < cr:
					t = T.CRATER
					var nl := _n_lava.get_noise_2d(u, v)
					if dcr > 9.0 and nl > 0.42:
						t = T.LAVA
					elif dcr > 9.0 and _n_lava.get_noise_2d(u + 777, v - 333) > 0.55:
						t = T.CRATER_WALL
				else:
					t = T.MOUNTAIN
				for d: Vector2 in pass_dirs:
					var rel := Vector2(g - cc)
					var along := rel.dot(d)
					var perp := absf(rel.x * d.y - rel.y * d.x)
					if along > cr - 10.0 and along < cr + ring + 4.0 and perp <= 3.5:
						t = T.PASS
			if t == T.LAND or t == T.BEACH:
				for ri in rivers.size():
					var river: Array = rivers[ri]
					if not _near_polyline(Vector2(g), river, 8.0):
						continue
					var dr := _dist_polyline(Vector2(g), river)
					var wdeep := 1.6 + _n_detail.get_noise_2d(u * 0.5, v * 0.5) * 0.8
					wdeep *= river_mult
					if dr < wdeep:
						t = T.WATER
					elif dr < wdeep + 1.5:
						t = T.BANK
				for lk: Dictionary in lakes:
					var lc := _v2(lk["cell"])
					var lr := float(lk["r"]) + _n_detail.get_noise_2d(u, v) * 1.5
					var dl := Vector2(g - lc).length()
					if dl < lr:
						t = T.WATER
					elif dl < lr + 1.5 and t != T.WATER:
						t = T.BANK
			_terr[i] = t
	# Assentamentos/acampamentos/entradas: chão firme e bioma declarado.
	for s: Dictionary in _layout["settlements"]:
		var half := _settlement_half(s)
		if String(s["type"]) in ["city", "port"]:
			var area := Rect2i(CITY_RECT.position + _v2(s["cell"]), CITY_RECT.size).grow(4)
			if bool(s.get("town_block", false)):
				area = Rect2i(TOWN_MIN, TOWN_MAX - TOWN_MIN + Vector2i.ONE)
			_force_rect(area, BIOMES.find(String(s["biome"])), T.LAND)
			continue
		_force_area(_v2(s["cell"]), half + Vector2i(3, 3), BIOMES.find(String(s["biome"])), T.LAND)
	for c: Dictionary in _layout["camps"]:
		_force_area(_v2(c["cell"]), Vector2i(CAMP_R + 2, CAMP_R + 2), BIOMES.find(String(c["biome"])), T.LAND)
	for d: Dictionary in _layout["dungeons"]:
		var bi := BIOMES.find(String(d["biome"]))
		_force_area(_v2(d["cell"]), Vector2i(DUNGEON_R + 2, DUNGEON_R + 2), bi, T.CRATER if bi == B.CATACLYSM else T.LAND)
	# Passagens da cratera: corredor e retângulo da região.
	for p: Dictionary in crater["passes"]:
		var d := Vector2(float(p["dir"][0]), float(p["dir"][1])).normalized()
		var a := cc + Vector2i((d * (cr - 6.0)).round())
		var bb := cc + Vector2i((d * (cr + ring + 3.0)).round())
		var r := Rect2i(Vector2i(mini(a.x, bb.x), mini(a.y, bb.y)), Vector2i.ZERO).expand(Vector2i(maxi(a.x, bb.x), maxi(a.y, bb.y))).grow(3)
		_passes.append({"id": String(p["id"]), "name": String(p["name"]), "a": a, "b": bb, "rect": r})

func _force_area(c: Vector2i, half: Vector2i, b: int, t: int) -> void:
	_force_rect(Rect2i(c - half, half * 2 + Vector2i.ONE), b, t)

func _force_rect(r: Rect2i, b: int, t: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var g := Vector2i(x, y)
			if not _in(g):
				continue
			var i := _idx(g)
			_biome[i] = b
			_terr[i] = t

## Teste barato (caixa de cada trecho) antes de `_dist_polyline`.
func _near_polyline(p: Vector2, pts: Array, margin: float) -> bool:
	for k in pts.size() - 1:
		if p.x >= minf(pts[k][0], pts[k + 1][0]) - margin and p.x <= maxf(pts[k][0], pts[k + 1][0]) + margin \
				and p.y >= minf(pts[k][1], pts[k + 1][1]) - margin and p.y <= maxf(pts[k][1], pts[k + 1][1]) + margin:
			return true
	return false

func _dist_polyline(p: Vector2, pts: Array) -> float:
	var best := INF
	for k in pts.size() - 1:
		var a := Vector2(float(pts[k][0]), float(pts[k][1]))
		var b := Vector2(float(pts[k + 1][0]), float(pts[k + 1][1]))
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

# ===================================================================== estruturas

func _plan_set(g: Vector2i, ground: int, obj: int, passable: bool) -> void:
	if not _in(g):
		return
	_plan[g] = [ground, obj]
	_foot[_idx(g)] = 2 if passable else 1

func _plan_structures() -> void:
	for s: Dictionary in _layout["settlements"]:
		var sid := String(s["id"])
		var c := _v2(s["cell"])
		var half := _settlement_half(s)
		var entry := s.duplicate()
		entry["half"] = half
		_settle[sid] = entry
		_lot_place = sid
		match String(s["type"]):
			"city", "port":
				if bool(s.get("town_block", false)):
					_plan_town_patches()
				_plan_town(sid)
			"ruin":
				_plan_city(c, half, String(s["biome"]), false, true)
			_:
				_plan_village(c, half, String(s["biome"]))
		var sign_cell := c + (Vector2i(-4, -5) if _is_city(sid) else Vector2i(-2, -2))
		_signs.append({"id": sid, "name": String(s["name"]), "cell": sign_cell, "kind": String(s["type"]), "post": true})
		if String(s["type"]) != "ruin":
			# A zona do Bastião está em TOWN_NODES e a região dele é `town_walls`.
			if not bool(s.get("town_block", false)):
				_safe_zones.append({"id": sid, "rect": _safe_rect_of(sid)})
		_mark_keepout(Rect2i(c - half, half * 2 + Vector2i.ONE).grow(SPAWN_KEEPOUT))
	for cp: Dictionary in _layout["camps"]:
		_plan_camp(cp)
	for d: Dictionary in _layout["dungeons"]:
		_plan_dungeon(d)
	_mark_keepout(Rect2i(TOWN_MIN, TOWN_MAX - TOWN_MIN + Vector2i.ONE).grow(2))
	for y in range(-GATE_CLEAR, GATE_CLEAR + 1):
		for x in range(-GATE_CLEAR, GATE_CLEAR + 1):
			var g := NORTH_GATE + Vector2i(x, y)
			if Vector2(x, y).length() < GATE_CLEAR and _in(g):
				_keepout[_idx(g)] = 1
	# Quem desembarca do barco não chega no meio de um encontro.
	for l: Dictionary in _layout.get("travel", {}).get("landings", []):
		_mark_keepout(Rect2i(_v2(l["near"]), Vector2i.ONE).grow(LANDING_KEEPOUT))
	for cl: Dictionary in _layout.get("clearings", []):
		_mark_keepout(_clearing_rect(cl).grow(CLEARING_KEEPOUT))

func _mark_keepout(r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var g := Vector2i(x, y)
			if _in(g):
				_keepout[_idx(g)] = 1

func _clearing_rect(cl: Dictionary) -> Rect2i:
	var half := _v2(cl["half"])
	return Rect2i(_v2(cl["cell"]) - half, half * 2 + Vector2i.ONE)

## Clareiras fixas do layout: tira árvores e troca chão bloqueado por grama.
## Roda depois da decoração para não mudar o sorteio do resto do mapa.
func _open_clearings() -> void:
	for cl: Dictionary in _layout.get("clearings", []):
		var r := _clearing_rect(cl)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var i := _idx(Vector2i(x, y))
				_obj[i] = -1
				if _blocked_code(_ground[i]):
					_ground[i] = _c("grass_0")
	# No campo, nada de árvore ou pedra em cima dos pontos das histórias nem dos
	# pontos de criaturas do Bastião.
	var open_cells: Array = _story_cells.keys()
	for e: Array in TOWN_SPAWNERS:
		open_cells.append(_town_cell(e[1]))
	for c: Vector2i in open_cells:
		if not _in(c) or _foot[_idx(c)] != 0:
			continue
		for y in range(-1, 2):
			for x in range(-1, 2):
				var g := c + Vector2i(x, y)
				if _in(g) and _foot[_idx(g)] == 0 and (g == c or not g in _chest_cells):
					_obj[_idx(g)] = -1

func _code_from_layer(layer: TileMapLayer, g: Vector2i) -> int:
	var s := layer.get_cell_source_id(g)
	if s < 0:
		return -1
	var ac := layer.get_cell_atlas_coords(g)
	return int(_code_by_src.get("%d:%d:%d" % [s, ac.x, ac.y], -1))

func _style(biome: String, ruin: bool) -> Dictionary:
	if ruin:
		return {"wall": ["ruin_wall_0", "ruin_wall_1"], "house": ["ruin_wall_0", "ruin_wall_1"],
			"street": ["snow_path", "snow_1"], "floor": ["snow_0", "snow_path"], "fence": false}
	match biome:
		"desert":
			return {"wall": ["sandstone_wall_0", "sandstone_wall_1"], "house": ["adobe_wall_0", "adobe_wall_1"],
				"street": ["sandstone_floor", "sandstone_floor"], "floor": ["wood_0", "wood_1"], "path": ["road_dirt_0", "road_dirt_1"]}
		"snow":
			return {"wall": ["snow_stone_wall_0", "snow_stone_wall_1"], "house": ["timber_wall_0", "timber_wall_1"],
				"street": ["snow_path", "snow_path"], "floor": ["wood_0", "wood_1"], "path": ["snow_path", "snow_path"]}
		"forest":
			return {"wall": ["town_wall_0", "town_wall_1"], "house": ["house_wall_0", "house_wall_1"],
				"street": ["paving_0", "paving_1"], "floor": ["wood_0", "wood_1"], "path": ["dirt_0", "dirt_1"]}
	return {"wall": ["stone_wall_0", "stone_wall_1"], "house": ["house_wall_0", "house_wall_1"],
		"street": ["road_cobble_0", "road_cobble_1"], "floor": ["wood_0", "wood_1"], "path": ["road_dirt_0", "road_dirt_1"]}

## Cidade murada (ou ruína): muralha com 4 portões, ruas em cruz, praça,
## casas (abertas com porta ou fechadas com telhado), poço e barracas.
func _plan_city(c: Vector2i, half: Vector2i, biome: String, port: bool, ruin: bool) -> void:
	var st := _style(biome, ruin)
	for dy in range(-half.y, half.y + 1):
		for dx in range(-half.x, half.x + 1):
			var g := c + Vector2i(dx, dy)
			var edge := absi(dx) == half.x or absi(dy) == half.y
			var street := absi(dx) <= 1 or absi(dy) <= 1
			var plaza := absi(dx) <= 5 and absi(dy) <= 4
			if edge:
				var gate := (absi(dy) == half.y and absi(dx) <= 1) or (absi(dx) == half.x and absi(dy) <= 1)
				if gate:
					_plan_set(g, _pick(st["street"], [3, 1]), -1, true)
				elif ruin and _rng.randf() < 0.28:
					_plan_set(g, _pick(st["floor"], [3, 1]), _c("snow_rock") if _rng.randf() < 0.3 else -1, false)
				else:
					_plan_set(g, _pick(st["wall"], [3, 1]), -1, false)
			elif street or plaza:
				_plan_set(g, _pick(st["street"], [3, 1]), -1, true)
			else:
				_plan_set(g, _pick(st["floor"], [3, 1]) if ruin else -1, -1, false)
	# Casas por quadrante.
	for sy in [-1, 1]:
		for sx in [-1, 1]:
			for x0 in [3, 11]:
				for y0 in [3, 8]:
					if x0 + 5 > half.x - 2 or y0 + 3 > half.y - 2:
						continue
					if x0 <= 6 and y0 <= 5:
						continue  # praça
					var xs := [sx * x0, sx * (x0 + 5)]
					var ys := [sy * y0, sy * (y0 + 3)]
					var a := c + Vector2i(mini(xs[0], xs[1]), mini(ys[0], ys[1]))
					var b := c + Vector2i(maxi(xs[0], xs[1]), maxi(ys[0], ys[1]))
					var door := Vector2i((a.x + b.x) / 2, a.y if sy > 0 else b.y)
					_plan_house(a, b, door, st, ruin)
	# Praça: poço, barracas, barris.
	_plan_obj(c + Vector2i(4, -3), "well")
	_plan_obj(c + Vector2i(2, -2), "barrel")
	if not ruin:
		_plan_obj(c + Vector2i(-4, 3), "market_stall")
		_plan_obj(c + Vector2i(4, 3), "market_stall")
		_plan_obj(c + Vector2i(-4, -3), "barrel")
	_plan_obj(c + Vector2i(-2, -2), "signpost")
	if port:
		_plan_dock(c, half)

func _plan_obj(g: Vector2i, tile_name: String) -> void:
	var cur: Array = _plan.get(g, [-1, -1])
	_plan_set(g, int(cur[0]), _c(tile_name), _colt[_c(tile_name)] == 0)

func _plan_house(a: Vector2i, b: Vector2i, door: Vector2i, st: Dictionary, ruin: bool) -> void:
	# O sorteio que antes fechava casas agora varia a mobília, mantendo
	# a sequência aleatória do terreno e dos encontros do resto do mundo.
	var crate_left := ruin or _rng.randf() < 0.5
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var g := Vector2i(x, y)
			var edge := x == a.x or x == b.x or y == a.y or y == b.y
			if ruin:
				if edge and g != door and _rng.randf() > 0.35:
					_plan_set(g, _pick(st["house"], [2, 1]), -1, false)
				else:
					_plan_set(g, _pick(st["floor"], [3, 1]), _c("snow_rock") if _rng.randf() < 0.06 else -1, false)
				continue
			if edge and g != door:
				_plan_set(g, _pick(st["house"], [2, 1]), -1, false)
			else:
				_plan_set(g, _pick(st["floor"], [1, 1]), -1, false)
	if ruin:
		return
	_add_building("house", a, b - a + Vector2i.ONE, door)
	_plan_obj(door, "door_open")
	var inside_y := a.y + 1 if door.y >= b.y - 1 else b.y - 1
	_plan_obj(Vector2i(a.x + 1, inside_y), "crate" if crate_left else "barrel")
	_plan_obj(Vector2i(b.x - 1, inside_y), "barrel" if crate_left else "crate")

## Planta em L do lote sudoeste. Mantém a porta lateral na mesma célula
## da casa-base e deixa um corredor ao sul, junto à cerca.
func _extend_village_house(a: Vector2i, st: Dictionary) -> void:
	var wall := _c(st["house"][0])
	var boards := _c(st["floor"][0])
	for x in 5:
		_plan_set(a + Vector2i(x, -1), wall, -1, false)
		if x > 0 and x < 4:
			_plan_set(a + Vector2i(x, 0), boards, -1, false)
	# Desloca os móveis para o fundo e recua o canto sudoeste.
	for x in [1, 3]:
		var obj: int = _plan[a + Vector2i(x, 2)][1]
		_plan_set(a + Vector2i(x, 0), boards, obj, false)
	for x in 5:
		_plan_set(a + Vector2i(x, 2), boards if x == 3 else wall, -1, false)
		_plan_set(a + Vector2i(x, 3), -1 if x < 2 else (boards if x == 3 else wall), -1, false)
		if x >= 2:
			_plan_set(a + Vector2i(x, 4), wall, -1, false)

## Cais do porto: do portão leste até 8 células dentro do mar fundo, com um T.
func _plan_dock(c: Vector2i, half: Vector2i) -> void:
	var x := c.x + half.x + 1
	var deep := 0
	var last := x
	while _in(Vector2i(x, c.y)) and deep < 8:
		var t := int(_terr[_idx(Vector2i(x, c.y))])
		if t == T.SEA_DEEP:
			deep += 1
		for dy in range(-1, 2):
			_plan_set(Vector2i(x, c.y + dy), _pick(["dock_wood_0", "dock_wood_1"], [2, 1]), -1, true)
		last = x
		x += 1
	for xx in range(last - 2, last + 1):
		for dy in range(-4, 5):
			_plan_set(Vector2i(xx, c.y + dy), _pick(["dock_wood_0", "dock_wood_1"], [2, 1]), -1, true)
	_plan_obj(Vector2i(last, c.y - 4), "barrel")
	_plan_obj(Vector2i(last, c.y + 4), "barrel")

## Vilarejo: cerca com 4 aberturas, caminhos em cruz, 4 casas, poço e placa.
func _plan_village(c: Vector2i, half: Vector2i, biome: String) -> void:
	var st := _style(biome, false)
	for dy in range(-half.y, half.y + 1):
		for dx in range(-half.x, half.x + 1):
			var g := c + Vector2i(dx, dy)
			var path := absi(dx) <= 1 or absi(dy) <= 1
			var hedge := absi(dy) == half.y
			var vedge := absi(dx) == half.x
			if path:
				_plan_set(g, _pick(st["path"], [3, 1]), -1, true)
			elif hedge:
				_plan_set(g, -1, _c("fence_h"), false)
			elif vedge:
				_plan_set(g, -1, _c("fence_v"), false)
			else:
				_plan_set(g, -1, -1, absi(dx) <= 2 and absi(dy) <= 2)
	for sy in [-1, 1]:
		for sx in [-1, 1]:
			var xs := [sx * 3, sx * 7]
			var ys := [sy * 3, sy * 6]
			var a := c + Vector2i(mini(xs[0], xs[1]), mini(ys[0], ys[1]))
			var b := c + Vector2i(maxi(xs[0], xs[1]), maxi(ys[0], ys[1]))
			# Vão lateral junto à praça, afastado dos guardas e moradores.
			var door := Vector2i(a.x if sx > 0 else b.x, a.y + 1 if sy > 0 else b.y - 1)
			_plan_house(a, b, door, st, false)
			if sx < 0 and sy > 0:
				_extend_village_house(a, st)
	_plan_obj(c + Vector2i(2, -2), "well")
	_plan_obj(c + Vector2i(-2, -2), "signpost")
	_plan_obj(c + Vector2i(2, 2), "barrel")

## Acampamento tribal: clareira redonda, tendas em anel, totem e fogueiras.
func _plan_camp(cp: Dictionary) -> void:
	var c := _v2(cp["cell"])
	var biome := String(cp["biome"])
	var floor_names: Array = ["dirt_0", "dirt_1"] if biome == "forest" else ["cracked_earth", "desert_sand_1"]
	for dy in range(-CAMP_R, CAMP_R + 1):
		for dx in range(-CAMP_R, CAMP_R + 1):
			if Vector2(dx, dy).length() <= CAMP_R + 0.3:
				_plan_set(c + Vector2i(dx, dy), _pick(floor_names, [3, 1]), -1, true)
	for k in 6:
		var ang := TAU * k / 6.0 + 0.26
		_plan_obj(c + Vector2i((Vector2(cos(ang), sin(ang)) * 5.2).round()), "tribal_tent")
	_plan_obj(c, "tribal_totem")
	_plan_obj(c + Vector2i(-2, 1), "campfire")
	_plan_obj(c + Vector2i(2, -1), "campfire")
	for k in 5:
		var ang := TAU * k / 5.0
		var g := c + Vector2i((Vector2(cos(ang), sin(ang)) * 3.4).round())
		_camp_spawn.append([g, String(cp.get("mob_pool", biome + "_tribe"))])
	_signs.append({"id": String(cp["id"]), "name": String(cp["name"]), "cell": c + Vector2i(0, -CAMP_R - 1), "kind": "camp", "post": false})

## Entrada reservada de dungeon (parte 4): clareira, pedras e MapExit fechado.
func _plan_dungeon(d: Dictionary) -> void:
	var c := _v2(d["cell"])
	var biome := String(d["biome"])
	var fl: Array = {"forest": ["limestone", "dirt_1"], "plains": ["limestone", "road_dirt_0"],
		"desert": ["sandstone_floor", "cracked_earth"], "snow": ["ice_0", "snow_path"],
		"cataclysm": ["obsidian_0", "ash_0"]}[biome]
	var rock: String = {"forest": "stump", "plains": "stump", "desert": "desert_rock",
		"snow": "snow_rock", "cataclysm": "meteor_rock"}[biome]
	for dy in range(-DUNGEON_R, DUNGEON_R + 1):
		for dx in range(-DUNGEON_R, DUNGEON_R + 1):
			if Vector2(dx, dy).length() <= DUNGEON_R + 0.3:
				_plan_set(c + Vector2i(dx, dy), _pick(fl, [3, 1]), -1, true)
	for off: Vector2i in [Vector2i(-3, -3), Vector2i(3, -3), Vector2i(-3, 3), Vector2i(3, 3)]:
		_plan_set(c + off, _pick(fl, [3, 1]), _c(rock), false)
	_exits.append({"id": String(d["id"]), "name": String(d["name"]), "cell": c, "map_id": String(d["map_id"])})
	# v7 parte 4: dungeon com cena gerada (tools/build_dungeons_v7.gd) = aberta.
	var open := FileAccess.file_exists("res://scenes/world/world_%s.tscn" % String(d["map_id"]))
	var sign_name := String(d["name"]) if open else "%s (em breve)" % String(d["name"])
	_signs.append({"id": "dg_" + String(d["id"]), "name": sign_name, "cell": c + Vector2i(0, -2), "kind": "dungeon", "post": false})
	_mark_keepout(Rect2i(c - Vector2i(5, 5), Vector2i(11, 11)))

# ===================================================================== cidades

## Planta das cinco cidades, em células a partir do centro da praça: a
## muralha, o palácio e um prédio por serviço. As casas têm a porta ao sul e
## uma rua na frente. Mudou aqui, mude também LARGE/CIVIC em build_houses.py
## se o tamanho de uma planta mudar.
const CityPaving := preload("res://scripts/world/city_paving.gd")
const CITY_RECT := CityPaving.BOUNDS
const PALACE := CityPaving.PALACE
const THRONE := Vector2i(-32, -33)
## Planta -> tamanho, porta e divisórias (eixo, linha ou coluna, primeira e
## última célula, vãos).
const PLANS := {
	"shop": [Vector2i(9, 7), Vector2i(4, 6), []],
	"bank": [Vector2i(10, 8), Vector2i(4, 7), [["y", 6, 1, 2, []], ["x", 3, 6, 8, [7]]]],
	"guild": [Vector2i(14, 10), Vector2i(6, 9), [["y", 9, 1, 4, []], ["x", 5, 9, 12, [11]]]],
	"lodge": [Vector2i(20, 12), Vector2i(9, 11), [["y", 4, 1, 3, []], ["y", 8, 1, 3, []], ["y", 13, 1, 3, []], ["x", 4, 1, 13, [2, 6, 10]]]],
	"temple": [Vector2i(12, 11), Vector2i(5, 10), []],
	"tribunal": [Vector2i(14, 10), Vector2i(6, 9), [["y", 8, 1, 5, []], ["x", 6, 8, 12, [10]]]],
	"jail": [Vector2i(12, 9), Vector2i(5, 8), [["y", 4, 1, 3, []], ["y", 8, 1, 3, []], ["x", 4, 1, 10, [2, 6, 9]]]],
	"barracks": [Vector2i(10, 8), Vector2i(4, 7), []],
	"cottage": [Vector2i(7, 6), Vector2i(3, 5), []],
	"home": [Vector2i(8, 7), Vector2i(3, 6), []],
}
## Uso -> [planta, canto noroeste, placa].
const LOTS := {
	"armas": ["shop", Vector2i(-15, -35), "Forja"],
	"pocoes": ["shop", Vector2i(4, -35), "Botica"],
	"magia": ["shop", Vector2i(14, -35), "Casa de Magia"],
	"banco": ["bank", Vector2i(25, -36), "Banco"],
	"armaduras": ["shop", Vector2i(-15, -25), "Armaduras"],
	"couro": ["shop", Vector2i(4, -25), "Coureiro"],
	"guilda": ["guild", Vector2i(15, -25), "Guilda"],
	"templo": ["temple", Vector2i(20, -13), "Templo"],
	"tribunal": ["tribunal", Vector2i(-43, 5), "Tribunal"],
	"quartel": ["barracks", Vector2i(-27, 5), "Quartel"],
	"masmorra": ["jail", Vector2i(-43, 19), "Cadeia"],
	"inn": ["lodge", Vector2i(-27, 18), "Estalagem"],
	"home": ["home", Vector2i(5, 22), ""],
	"carpintaria": ["shop", Vector2i(16, 22), "Carpintaria"],
	"casa_1": ["cottage", Vector2i(14, 5), ""], "casa_2": ["cottage", Vector2i(22, 5), ""],
	"casa_3": ["cottage", Vector2i(30, 5), ""], "casa_4": ["cottage", Vector2i(5, 14), ""],
	"casa_5": ["cottage", Vector2i(13, 14), ""], "casa_6": ["cottage", Vector2i(21, 14), ""],
	"casa_7": ["cottage", Vector2i(30, 14), ""],
}
## Máscara inicial usada pelo sorteio de jardins e rotas. A pintura final
## vem depois de fixar os NPCs para preservar a semente fora das cidades.
const PAVED: Array[Rect2i] = [
	Rect2i(-2, -38, 5, 74), Rect2i(-46, -2, 85, 5), Rect2i(-11, -9, 23, 19),
	Rect2i(-45, -37, 83, 2), Rect2i(-45, 33, 83, 2), Rect2i(-45, -37, 2, 72), Rect2i(36, -37, 2, 72),
	Rect2i(-19, -36, 4, 34), Rect2i(-19, -28, 56, 3), Rect2i(-19, -18, 34, 3), Rect2i(13, -36, 1, 21),
	Rect2i(3, -15, 34, 2), Rect2i(-43, -19, 25, 17), Rect2i(-45, 15, 43, 3), Rect2i(-45, 28, 17, 6),
	Rect2i(-30, 5, 3, 28), Rect2i(-28, 30, 27, 4), Rect2i(-7, 15, 5, 19), Rect2i(3, 11, 34, 3),
	Rect2i(3, 20, 34, 2), Rect2i(3, 29, 34, 5), Rect2i(-17, 5, 2, 12),
]
const YARD := Rect2i(25, 22, 11, 6)

func _finish_streets(ground: TileMapLayer, objects: TileMapLayer) -> void:
	var lots: Array[Rect2i] = [PALACE]
	for use: String in LOTS:
		lots.append(Rect2i(LOTS[use][1], PLANS[LOTS[use][0]][0]))
	var paved := CityPaving.paving(lots)
	for place: Dictionary in _layout.settlements:
		if not place.type in ["city", "port"]:
			continue
		var center := _v2(place.cell)
		var biome := String(place.biome)
		var street: Array = _style(biome, false).street
		var plants: Array = GARDEN_TREES[biome] + [GARDEN_BUSH[biome]]
		# Os dois poços ficavam no eixo da rua e na calçada da cadeia.
		# Mova a própria célula de colisão junto com o desenho.
		for pair in [[Vector2i(28,12),Vector2i(11,10)], [Vector2i(-37,30),Vector2i(-37,29)]]:
			var old: Vector2i = center + pair[0]
			var target: Vector2i = center + pair[1]
			var well := _c("well")
			if _code_from_layer(objects, old) == well and objects.get_cell_source_id(target) == -1:
				objects.erase_cell(old)
				objects.set_cell(target, _src[well], _atlas[well])
		for y in range(CityPaving.INNER.position.y, CityPaving.INNER.end.y):
			for x in range(CityPaving.INNER.position.x, CityPaving.INNER.end.x):
				var d := Vector2i(x,y)
				var g := center + d
				if lots.any(func(r: Rect2i) -> bool: return r.has_point(d)):
					continue
				var tile := _code_from_layer(ground, g)
				if tile < 0 or _names[tile].begins_with("dock_") or _blocked_code(tile):
					continue
				var code := -1
				if paved.has(d):
					if _names[tile] in street:
						continue
					code = _c(street[1 if hash(g) % 4 == 0 else 0])
					var prop := _code_from_layer(objects, g)
					if prop >= 0 and _names[prop] in plants:
						objects.erase_cell(g)
				elif not YARD.has_point(d) and _names[tile] in street:
					code = _c(GARDEN[biome][0][hash(g) % 2])
				if code >= 0:
					ground.set_cell(g, _src[code], _atlas[code])

func _is_city(sid: String) -> bool:
	return _settle[sid].type in ["city", "port"]

func _city_rect(sid: String) -> Rect2i:
	return Rect2i(CITY_RECT.position + _v2(_settle[sid].cell), CITY_RECT.size)

func _palace_rect(sid: String) -> Rect2i:
	return Rect2i(PALACE.position + _v2(_settle[sid].cell), PALACE.size)

func _plan_town(sid: String) -> void:
	var s: Dictionary = _settle[sid]
	var c := _v2(s.cell)
	var biome := String(s.biome)
	var st := _style(biome, false)
	var rect := _city_rect(sid)
	_mark_keepout(rect.grow(SPAWN_KEEPOUT))
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var g := Vector2i(x, y)
			var d := g - c
			var edge := x == rect.position.x or x == rect.end.x - 1 or y == rect.position.y or y == rect.end.y - 1
			var gate := absi(d.x) <= 1 or absi(d.y) <= 1
			if edge:
				_plan_set(g, _pick(st.street if gate else st.wall, [3, 1]), -1, gate)
			elif PAVED.any(func(r: Rect2i) -> bool: return r.has_point(d)):
				_plan_set(g, _pick(st.street, [3, 1]), -1, true)
			elif YARD.has_point(d):
				_plan_set(g, _pick(st.path, [3, 1]), -1, false)
			else:
				_plan_set(g, _pick(GARDEN[biome][0], GARDEN[biome][1]), -1, false)
	# Palácio: muralha própria e o salão inteiro livre, sem colunas.
	for y in PALACE.size.y:
		for x in PALACE.size.x:
			var edge := x == 0 or y == 0 or x == PALACE.size.x - 1 or y == PALACE.size.y - 1
			var door := y == PALACE.size.y - 1 and absi(PALACE.position.x + x - THRONE.x) <= 1
			var wall := edge and not door
			_plan_set(c + PALACE.position + Vector2i(x, y), _pick(st.wall if wall else st.street, [4, 1]), -1, false)
	for use: String in LOTS:
		_plan_building(LOTS[use][0], use, c + LOTS[use][1], st)
		if not String(LOTS[use][2]).is_empty():
			var post: Vector2i = c + LOTS[use][1] + PLANS[LOTS[use][0]][1] + Vector2i(2, 0)
			_signs.append({"id": "%s_%s" % [use, sid], "name": LOTS[use][2], "cell": post, "kind": "building", "post": false})
	var trees: Array = GARDEN_TREES[biome]
	var bush: String = GARDEN_BUSH[biome]
	for e: Array in [
			# Praça e avenida
			[5, -5, "fountain"], [-4, -5, "signpost"], [10, 29, "signpost"], [-8, 7, "statue"], [8, 7, "statue"],
			[-10, -8, trees[0]], [10, -8, trees[1]], [-10, 8, trees[1]], [10, 8, trees[0]],
			# Pátio da corte
			[-32, -12, "fountain"], [-36, -12, "statue"], [-28, -12, "statue"], [-41, -16, trees[0]], [-23, -16, trees[1]],
			[-41, -5, trees[1]], [-23, -5, trees[0]], [-37, -5, bush], [-27, -5, bush],
			# Pátio da carpintaria
			[27, 24, "stump"], [27, 25, "stump"], [34, 23, "crate"], [34, 24, "crate"], [33, 23, "barrel"],
			# Poços dos bairros
			[-10, -13, "well"], [28, 12, "well"], [-37, 30, "well"]]:
		_plan_obj(c + Vector2i(e[0], e[1]), e[2])
	# Jardins: árvores soltas, nunca vizinhas umas das outras nem de porta.
	for y in range(rect.position.y + 2, rect.end.y - 2):
		for x in range(rect.position.x + 2, rect.end.x - 2):
			var g := Vector2i(x, y)
			if _rng.randf() > 0.16 or PALACE.has_point(g - c) or PAVED.any(func(r: Rect2i) -> bool: return r.has_point(g - c)):
				continue
			var free := true
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var cell: Array = _plan[g + Vector2i(dx, dy)]
					free = free and int(cell[1]) < 0 and (int(cell[0]) < 0 or not _blocked_code(int(cell[0])))
					free = free and not _names[int(cell[0])].begins_with("wood_") and not YARD.has_point(g - c)
			if free:
				_plan_obj(g, bush if _rng.randf() < 0.35 else trees[_rng.randi() % 2])
	if s.type == "port":
		_plan_dock(c, Vector2i(CITY_RECT.end.x - 1, 0))

func _plan_building(kind: String, use: String, a: Vector2i, st: Dictionary) -> void:
	var size: Vector2i = PLANS[kind][0]
	var door: Vector2i = PLANS[kind][1]
	for y in size.y:
		for x in size.x:
			var g := Vector2i(x, y)
			var wall := x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1
			for e: Array in PLANS[kind][2]:
				var along := y if e[0] == "y" else x
				var across := x if e[0] == "y" else y
				wall = wall or (across == e[1] and along >= e[2] and along <= e[3] and not along in e[4])
			_plan_set(a + g, _pick(st.house if wall and g != door else st.floor, [2, 1]), -1, false)
	_plan_obj(a + door, "door_open")
	_add_building(kind, a, size, a + door)
	_buildings.back()["use"] = use

## Arredores do Bastião pintados na v6 (cemitério, acampamento, brejo...).
## Cada lugar foi afastado inteiro da muralha: [retângulo antigo, passo].
const TOWN_PATCHES := [
	[Rect2i(-40, -34, 18, 15), Vector2i(-10, -22)], [Rect2i(19, -36, 26, 17), Vector2i(23, -15)],
	[Rect2i(29, -8, 16, 16), Vector2i(19, -15)], [Rect2i(20, 17, 18, 14), Vector2i(23, 3)],
	[Rect2i(-38, 17, 16, 14), Vector2i(-30, 3)], [Rect2i(-44, -6, 14, 16), Vector2i(-20, 9)],
	[Rect2i(-8, -33, 17, 14), Vector2i(-18, -24)],
]
var _patch := {}

func _plan_town_patches() -> void:
	var town: Node = (load(TOWN_TILES) as PackedScene).instantiate()
	var ground: TileMapLayer = town.get_node("Ground")
	var objects: TileMapLayer = town.get_node("Objects")
	var old := Rect2i(-20, -23, 40, 49)
	for p: Array in TOWN_PATCHES:
		var r: Rect2i = p[0]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var from := Vector2i(x, y)
				var g: Vector2i = from + p[1]
				var gc := _code_from_layer(ground, from)
				if old.has_point(from) or gc < 0 or _names[gc].begins_with("town_wall") or _names[gc].begins_with("paving"):
					continue
				_plan_set(g, gc, _code_from_layer(objects, from), true)
				_patch[g] = true
	town.free()

# ===================================================================== estradas

func _road_solid(i: int, trail: bool) -> bool:
	var t := int(_terr[i])
	if t == T.SEA_DEEP or t == T.SEA_SHALLOW or t == T.MOUNTAIN or t == T.CRATER_WALL:
		return true
	if not trail and (t == T.CRATER or t == T.LAVA or t == T.PASS):
		return true
	return _foot[i] == 1

func _road_weight(i: int, trail: bool) -> float:
	var t := int(_terr[i])
	if _road[i] == 1:
		return 0.3
	if _road[i] == 2:
		return 0.6
	var w := 1.0 + 1.4 * (_n_cluster.get_noise_2d(i % W, i / W) + 1.0) * 0.5
	match t:
		T.WATER:
			w += 7.0
		T.BANK:
			w += 2.0
		T.LAVA:
			w += 25.0
	if trail and _foot[i] == 2:
		w = 0.8
	return w

func _setup_astar(trail: bool) -> void:
	if _astar == null:
		_astar = AStarGrid2D.new()
		_astar.region = Rect2i(0, 0, W, H)
		_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		_astar.update()
	for i in W * H:
		var p := Vector2i(i % W, i / W)
		var solid := _road_solid(i, trail)
		_astar.set_point_solid(p, solid)
		if not solid:
			_astar.set_point_weight_scale(p, _road_weight(i, trail))

func _path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not _in(a) or not _in(b):
		return out
	for p in _astar.get_id_path(a - ORIGIN, b - ORIGIN):
		out.append(Vector2i(p) + ORIGIN)
	return out

func _build_roads() -> void:
	_setup_astar(false)
	var failed := 0
	for pair: Array in _layout["roads"]:
		var sa: Dictionary = _settle[String(pair[0])]
		var sb: Dictionary = _settle[String(pair[1])]
		var ca := _v2(sa["cell"])
		var cb := _v2(sb["cell"])
		var a := ca
		var b := cb
		var main := String(sa["type"]) in ["city", "port"] and String(sb["type"]) in ["city", "port"]
		var path := _path(a, b)
		if path.is_empty():
			push_warning("estrada %s -> %s sem caminho" % [pair[0], pair[1]])
			failed += 1
			continue
		for g in path:
			for off: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var gg := g + off
				if not _in(gg):
					continue
				var i := _idx(gg)
				if _foot[i] != 0 or _road_solid(i, false):
					continue
				_road[i] = 1
				_astar.set_point_weight_scale(gg - ORIGIN, 0.3)
			_main_road[g] = main
	if failed > 0:
		push_warning("%d estrada(s) sem caminho" % failed)
	# Trilhas (1 célula): acampamentos, entradas, passagens da cratera.
	_setup_astar(true)
	var road_cells: Array[Vector2i] = []
	for i in W * H:
		if _road[i] == 1:
			road_cells.append(_cell(i))
	var targets: Array = [CRYPT_CELL + Vector2i.DOWN, CAVE_CELL + Vector2i.DOWN]
	for cp: Dictionary in _layout["camps"]:
		targets.append(_v2(cp["cell"]) + Vector2i(0, 1))
	for d: Dictionary in _layout["dungeons"]:
		if String(d["biome"]) != "cataclysm":
			targets.append(_v2(d["cell"]))
	for p: Dictionary in _passes:
		targets.append(p["b"])
	for tgt: Vector2i in targets:
		_trail(tgt, _nearest(road_cells, tgt))
	# Dentro da cratera: da ponta interna de cada passagem às entradas.
	for d: Dictionary in _layout["dungeons"]:
		if String(d["biome"]) != "cataclysm":
			continue
		for p: Dictionary in _passes:
			_trail(_v2(d["cell"]), p["a"])
	for p: Dictionary in _passes:
		_trail(p["a"], p["b"])

var _main_road: Dictionary = {}

func _nearest(cells: Array[Vector2i], to: Vector2i) -> Vector2i:
	var best := to
	var bd := INF
	for g in cells:
		var d := Vector2(g - to).length_squared()
		if d < bd:
			bd = d
			best = g
	return best

func _trail(a: Vector2i, b: Vector2i) -> void:
	var path := _path(a, b)
	if path.is_empty():
		push_warning("trilha %s -> %s sem caminho" % [a, b])
		return
	for g in path:
		var i := _idx(g)
		if _foot[i] != 0 or _road[i] == 1:
			continue
		_road[i] = 2
		_astar.set_point_weight_scale(g - ORIGIN, 0.6)

## Distância (4-vizinhos, células) até a estrada mais próxima ou até um
## assentamento — define as faixas road/wild/deep das regiões.
func _compute_road_distance() -> void:
	_road_dist.fill(1 << 30)
	var queue := PackedInt32Array()
	for i in W * H:
		if _road[i] == 1:
			_road_dist[i] = 0
			queue.append(i)
	for sid: String in _settle:
		var s: Dictionary = _settle[sid]
		var c := _v2(s["cell"])
		var half: Vector2i = s["half"]
		if bool(s.get("town_block", false)):
			half = Vector2i(20, 11)
		for y in range(c.y - half.y, c.y + half.y + 1):
			for x in range(c.x - half.x, c.x + half.x + 1):
				var g := Vector2i(x, y)
				if _in(g) and _road_dist[_idx(g)] != 0:
					_road_dist[_idx(g)] = 0
					queue.append(_idx(g))
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var u := i % W
		var v := i / W
		var d := _road_dist[i] + 1
		if u > 0 and _road_dist[i - 1] > d:
			_road_dist[i - 1] = d
			queue.append(i - 1)
		if u < W - 1 and _road_dist[i + 1] > d:
			_road_dist[i + 1] = d
			queue.append(i + 1)
		if v > 0 and _road_dist[i - W] > d:
			_road_dist[i - W] = d
			queue.append(i - W)
		if v < H - 1 and _road_dist[i + W] > d:
			_road_dist[i + W] = d
			queue.append(i + W)

func _band_of_dist(d: int) -> String:
	var bd: Dictionary = _layout.get("band_distance", {"road": 14, "wild": 34})
	if d <= int(bd["road"]):
		return "road"
	if d <= int(bd["wild"]):
		return "wild"
	return "deep"

# ===================================================================== pintura

func _paint_base() -> void:
	var crater: Dictionary = _layout["crater"]
	var cc := _v2(crater["center"])
	var core := float(crater.get("core_radius", 24))
	for i in W * H:
		var u := i % W
		var v := i / W
		var b := int(_biome[i])
		var t := int(_terr[i])
		var code := -1
		match t:
			T.SEA_DEEP:
				code = _pick(["sea_deep_0", "sea_deep_1"], [3, 1])
			T.SEA_SHALLOW:
				code = _c("sea_shallow")
			T.BEACH:
				code = _pick(["beach_sand", "sand_0", "sand_1"], [5, 2, 1])
			T.MOUNTAIN:
				code = _c("mountain_wall")
			T.WATER:
				match b:
					B.SNOW:
						code = _c("frozen_water")
					B.DESERT:
						code = _c("oasis_water")
					_:
						code = _pick(["deep_water", "deep_water_1"], [3, 1])
			T.BANK:
				match b:
					B.SNOW:
						code = _c("ice_0")
					B.DESERT:
						code = _pick(["sand_0", "sand_1"], [1, 1])
					_:
						code = _c("shallow_water")
			T.LAVA:
				code = _c("lava")
			T.CRATER_WALL:
				code = _c("obsidian_wall")
			T.PASS:
				code = _pick(["ash_0", "scorched_earth_1"], [2, 1])
			T.CRATER:
				var dc := Vector2(_cell(i) - cc).length()
				if dc < core:
					code = _pick(["obsidian_0", "scorched_earth_1", "ash_0"], [3, 2, 1])
				elif _n_detail.get_noise_2d(u, v) > 0.25:
					code = _c("ash_0")
				else:
					code = _pick(["scorched_earth_0", "scorched_earth_1"], [3, 2])
			_:
				code = _land_ground(b, u, v, _road_dist[i])
		_ground[i] = code

# ===================================================================== transições (v9)

## v9 (Agente P) — transição entre biomas sem escadinha dura. Cada célula é
## 100% de um bioma, então a fronteira virava degraus retos entre dois
## chãos. Agora, por cima do chão, duas camadas SEM colisão
## (`BlendEdges`, `BlendCorners`) recebem tiles de mistura gerados por
## código (tools/build_biome_blend.py -> assets/tiles/biome_blend.png,
## source 2 do TileSet): na célula do bioma "mais fraco", a textura do
## vizinho "mais forte" invade com borda ondulada e pontilhada
## (neve > gelo > deserto > terra rachada > mata fechada > floresta >
## planície — `order` no biome_blend.json; vale também para as manchas
## dentro do bioma).
## Chão, objetos, `_walk`, regiões e spawners NÃO mudam (só camadas novas).
## Sem o atlas (biome_blend.png) o passo é pulado.
const BLEND_JSON := "res://assets/tiles/biome_blend.json"
const BLEND_PNG := "res://assets/tiles/biome_blend.png"
const BLEND_SOURCE := 2
## Famílias de chão que misturam (nome do tile -> família).
const BLEND_FAMILY_TILES := {
	"snow": ["snow_0", "snow_1", "snow_2"],
	"ice": ["ice_0"],
	"desert": ["desert_sand_0", "desert_sand_1", "desert_sand_2"],
	"cracked": ["cracked_earth"],
	"forest_floor": ["forest_floor_0", "forest_floor_1"],
	"forest": ["grass_0", "grass_1", "grass_2", "grass_flowers_red", "grass_flowers_yellow", "grass_flowers_blue"],
	"plains": ["plains_grass_0", "plains_grass_1", "plains_grass_2", "plains_flowers"],
}
var _blend_e := PackedInt32Array()      # por célula: índice em _blend_coords ou -1
var _blend_k := PackedInt32Array()
var _blend_coords: Array[Vector2i] = []
var _blend_index: Dictionary = {}       # "blend_<fam>_<e|k><m>" -> índice
var _blend_order: Array = []

func _ensure_blend_source() -> void:
	if not ResourceLoader.exists(BLEND_PNG) or not FileAccess.file_exists(BLEND_JSON):
		push_warning("Sem %s: rode tools/build_biome_blend.py e --import (transições puladas)." % BLEND_PNG)
		return
	var bj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BLEND_JSON))
	_blend_order = bj.get("order", ["snow", "desert", "forest", "plains"])
	var tiles: Dictionary = bj["tiles"]
	for tile_name: String in tiles:
		var e: Array = tiles[tile_name]
		_blend_index[tile_name] = _blend_coords.size()
		_blend_coords.append(Vector2i(int(e[0]), int(e[1])))
	var ts: TileSet = load(TILESET_PATH)
	if ts.has_source(BLEND_SOURCE):
		var old := ts.get_source(BLEND_SOURCE) as TileSetAtlasSource
		if old and old.texture and old.texture.resource_path == BLEND_PNG and old.get_tiles_count() == tiles.size():
			return
		ts.remove_source(BLEND_SOURCE)
	var src := TileSetAtlasSource.new()
	src.texture = load(BLEND_PNG)
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, BLEND_SOURCE)
	for tile_name: String in tiles:
		var coords: Vector2i = _blend_coords[_blend_index[tile_name]]
		src.create_tile(coords)
		src.get_tile_data(coords, 0).set_custom_data("name", tile_name)
	var err := ResourceSaver.save(ts, TILESET_PATH)
	if err != OK:
		push_error("Falha ao salvar TileSet (source %d): %d" % [BLEND_SOURCE, err])
	else:
		print("TileSet: source %d (biome_blend) gravada com %d tiles." % [BLEND_SOURCE, tiles.size()])

func _compute_blend() -> void:
	if _blend_coords.is_empty():
		return
	var n_fam := _blend_order.size()
	# Prioridade por código de tile (0 = não mistura); fam_of[p] = família.
	var prio := PackedByteArray()
	prio.resize(_names.size())
	prio.fill(0)
	var fam_of: Array[String] = []
	fam_of.resize(n_fam + 1)
	for k in n_fam:
		var fam := String(_blend_order[k])
		var p := n_fam - k
		fam_of[p] = fam
		for tn: String in BLEND_FAMILY_TILES.get(fam, []):
			if _code_of.has(tn):
				prio[_code_of[tn]] = p
	_blend_e.resize(W * H)
	_blend_e.fill(-1)
	_blend_k.resize(W * H)
	_blend_k.fill(-1)
	var card: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	# Canto c fica entre os lados c e c+1: NE = N+L, SE = L+S, SO = S+O, NO = O+N.
	var diag: Array[Vector2i] = [Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var n_e := 0
	var n_k := 0
	for i in W * H:
		var gc := _ground[i]
		if gc < 0 or prio[gc] == 0 or _foot[i] != 0:
			continue  # estruturas (cidades, vilas, acampamentos) ficam retas
		if _in_town(_cell(i)):
			continue
		var p := int(prio[gc])
		var u := i % W
		var v := i / W
		var np: Array[int] = [0, 0, 0, 0]
		var best := 0
		for s in 4:
			var uu := u + card[s].x
			var vv := v + card[s].y
			if uu < 0 or vv < 0 or uu >= W or vv >= H:
				continue
			var j2 := vv * W + uu
			var c2 := _ground[j2]
			np[s] = int(prio[c2]) if c2 >= 0 and _foot[j2] == 0 else 0
			if np[s] > p and np[s] > best:
				best = np[s]
		if best > 0:
			var m := 0
			for s in 4:
				if np[s] == best:
					m |= 1 << s
			_blend_e[i] = _blend_index["blend_%s_e%d" % [fam_of[best], m]]
			n_e += 1
		# Cantos: vizinho mais forte só na diagonal (os dois lados do canto
		# não são dessa família — senão a borda já cobre).
		var kbest := 0
		var dp: Array[int] = [0, 0, 0, 0]
		for c in 4:
			var uu := u + diag[c].x
			var vv := v + diag[c].y
			if uu < 0 or vv < 0 or uu >= W or vv >= H:
				continue
			var j3 := vv * W + uu
			var c3 := _ground[j3]
			var q := int(prio[c3]) if c3 >= 0 and _foot[j3] == 0 else 0
			if q > p and np[c] < q and np[(c + 1) % 4] < q:
				dp[c] = q
				kbest = maxi(kbest, q)
		if kbest > 0 and kbest >= best:
			var km := 0
			for c in 4:
				if dp[c] == kbest:
					km |= 1 << c
			_blend_k[i] = _blend_index["blend_%s_k%d" % [fam_of[kbest], km]]
			n_k += 1
	print("[build_overworld] transição de biomas: %d bordas, %d cantos" % [n_e, n_k])

func _land_ground(b: int, u: int, v: int, dist: int) -> int:
	var nd := _n_detail.get_noise_2d(u, v)
	var ncl := _n_cluster.get_noise_2d(u, v)
	match b:
		B.FOREST:
			if _band_of_dist(dist) == "deep" or ncl > 0.3:
				return _pick(["forest_floor_0", "forest_floor_1"], [3, 2])
			return _pick(["grass_0", "grass_1", "grass_2", "grass_flowers_red", "grass_flowers_yellow", "grass_flowers_blue"],
				[50, 25, 15, 1, 1, 1])
		B.DESERT:
			if absf(_n_cluster.get_noise_2d(u * 0.6, v * 1.8)) < 0.035:
				return _c("dune_ridge")
			if nd > 0.45:
				return _c("cracked_earth")
			return _pick(["desert_sand_0", "desert_sand_1", "desert_sand_2"], [5, 3, 2])
		B.SNOW:
			if nd > 0.5:
				return _c("ice_0")
			return _pick(["snow_0", "snow_1", "snow_2"], [5, 3, 2])
		B.CATACLYSM:
			return _pick(["scorched_earth_0", "ash_0"], [3, 1])
	return _pick(["plains_grass_0", "plains_grass_1", "plains_grass_2", "plains_flowers"], [50, 30, 20, 4])

func _road_tile(b: int, main: bool, trail: bool, t: int) -> int:
	if t == T.WATER or t == T.BANK:
		return _pick(["dock_wood_0", "dock_wood_1"], [2, 1])
	if t == T.LAVA:
		return _c("obsidian_0")
	match b:
		B.FOREST:
			return _pick(["dirt_0", "dirt_1"], [3, 1])
		B.DESERT:
			if main and not trail:
				return _c("sandstone_floor")
			return _pick(["road_dirt_0", "road_dirt_1"], [3, 1])
		B.SNOW:
			return _c("snow_path")
		B.CATACLYSM:
			return _pick(["ash_0", "obsidian_0"], [3, 1])
	if main and not trail:
		return _pick(["road_cobble_0", "road_cobble_1"], [3, 1])
	return _pick(["road_dirt_0", "road_dirt_1"], [3, 1])

func _paint_roads() -> void:
	# Estrada principal (cidade-cidade): o flag vale para a célula do
	# caminho e o alargamento 2x2 herda do vizinho.
	var main_cells := {}
	for g: Vector2i in _main_road:
		if _main_road[g]:
			for off: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				main_cells[g + off] = true
	for i in W * H:
		if _road[i] == 0:
			continue
		var g := _cell(i)
		var t := int(_terr[i])
		_ground[i] = _road_tile(int(_biome[i]), main_cells.has(g), _road[i] == 2, t)
		if t == T.LAVA or t == T.WATER or t == T.BANK or t == T.CRATER_WALL:
			_terr[i] = T.LAND if t != T.LAVA else T.CRATER

func _apply_plan() -> void:
	# A trilha até a Cripta e a Caverna passa por cima da pintura da v6.
	for g: Vector2i in _patch:
		if _road[_idx(g)] != 0:
			_plan.erase(g)
	for g: Vector2i in _plan:
		var e: Array = _plan[g]
		var i := _idx(g)
		if int(e[0]) >= 0:
			_ground[i] = int(e[0])
		_obj[i] = int(e[1])

## Expansões feitas sobre o terreno pronto para preservar a semente das
## estradas e dos encontros. A entrada antiga continua sendo a via central.
func _expand_districts() -> void:
	_plan.clear()
	var previous_state := _rng.state
	for sid: String in _settle:
		var s: Dictionary = _settle[sid]
		var c := _v2(s.cell)
		var st := _style(s.biome, false)
		if s.type != "village":
			continue
		_lot_place = sid
		var bounds := _core_rect_of(sid)
		_mark_keepout(bounds.grow(SPAWN_KEEPOUT))
		if s.type == "village":
			# Um beco entre as duas fileiras de casas de cada lado da praça.
			for side in [-1, 1]:
				for x in range(9, 16):
					for y in range(-9, 10):
						var g := c + Vector2i(side * x, y)
						var fence := ""
						if absi(y) == 9:
							fence = "fence_h"
						elif x == 15 and absi(y) > 1:
							fence = "fence_v"
						var paving := absi(y) <= 1 or _blocked_code(_ground[_idx(g)])
						var surface := _pick(st.path, [3,1]) if paving else -1
						_plan_set(g, surface, -1 if fence.is_empty() else _c(fence), fence.is_empty())
				for y in [-6, 3]:
					var a := c + Vector2i(-13 if side < 0 else 9, y)
					var door := a + (Vector2i(4,2) if side < 0 else Vector2i(0,1))
					_plan_house(a, a + Vector2i(4,3), door, st, false)
			continue
	_plan_rat_clearing()
	_rng.state = previous_state
	_apply_plan()

func _near_road(u: int, v: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var uu := u + dx
			var vv := v + dy
			if uu >= 0 and vv >= 0 and uu < W and vv < H and _road[vv * W + uu] != 0:
				return true
	return false

func _decorate() -> void:
	var oases: Array = []
	for lk: Dictionary in _layout.get("lakes", []):
		if String(lk["kind"]) == "oasis":
			oases.append([_v2(lk["cell"]), float(lk["r"])])
	for i in W * H:
		if _foot[i] != 0 or _road[i] != 0 or _obj[i] >= 0:
			continue
		var u := i % W
		var v := i / W
		var g := _cell(i)
		var t := int(_terr[i])
		if _near_road(u, v):
			continue
		var b := int(_biome[i])
		var cl := (_n_cluster.get_noise_2d(u, v) + 1.0) * 0.5  # 0..1, aglomera
		var r := _rng.randf()
		if t == T.CRATER:
			if r < 0.03:
				_obj[i] = _c("meteor_rock")
			elif r < 0.05:
				_obj[i] = _c("crystal_glow")
			continue
		if t == T.BEACH:
			if b == B.DESERT or b == B.PLAINS:
				if r < 0.012:
					_obj[i] = _c("palm_tree")
			continue
		if t != T.LAND and t != T.BANK:
			continue
		if t == T.BANK:
			continue
		var band := _band_of_dist(_road_dist[i])
		match b:
			B.FOREST:
				var dens: float = {"road": 0.10, "wild": 0.22, "deep": 0.34}[band] * (0.3 + 1.4 * cl)
				if r < dens:
					var gn := _names[_ground[i]]
					if gn.begins_with("forest_floor"):
						_obj[i] = _pick(["tall_tree_0", "tall_tree_1", "tree_1", "dead_tree"], [5, 5, 2, 1])
					else:
						_obj[i] = _pick(["tree_0", "tree_1", "bush_0", "bush_1", "dead_tree", "stump"], [6, 6, 2, 2, 1, 1])
			B.PLAINS:
				if r < 0.03 * (0.4 + 1.6 * cl):
					_obj[i] = _pick(["tree_0", "tree_1", "stump"], [4, 4, 1])
				elif r < 0.06:
					_obj[i] = _pick(["bush_0", "bush_1"], [1, 1])
			B.DESERT:
				var near_oasis := false
				for o: Array in oases:
					if Vector2(g - o[0]).length() < float(o[1]) + 5.0:
						near_oasis = true
				if near_oasis and r < 0.25:
					_obj[i] = _c("palm_tree")
				elif r < 0.022:
					_obj[i] = _pick(["cactus_0", "cactus_1"], [1, 1])
				elif r < 0.036:
					_obj[i] = _c("desert_rock")
				elif r < 0.042:
					_obj[i] = _c("desert_skull")
			B.SNOW:
				var sd: float = {"road": 0.06, "wild": 0.16, "deep": 0.26}[band] * (0.3 + 1.4 * cl)
				if r < sd:
					_obj[i] = _pick(["pine_snow_0", "pine_snow_1"], [1, 1])
				elif r < sd + 0.015:
					_obj[i] = _c("snow_rock")
				elif r < sd + 0.02:
					_obj[i] = _c("ice_crystal")

## Abre passagem na mata: entre uma árvore e qualquer outro obstáculo natural
## sobram pelo menos TREE_GAP células livres. O sorteio da decoração continua
## fechado (as criaturas são postas com ele) e aqui só se tira árvore, então
## nada mais no mundo sai do lugar. Jardins, vilas e acampamentos não contam.
const TREE_GAP := 2
const TREES := ["tree_0", "tree_1", "tall_tree_0", "tall_tree_1", "pine_snow_0", "pine_snow_1", "dead_tree", "stump"]

func _place_sacred_sites() -> void:
	# O pinheiro não deve encobrir o martelo da face sudoeste.
	var tree := _idx(Sacred.NINE + Vector2i(-2, 1))
	var west := _idx(Sacred.NINE + Vector2i(-4, 1))
	if _obj[tree] >= 0 and "tree" in _names[_obj[tree]] and _obj[west] < 0:
		_obj[west] = _obj[tree]
		_obj[tree] = -1
	for offset: Vector2i in Sacred.SHRINE_SOLIDS:
		var cell := Sacred.KAELOR + offset
		if not _story_cells.has(cell) and _obj[_idx(cell)] < 0:
			_obj[_idx(cell)] = _c("crate")
	for b: Dictionary in _buildings:
		if b.kind == "temple":
			# Uma única identificação de porta, com duas células de piso.
			_ground[_idx(b.door + Vector2i.RIGHT)] = _ground[_idx(b.door)]
			for offset: Vector2i in Sacred.TEMPLE_SOLIDS:
				_obj[_idx(b.origin + offset)] = _c("crate")
	_compute_walk_and_reach()

func _space_trees() -> void:
	var codes := {}
	for tile_name: String in TREES:
		codes[_c(tile_name)] = true
	var trees: Array[int] = []
	var taken := PackedByteArray()
	taken.resize(W * H)
	for i in W * H:
		if _obj[i] < 0:
			continue
		if codes.has(_obj[i]) and (_foot[i] == 0 or _patch.has(_cell(i))):
			trees.append(i)
		elif _foot[i] == 0 and _blocked_code(_obj[i]):
			taken[i] = 1
	# Varrer em linha deixaria as árvores em fileiras. A ordem sorteada depende
	# só da célula: mexer num canto do mapa não troca a mata do resto.
	var order := {}
	for i in trees:
		order[i] = rand_from_seed(int(_layout.get("seed", 20261222)) + i * 7919)[0]
	trees.sort_custom(func(a: int, b: int) -> bool: return order[a] < order[b] if order[a] != order[b] else a < b)
	var kept := 0
	for i in trees:
		if _tree_fits(i, taken):
			taken[i] = 1
			kept += 1
		else:
			_obj[i] = -1
	print("  árvores: %d de %d ficaram" % [kept, trees.size()])

func _tree_fits(i: int, taken: PackedByteArray) -> bool:
	var u := i % W
	var v := i / W
	for y in range(maxi(0, v - TREE_GAP), mini(H, v + TREE_GAP + 1)):
		for x in range(maxi(0, u - TREE_GAP), mini(W, u + TREE_GAP + 1)):
			if taken[y * W + x] != 0:
				return false
	return true

## Marcos do espaço selvagem: um candidato por bloco de LANDMARK_CHUNK, só
## em terreno livre e longe de estruturas. Usa um RNG próprio (seed + 13),
## assim mudar os marcos não altera a decoração nem os encontros. Nenhum
## desenho fecha a passagem: os anéis e cercas são sempre interrompidos.
const LANDMARK_CHUNK := 45
var _landmarks: Array = []

## NPCs de campo e baús têm célula fixa: o entorno fica sem árvores e sem
## encontros para o acesso (o baú é aberto pela célula ao sul).
func _reserve_points(radius: int) -> void:
	var cells: Array[Vector2i] = []
	for e: Dictionary in _layout.get("field_npcs", []):
		cells.append(_v2(e["cell"]))
	var chests: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/chests.json"))
	for id: String in chests:
		if chests[id] is Dictionary and (chests[id].get("cell", []) as Array).size() == 2:
			var c := _v2(chests[id]["cell"])
			cells.append(c)
			if not c in _chest_cells:
				_chest_cells.append(c)
	for c in cells:
		_mark_keepout(Rect2i(c - Vector2i(radius, radius), Vector2i.ONE * (radius * 2 + 1)))
		for y in range(-1, 3):
			for x in range(-1, 2):
				var g := c + Vector2i(x, y)
				if _in(g) and _foot[_idx(g)] == 0:
					_obj[_idx(g)] = -1

func _place_landmarks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_layout.get("seed", 20261222)) + 13
	for cy in range(0, H, LANDMARK_CHUNK):
		for cx in range(0, W, LANDMARK_CHUNK):
			for attempt in 14:
				var c := Vector2i(cx + rng.randi_range(6, LANDMARK_CHUNK - 7), cy + rng.randi_range(6, LANDMARK_CHUNK - 7)) + ORIGIN
				if not _landmark_fits(c):
					continue
				var b := int(_biome[_idx(c)])
				_draw_landmark(c, b, rng)
				_landmarks.append([c, BIOMES[b]])
				break
	print("  marcos: %d" % _landmarks.size())

func _landmark_fits(c: Vector2i) -> bool:
	if not _in(c - Vector2i(6, 6)) or not _in(c + Vector2i(6, 6)):
		return false
	var b := _biome[_idx(c)]
	for y in range(c.y - 6, c.y + 7):
		for x in range(c.x - 6, c.x + 7):
			var g := Vector2i(x, y)
			var i := _idx(g)
			if _foot[i] != 0 or _road[i] != 0 or _keepout[i] != 0 or _biome[i] != b or _in_town(g) \
					or not int(_terr[i]) in [T.LAND, T.CRATER]:
				return false
	return true

func _draw_landmark(c: Vector2i, b: int, rng: RandomNumberGenerator) -> void:
	for y in range(-6, 7):
		for x in range(-6, 7):
			var d := Vector2(x, y).length()
			if d > 6.3:
				continue
			var i := _idx(c + Vector2i(x, y))
			_obj[i] = -1
			var ring := d > 5.2 and rng.randf() < 0.45
			match b:
				B.FOREST:  # clareira entre troncos apodrecidos
					if ring:
						_obj[i] = _c(["tall_tree_0", "dead_tree", "stump"][rng.randi_range(0, 2)])
				B.PLAINS:  # lavoura abandonada, cerca interrompida
					if absi(x) <= 4 and absi(y) <= 3:
						if absi(y) % 2 == 1:
							_ground[i] = _c("road_dirt_0")
							if rng.randf() < 0.22:
								_obj[i] = _c("bush_0")
					elif absi(y) == 4 and absi(x) <= 4 and rng.randf() < 0.6:
						_obj[i] = _c("fence_h")
				B.DESERT:  # restos de caravana entre rochas
					if ring:
						_obj[i] = _c("desert_rock")
					elif d < 3.0:
						_ground[i] = _c("cracked_earth")
				B.SNOW:  # lago congelado e raso num bosque de pinheiros
					if d < 3.8:
						_ground[i] = _c("ice_0")
					elif ring:
						_obj[i] = _c("pine_snow_0")
				B.CATACLYSM:  # campo de impacto
					if d < 3.0:
						_ground[i] = _c("ash_0")
					elif ring:
						_obj[i] = _c("meteor_rock")
	match b:
		B.DESERT:
			_obj[_idx(c)] = _c("well" if rng.randf() < 0.35 else "crate")
			_obj[_idx(c + Vector2i(2, -1))] = _c("barrel")
			_obj[_idx(c + Vector2i(-2, 1))] = _c("desert_skull")
		B.SNOW:
			_obj[_idx(c + Vector2i(4, 0))] = _c("ice_crystal")
		B.CATACLYSM:
			_obj[_idx(c)] = _c("crystal_glow")

# ===================================================================== andável / spawners

func _blocked_code(code: int) -> bool:
	return code >= 0 and _colt[code] != 0

func _compute_walk_and_reach() -> void:
	for i in W * H:
		_walk[i] = 1 if _ground[i] >= 0 and not _blocked_code(_ground[i]) and not _blocked_code(_obj[i]) else 0
	_reach.fill(0)
	var start := _idx(Vector2i(-1, -1))
	var queue := PackedInt32Array([start])
	_reach[start] = 1
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var u := i % W
		var v := i / W
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var uu := u + d.x
			var vv := v + d.y
			if uu < 0 or vv < 0 or uu >= W or vv >= H:
				continue
			var j := vv * W + uu
			if _reach[j] == 0 and _walk[j] == 1:
				_reach[j] = 1
				queue.append(j)

func _spawn_ok(g: Vector2i, generic: bool) -> bool:
	if not _in(g):
		return false
	var i := _idx(g)
	if _reach[i] == 0 or _walk[i] == 0 or _road[i] != 0:
		return false
	if generic and (_keepout[i] == 1 or _foot[i] != 0 or _in_town(g)):
		return false
	var gn := _names[_ground[i]]
	if gn.begins_with("wood") or gn == "shallow_water" or gn == "sea_shallow" or gn.begins_with("dock"):
		return false
	for dy in range(-SPAWN_MIN_DIST + 1, SPAWN_MIN_DIST):
		for dx in range(-SPAWN_MIN_DIST + 1, SPAWN_MIN_DIST):
			if _spawn_cells.has(g + Vector2i(dx, dy)):
				return false
	# Nada a menos de 2 células de uma estrada (o mob fica fora dela).
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var gg := g + Vector2i(dx, dy)
			if _in(gg) and _road[_idx(gg)] == 1:
				return false
	return true

func _add_spawner(g: Vector2i, pool: String, rng: RandomNumberGenerator = null) -> bool:
	var mobs: Array = _layout["biome_mobs"].get(pool, [])
	if mobs.is_empty():
		push_warning("pool sem mobs: %s" % pool)
		return false
	var total := 0.0
	for m: Dictionary in mobs:
		total += float(m["weight"])
	var r := (rng if rng else _rng).randf() * total
	var mob := String(mobs[-1]["mob_id"])
	for m: Dictionary in mobs:
		r -= float(m["weight"])
		if r <= 0.0:
			mob = String(m["mob_id"])
			break
	_spawn_cells[g] = true
	_spawners.append({"name": "Spawn_%s_%03d" % [pool, _spawners.size() + 1], "cell": g, "mob_id": mob, "pool": pool})
	return true

func _place_spawners() -> void:
	# Acampamentos e ruína primeiro (posições fixas).
	for e: Array in _camp_spawn:
		var g: Vector2i = e[0]
		if _spawn_ok_relaxed(g):
			_add_spawner(g, e[1])
	for sid: String in _settle:
		var s: Dictionary = _settle[sid]
		if String(s["type"]) != "ruin":
			continue
		var c := _v2(s["cell"])
		var half: Vector2i = s["half"]
		var placed := 0
		for sp: Dictionary in _spawners:
			placed += 1 if sp["pool"] == "snow_ruin" else 0
		var tries := 0
		while placed < 12 and tries < 400:
			tries += 1
			var g := c + Vector2i(_rng.randi_range(-half.x + 1, half.x - 1), _rng.randi_range(-half.y + 1, half.y - 1))
			if _spawn_ok_relaxed(g) and _add_spawner(g, "snow_ruin"):
				placed += 1
	# Espalhados: um candidato por chunk (chance pela faixa da região).
	for cy in range(0, H, SPAWN_CHUNK):
		for cx in range(0, W, SPAWN_CHUNK):
			for attempt in 2:
				var cg := Vector2i(cx + SPAWN_CHUNK / 2, cy + SPAWN_CHUNK / 2) + ORIGIN
				var key := _pool_at(cg)
				if key.is_empty():
					break
				var band := key.get_slice("_", 1)
				var chance: float = SPAWN_CHANCE.get(band, 0.6)
				if attempt == 1:
					chance = 0.45 if band in ["deep", "rim", "core"] else 0.0
				if _rng.randf() >= chance:
					continue
				for k in 16:
					var g := Vector2i(cx + _rng.randi_range(0, SPAWN_CHUNK - 1), cy + _rng.randi_range(0, SPAWN_CHUNK - 1)) + ORIGIN
					if not _spawn_ok(g, true):
						continue
					var pool := _pool_at(g)
					if pool.is_empty() or pool.ends_with("_tribe") or pool == "snow_ruin":
						continue
					_add_spawner(g, pool)
					break
	_reinforce_spawners()

## v7 parte 3: sub-regiões pequenas (coração e passagens da cratera, mata
## fechada) recebem poucos spawners pelo sorteio por chunk. `spawn_min` do
## layout ({pool: mínimo}) completa o que faltar, DEPOIS de todos os outros e
## com um RNG próprio (seed + 7) — assim os spawners anteriores (posições,
## nomes e mobs) não mudam quando o mínimo muda.
func _reinforce_spawners() -> void:
	var mins: Dictionary = _layout.get("spawn_min", {})
	if mins.is_empty():
		return
	var have := {}
	for sp: Dictionary in _spawners:
		have[sp["pool"]] = int(have.get(sp["pool"], 0)) + 1
	var cands := {}
	for pool: String in mins:
		if int(have.get(pool, 0)) < int(mins[pool]):
			cands[pool] = []
	if cands.is_empty():
		return
	var wanted := {}
	for pool: String in cands:
		wanted[pool.get_slice("_", 0)] = true
	for v in H:
		for u in W:
			var g := Vector2i(u, v) + ORIGIN
			var i := _idx(g)
			if _walk[i] == 0 or _reach[i] == 0 or not wanted.has(BIOMES[_biome[i]]):
				continue
			var pool := _pool_at(g)
			if cands.has(pool):
				cands[pool].append(g)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_layout.get("seed", 20261222)) + 7
	for pool: String in cands:
		var list: Array = cands[pool]
		var n := int(have.get(pool, 0))
		var tries := 0
		while n < int(mins[pool]) and tries < 4000 and not list.is_empty():
			tries += 1
			var g: Vector2i = list[rng.randi_range(0, list.size() - 1)]
			if _spawn_ok(g, true) and _add_spawner(g, pool, rng):
				n += 1
		if n < int(mins[pool]):
			push_warning("spawn_min: %s ficou com %d de %d" % [pool, n, mins[pool]])

## Como _spawn_ok, mas dentro de estruturas (acampamento/ruína).
func _spawn_ok_relaxed(g: Vector2i) -> bool:
	if not _in(g):
		return false
	var i := _idx(g)
	if _reach[i] == 0 or _walk[i] == 0:
		return false
	var gn := _names[_ground[i]]
	if gn.begins_with("wood"):
		return false
	for c in _chest_cells:
		if maxi(absi(c.x - g.x), absi(c.y - g.y)) < 3:
			return false
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if _spawn_cells.has(g + Vector2i(dx, dy)):
				return false
	return true

# ===================================================================== grupos de caça

func _town_cell(px: Vector2) -> Vector2i:
	return Vector2i((px / TILE).floor())

## `late` no layout: grupo posto depois da fauna sorteada, para um grupo novo
## não mudar o mapa inteiro. Ele diz `mob` e `count` em vez de ler a missão.
func _place_hunts(late := false) -> void:
	var quests: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(QUESTS_PATH))
	var mobs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mobs.json"))
	if late:
		for site: Dictionary in _layout.get("hunt_sites", []):
			if site.get("late", false):
				_place_hunt(site, quests, mobs, {})
			# `neighbors`: a fauna sorteada dentro da área vira esta criatura
			# (a primeira caçada do jogo não pode ter um lobo no meio).
			if site.has("neighbors"):
				for sp: Dictionary in _spawners:
					var gap: Vector2i = (sp["cell"] - _v2(site["cell"])).abs()
					if not sp.has("hunt") and maxi(gap.x, gap.y) <= int(site["radius"]):
						sp["mob_id"] = String(site["neighbors"])
			# `clear`: tantas células além da área ficam sem criatura de outro
			# bioma (o deserto, nível 25, encosta no ponto de partida).
			if site.has("clear"):
				_spawners = _spawners.filter(func(sp: Dictionary) -> bool:
					var gap: Vector2i = (sp["cell"] - _v2(site["cell"])).abs()
					return sp.has("hunt") or String(sp["pool"]).begins_with(String(site["biome"])) \
						or maxi(gap.x, gap.y) > int(site["radius"]) + int(site["clear"]))
		return
	var moved := {}
	for site: Dictionary in _layout.get("hunt_sites", []):
		for n: String in site.get("nodes", []):
			moved[n] = true
	# Os outros pontos da cidade continuam onde estavam e contam na distância.
	for e: Array in TOWN_SPAWNERS:
		if not moved.has(e[0]):
			_spawn_cells[_town_cell(e[1])] = true
	print("=== grupos de caça")
	var covered := {}
	for site: Dictionary in _layout.get("hunt_sites", []):
		if not site.get("late", false):
			_place_hunt(site, quests, mobs, covered)
	for qid: String in quests:
		var q: Dictionary = quests[qid]
		if String(q.get("objective", {}).get("type", "")) == "kill" and not q.has("marker_map") and not covered.has(qid):
			push_warning("hunt_sites: missão %s (%s) sem grupo de caça" % [qid, q["objective"]["target"]])
	for n: String in moved:
		if not _town_moved.has(n):
			push_error("hunt_sites: ponto da cidade %s ficou sem posição" % n)

func _place_hunt(site: Dictionary, quests: Dictionary, mobs: Dictionary, covered: Dictionary) -> void:
	var id := String(site["id"])
	var center := _v2(site["cell"])
	var mob := String(site.get("mob", ""))
	var asked := int(site.get("count", 0))
	for qid: String in site["quests"] if mob.is_empty() else []:
		var o: Dictionary = quests.get(qid, {}).get("objective", {})
		if String(o.get("type", "")) != "kill" or (not mob.is_empty() and String(o["target"]) != mob):
			push_error("hunt_sites: %s não serve à missão %s (abate de uma única espécie)" % [id, qid])
			return
		mob = String(o["target"])
		asked = maxi(asked, int(o["count"]))
		covered[qid] = true
	var elite := String(mobs[mob].get("rank", "normal")) == "elite"
	var want := asked if elite else asked + 1
	var inner := false
	var pools: Array[String] = []
	for band: String in site["bands"]:
		pools.append("%s_%s" % [site["biome"], band])
		inner = inner or band in ["tribe", "ruin"]
		if band != "town" and not _pool_has(pools[-1], mob):
			push_error("hunt_sites: %s não vive em %s (%s)" % [mob, pools[-1], id])
			return
	var gaps: Array = HUNT_GAPS_ELITE if elite else (HUNT_GAPS_INNER if inner else HUNT_GAPS)
	var cands := _hunt_candidates(center, int(site["radius"]), pools, inner)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_layout.get("seed", 20261222)) + id.hash()
	var points: Array[Vector2i] = []
	var used_gap := 0
	for gap: int in gaps:
		for attempt in 24:
			var pick := _hunt_pick(cands, want, gap, rng)
			if pick.size() > points.size():
				points = pick
				used_gap = gap
			if points.size() >= want:
				break
		if points.size() >= want:
			break
	var nodes: Array = site.get("nodes", [])
	if not nodes.is_empty():
		# Os nós antigos ficam com os pontos mais perto da cidade.
		points.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	for k in points.size():
		var g := points[k]
		if k < nodes.size():
			_town_moved[nodes[k]] = {"cell": g, "site": id}
			_spawn_cells[g] = true
			continue
		_spawn_cells[g] = true
		var town := _in_town(g)
		_spawners.append({"name": ("Hunt_%s_%d" % [id, k + 1]) if town else "Spawn_%s_%03d" % [_pool_at(g), _spawners.size() + 1],
			"cell": g, "mob_id": mob, "pool": "" if town else _pool_at(g), "hunt": id})
	_hunts.append({"site": site, "mob_id": mob, "count": points.size(), "points": points})
	print("  %-20s %-16s pedido %d, pontos %d/%d, espaço %d, centro %s, missões %s" % [
		id, mob, asked, points.size(), want, used_gap, center, ", ".join(PackedStringArray(site["quests"]))])
	if points.size() < want:
		for qid: String in site["quests"]:
			push_warning("hunt_sites: missão %s com %d de %d %s em %s %s (%d células candidatas)" % [
				qid, points.size(), want, mob, id, center, cands.size()])

func _pool_has(pool: String, mob: String) -> bool:
	for m: Dictionary in _layout["biome_mobs"].get(pool, []):
		if String(m["mob_id"]) == mob:
			return true
	return false

## Células que servem ao grupo, todas do mesmo lado de rios e penhascos:
## fica a parte ligada (por dentro da área) que tiver mais candidatas.
func _hunt_candidates(center: Vector2i, radius: int, pools: Array[String], inner: bool) -> Array[Vector2i]:
	var ok := {}
	var box := radius + 4
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var g := center + Vector2i(x, y)
			if Vector2(x, y).length() <= radius and _hunt_ok(g, pools, inner):
				ok[g] = true
	var best: Array[Vector2i] = []
	var seen := {}
	for start: Vector2i in ok:
		if seen.has(start):
			continue
		var part: Array[Vector2i] = []
		var queue: Array[Vector2i] = [start]
		seen[start] = true
		var head := 0
		while head < queue.size():
			var g := queue[head]
			head += 1
			if ok.has(g):
				part.append(g)
			for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
				var n := g + d
				if seen.has(n) or not _in(n) or _walk[_idx(n)] == 0 or maxi(absi(n.x - center.x), absi(n.y - center.y)) > box:
					continue
				seen[n] = true
				queue.append(n)
		if part.size() > best.size():
			best = part
	return best

func _hunt_ok(g: Vector2i, pools: Array[String], inner: bool) -> bool:
	if not _in(g):
		return false
	# Espaço para lutar: a maior parte do 5 × 5 em volta é caminhável.
	var free := 0
	for y in range(-2, 3):
		for x in range(-2, 3):
			var n := g + Vector2i(x, y)
			if _in(n) and _walk[_idx(n)] == 1:
				free += 1
	if free < (13 if inner else 18):
		return false
	if _in_town(g):
		return "forest_town" in pools and _hunt_town_ok(g)
	if not _pool_at(g) in pools:
		return false
	if inner:
		return _spawn_ok_relaxed(g)
	return _road_dist[_idx(g)] >= HUNT_ROAD_GAP and _spawn_ok(g, true)

## Arredores do Bastião, dentro do bloco da cidade (que a fauna sorteada
## não usa): longe da muralha, dos corredores e das escadas.
func _hunt_town_ok(g: Vector2i) -> bool:
	var i := _idx(g)
	if _walk[i] == 0 or _reach[i] == 0 or _safe_rect_of("bastiao").grow(8).has_point(g):
		return false
	for cl: Dictionary in _layout.get("clearings", []):
		if _clearing_rect(cl).grow(CLEARING_KEEPOUT).has_point(g):
			return false
	for c: Vector2i in [CRYPT_CELL, CAVE_CELL]:
		if maxi(absi(g.x - c.x), absi(g.y - c.y)) <= 5:
			return false
	for c: Vector2i in _spawn_cells:
		if maxi(absi(g.x - c.x), absi(g.y - c.y)) < SPAWN_MIN_DIST:
			return false
	return true

func _hunt_pick(cands: Array[Vector2i], want: int, gap: int, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for tries in cands.size() * 2:
		var g: Vector2i = cands[rng.randi_range(0, cands.size() - 1)]
		var far := true
		for p in out:
			if maxi(absi(p.x - g.x), absi(p.y - g.y)) < gap:
				far = false
				break
		if far:
			out.append(g)
			if out.size() >= want:
				break
	return out

func _write_hunt_sites() -> int:
	var sites := {}
	for h: Dictionary in _hunts:
		var site: Dictionary = h["site"]
		var points := []
		for p: Vector2i in h["points"]:
			points.append([p.x, p.y])
		var c := _site_center(site)
		sites[site["id"]] = {"name": site["name"], "map": "overworld", "biome": site["biome"], "mob_id": h["mob_id"],
			"quests": site["quests"], "center": [c.x, c.y], "radius": int(site["radius"]), "count": h["count"], "points": points}
	var f := FileAccess.open(HUNT_SITES_PATH, FileAccess.WRITE)
	if f == null:
		push_error("não abriu %s" % HUNT_SITES_PATH)
		return FAILED
	var L: PackedStringArray = []
	for id: String in sites:
		L.append("\t\t%s: %s" % [JSON.stringify(id), JSON.stringify(sites[id], "", false)])
	f.store_string("{\n\t\"_doc\": \"Gerado por tools/build_overworld.gd (hunt_sites do layout). Células globais. Não editar à mão.\",\n\t\"sites\": {\n%s\n\t}\n}\n" % ",\n".join(L))
	f.close()
	return OK

# ===================================================================== NPCs (v7 parte 5)

## Zona segura (células) de um assentamento, com o bairro do sul.
func _safe_rect_of(sid: String) -> Rect2i:
	return _city_rect(sid) if _is_city(sid) else _core_rect_of(sid)

## Cerca do vilarejo ou muro da ruína.
func _core_rect_of(sid: String) -> Rect2i:
	var s: Dictionary = _settle[sid]
	if _is_city(sid):
		return _city_rect(sid)
	var half: Vector2i = s["half"]
	var rect := Rect2i(_v2(s["cell"]) - half, half * 2 + Vector2i.ONE)
	return rect.grow_individual(VILLAGE_WING, 0, VILLAGE_WING, 0) if s.type == "village" else rect

func _npc_ok(g: Vector2i) -> bool:
	if not _in(g):
		return false
	var i := _idx(g)
	if _walk[i] == 0 or _reach[i] == 0 or _npc_cells.has(g) or _spawn_cells.has(g):
		return false
	return _obj[i] < 0 or _names[_obj[i]] != "door_open"

## Célula livre mais próxima de `want` dentro de `rect` (anéis crescentes;
## empate = a primeira na ordem de varredura, determinístico).
func _npc_spot(want: Vector2i, rect: Rect2i, max_r: int = 12) -> Vector2i:
	for r in range(0, max_r + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var g := want + Vector2i(dx, dy)
				if rect.has_point(g) and _npc_ok(g):
					return g
	return Vector2i(-99999, -99999)

## Célula de chegada da viagem ao lado do NPC (sul, leste, oeste, norte...).
func _arrive_of(cell: Vector2i) -> Vector2i:
	for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if _npc_ok(cell + d):
			return cell + d
	return cell

func _add_npc(e: Dictionary, cell: Vector2i, place: String, travel_stop: String) -> void:
	_walk[_idx(cell)] = 0
	_npc_cells[cell] = true
	var n := {"node": String(e.get("node", "NPC_" + String(e["id"]))), "npc_id": String(e["id"]), "name": String(e["name"]),
		"dialogue": String(e.get("dialogue", "")), "shop": String(e.get("shop", "")), "cell": cell,
		"place": place, "travel_net": String(e.get("travel", "")), "travel_stop": travel_stop, "arrive": cell}
	if not String(n["travel_net"]).is_empty():
		var a := _arrive_of(cell)
		n["arrive"] = a
		_npc_cells[a] = true  # a chegada fica livre de outros NPCs
	_npcs.append(n)

func _place_npcs() -> void:
	# NPCs da cidade da v6 já ocupam as células deles (_compute_walk_and_reach).
	var npcs: Dictionary = _layout.get("npcs", {})
	for sid: String in npcs.keys():
		if sid.begins_with("_"):
			continue
		if not _settle.has(sid):
			push_warning("npcs: assentamento desconhecido '%s'" % sid)
			continue
		var c := _v2(_settle[sid]["cell"])
		var rect := _safe_rect_of(sid).grow(-1)
		for e: Dictionary in npcs[sid]:
			var want := c + _v2(e["at"])
			var lot := _palace_rect(sid).grow(-1) if String(e.id).begins_with("court_") else rect
			var cell := _npc_spot(want, lot)
			if not _in(cell):
				push_error("npcs: sem célula livre para %s em %s" % [e["id"], sid])
				continue
			if cell != want:
				print("  npc %s: %s ocupada -> %s" % [e["id"], want, cell])
			_add_npc(e, cell, sid, sid if e.has("travel") else "")
	for sid: String in _stables:
		var post: Vector2i = _stables[sid]["rect"].position + STABLE_KEEPER
		if not _npc_ok(post):
			push_error("haras de %s: tratador sem lugar em %s" % [sid, post])
			continue
		_add_npc(_stables[sid]["npc"], post, sid, "")
	for sid: String in _taverns:
		var at: Vector2i = _taverns[sid]["rect"].position
		for who: Array in [["keeper", TAVERN_KEEPER, ""], ["coach", TAVERN_COACH, sid]]:
			if _npc_ok(at + who[1]):
				_add_npc(_taverns[sid]["spec"][who[0]], at + who[1], sid, who[2])
			else:
				push_error("taverna de %s: %s sem lugar em %s" % [sid, who[0], at + who[1]])
	# Fora dos assentamentos, as posições são células globais do mapa.
	for e: Dictionary in _layout.get("field_npcs", []):
		var cell := _v2(e["cell"])
		if not _npc_ok(cell):
			push_error("NPC %s em célula indisponível: %s" % [e["id"], cell])
			continue
		_add_npc(e, cell, "field", "")
	# Desembarques do barco: praia andável mais perto de `near`, longe de spawners.
	var travel: Dictionary = _layout.get("travel", {})
	for l: Dictionary in travel.get("landings", []):
		var near := _v2(l["near"])
		var best := Vector2i(-99999, -99999)
		for r in range(0, 30):
			if best.x > -99999:
				break
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					if best.x > -99999 or maxi(absi(dx), absi(dy)) != r:
						continue
					var g := near + Vector2i(dx, dy)
					if not _npc_ok(g) or int(_terr[_idx(g)]) != T.BEACH or _arrive_of(g) == g:
						continue
					var clear := true
					for sc: Vector2i in _spawn_cells:
						if absi(sc.x - g.x) <= 7 and absi(sc.y - g.y) <= 7:
							clear = false
							break
					if clear:
						best = g
		if best.x <= -99999:
			push_error("travel: sem praia livre para o desembarque %s" % l["id"])
			continue
		var e: Dictionary = (l["npc"] as Dictionary).duplicate()
		e["travel"] = "boat"
		_add_npc(e, best, String(l["id"]), String(l["id"]))
		_signs.append({"id": "land_" + String(l["id"]), "name": String(l["name"]), "cell": best + Vector2i(0, -2), "kind": "landing", "post": false})
		print("  desembarque %s: %s" % [l["id"], best])

# ===================================================================== bairro do sul

## Clareira dos Ratos, ao sul da muralha do Bastião.
const RAT_CLEARING := Vector2i(-20, 46)
const INN_BEDS := ["bed", "bed_double"]
const GARDEN := {
	"forest": [["grass_0", "grass_1", "grass_2", "grass_flowers_red", "grass_flowers_yellow"], [50, 25, 15, 6, 6]],
	"plains": [["plains_grass_0", "plains_grass_1", "plains_grass_2", "plains_flowers"], [50, 30, 20, 14]],
	"desert": [["desert_sand_0", "desert_sand_1", "desert_sand_2"], [5, 3, 2]],
	"snow": [["snow_0", "snow_1", "snow_2"], [5, 3, 2]],
}
const GARDEN_TREES := {"forest": ["tree_0", "tree_1"], "desert": ["palm_tree", "cactus_0"],
	"plains": ["tall_tree_0", "tree_1"], "snow": ["pine_snow_0", "pine_snow_1"]}
const GARDEN_BUSH := {"forest": "bush_0", "desert": "cactus_1", "plains": "bush_1", "snow": "ice_crystal"}

var _lot_place := ""
var _buildings: Array = []      # {kind, place, origin, size, door}
var _furniture: Array = []      # {cell, kind, style, facing}

func _add_building(kind: String, origin: Vector2i, size: Vector2i, door: Vector2i) -> void:
	_buildings.append({"kind": kind, "place": _lot_place, "origin": origin, "size": size, "door": door})

func _expand_south() -> void:
	var previous_state := _rng.state
	_move_river()
	_compute_walk_and_reach()
	_ring_roads()
	_link_villages()
	_compute_walk_and_reach()
	_plan_stables()
	_plan_taverns()
	_furnish()
	_open_clearings()
	_compute_walk_and_reach()
	_settle_spawners()
	_rng.state = previous_state

func _plan_large(kind: String, a: Vector2i, size: Vector2i, door: Vector2i, st: Dictionary) -> void:
	for y in size.y:
		for x in size.x:
			var g := Vector2i(x, y)
			var wall := x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1
			if kind == "tavern" and not wall:
				# Dois quartos ao norte e o salão ao sul.
				wall = (y == 3 and not x in [2, 6]) or (y < 3 and x == 4)
			wall = wall and g != door
			_plan_set(a + g, _pick(st.house if wall else st.floor, [2, 1]), -1, false)
	_plan_obj(a + door, "door_open")
	_add_building(kind, a, size, a + door)

## Clareira de caça ao sul do anel novo, com trilha até o portão.
func _plan_rat_clearing() -> void:
	for y in range(-5, 5):
		for x in range(-12, 13):
			var edge := Vector2(x / 12.0, y / 4.6).length()
			if edge < 0.92 + 0.08 * _n_detail.get_noise_2d(x * 9, y * 9):
				_plan_set(RAT_CLEARING + Vector2i(x, y), _pick(GARDEN.forest[0], [40, 25, 15, 3, 3]), -1, true)
	# Clareira de caça ao norte, entre as árvores. Mantém o chão original.
	for y in range(-63, -51):
		for x in range(-23, -4):
			if Vector2((x + 14) / 9.0, (y + 57) / 5.5).length() < 1.0:
				_plan_set(Vector2i(x, y), -1, -1, true)
	var gate := CITY_RECT.end.y + RING_FAR
	for y in range(gate, RAT_CLEARING.y + 2):
		for x in range(-9 if y >= RAT_CLEARING.y - 1 else -2, 1):
			_plan_set(Vector2i(x, y), _pick(["dirt_0", "dirt_1"], [3, 1]), -1, true)

## Portões das cidades muradas, além dos centrais: [muro, posição desejada].
## A posição é contada a partir do centro; a busca anda até achar rua livre
## do lado de dentro.
const GATES := [["n", 20], ["s", -20], ["e", -14], ["e", 21], ["w", -17], ["w", 16]]
const GATE_SPAN := 3
## Faixas a partir da muralha: 1 = grama, RING_NEAR..RING_FAR = estrada.
const RING_NEAR := 2
const RING_FAR := 3
## O rio que raspava a muralha de Altarrubra corre RIVER_SHIFT células ao
## norte, voltando ao leito em RIVER_RAMP células.
const RIVER_SHIFT := 12
const RIVER_FLAT := 52
const RIVER_RAMP := 34

func _city_rects(sid: String) -> Array[Rect2i]:
	return [_city_rect(sid)]

## Distância em quadros (Chebyshev) até o retângulo mais próximo (0 = dentro).
func _rects_dist(g: Vector2i, rects: Array[Rect2i]) -> int:
	var best := 1 << 20
	for r in rects:
		var dx := maxi(maxi(r.position.x - g.x, g.x - r.end.x + 1), 0)
		var dy := maxi(maxi(r.position.y - g.y, g.y - r.end.y + 1), 0)
		best = mini(best, maxi(dx, dy))
	return best

func _is_dock(i: int) -> bool:
	return _ground[i] >= 0 and _names[_ground[i]].begins_with("dock_wood")

func _natural(g: Vector2i) -> int:
	if _in_town(g):
		return _pick(["grass_0", "grass_1", "grass_2"], [5, 3, 2])
	var i := _idx(g)
	return _land_ground(int(_biome[i]), i % W, i / W, 0)

func _pave(g: Vector2i) -> void:
	var i := _idx(g)
	_obj[i] = -1
	_road[i] = 1
	if _is_dock(i):
		return
	_ground[i] = _road_tile(int(_biome[i]), false, false, int(_terr[i]))
	if int(_terr[i]) in [T.WATER, T.BANK]:
		_terr[i] = T.LAND

func _move_river() -> void:
	var c := _v2(_settle["altarrubra"].cell)
	for x in range(c.x - RIVER_FLAT - RIVER_RAMP, c.x + RIVER_FLAT + RIVER_RAMP + 1):
		var off := maxf(0.0, absf(x - c.x) - RIVER_FLAT) / RIVER_RAMP
		var shift := roundi(RIVER_SHIFT * (1.0 - smoothstep(0.0, 1.0, off)))
		if shift == 0:
			continue
		var bed: Array = []   # [y, tile, terreno]
		for y in range(c.y - 80, c.y - 30):
			var i := _idx(Vector2i(x, y))
			# O leito antigo passa por baixo da muralha: ali já é cidade.
			if _rects_dist(Vector2i(x, y), _city_rects("altarrubra")) == 0:
				continue
			if int(_terr[i]) in [T.WATER, T.BANK]:
				bed.append([y, _c("deep_water" if int(_terr[i]) == T.WATER else "shallow_water"), _terr[i]])
			elif _is_dock(i):
				bed.append([y, _c("deep_water"), T.WATER])
		for e: Array in bed:
			var g := Vector2i(x, e[0])
			_terr[_idx(g)] = T.LAND
			if _road[_idx(g)] == 0:
				_ground[_idx(g)] = _natural(g)
			else:
				_pave_over(g)
		for e: Array in bed:
			var g := Vector2i(x, int(e[0]) - shift)
			var i := _idx(g)
			_obj[i] = -1
			_terr[i] = e[2]
			_ground[i] = e[1]
			if _road[i] != 0:
				_ground[i] = _road_tile(int(_biome[i]), false, false, int(e[2]))
				_terr[i] = T.LAND

func _pave_over(g: Vector2i) -> void:
	_ground[_idx(g)] = -1
	_pave(g)

## Abre um portão de GATE_SPAN células no muro, no ponto mais próximo do
## desejado com duas fileiras de rua livre e alcançável por dentro.
func _open_gate(sid: String, spec: Array, st: Dictionary) -> void:
	var c := _v2(_settle[sid].cell)
	var main := _city_rect(sid)
	var at := int(spec[1])
	var wall: Array = {    # [ponto do muro, ao longo, para fora]
		"n": [Vector2i(c.x + at, main.position.y), Vector2i.RIGHT, Vector2i.UP],
		"s": [Vector2i(c.x + at, main.end.y - 1), Vector2i.RIGHT, Vector2i.DOWN],
		"e": [Vector2i(main.end.x - 1, c.y + at), Vector2i.DOWN, Vector2i.RIGHT],
		"w": [Vector2i(main.position.x, c.y + at), Vector2i.DOWN, Vector2i.LEFT],
	}[spec[0]]
	var busy := {}
	for f: Dictionary in _furniture:
		for g in _piece_cells(f.cell, f.kind, f.facing):
			busy[g] = true
	for off: int in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
		var ok := true
		for span: int in [GATE_SPAN, 2]:
			ok = true
			for k in span:
				var g: Vector2i = wall[0] + wall[1] * (off + k - 1)
				# As pontas precisam continuar sendo muro, senão o vão cresce.
				ok = ok and _walk[_idx(g)] == 0
				for depth in [1, 2] if span == GATE_SPAN else [1]:
					var inside: Vector2i = g - wall[2] * depth
					ok = ok and _walk[_idx(inside)] == 1 and _reach[_idx(inside)] == 1 and not busy.has(inside)
				# A saída dá no anel, não na grama do canto com a corte.
				for depth in [1, 2]:
					ok = ok and _rects_dist(g + wall[2] * depth, _city_rects(sid)) == depth
			if ok:
				var cells: Array[Vector2i] = []
				for k in span:
					var g: Vector2i = wall[0] + wall[1] * (off + k - 1)
					cells.append(g)
					_ground[_idx(g)] = _pick(st.street, [3, 1])
					_obj[_idx(g)] = -1
					_foot[_idx(g)] = 2
				_gate_list[sid].append({"cells": cells, "out": wall[2], "side": spec[0]})
				return
	push_error("portão %s de %s sem lugar" % [spec[0], sid])

var _gate_list: Dictionary = {}    # cidade -> [{cells, out, side}]

## Portões que o desenho da cidade já tinha: vãos andáveis no contorno.
func _old_gates(sid: String) -> Array:
	var rects := _city_rects(sid)
	var out: Array = []
	for r in rects:
		for side: Array in [[r.position, Vector2i.RIGHT, r.size.x, Vector2i.UP],
				[Vector2i(r.position.x, r.end.y - 1), Vector2i.RIGHT, r.size.x, Vector2i.DOWN],
				[r.position, Vector2i.DOWN, r.size.y, Vector2i.LEFT],
				[Vector2i(r.end.x - 1, r.position.y), Vector2i.DOWN, r.size.y, Vector2i.RIGHT]]:
			var run: Array[Vector2i] = []
			for k in int(side[2]) + 1:
				var g: Vector2i = side[0] + side[1] * k
				if k < int(side[2]) and _walk[_idx(g)] == 1 and _rects_dist(g + side[3], rects) == 1:
					run.append(g)
				elif not run.is_empty():
					out.append({"cells": run, "out": side[3], "side": "antigo"})
					run = []
	return out

## Estrada em anel por fora de cada muralha. Toda estrada que chega à cidade
## cruza o anel e todo portão sai nele, então nenhum trecho morre no muro.
func _ring_roads() -> void:
	for sid: String in _settle:
		if not _settle[sid].type in ["city", "port"]:
			continue
		var st := _style(_settle[sid].biome, false)
		_gate_list[sid] = _old_gates(sid)
		for spec: Array in GATES:
			_open_gate(sid, spec, st)
		var rects := _city_rects(sid)
		var area := rects[0].grow(RING_FAR)
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var g := Vector2i(x, y)
				var d := _rects_dist(g, rects)
				if d == 0 or d > RING_FAR or int(_terr[_idx(g)]) in [T.SEA_DEEP, T.SEA_SHALLOW]:
					continue
				if d >= RING_NEAR:
					_pave(g)
				elif not _is_dock(_idx(g)):
					_road[_idx(g)] = 0
					_obj[_idx(g)] = -1
					_ground[_idx(g)] = _natural(g)
		for gate: Dictionary in _gate_list[sid]:
			for g: Vector2i in gate.cells:
				_pave(g + gate.out)
		var center := _v2(_settle[sid].cell)
		print("  %s: %d portões %s" % [sid, _gate_list[sid].size(), _gate_list[sid].map(
			func(e: Dictionary) -> String: return "%s%s" % [e.side, e.cells[0] - center])])
	for door: Vector2i in [CRYPT_CELL, CAVE_CELL]:
		_link_to_ring(door + Vector2i.DOWN, _city_rects("bastiao"))

## Trilha da escada até o anel da cidade, desviando das árvores.
func _link_to_ring(from: Vector2i, rects: Array[Rect2i]) -> void:
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var g := queue[head]
		head += 1
		if _rects_dist(g, rects) in [RING_NEAR, RING_FAR]:
			while g != from:
				_pave(g)
				g = prev[g]
			_pave(from)
			return
		for d in SIDES4:
			var n := g + d
			if not prev.has(n) and _in(n) and _walk[_idx(n)] == 1:
				prev[n] = g
				queue.append(n)
	push_error("trilha de %s ao anel sem caminho" % from)

## Estrada que encosta na cerca de uma vila fora das quatro aberturas ganha
## um trecho por fora da cerca até a abertura mais próxima.
func _link_villages() -> void:
	for sid: String in _settle:
		if _settle[sid].type != "village":
			continue
		var c := _v2(_settle[sid].cell)
		var rect := _core_rect_of(sid)
		var rects: Array[Rect2i] = [rect]
		var exits: Array[Vector2i] = []
		for k in [-1, 0, 1]:
			exits.append_array([Vector2i(c.x + k, rect.position.y - 1), Vector2i(c.x + k, rect.end.y),
				Vector2i(rect.position.x - 1, c.y + k), Vector2i(rect.end.x, c.y + k)])
		var starts: Array[Vector2i] = []
		var rim := rect.grow(1)
		for y in range(rim.position.y, rim.end.y):
			for x in range(rim.position.x, rim.end.x):
				var g := Vector2i(x, y)
				if not rect.has_point(g) and _road[_idx(g)] != 0:
					starts.append(g)
		var linked := {}
		for start in starts:
			if linked.has(start):
				continue
			# Caminho mais curto pela faixa de fora da cerca.
			var from := {start: start}
			var queue: Array[Vector2i] = [start]
			var head := 0
			var goal := Vector2i(1 << 20, 0)
			while head < queue.size() and goal.x == 1 << 20:
				var g := queue[head]
				head += 1
				linked[g] = linked.get(g, false) or (_road[_idx(g)] != 0 and rim.has_point(g))
				if g in exits:
					goal = g
					break
				for d in SIDES4:
					var n := g + d
					if not from.has(n) and _rects_dist(n, rects) in [1, 2]:
						from[n] = g
						queue.append(n)
			if goal == start or goal.x == 1 << 20:
				continue
			var at := goal
			while at != start:
				for off: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
					if _rects_dist(at + off, rects) in [1, 2] and (off == Vector2i.ZERO or _rects_dist(at + off, rects) != _rects_dist(at, rects)):
						_pave(at + off)
				at = from[at]
			print("  %s: estrada em %s ligada à abertura %s" % [sid, start, goal])

# ===================================================================== haras

## Lote do haras, a partir do canto noroeste: cocheira a oeste, tratador no
## vão, cercado a leste e o caminho na última fileira.
const STABLE_LOT := Vector2i(18, 7)
const STABLE_HOUSE := Vector2i(8, 6)
const STABLE_DOOR := Vector2i(3, 5)
const STABLE_YARD := Rect2i(10, 0, 8, 6)
const STABLE_KEEPER := Vector2i(9, 4)
## Na beira de fora do caminho, para não fechar a passagem.
const STABLE_SIGN := Vector2i(10, 7)
## Células fechadas fora das paredes e da cerca: baias, fardos e selas.
const STABLE_SOLID := [Rect2i(1, 1, 6, 2), Rect2i(8, 0, 2, 1), Rect2i(8, 2, 2, 1)]
const STABLE_SEARCH := 26
const STABLE_PATH := 14
## Fauna sorteada mais perto que isto se muda; grupo de caça não se mexe, e
## o lote é que fica longe dele.
const STABLE_SPAWN_GAP := 9
const STABLE_HUNT_GAP := 8
var _stables: Dictionary = {}      # assentamento -> {rect, name, npc}

## Lote da taverna, com a mesma busca: a casa a oeste e, a leste dela, o
## cocheiro na beira da rua. A carroça para atrás dele (travel_vehicles.gd).
const TAVERN_LOT := Vector2i(14, 9)
const TAVERN_HOUSE := Vector2i(10, 8)
const TAVERN_DOOR := Vector2i(4, 7)
const TAVERN_KEEPER := Vector2i(8, 4)
const TAVERN_COACH := Vector2i(11, 7)
const TAVERN_SIGN := Vector2i(9, 9)
## Forma do lote para a busca: tamanho, placa e onde começa a frente livre.
const STABLE_SHAPE := {"size": STABLE_LOT, "sign": STABLE_SIGN, "front": 6}
const TAVERN_SHAPE := {"size": TAVERN_LOT, "sign": TAVERN_SIGN, "front": 0}
var _taverns: Dictionary = {}      # vila -> {rect, spec}

## Um haras por lugar listado em `stables` no layout: o lote livre com o
## caminho mais curto até a estrada e perto de um portão. O sorteio dos
## tiles é próprio e o resto do mundo não muda.
func _plan_stables() -> void:
	var busy := _stable_keepouts()
	var state := _rng.state
	_plan.clear()
	for sid: String in _layout.get("stables", {}):
		if sid.begins_with("_"):
			continue
		var found := _find_lot(sid, STABLE_SHAPE, busy)
		if found.is_empty():
			push_error("haras de %s sem lugar" % sid)
			continue
		_build_stable(sid, _layout["stables"][sid], found["at"], found["path"])
	_rng.state = state
	print("  haras: %d" % _stables.size())

## Uma taverna por vila listada em `taverns`.
func _plan_taverns() -> void:
	var busy := _stable_keepouts()
	var state := _rng.state
	_plan.clear()
	for sid: String in _layout.get("taverns", {}):
		if sid.begins_with("_"):
			continue
		var found := _find_lot(sid, TAVERN_SHAPE, busy)
		if found.is_empty():
			push_error("taverna de %s sem lugar" % sid)
			continue
		_build_tavern(sid, _layout["taverns"][sid], found["at"], found["path"])
	_rng.state = state
	print("  tavernas: %d" % _taverns.size())

## Melhor lote livre com a forma `shape` perto de uma entrada de `sid`:
## {at, path} ou {}.
func _find_lot(sid: String, shape: Dictionary, busy: Array) -> Dictionary:
	var size: Vector2i = shape["size"]
	var gates: Array[Vector2i] = []
	var rects: Array[Rect2i] = []
	if _settle[sid].type == "village":
		var c := _v2(_settle[sid].cell)
		var core := _core_rect_of(sid)
		rects = [core]
		gates = [Vector2i(c.x, core.position.y - 1), Vector2i(c.x, core.end.y),
			Vector2i(core.position.x - 1, c.y), Vector2i(core.end.x, c.y)]
	else:
		rects = _city_rects(sid)
		# Só os portões das ruas principais: é por onde se chega e sai.
		for gate: Dictionary in _gate_list[sid]:
			if gate.side == "antigo":
				gates.append(gate.cells[gate.cells.size() / 2] + gate.out)
	var area := rects[0]
	for r in rects:
		area = area.merge(r)
	area = area.grow(STABLE_SEARCH)
	# Do mais perto ao mais longe: quando nem a distância ganha da melhor
	# nota, o resto da lista também não ganha. Empate fica com o mais ao norte.
	var spots: Array = []
	for y in range(area.position.y, area.end.y - size.y):
		for x in range(area.position.x, area.end.x - size.x):
			var near := INF
			for g in gates:
				near = minf(near, Vector2(g - Vector2i(x, y) - shape["sign"]).length())
			spots.append([near * 1.5, y, x])
	spots.sort()
	var best := {}
	var best_key := [INF, 0, 0]
	for spot: Array in spots:
		if spot[0] >= best_key[0]:
			break
		var at := Vector2i(spot[2], spot[1])
		var lot := Rect2i(at, size)
		if not _stable_fits(lot, sid, rects, busy):
			continue
		var path := _lot_path(lot, shape)
		if path.is_empty():
			continue
		var score: float = spot[0] + path.size()
		for g: Vector2i in _spawn_cells:
			score += 2.0 if lot.grow(STABLE_SPAWN_GAP).has_point(g) else 0.0
		if [score, at.y, at.x] < best_key:
			best_key = [score, at.y, at.x]
			best = {"at": at, "path": path}
	return best

## Lugares que nenhum haras pode ocupar: [centro, folga].
func _stable_keepouts() -> Array:
	var out: Array = []
	for c: Array in _landmarks:
		out.append([c[0], 5])
	for e: Dictionary in _exits:
		out.append([e["cell"], 9])
	for cp: Dictionary in _layout["camps"]:
		out.append([_v2(cp["cell"]), 16])
	for c in _chest_cells:
		out.append([c, 3])
	for h: Dictionary in _hunts:
		for p: Vector2i in h["points"]:
			out.append([p, STABLE_HUNT_GAP])
	for cl: Dictionary in _layout.get("clearings", []):
		out.append([_v2(cl["cell"]), 14])
	for e: Dictionary in _layout.get("field_npcs", []):
		out.append([_v2(e["cell"]), 5])
	for l: Dictionary in _layout.get("travel", {}).get("landings", []):
		out.append([_v2(l["near"]), 12])
	for c: Vector2i in _story_cells:
		out.append([c, 3])
	# Escadas, chegadas e ervas da cidade da v6.
	var found := RegEx.create_from_string("Vector2\\((-?\\d+), (-?\\d+)\\)")
	for m in found.search_all(TOWN_NODES):
		out.append([Vector2i(floori(m.get_string(1).to_int() / 32.0), floori(m.get_string(2).to_int() / 32.0)), 4])
	for e: Array in TOWN_SPAWNERS:
		if not _town_moved.has(e[0]):
			out.append([_town_cell(e[1]), STABLE_HUNT_GAP])
	# Pontos das missões e dos contratos.
	var files: Array[String] = [QUESTS_PATH, "res://data/contracts.json", "res://data/chests.json"]
	for f in DirAccess.get_files_at("res://data/quests"):
		if f.ends_with(".json"):
			files.append("res://data/quests/" + f)
	for path in files:
		_collect_cells(JSON.parse_string(FileAccess.get_file_as_string(path)), out)
	return out

func _collect_cells(node: Variant, out: Array) -> void:
	if node is Dictionary:
		for key: String in node:
			_collect_cells(node[key], out)
	elif node is Array:
		if node.size() == 2 and node.all(func(v): return v is float):
			out.append([_v2(node), 2])
		else:
			for v in node:
				_collect_cells(v, out)

## Terreno sem estrada nem construção. O bloco do Bastião é todo estrutura
## no plano, então ali vale o tipo do chão.
func _open_land(g: Vector2i) -> bool:
	if not _in(g):
		return false
	var i := _idx(g)
	if int(_terr[i]) != T.LAND or _road[i] != 0 or _ground[i] < 0 or _blocked_code(_ground[i]):
		return false
	if _in_town(g):
		var n := _names[_ground[i]]
		return n.begins_with("grass") or n.begins_with("forest_floor")
	return _foot[i] == 0

func _stable_fits(lot: Rect2i, sid: String, rects: Array[Rect2i], busy: Array) -> bool:
	var margin := RING_FAR + 1 if _settle[sid].type != "village" else 2
	for r in rects:
		if lot.grow(margin).intersects(r):
			return false
	var biome := BIOMES.find(String(_settle[sid].biome))
	var around := lot.grow(1)
	# Cantos primeiro: descartam a maioria das posições.
	for step: int in [6, 1]:
		for y in range(around.position.y, around.end.y, step):
			for x in range(around.position.x, around.end.x, step):
				var g := Vector2i(x, y)
				if not _open_land(g) or int(_biome[_idx(g)]) != biome:
					return false
	for e: Array in busy:
		if lot.grow(e[1]).has_point(e[0]):
			return false
	return true

## Caminho mais curto da frente do lote até uma estrada.
func _lot_path(lot: Rect2i, shape: Dictionary) -> Array[Vector2i]:
	var front := lot.end.y - 1
	var from := {}
	var queue: Array[Vector2i] = []
	for x in range(lot.position.x + shape["front"], lot.end.x):
		from[Vector2i(x, front)] = Vector2i(x, front)
		queue.append(Vector2i(x, front))
	var head := 0
	while head < queue.size():
		var g := queue[head]
		head += 1
		for d in SIDES4:
			var n := g + d
			if from.has(n) or lot.has_point(n) or n == lot.position + shape["sign"] or not lot.grow(STABLE_PATH).has_point(n) or not _in(n):
				continue
			from[n] = g
			var i := _idx(n)
			if _road[i] == 1 and _reach[i] == 1:
				var out: Array[Vector2i] = []
				while from[n] != n:
					out.append(n)
					n = from[n]
				return out
			# As manchas de terra da cidade antiga não são estrada, mas dá para passar.
			if _open_land(n) or (_in_town(n) and _walk[i] == 1 and _names[_ground[i]].begins_with("dirt")):
				queue.append(n)
	return []

func _build_stable(sid: String, spec: Dictionary, at: Vector2i, path: Array[Vector2i]) -> void:
	var lot := Rect2i(at, STABLE_LOT)
	var st := _style(_settle[sid].biome, false)
	_rng.seed = int(_layout.get("seed", 20261222)) + hash("haras_" + sid)
	_clear_lot(sid, lot)
	_lot_place = sid
	_plan_large("stable", at, STABLE_HOUSE, STABLE_DOOR, st)
	for y in range(1, STABLE_HOUSE.y - 1):
		for x in range(1, STABLE_HOUSE.x - 1):
			_plan_set(at + Vector2i(x, y), _pick(st.path, [3, 1]), -1, true)
	_apply_plan()
	_plan.clear()
	for r: Rect2i in STABLE_SOLID:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				_obj[_idx(at + Vector2i(x, y))] = _c("crate")
	# Cercado: o miolo é fechado para ninguém ficar preso lá dentro.
	var yard := Rect2i(at + STABLE_YARD.position, STABLE_YARD.size)
	for y in range(yard.position.y, yard.end.y):
		for x in range(yard.position.x, yard.end.x):
			var g := Vector2i(x, y)
			var row := y == yard.position.y or y == yard.end.y - 1
			var rim := row or x == yard.position.x or x == yard.end.x - 1
			_obj[_idx(g)] = _c("crate" if not rim else "fence_h" if row else "fence_v")
			_foot[_idx(g)] = 1
			if not rim and _rng.randf() < 0.4:
				_ground[_idx(g)] = _pick(st.path, [3, 1])
	for x in range(1, STABLE_LOT.x):
		_pave(at + Vector2i(x, STABLE_LOT.y - 1))
	for y in range(3, STABLE_LOT.y - 1):
		for x in [8, 9]:
			_pave(at + Vector2i(x, y))
	_pave_path(path, lot, at + STABLE_SIGN)
	_post_sign("stable_" + sid, String(spec["name"]), "stable", at + STABLE_SIGN)
	_mark_keepout(lot.grow(SPAWN_KEEPOUT))
	_stables[sid] = {"rect": lot, "name": String(spec["name"]), "npc": spec["npc"]}
	print("  haras %s em %s, %d passos até a estrada" % [sid, at, path.size()])

## Taverna de vila: a casa, a rua na frente, o canto do cocheiro e a placa.
func _build_tavern(sid: String, spec: Dictionary, at: Vector2i, path: Array[Vector2i]) -> void:
	var lot := Rect2i(at, TAVERN_LOT)
	_rng.seed = int(_layout.get("seed", 20261222)) + hash("taverna_" + sid)
	_clear_lot(sid, lot)
	_lot_place = sid
	_plan_large("tavern", at, TAVERN_HOUSE, TAVERN_DOOR, _style(_settle[sid].biome, false))
	_apply_plan()
	_plan.clear()
	for x in TAVERN_LOT.x:
		_pave(at + Vector2i(x, TAVERN_LOT.y - 1))
	for x in [11, 12]:
		_pave(at + Vector2i(x, TAVERN_LOT.y - 2))
	_pave_path(path, lot, at + TAVERN_SIGN)
	_obj[_idx(at + Vector2i(10, 3))] = _c("barrel")
	_obj[_idx(at + Vector2i(10, 4))] = _c("crate")
	_post_sign("inn_" + sid, String(spec["name"]), "inn", at + TAVERN_SIGN)
	_mark_keepout(lot.grow(SPAWN_KEEPOUT))
	_taverns[sid] = {"rect": lot, "spec": spec}
	print("  taverna %s em %s, %d passos até a estrada" % [sid, at, path.size()])

func _pave_path(path: Array[Vector2i], lot: Rect2i, post: Vector2i) -> void:
	for g in path:
		_pave(g)
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if _open_land(g + d) and not lot.has_point(g + d) and g + d != post:
				_pave(g + d)

func _post_sign(id: String, text: String, kind: String, cell: Vector2i) -> void:
	_obj[_idx(cell)] = _c("signpost")
	_signs.append({"id": id, "name": text, "cell": cell, "kind": kind, "post": true})

## Tira árvores e pedras do lote e em volta dele.
func _clear_lot(sid: String, lot: Rect2i) -> void:
	# Terreno batido: sem árvore, gelo, duna nem terra rachada.
	var soil: String = {"forest": "grass_0", "plains": "plains_grass_0", "desert": "desert_sand_0", "snow": "snow_0"}[_settle[sid].biome]
	for y in range(lot.position.y - 1, lot.end.y + 1):
		for x in range(lot.position.x - 1, lot.end.x + 1):
			var i := _idx(Vector2i(x, y))
			_obj[i] = -1
			_foot[i] = 2
			if not _names[_ground[i]].begins_with(soil.trim_suffix("_0")):
				_ground[i] = _c(soil)

## Pontos de surgimento sorteados antes do bairro: os que ficaram perto dele
## vão para a célula válida mais próxima, sem mudar nome, espécie ou grupo.
func _settle_spawners() -> void:
	var moved := 0
	for sp: Dictionary in _spawners:
		var g: Vector2i = sp["cell"]
		var near := false
		for sid: String in _settle:
			near = near or (_settle[sid].type in ["city", "port"] and _city_rect(sid).grow(SPAWN_KEEPOUT).has_point(g))
		for lots: Dictionary in [_stables, _taverns]:
			for sid: String in lots:
				near = near or (not sp.has("hunt") and (lots[sid]["rect"] as Rect2i).grow(STABLE_SPAWN_GAP).has_point(g))
		# `moved_to` no layout: grupo cuja área antiga ficou sob o bairro.
		if sp.has("hunt") and not near:
			var site := _hunt_site(sp["hunt"])
			near = site.has("moved_to") and Vector2(g - _site_center(site)).length() > float(site["radius"])
		# A estrada nova pode mudar a faixa da região em volta do ponto.
		elif not sp.has("hunt") and _pool_at(g) != String(sp["pool"]):
			near = true
		if not near and _walk[_idx(g)] == 1 and _reach[_idx(g)] == 1:
			continue
		_spawn_cells.erase(g)
		var to := _hunt_spot(sp) if sp.has("hunt") else _wild_spot(g, sp["pool"])
		if to == g:
			push_error("bairro do sul: sem lugar para %s em %s" % [sp["name"], g])
		sp["cell"] = to
		_spawn_cells[to] = true
		moved += 1
		print("  %s: %s -> %s" % [sp["name"], g, to])
	print("  pontos de surgimento afastados do bairro: %d" % moved)

func _hunt_site(id: String) -> Dictionary:
	for h: Dictionary in _hunts:
		if h["site"]["id"] == id:
			return h["site"]
	return {}

func _site_center(site: Dictionary) -> Vector2i:
	return _v2(site.get("moved_to", site["cell"]))

func _wild_spot(from: Vector2i, pool: String) -> Vector2i:
	for r in range(1, 70):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var g := from + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and _pool_at(g) == pool and _spawn_ok(g, true):
					return g
	return from

func _hunt_spot(sp: Dictionary) -> Vector2i:
	for h: Dictionary in _hunts:
		var site: Dictionary = h["site"]
		if site["id"] != sp["hunt"]:
			continue
		# Primeiro a faixa do próprio ponto; depois as outras do grupo em que a
		# espécie também vive.
		var pools: Array = [String(sp["pool"])]
		for band: String in site["bands"]:
			var other := "%s_%s" % [site["biome"], band]
			if not pools.has(other) and _layout["biome_mobs"].get(other, []).any(func(e): return e["mob_id"] == sp["mob_id"]):
				pools.append(other)
		# Clareira da vila: sem faixa própria, vale qualquer uma do grupo.
		var town := String(sp["pool"]).is_empty()
		if town:
			pools.erase("")
		var points: Array[Vector2i] = h["points"]
		var from: Vector2i = sp["cell"]
		var best := from
		var best_score := -INF
		for pool: String in pools:
			var band_pool: Array[String] = [pool]
			for g in _hunt_candidates(_site_center(site), int(site["radius"]), band_pool, false):
				var gap := 99
				for p in points:
					if p != from:
						gap = mini(gap, maxi(absi(p.x - g.x), absi(p.y - g.y)))
				# Primeiro o espaço entre os pontos, depois a distância ao original.
				var score := mini(gap, HUNT_GAPS[0]) * 100.0 - Vector2(g - from).length()
				if gap >= HUNT_GAPS[-1] and score > best_score:
					best = g
					best_score = score
			if best != from:
				sp["pool"] = "" if town else pool
				break
		points[points.find(from)] = best
		return best
	return sp["cell"]

# ===================================================================== mobília

## Tamanho de cada móvel olhando para o sul (contrato do catálogo) e se fecha
## a passagem. Para leste e oeste, largura e altura trocam.
const FURNITURE := {
	"bed": [1, 2, true], "bed_double": [2, 2, true], "wardrobe": [2, 1, true], "chest": [1, 1, true],
	"bookshelf": [2, 1, true], "table": [1, 1, true], "table_long": [2, 1, true], "chair": [1, 1, false],
	"stool": [1, 1, false], "bench": [2, 1, false], "weapon_rack": [2, 1, true], "armor_stand": [1, 1, true],
	"showcase": [1, 1, true], "fireplace": [2, 1, true], "lamp": [1, 1, true], "plant": [1, 1, true],
	"rug": [2, 2, false], "counter": [2, 1, true], "workbench": [2, 1, true], "anvil": [1, 1, true],
	"alchemy_table": [2, 1, true], "barrel": [1, 1, true], "crate": [1, 1, true],
}
const FRONT := {"s": Vector2i.DOWN, "n": Vector2i.UP, "e": Vector2i.RIGHT, "w": Vector2i.LEFT}
## O que cada prédio da cidade leva dentro, em ordem de prioridade. As lojas
## de SHOWCASES têm ainda a vitrine do ofício ao lado do vendedor.
const SHOWCASES := ["armas", "armaduras", "pocoes", "magia", "banco", "guilda", "couro"]
const USE_WISH := {
	"armas": ["weapon_rack", "anvil", "workbench", "armor_stand", "barrel", "crate", "table", "stool"],
	"armaduras": ["armor_stand", "armor_stand", "armor_stand", "workbench", "chest", "showcase", "stool"],
	"pocoes": ["alchemy_table", "bookshelf", "plant", "alchemy_table", "showcase", "barrel", "plant", "stool"],
	"magia": ["bookshelf", "showcase", "bookshelf", "alchemy_table", "lamp", "showcase", "table", "stool"],
	"couro": ["wardrobe", "workbench", "armor_stand", "crate", "table", "stool", "barrel"],
	"carpintaria": ["workbench", "workbench", "wardrobe", "showcase", "table", "chair", "crate", "barrel"],
	"banco": ["counter", "chest", "chest", "chest", "bookshelf", "lamp", "table", "chair", "plant"],
	"guilda": ["weapon_rack", "table_long", "bench", "table_long", "bench", "bookshelf", "chest", "chest", "armor_stand", "fireplace", "lamp"],
	"tribunal": ["bookshelf", "bookshelf", "bookshelf", "table", "chair", "chest", "plant", "lamp"],
	"quartel": ["bed", "bed", "bed", "weapon_rack", "armor_stand", "armor_stand", "table_long", "stool", "stool", "chest"],
	"masmorra": ["bed", "bed", "bed", "table", "chair", "weapon_rack", "chest", "stool"],
}
## Peças em lugar certo: bancos do templo e do tribunal de frente para quem fala.
const USE_SET := {
	"templo": [
		[2, 5, "bench", "n"], [8, 5, "bench", "n"], [2, 7, "bench", "n"], [8, 7, "bench", "n"],
		[1, 1, "plant", "s"], [2, 1, "chest", "s"], [4, 1, "lamp", "s"],
		[7, 1, "lamp", "s"], [8, 1, "bookshelf", "s"],
	],
	"tribunal": [[4, 3, "table_long", "s"], [2, 6, "bench", "n"], [5, 7, "bench", "n"], [2, 7, "bench", "n"]],
}
## Jeitos de morar. Cada casa de um lugar recebe um diferente da vizinha.
const HOME_WISH := [
	["bed", "table", "chair", "wardrobe", "plant"],
	["bed", "bookshelf", "table", "stool", "lamp"],
	["fireplace", "bed", "table", "chair", "barrel"],
	["bed_double", "wardrobe", "plant", "lamp"],
	["bed", "workbench", "crate", "stool", "barrel"],
	["bed", "chest", "armor_stand", "barrel", "stool"],
	["fireplace", "table_long", "chair", "chair", "bed"],
	["bed", "bed", "chest", "stool", "plant"],
]
## Peças altas: só com as costas inteiras na parede.
const TALL := ["wardrobe", "bookshelf", "weapon_rack", "fireplace", "alchemy_table", "counter"]
## Mobília fixa das plantas grandes, em células da própria planta.
const INN_SETS := [
	[[3, 1, "bed", "s"], [1, 1, "chest", "s"], [1, 2, "table", "s"], [1, 3, "lamp", "s"], [3, 3, "stool", "s"],
	[5, 1, "bed", "s"], [7, 1, "table", "s"], [7, 2, "chair", "n"], [7, 3, "lamp", "s"], [5, 3, "chest", "s"],
	[11, 1, "bed_double", "s"], [9, 1, "armor_stand", "s"], [9, 2, "table", "s"], [9, 3, "lamp", "s"], [12, 3, "stool", "s"]],
	[[1, 1, "bed", "s"], [3, 1, "table", "s"], [3, 2, "chair", "n"], [3, 3, "lamp", "s"], [1, 3, "chest", "s"],
	[7, 1, "bed", "s"], [5, 1, "armor_stand", "s"], [5, 2, "table", "s"], [5, 3, "lamp", "s"], [7, 3, "chest", "s"],
	[11, 1, "bed_double", "s"], [9, 1, "table", "s"], [9, 2, "stool", "n"], [9, 3, "lamp", "s"], [12, 3, "chest", "s"]],
]
const INN_HALL := [[1, 5, "plant", "s"], [3, 5, "lamp", "s"], [7, 5, "fireplace", "s"], [11, 5, "bookshelf", "s"], [10, 7, "counter", "s"],
	[1, 7, "table_long", "s"], [1, 6, "chair", "s"], [2, 6, "chair", "s"], [1, 8, "bench", "n"],
	[6, 8, "table", "s"], [5, 8, "stool", "e"], [7, 8, "stool", "w"], [1, 10, "barrel", "s"],
	# Taverna, na ala leste: balcão, barris e mesas
	[14, 1, "barrel", "s"], [15, 1, "barrel", "s"], [18, 1, "crate", "s"], [15, 4, "counter", "s"], [17, 4, "table", "s"],
	[14, 7, "table", "s"], [15, 7, "stool", "w"], [14, 6, "chair", "s"], [17, 7, "table_long", "s"], [17, 6, "chair", "s"], [18, 6, "chair", "s"],
	[17, 8, "bench", "n"], [18, 10, "plant", "s"], [14, 10, "lamp", "s"]]
## Taverna de vila: dois quartos com uma cama cada e o salão.
const TAVERN_SETS := [
	[[1, 1, "bed", "s"], [3, 1, "table", "s"], [3, 2, "stool", "n"], [8, 1, "bed", "s"], [5, 1, "chest", "s"], [5, 2, "lamp", "s"],
	[3, 4, "fireplace", "s"], [7, 5, "counter", "s"], [5, 4, "lamp", "s"], [1, 4, "plant", "s"],
	[1, 6, "table", "s"], [1, 5, "chair", "s"], [2, 6, "stool", "w"], [8, 6, "barrel", "s"]],
	[[1, 1, "bed", "s"], [3, 1, "chest", "s"], [3, 2, "lamp", "s"], [7, 1, "bed_double", "s"], [5, 1, "table", "s"], [5, 2, "stool", "n"],
	[3, 4, "fireplace", "s"], [7, 5, "counter", "s"], [5, 4, "plant", "s"], [1, 4, "barrel", "s"],
	[1, 6, "table_long", "s"], [1, 5, "chair", "s"], [2, 5, "chair", "s"], [8, 6, "table", "s"], [7, 6, "stool", "e"]],
]
const WORKSHOP_SETS := [
	[[1, 1, "workbench", "s"], [4, 1, "wardrobe", "s"], [1, 3, "table", "s"], [2, 3, "chair", "w"], [5, 3, "crate", "s"]],
	[[1, 1, "workbench", "s"], [4, 1, "bookshelf", "s"], [5, 3, "table", "s"], [4, 3, "stool", "e"], [1, 3, "barrel", "s"]],
	[[1, 1, "workbench", "s"], [4, 1, "wardrobe", "s"], [1, 3, "showcase", "s"], [5, 3, "crate", "s"], [2, 3, "stool", "s"]],
]
const CITY_ORDER := ["bastiao", "altarrubra", "porto_bruma", "solmorto", "fortefrio"]

## Estilo dos móveis: o da corte do mesmo bioma; nas planícies, a mais perto.
func _furniture_style(sid: String) -> String:
	var s: Dictionary = _settle[sid]
	if s.type in ["city", "port"]:
		return sid
	if s.biome == "plains":
		var c := Vector2(_v2(s.cell))
		var near_port: bool = c.distance_to(_v2(_settle.porto_bruma.cell)) < c.distance_to(_v2(_settle.altarrubra.cell))
		return "porto_bruma" if near_port else "altarrubra"
	return {"forest": "bastiao", "desert": "solmorto", "snow": "fortefrio"}[s.biome]

func _piece_cells(cell: Vector2i, kind: String, facing: String) -> Array[Vector2i]:
	var size := Vector2i(FURNITURE[kind][0], FURNITURE[kind][1])
	if facing in ["e", "w"]:
		size = Vector2i(size.y, size.x)
	var out: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			out.append(cell + Vector2i(x, y))
	return out

## Registra o móvel e, se fechar a passagem, pinta um objeto sólido em cada
## célula. O relevo desenha o móvel no lugar dele.
func _add_furniture(cell: Vector2i, kind: String, style: String, facing: String) -> void:
	_furniture.append({"cell": cell, "kind": kind, "style": style, "facing": facing})

func _furnish() -> void:
	var clerks := {}
	for sid: String in _layout["npcs"]:
		if not _settle.has(sid):
			continue
		for e: Dictionary in _layout["npcs"][sid]:
			clerks[_v2(_settle[sid].cell) + _v2(e["at"])] = String(e["id"])
	var counters := {}
	for b: Dictionary in _buildings:
		var place := String(b["place"])
		var style := _furniture_style(place)
		var n: int = counters.get([place, b["kind"]], 0)
		counters[[place, b["kind"]]] = n + 1
		var city := CITY_ORDER.find(place)
		match String(b["kind"]):
			"lodge":
				for e: Array in INN_SETS[city % INN_SETS.size()] + INN_HALL:
					_add_furniture(b["origin"] + Vector2i(e[0], e[1]), e[2], style, e[3])
			"tavern":
				for e: Array in TAVERN_SETS[_taverns.keys().find(place) % TAVERN_SETS.size()]:
					_add_furniture(b["origin"] + Vector2i(e[0], e[1]), e[2], style, e[3])
			"workshop":
				for e: Array in WORKSHOP_SETS[city % WORKSHOP_SETS.size()]:
					_add_furniture(b["origin"] + Vector2i(e[0], e[1]), e[2], style, e[3])
			"home", "stable":
				pass
			_:
				_furnish_house(b, clerks, style, n)
	for sid in CITY_ORDER:
		_furnish_court(sid)
	for f: Dictionary in _furniture:
		if FURNITURE[f["kind"]][2]:
			for g in _piece_cells(f["cell"], f["kind"], f["facing"]):
				_obj[_idx(g)] = _c("crate")

## Salão da corte: bancos junto às paredes, armas e registros ao lado do trono.
func _furnish_court(sid: String) -> void:
	var c := _v2(_settle[sid].cell) + THRONE
	for e: Array in [[-10, -1, "armor_stand", "s"], [10, -1, "armor_stand", "s"], [-9, -1, "weapon_rack", "s"], [8, -1, "bookshelf", "s"],
			[-6, -1, "plant", "s"], [6, -1, "plant", "s"], [-10, 5, "bench", "e"], [10, 5, "bench", "w"],
			[-10, 8, "bench", "e"], [10, 8, "bench", "w"], [-10, 12, "plant", "s"], [10, 12, "plant", "s"]]:
		_add_furniture(c + Vector2i(e[0], e[1]), e[2], sid, e[3])

## Casa comum: o interior é o piso de madeira ligado à porta (serve também à
## planta em L). O vendedor, a célula de atendimento e a entrada ficam livres.
func _furnish_house(b: Dictionary, clerks: Dictionary, style: String, index: int) -> void:
	var inside := _interior(b["door"])
	var taken := {}
	var keep := {}
	var clerk := ""
	var entry: Vector2i = b["door"]
	for d: Vector2i in SIDES4:
		if inside.has(entry + d):
			keep[entry + d] = true
	_groups.clear()
	# Planta em L: o meio do anexo fica livre.
	var annex := Vector2i(b["origin"]) + Vector2i(3, Vector2i(b["size"]).y - 1)
	if inside.has(annex):
		keep[annex] = true
	for g: Vector2i in inside:
		_obj[_idx(g)] = -1
		if _story_cells.has(g):
			# Gente e pontos das missões: a célula e um lado dela ficam livres.
			keep[g] = true
			keep[g + Vector2i.DOWN] = true
		if clerks.has(g):
			clerk = clerks[g]
			taken[g] = true
			_groups.append([g])
			keep[g + Vector2i.DOWN] = true
			if clerk.begins_with("market_guilda_"):
				# TownLife cria o intendente à direita do mestre após gerar o mapa.
				var post := g + Vector2i.RIGHT
				taken[post] = true
				_groups.append([post])
				keep[post + Vector2i.DOWN] = true
	var place := String(b["place"])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_layout.get("seed", 20261222)) + hash(Vector2i(b["origin"]))
	var wish: Array = []
	var use := String(b.get("use", ""))
	if use in SHOWCASES and not clerk.is_empty():
		# Vitrine do serviço, desenhada pelo relevo, duas células à esquerda.
		var stand: Vector2i = clerks.find_key(clerk) + Vector2i(-2, 0)
		_obj[_idx(stand)] = _c("crate")
		taken[stand] = true
		_groups.append([stand])
		b["stand"] = stand
	for e: Array in USE_SET.get(use, []):
		var cell: Vector2i = Vector2i(b["origin"]) + Vector2i(e[0], e[1])
		var cells := _piece_cells(cell, e[2], e[3])
		for g in cells:
			taken[g] = e[2] if FURNITURE[e[2]][2] else String(e[2]) + "_free"
		if FURNITURE[e[2]][2]:
			_groups.append(cells)
		_add_furniture(cell, e[2], style, e[3])
	if use == "templo":
		# Em Altarrubra o vaso fica entre as fileiras, na lateral oeste.
		if place == "altarrubra":
			_add_furniture(b.origin + Vector2i(1,6), "plant", style, "e")
		else:
			_add_furniture(b.origin + Vector2i(10,1), "plant", style, "s")
		return
	if USE_WISH.has(use):
		wish = USE_WISH[use]
	else:
		# Uma volta completa pelos jeitos de morar, começando em outro ponto a
		# cada lugar. O passo 3 separa casas vizinhas.
		var first := absi(hash(place)) % HOME_WISH.size()
		wish = HOME_WISH[(first + index * 3) % HOME_WISH.size()]
	var fronts := {}
	for kind: String in wish:
		_try_piece(kind, inside, taken, keep, fronts, entry, style, rng)
	# Casa pequena em que quase nada coube: completa com peças miúdas.
	var small := ["table", "chest", "barrel", "stool"]
	small.push_back(small.pop_at(rng.randi() % 3))
	for kind: String in small:
		if fronts.size() + keep.size() < 4 and clerk.is_empty():
			_try_piece(kind, inside, taken, keep, fronts, entry, style, rng)

## Células de cada peça sólida da casa em montagem.
var _groups: Array = []
const SIDES4: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

## Células que as missões, a lore e o elenco usam no overworld.
var _story_cells := {}

func _index_story_cells() -> void:
	for dir: String in ["res://data/quests", "res://data/lore", "res://data/cast"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".json"):
				_story_walk(JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f))), "overworld")

	# Dos mapas dos finais, só a entrada fica no overworld.
	for f in DirAccess.get_files_at("res://data/finales"):
		var gate: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/finales/" + f)).get("entrance", {})
		for key: String in ["cell", "back"]:
			if gate.has(key):
				_story_cells[_v2(gate[key])] = true
	for f in ["contracts", "dialogues"]:
		_story_walk(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % f)), "overworld")

func _story_walk(node: Variant, map: String) -> void:
	if node is Dictionary:
		map = str(node.get("map", map))
		for key: String in node:
			var v: Variant = node[key]
			if key in ["cell", "to"] and map == "overworld" and v is Array and v.size() >= 2:
				_story_cells[_v2(v)] = true
			elif key == "cells" and map == "overworld" and v is Array:
				for c: Array in v:
					_story_cells[_v2(c)] = true
			else:
				_story_walk(v, map)
	elif node is Array:
		for v in node:
			_story_walk(v, map)

func _interior(door: Vector2i) -> Dictionary:
	var out := {}
	var queue: Array[Vector2i] = [door]
	while not queue.is_empty():
		var g: Vector2i = queue.pop_back()
		for d in SIDES4:
			var n := g + d
			if n != door and not out.has(n) and _names[_ground[_idx(n)]].begins_with("wood_"):
				out[n] = true
				queue.append(n)
	return out

## Melhor lugar para o móvel: costas na parede, cadeira virada para a mesa.
## Devolve sem pôr nada quando ele fecharia o caminho ou ficaria amontoado.
func _try_piece(kind: String, inside: Dictionary, taken: Dictionary, keep: Dictionary, fronts: Dictionary, door: Vector2i, style: String, rng: RandomNumberGenerator) -> void:
	var solid: bool = FURNITURE[kind][2]
	var seat := kind in ["chair", "stool"]
	var best: Array = []
	var best_score := -INF
	for cell: Vector2i in inside:
		for facing: String in FRONT:
			if facing == "n" and not kind in ["chair", "stool", "bench"]:
				continue
			var cells := _piece_cells(cell, kind, facing)
			var ok := true
			for g in cells:
				ok = ok and inside.has(g) and not taken.has(g) and not keep.has(g)
			if not ok:
				continue
			var front: Vector2i = FRONT[facing]
			# A face oeste mostra as costas dos móveis na projeção do jogo.
			var score := rng.randf() * 0.9 + {"s": 1.0, "e": 0.4, "w": -1.5, "n": 0.0}[facing] as float
			if seat:
				var at_table := str(taken.get(cell + front, "")) in ["table", "table_long", "workbench"]
				score += 4.0 if at_table else 0.0
			else:
				for g in cells:
					if not inside.has(g - front) and not cells.has(g - front):
						score += 3.0 / cells.size()
					var ahead: Vector2i = g + front
					if inside.has(ahead) and not taken.has(ahead):
						score += 1.5 / cells.size()
			for g in cells:
				# Não tapar a frente de outro móvel.
				if solid and fronts.has(g):
					score -= 2.5
				for d in SIDES4:
					score += 0.0 if inside.has(g + d) else 0.2
			if score <= best_score or (kind in TALL and (facing == "w" or inside.has(cell + Vector2i.UP) or not cells.all(func(g): return not inside.has(g - front)))):
				continue
			if solid and not _still_open(inside, taken, cells, door):
				continue
			best_score = score
			best = [cell, facing, cells]
	if best.is_empty() or best_score < 1.2:
		return
	if solid:
		_groups.append(best[2])
	for g: Vector2i in best[2]:
		taken[g] = kind if solid else kind + "_free"
		if not seat:
			fronts[g + Vector2i(FRONT[best[1]])] = true
	_add_furniture(best[0], kind, style, best[1])

## Com `extra` ocupado, todo o chão livre segue ligado à porta e cada peça
## (e o vendedor) mantém ao menos um lado acessível.
func _still_open(inside: Dictionary, taken: Dictionary, extra: Array[Vector2i], door: Vector2i) -> bool:
	var solid := {}
	for g: Vector2i in taken:
		if not str(taken[g]).ends_with("_free"):
			solid[g] = true
	for g in extra:
		solid[g] = true
	var seen := {door: true}
	var queue: Array[Vector2i] = [door]
	while not queue.is_empty():
		var g: Vector2i = queue.pop_back()
		for d in SIDES4:
			var n := g + d
			if inside.has(n) and not solid.has(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	if seen.size() - 1 + solid.size() < inside.size():
		return false
	for group: Array in _groups + [extra]:
		if not group.any(func(g): return SIDES4.any(func(d): return g + d != door and seen.has(g + d))):
			return false
	return true

func _write_furniture() -> int:
	var arr := func(v: Vector2i) -> Array: return [v.x, v.y]
	var houses := {}
	var inns := {}
	var plans: Array = []
	for b: Dictionary in _buildings:
		var kind := String(b["kind"])
		if kind == "house":
			continue
		var use := String(b.get("use", ""))
		var place := String(b["place"])
		var origin: Vector2i = b["origin"]
		var size: Vector2i = b["size"]
		var biome: int = ["forest", "desert", "snow", "plains"].find(String(_settle[place].biome))
		var plan := {"kind": kind, "place": place, "origin": arr.call(origin), "size": arr.call(size),
			"door": arr.call(b["door"]), "finish": biome + (4 if kind == "home" or _settle[place].type == "village" else 0)}
		if not use.is_empty():
			plan["use"] = use
		if b.has("stand"):
			plan["stand"] = arr.call(b["stand"])
		plans.append(plan)
		if kind == "home":
			houses[place] = {"interior": [origin.x + 1, origin.y + 1, size.x - 2, size.y - 2], "door": arr.call(b["door"]),
				"sign": arr.call(Vector2i(b["door"]) + Vector2i(2, 1))}
		elif use == "inn" or kind == "tavern":
			var beds: Array = []
			for f: Dictionary in _furniture:
				if f["kind"] in INN_BEDS and Rect2i(origin, size).has_point(f["cell"]):
					beds.append(arr.call(f["cell"]))
			inns[place] = {"rect": [origin.x, origin.y, size.x, size.y], "beds": beds, "door": arr.call(b["door"])}
			if _taverns.has(place):
				inns[place]["name"] = _taverns[place]["spec"]["name"]
				inns[place]["rent"] = int(_taverns[place]["spec"]["rent"])
	var rows := func(list: Array) -> String:
		var lines: PackedStringArray = []
		for e: Dictionary in list:
			lines.append("\t\t" + JSON.stringify(e, "", false))
		return ",\n".join(lines)
	var table := func(d: Dictionary) -> String:
		var lines: PackedStringArray = []
		for k: String in d:
			lines.append("\t\t%s: %s" % [JSON.stringify(k), JSON.stringify(d[k], "", false)])
		return ",\n".join(lines)
	var stables := {}
	for sid: String in _stables:
		var lot: Rect2i = _stables[sid]["rect"]
		var yard := Rect2i(lot.position + STABLE_YARD.position, STABLE_YARD.size)
		stables[sid] = {"name": _stables[sid]["name"], "rect": [lot.position.x, lot.position.y, lot.size.x, lot.size.y],
			"yard": [yard.position.x, yard.position.y, yard.size.x, yard.size.y],
			"door": arr.call(lot.position + STABLE_DOOR), "keeper": arr.call(lot.position + STABLE_KEEPER)}
	var pieces: Array = []
	for e: Dictionary in _furniture:
		pieces.append({"cell": arr.call(e["cell"]), "kind": e["kind"], "style": e["style"], "facing": e["facing"]})
	var f := FileAccess.open(FURNITURE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("não abriu %s" % FURNITURE_PATH)
		return FAILED
	f.store_string("{\n\t\"_doc\": %s,\n\t\"houses\": {\n%s\n\t},\n\t\"inns\": {\n%s\n\t},\n\t\"stables\": {\n%s\n\t},\n\t\"buildings\": [\n%s\n\t],\n\t\"furniture\": [\n%s\n\t]\n}\n" % [
		JSON.stringify("Gerado por tools/build_overworld.gd. Células globais; a célula de um móvel é o canto noroeste. finish = linha de houses_large.png. Não editar à mão."),
		table.call(houses), table.call(inns), table.call(stables), rows.call(plans), rows.call(pieces)])
	f.close()
	print("house_furniture.json: %d móveis, %d casas à venda, %d estalagens" % [pieces.size(), houses.size(), inns.size()])
	return OK


# ===================================================================== regiões

## Chave de região/pool (sem as zonas seguras): acampamento, ruína,
## passagem, cratera, ou '<bioma>_<faixa>' do chunk de região.
func _pool_at(g: Vector2i) -> String:
	if not _in(g):
		return ""
	for cp: Dictionary in _layout["camps"]:
		if _camp_rect(cp).has_point(g):
			return String(cp.get("mob_pool", String(cp["biome"]) + "_tribe"))
	for sid: String in _settle:
		var s: Dictionary = _settle[sid]
		if String(s["type"]) == "ruin" and _ruin_rect(s).has_point(g):
			return "snow_ruin"
	for p: Dictionary in _passes:
		if (p["rect"] as Rect2i).has_point(g):
			return "cataclysm_pass"
	return _chunk_key(_chunk_of(g))

func _camp_rect(cp: Dictionary) -> Rect2i:
	return Rect2i(_v2(cp["cell"]) - Vector2i(10, 10), Vector2i(21, 21))

func _ruin_rect(s: Dictionary) -> Rect2i:
	var half: Vector2i = s["half"]
	return Rect2i(_v2(s["cell"]) - half - Vector2i(4, 4), half * 2 + Vector2i(9, 9))

func _chunk_of(g: Vector2i) -> Vector2i:
	return Vector2i((g.x - ORIGIN.x) / REGION_CHUNK, (g.y - ORIGIN.y) / REGION_CHUNK)

var _chunk_cache: Dictionary = {}

func _chunk_key(ch: Vector2i) -> String:
	if _chunk_cache.has(ch):
		return _chunk_cache[ch]
	# Bioma = o mais comum entre as células de terra do chunk; faixa pela
	# distância à estrada no centro do chunk.
	var counts := [0, 0, 0, 0, 0]
	var dist_sum := 0
	var n := 0
	for y in REGION_CHUNK:
		for x in REGION_CHUNK:
			var u := ch.x * REGION_CHUNK + x
			var v := ch.y * REGION_CHUNK + y
			if u >= W or v >= H:
				continue
			var i := v * W + u
			var t := int(_terr[i])
			var w := 1 if t != T.SEA_DEEP and t != T.SEA_SHALLOW else 0
			counts[int(_biome[i])] += w * 4 + 1
			dist_sum += mini(_road_dist[i], 200)
			n += 1
	var best := 0
	for b in 5:
		if counts[b] > counts[best]:
			best = b
	var key := ""
	if best == B.CATACLYSM:
		var cc := _v2(_layout["crater"]["center"])
		var center := Vector2i(ch.x * REGION_CHUNK + REGION_CHUNK / 2, ch.y * REGION_CHUNK + REGION_CHUNK / 2) + ORIGIN
		key = "cataclysm_core" if Vector2(center - cc).length() < float(_layout["crater"].get("core_radius", 24)) else "cataclysm_rim"
	else:
		key = "%s_%s" % [BIOMES[best], _band_of_dist(dist_sum / maxi(1, n))]
	_chunk_cache[ch] = key
	return key

func _region_level(biome: String, band: String) -> Array:
	return _layout["biomes"][biome]["bands"][band]["level"]

func _region_tier(biome: String, band: String) -> int:
	return int(_layout["biomes"][biome]["bands"][band]["tier"])

func _write_regions() -> int:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REGIONS_PATH))
	var kept: Array = []
	var town: Array = []
	for r: Dictionary in data.get("regions", []):
		var m := String(r.get("map", ""))
		var rid := String(r["id"])
		if m == "town" or (m == "overworld" and rid.begins_with("town_")):
			var rr := r.duplicate(true)
			rr["map"] = "overworld"
			if rid == "town_outskirts":
				rr["rects"] = [[TOWN_MIN.x, TOWN_MIN.y, TOWN_MAX.x - TOWN_MIN.x + 1, TOWN_MAX.y - TOWN_MIN.y + 1]]
				rr["priority"] = 5
			if rid == "town_rat_clearing":
				rr["rects"] = [[RAT_CLEARING.x - 12, RAT_CLEARING.y - 5, 25, 10]]
			if rid == "town_walls":
				rr["name"] = String(_settle["bastiao"]["name"])
				var walls := _safe_rect_of("bastiao")
				rr["rects"] = [[walls.position.x, walls.position.y, walls.size.x, walls.size.y]]
				rr["rects"].append_array(_annex_rects("bastiao"))
			town.append(rr)
		elif m != "overworld":
			kept.append(r)
	var out: Array = []
	# Zonas seguras (cidades e vilarejos; a ruína não).
	for z: Dictionary in _safe_zones:
		var s: Dictionary = _settle[z["id"]]
		var b := String(s["biome"])
		var rc: Rect2i = z["rect"]
		var lv: Array = _region_level(b, "road")
		out.append({"id": "ow_safe_%s" % z["id"], "name": String(s["name"]), "map": "overworld", "biome": b,
			"level": [int(lv[0]), int(lv[0])], "loot_tier": _region_tier(b, "road"), "priority": 100, "safe": true,
			"rects": [[rc.position.x, rc.position.y, rc.size.x, rc.size.y]]})
		out.back().rects.append_array(_annex_rects(s.id))
	for sid: String in _settle:
		var s: Dictionary = _settle[sid]
		if String(s["type"]) != "ruin":
			continue
		var rc := _ruin_rect(s)
		out.append({"id": "ow_ruin_%s" % sid, "name": String(s["name"]), "map": "overworld", "biome": "snow",
			"level": [58, 68], "loot_tier": 4, "priority": 50,
			"rects": [[rc.position.x, rc.position.y, rc.size.x, rc.size.y]]})
	for cp: Dictionary in _layout["camps"]:
		var rc := _camp_rect(cp)
		out.append({"id": "ow_camp_%s" % cp["id"], "name": String(cp["name"]), "map": "overworld", "biome": String(cp["biome"]),
			"level": cp["level"], "loot_tier": int(cp["tier"]), "priority": 20,
			"rects": [[rc.position.x, rc.position.y, rc.size.x, rc.size.y]]})
	for p: Dictionary in _passes:
		var rc: Rect2i = p["rect"]
		out.append({"id": "ow_pass_%s" % p["id"], "name": String(p["name"]), "map": "overworld", "biome": "cataclysm",
			"level": _region_level("cataclysm", "pass"), "loot_tier": _region_tier("cataclysm", "pass"), "priority": 15,
			"rects": [[rc.position.x, rc.position.y, rc.size.x, rc.size.y]]})
	# Trechos mais mansos que o bioma em volta (começo do jogo).
	for c: Dictionary in _layout.get("calm", []):
		out.append({"id": c.id, "name": c.name, "map": "overworld", "biome": c.biome, "level": c.level,
			"loot_tier": int(c.loot_tier), "priority": int(c.priority), "rects": c.rects})
	out.append_array(town)
	# Fundo: bioma x faixa por chunk, retângulos fundidos.
	var cw := (W + REGION_CHUNK - 1) / REGION_CHUNK
	var chh := (H + REGION_CHUNK - 1) / REGION_CHUNK
	var keys: Array[String] = []
	var grid: Array = []
	for cy in chh:
		var row: Array = []
		for cx in cw:
			var k := _chunk_key(Vector2i(cx, cy))
			row.append(k)
			if not keys.has(k):
				keys.append(k)
		grid.append(row)
	var band_names := {"road": "estradas", "wild": "ermos", "deep": "profundezas", "rim": "bordas", "core": "coração"}
	var order: Array[String] = []
	for b: String in BIOMES:
		for band: String in ["road", "wild", "deep", "rim", "core"]:
			var k := "%s_%s" % [b, band]
			if keys.has(k):
				order.append(k)
	for k: String in order:
		var b := k.get_slice("_", 0)
		var band := k.get_slice("_", 1)
		var rects := _merge_rects(grid, k, cw, chh)
		var bname := String(_layout["biomes"][b]["name"])
		out.append({"id": "ow_%s" % k, "name": "%s — %s" % [bname, band_names[band]], "map": "overworld", "biome": b,
			"level": _region_level(b, band), "loot_tier": _region_tier(b, band), "priority": 0, "rects": rects})
	out.append_array(kept)
	data["regions"] = out
	var f := FileAccess.open(REGIONS_PATH, FileAccess.WRITE)
	if f == null:
		push_error("não abriu %s" % REGIONS_PATH)
		return FAILED
	f.store_string(_regions_json(data))
	f.close()
	print("regions.json: %d regiões (%d do overworld)" % [out.size(), out.size() - kept.size()])
	return OK

## O haras e a taverna fazem parte da zona segura do lugar.
func _annex_rects(sid: String) -> Array:
	var out: Array = []
	for lots: Dictionary in [_stables, _taverns]:
		if lots.has(sid):
			var r := (lots[sid]["rect"] as Rect2i).grow(1)
			out.append([r.position.x, r.position.y, r.size.x, r.size.y])
	return out

## Retângulos (em células) cobrindo os chunks de chave `k`: corridas
## horizontais fundidas verticalmente quando iguais.
func _merge_rects(grid: Array, k: String, cw: int, chh: int) -> Array:
	var open := {}  # "x0:x1" -> [x0, y0, x1, y1]
	var done: Array = []
	for cy in chh + 1:
		var runs := {}
		if cy < chh:
			var cx := 0
			while cx < cw:
				if grid[cy][cx] == k:
					var x0 := cx
					while cx < cw and grid[cy][cx] == k:
						cx += 1
					runs["%d:%d" % [x0, cx - 1]] = [x0, cx - 1]
				else:
					cx += 1
		var next_open := {}
		for key: String in open:
			if runs.has(key):
				var r: Array = open[key]
				r[3] = cy
				next_open[key] = r
			else:
				done.append(open[key])
		for key: String in runs:
			if not next_open.has(key):
				next_open[key] = [runs[key][0], cy, runs[key][1], cy]
		open = next_open
	var out: Array = []
	for r: Array in done:
		var x := int(r[0]) * REGION_CHUNK + ORIGIN.x
		var y := int(r[1]) * REGION_CHUNK + ORIGIN.y
		var wd := mini((int(r[2]) + 1) * REGION_CHUNK, W) - int(r[0]) * REGION_CHUNK
		var ht := mini((int(r[3]) + 1) * REGION_CHUNK, H) - int(r[1]) * REGION_CHUNK
		out.append([x, y, wd, ht])
	return out

## JSON legível: uma região por bloco, rects numa linha só.
func _regions_json(data: Dictionary) -> String:
	var lines: PackedStringArray = ["{", "\t\"_doc\": %s," % JSON.stringify(String(data.get("_doc", ""))), "\t\"regions\": ["]
	var regs: Array = data["regions"]
	for ri in regs.size():
		var r: Dictionary = regs[ri]
		var parts: PackedStringArray = []
		for key: String in r:
			parts.append("\t\t\t%s: %s" % [JSON.stringify(key), JSON.stringify(r[key])])
		lines.append("\t\t{")
		lines.append(",\n".join(parts))
		lines.append("\t\t}" + ("," if ri < regs.size() - 1 else ""))
	lines.append("\t]")
	lines.append("}")
	return "\n".join(lines) + "\n"

# ===================================================================== cenas

func _write_tiles_scene() -> int:
	var tileset: TileSet = load(TILESET_PATH)
	var root := Node2D.new()
	root.name = "OverworldTiles"
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = tileset
	var objects := TileMapLayer.new()
	objects.name = "Objects"
	objects.tile_set = tileset
	ground.add_to_group("minimap_ground", true)
	root.add_child(ground)
	# v9 (Agente P): transições entre biomas, entre o chão e os objetos.
	var blend_layers: Array[TileMapLayer] = []
	if not _blend_e.is_empty():
		for ln in ["BlendEdges", "BlendCorners"]:
			var bl := TileMapLayer.new()
			bl.name = ln
			bl.tile_set = tileset
			root.add_child(bl)
			bl.owner = root
			blend_layers.append(bl)
	root.add_child(objects)
	ground.owner = root
	objects.owner = root
	for i in W * H:
		var g := _cell(i)
		var gc := _ground[i]
		if gc >= 0:
			ground.set_cell(g, _src[gc], _atlas[gc])
		var oc := _obj[i]
		if oc >= 0:
			objects.set_cell(g, _src[oc], _atlas[oc])
		if not blend_layers.is_empty():
			if _blend_e[i] >= 0:
				blend_layers[0].set_cell(g, BLEND_SOURCE, _blend_coords[_blend_e[i]])
			if _blend_k[i] >= 0:
				blend_layers[1].set_cell(g, BLEND_SOURCE, _blend_coords[_blend_k[i]])
	_finish_streets(ground, objects)
	return _save_tiles(root)

func _save_tiles(root: Node) -> int:
	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, TILES_SCENE)
	root.free()
	if err != OK:
		push_error("Falha ao salvar %s: %d" % [TILES_SCENE, err])
	return err

func _px(g: Vector2i) -> Vector2:
	return Vector2(g * TILE) + Vector2(TILE / 2.0, TILE / 2.0)

func _vec(p: Vector2) -> String:
	return "Vector2(%d, %d)" % [int(p.x), int(p.y)]

func _write_world_scene() -> int:
	var L: PackedStringArray = []
	L.append("[gd_scene format=3]")
	L.append("")
	L.append("[ext_resource type=\"PackedScene\" uid=\"uid://b1enemy00001\" path=\"res://scenes/enemies/enemy.tscn\" id=\"1_enemy\"]")
	L.append("[ext_resource type=\"PackedScene\" uid=\"uid://b1npc000001\" path=\"res://scenes/npcs/npc.tscn\" id=\"2_npc\"]")
	L.append("[ext_resource type=\"PackedScene\" uid=\"uid://b1spawner001\" path=\"res://scenes/world/enemy_spawner.tscn\" id=\"3_spawner\"]")
	L.append("[ext_resource type=\"PackedScene\" uid=\"uid://b1pickup0001\" path=\"res://scenes/world/item_pickup.tscn\" id=\"4_pickup\"]")
	L.append("[ext_resource type=\"PackedScene\" path=\"%s\" id=\"5_tiles\"]" % TILES_SCENE)
	L.append("[ext_resource type=\"Script\" path=\"res://scripts/world/game_map.gd\" id=\"5_map\"]")
	L.append("[ext_resource type=\"Script\" path=\"res://scripts/world/safe_zone.gd\" id=\"6_safe\"]")
	L.append("[ext_resource type=\"Script\" path=\"res://scripts/world/map_exit.gd\" id=\"7_exit\"]")
	L.append("")
	L.append("[node name=\"WorldOverworld\" type=\"Node2D\"]")
	L.append("script = ExtResource(\"5_map\")")
	L.append("map_id = \"overworld\"")
	L.append("display_name = \"%s\"" % String(_layout.get("world_name", "Mundo")))
	L.append("")
	L.append("[node name=\"OverworldTiles\" parent=\".\" instance=ExtResource(\"5_tiles\")]")
	L.append(TOWN_NODES)
	for e: Array in TOWN_SPAWNERS:
		L.append("[node name=\"%s\" parent=\".\" instance=ExtResource(\"3_spawner\")]" % e[0])
		var moved: Dictionary = _town_moved.get(e[0], {})
		L.append("position = %s" % _vec(e[1] if moved.is_empty() else _px(moved["cell"])))
		L.append("enemy_scene = ExtResource(\"1_enemy\")")
		L.append("mob_id = \"%s\"" % e[2])
		if not moved.is_empty():
			L.append("metadata/hunt_site = \"%s\"" % moved["site"])
		L.append("")
	var zones := _safe_zones.duplicate()
	for sid: String in _settle:
		if _stables.has(sid):
			zones.append({"id": "stable_" + sid, "rect": (_stables[sid]["rect"] as Rect2i).grow(1)})
		if _taverns.has(sid):
			zones.append({"id": "inn_" + sid, "rect": (_taverns[sid]["rect"] as Rect2i).grow(1)})
	for z: Dictionary in zones:
		var rc: Rect2i = z["rect"]
		var center := Vector2(rc.position * TILE) + Vector2(rc.size * TILE) / 2.0
		L.append("[node name=\"SafeZone_%s\" type=\"Node2D\" parent=\".\"]" % z["id"])
		L.append("position = %s" % _vec(center))
		L.append("script = ExtResource(\"6_safe\")")
		L.append("size = %s" % _vec(Vector2(rc.size * TILE)))
		L.append("")
	# Entradas de dungeon (fechadas até o mapa existir em WorldManager.MAPS).
	for e: Dictionary in _exits:
		L.append("[node name=\"Dungeon_%s\" type=\"Area2D\" parent=\".\"]" % e["id"])
		L.append("position = %s" % _vec(_px(e["cell"])))
		L.append("script = ExtResource(\"7_exit\")")
		L.append("target_map = \"%s\"" % e["map_id"])
		L.append("target_spawn = \"PlayerSpawn\"")
		L.append("prompt = \"E: %s\"" % e["name"])
		L.append("")
		# Ponto de volta da dungeon (parte 4): uma célula ao sul da escada.
		L.append("[node name=\"FromDungeon_%s\" type=\"Marker2D\" parent=\".\" groups=[\"spawn_point\"]]" % e["id"])
		L.append("position = %s" % _vec(_px(e["cell"] + Vector2i(0, 1))))
		L.append("")
	# Placas com o nome do lugar.
	for s: Dictionary in _signs:
		var p := _px(s["cell"]) + (Vector2(0, -30) if bool(s["post"]) else Vector2.ZERO)
		var big := String(s["kind"]) in ["city", "port", "ruin"]
		var hw := 160 if big else 130
		L.append("[node name=\"Placa_%s\" type=\"Label\" parent=\".\" groups=[\"%s\"]]" % [s["id"], "building_sign" if s["kind"] == "building" else "place_sign"])
		L.append("z_index = 20")
		L.append("offset_left = %d" % int(p.x - hw))
		L.append("offset_top = %d" % int(p.y - 14))
		L.append("offset_right = %d" % int(p.x + hw))
		L.append("offset_bottom = %d" % int(p.y + 14))
		L.append("mouse_filter = 2")
		L.append("theme_override_colors/font_color = Color(0.9529412, 0.9019608, 0.76862746, 1)")
		L.append("theme_override_colors/font_outline_color = Color(0.08, 0.05, 0.02, 1)")
		L.append("theme_override_constants/outline_size = 5")
		L.append("theme_override_font_sizes/font_size = %d" % (18 if big else 14))
		L.append("text = %s" % JSON.stringify(String(s["name"])))
		L.append("horizontal_alignment = 1")
		L.append("vertical_alignment = 1")
		L.append("metadata/place_id = \"%s\"" % s["id"])
		L.append("metadata/place_kind = \"%s\"" % s["kind"])
		L.append("")
	# Spawners do overworld.
	for sp: Dictionary in _spawners:
		L.append("[node name=\"%s\" parent=\".\" instance=ExtResource(\"3_spawner\")]" % sp["name"])
		L.append("position = %s" % _vec(_px(sp["cell"])))
		L.append("enemy_scene = ExtResource(\"1_enemy\")")
		L.append("mob_id = \"%s\"" % sp["mob_id"])
		if not String(sp["pool"]).is_empty():
			L.append("metadata/mob_pool = \"%s\"" % sp["pool"])
		if sp.has("hunt"):
			L.append("metadata/hunt_site = \"%s\"" % sp["hunt"])
		L.append("")
	# NPCs das cidades/vilarejos novos e da viagem (v7 parte 5).
	for n: Dictionary in _npcs:
		L.append("[node name=\"%s\" parent=\".\" instance=ExtResource(\"2_npc\")]" % n["node"])
		L.append("position = %s" % _vec(_px(n["cell"])))
		L.append("npc_id = \"%s\"" % n["npc_id"])
		L.append("npc_name = %s" % JSON.stringify(n["name"]))
		L.append("dialogue_id = \"%s\"" % n["dialogue"])
		if not String(n["shop"]).is_empty():
			L.append("shop_id = \"%s\"" % n["shop"])
		L.append("metadata/place = \"%s\"" % n["place"])
		if not String(n["travel_net"]).is_empty():
			var a: Vector2i = n["arrive"]
			L.append("metadata/travel_net = \"%s\"" % n["travel_net"])
			L.append("metadata/travel_stop = \"%s\"" % n["travel_stop"])
			L.append("metadata/arrive_cell = Vector2i(%d, %d)" % [a.x, a.y])
		L.append("")
	var f := FileAccess.open(WORLD_SCENE, FileAccess.WRITE)
	if f == null:
		push_error("não abriu %s" % WORLD_SCENE)
		return FAILED
	f.store_string("\n".join(L))
	f.close()
	print("%s: %d spawners novos, %d placas, %d entradas reservadas, %d zonas seguras novas, %d NPCs novos." % [
		WORLD_SCENE, _spawners.size(), _signs.size(), _exits.size(), _safe_zones.size(), _npcs.size()])
	return OK

# ===================================================================== placeholder

func _make_placeholder() -> void:
	var bj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BIOME_JSON))
	var cols := int(bj["columns"])
	var rows := int(bj["rows"])
	var img := Image.create(cols * TILE, rows * TILE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tiles: Dictionary = bj["tiles"]
	for tile_name: String in tiles:
		var e: Array = tiles[tile_name]
		var ox := int(e[0]) * TILE
		var oy := int(e[1]) * TILE
		var col: Color = PH_COLORS.get(tile_name, Color(1, 0, 1))
		if tile_name in OBJ_NAMES:
			_ph_object(img, ox, oy, tile_name, col)
			continue
		for y in TILE:
			for x in TILE:
				var k := rng.randf_range(-0.035, 0.035)
				var c := Color(col.r + k, col.g + k, col.b + k)
				if tile_name.contains("wall") or tile_name.contains("roof"):
					# Fiadas de pedra / telhas.
					var row := y / 8
					var off := 8 if row % 2 == 1 else 0
					if y % 8 == 0 or (x + off) % 16 == 0:
						c = col.darkened(0.35)
				elif tile_name.begins_with("sea") or tile_name.contains("water") or tile_name == "lava":
					if (x + y * 2 + int(oy / 7)) % 13 == 0:
						c = col.lightened(0.25)
				elif tile_name.begins_with("road_cobble") or tile_name == "sandstone_floor":
					if x % 8 == 0 or y % 8 == 0:
						c = col.darkened(0.2)
				elif tile_name.begins_with("dock"):
					if y % 8 == 0:
						c = col.darkened(0.35)
				elif tile_name == "plains_flowers" and rng.randf() < 0.04:
					c = Color(0.95, 0.85, 0.3)
				img.set_pixel(ox + x, oy + y, c)
	img.save_png(ProjectSettings.globalize_path(BIOME_PNG))

func _ph_object(img: Image, ox: int, oy: int, tile_name: String, col: Color) -> void:
	var dark := col.darkened(0.45)
	for y in TILE:
		for x in TILE:
			var p := Vector2(x - 15.5, y - 15.5)
			var on := false
			var c := col
			if tile_name.contains("tree") or tile_name.begins_with("pine") or tile_name.begins_with("cactus"):
				if tile_name.begins_with("pine"):
					on = y >= 3 and y <= 24 and absf(p.x) <= (y - 3) * 0.55
				elif tile_name.begins_with("cactus"):
					on = (absf(p.x) <= 3 and y >= 5 and y <= 28) or (y >= 12 and y <= 15 and absf(p.x) <= 9) \
						or (absf(absf(p.x) - 8) <= 1.5 and y >= 7 and y <= 15)
				else:
					on = Vector2(p.x, p.y + 4).length() <= 12.0
				if not on and absf(p.x) <= 2 and y >= 22 and y <= 30:
					on = true
					c = Color(0.35, 0.22, 0.12)
			elif tile_name.contains("rock") or tile_name == "desert_skull":
				var rr := 6.0 if tile_name == "desert_skull" else 11.0
				on = Vector2(p.x, p.y * 1.4 - 3.0).length() <= rr
			elif tile_name == "ice_crystal" or tile_name == "crystal_glow":
				on = absf(p.x) * 1.6 + absf(p.y + 2) <= 13.0
			elif tile_name == "tribal_tent":
				on = y >= 4 and y <= 28 and absf(p.x) <= (y - 4) * 0.6
				if on and absf(p.x) <= 2 and y >= 20:
					c = dark
			elif tile_name == "tribal_totem":
				on = absf(p.x) <= 5 and y >= 2 and y <= 30
				if on and y % 7 < 2:
					c = dark
			elif tile_name == "campfire":
				on = p.length() <= 9.0
				if on and p.length() > 6.5:
					c = Color(0.3, 0.3, 0.3)
			elif tile_name == "well":
				on = p.length() <= 12.0 and p.length() >= 7.0
				if p.length() < 7.0:
					on = true
					c = Color(0.1, 0.15, 0.25)
			elif tile_name == "market_stall":
				on = absf(p.x) <= 14 and y >= 6 and y <= 26
				if on and y < 14 and (x / 4) % 2 == 0:
					c = Color(0.9, 0.85, 0.7)
			elif tile_name == "signpost":
				on = (absf(p.x) <= 1.5 and y >= 10) or (absf(p.x) <= 11 and y >= 6 and y <= 14)
			elif tile_name == "barrel":
				on = absf(p.x) <= 9 and y >= 6 and y <= 28
				if on and (y == 10 or y == 23):
					c = dark
			elif tile_name == "fence_h":
				on = (y >= 12 and y <= 14) or (y >= 20 and y <= 22) or (x % 10 < 3 and y >= 8 and y <= 26)
			elif tile_name == "fence_v":
				on = (x >= 12 and x <= 14) or (x >= 18 and x <= 20) or (y % 10 < 3 and x >= 8 and x <= 24)
			else:
				on = p.length() <= 10.0
			if on:
				img.set_pixel(ox + x, oy + y, c)

# ===================================================================== prévias

func _atlas_images() -> Dictionary:
	var out := {}
	out[0] = Image.load_from_file(ProjectSettings.globalize_path(WORLD_PNG))
	out[BIOME_SOURCE] = Image.load_from_file(ProjectSettings.globalize_path(BIOME_PNG))
	for k in out:
		(out[k] as Image).convert(Image.FORMAT_RGBA8)
	return out

func _write_previews(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var atl := _atlas_images()
	var avg: Array[Color] = []
	for code in _names.size():
		var im: Image = atl[_src[code]]
		var r := Color(0, 0, 0, 0)
		var n := 0.0
		for y in TILE:
			for x in TILE:
				var c := im.get_pixel(_atlas[code].x * TILE + x, _atlas[code].y * TILE + y)
				if c.a > 0.5:
					r += c
					n += 1.0
		avg.append(Color(r.r / n, r.g / n, r.b / n) if n > 0 else Color.MAGENTA)
	var full := Image.create(W, H, false, Image.FORMAT_RGB8)
	for i in W * H:
		var c := Color.BLACK
		if _ground[i] >= 0:
			c = avg[_ground[i]]
		if _obj[i] >= 0:
			c = avg[_obj[i]].darkened(0.15)
		full.set_pixel(i % W, i / W, c)
	for sp: Dictionary in _spawners:
		var g: Vector2i = sp["cell"] - ORIGIN
		full.set_pixel(g.x, g.y, Color(1, 0.1, 0.1))
	full.save_png(dir.path_join("overworld_full_raw.png"))
	var names: Array = []
	for sid: String in _settle:
		var s: Dictionary = _settle[sid]
		var g := _v2(s["cell"]) - ORIGIN
		names.append({"name": String(s["name"]), "x": g.x, "y": g.y, "type": String(s["type"]), "biome": String(s["biome"])})
	for cp: Dictionary in _layout["camps"]:
		var g := _v2(cp["cell"]) - ORIGIN
		names.append({"name": String(cp["name"]), "x": g.x, "y": g.y, "type": "camp", "biome": String(cp["biome"])})
	for d: Dictionary in _layout["dungeons"]:
		var g := _v2(d["cell"]) - ORIGIN
		names.append({"name": String(d["name"]), "x": g.x, "y": g.y, "type": "dungeon", "biome": String(d["biome"])})
	var f := FileAccess.open(dir.path_join("overworld_names.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(names, "\t"))
	f.close()
	for sid: String in CITY_ORDER:
		_crop_1to1(atl, _city_rect(sid).get_center(), CITY_RECT.size / 2 + Vector2i(5, 5), dir.path_join("crop_city_%s.png" % sid))
	_crop_1to1(atl, _v2(_settle["musgo"]["cell"]), Vector2i(15, 12), dir.path_join("crop_village_musgo.png"))
	print("prévias em %s" % dir)

func _crop_1to1(atl: Dictionary, c: Vector2i, half: Vector2i, path: String) -> void:
	var size := (half * 2 + Vector2i.ONE) * TILE
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	for dy in range(-half.y, half.y + 1):
		for dx in range(-half.x, half.x + 1):
			var g := c + Vector2i(dx, dy)
			if not _in(g):
				continue
			var i := _idx(g)
			var dst := Vector2i(dx + half.x, dy + half.y) * TILE
			for code in [_ground[i], _obj[i]]:
				if code < 0:
					continue
				var src_img: Image = atl[_src[code]]
				img.blend_rect(src_img, Rect2i(_atlas[code] * TILE, Vector2i(TILE, TILE)), dst)
			if _spawn_cells.has(g):
				img.fill_rect(Rect2i(dst + Vector2i(12, 12), Vector2i(8, 8)), Color(1, 0, 0))
	img.save_png(path)
