extends Node2D
class_name GameMap
## Raiz de um mapa (`scenes/world/world_<map_id>.tscn`). O WorldManager
## instancia a cena como nó `World` dentro de `main.tscn` e troca quando o
## player passa por um `MapExit`.
##
## Contrato (ver docs/desenvolvimento/arquitetura/mundo.md):
##  - `map_id` estável ("overworld", "crypt", "cave") — é o que vai no save.
##    ("town" = mapa antigo, hoje apelido de "overworld" no WorldManager.)
##  - um `TileMapLayer` de chão no grupo `"minimap_ground"` (minimapa).
##  - spawn points = `Marker2D` no grupo `"spawn_point"` (nome do nó é o id).
##  - saídas = `MapExit` no grupo `"map_exit"`.

const DungeonPace := preload("res://scripts/world/dungeon_pace.gd")
const ToolSpots := preload("res://scripts/world/tool_spots.gd")

@export var map_id: String = "overworld"
## Nome mostrado ao jogador na troca de mapa (toast).
@export var display_name: String = "Cidade"
## O nome como está nos dados, para o save não depender do idioma.
var source_name := ""
## Dungeon? (o WorldManager manda o player de volta à cidade ao morrer
## lá dentro.)
@export var is_dungeon: bool = false

## Antes dos pontos de criatura ficarem prontos.
func _enter_tree() -> void:
	if is_dungeon:
		DungeonPace.prepare(self, map_id)
	load("res://scripts/enemies/squad.gd").plan(self, map_id, is_dungeon)

func _ready() -> void:
	add_to_group("game_map")
	source_name = display_name
	display_name = Lang.t(display_name)
	Lang.scene(self)
	var quests := QuestWorld.new()
	quests.name = "QuestWorld"
	add_child(quests)
	if not ToolSpots.list_of(map_id).is_empty():
		var spots := ToolSpots.new()
		spots.setup(self)
		add_child(spots)
	FinaleMap.add_entrances(self)
	var tiles := get_node_or_null("OverworldTiles")
	if tiles and tiles.has_node("Ground") and tiles.has_node("Objects"):
		# As fileiras do cenário e os NPCs compartilham a ordenação por Y.
		y_sort_enabled = true
		tiles.z_index = -2
		var relief := preload("res://scripts/world/overworld_relief.gd").new()
		relief.name = "OverworldRelief"
		relief.setup(tiles)
		add_child(relief)
		move_child(relief, tiles.get_index() + 1)
		if map_id == "overworld":
			WorldManager.place_exploration_chests(self)
			var life := preload("res://scripts/world/town_life.gd").new()
			life.name = "TownLife"
			add_child(life)
			var vehicles := preload("res://scripts/world/travel_vehicles.gd").new()
			vehicles.name = "TravelVehicles"
			add_child(vehicles)
			vehicles.setup(self, relief, life)
			var homes := preload("res://scripts/world/house_world.gd").new()
			homes.name = "Homes"
			add_child(homes)
			var yards := StableYard.new()
			yards.name = "StableYard"
			add_child(yards)
			var events := RoadEvents.new()
			events.name = "RoadEvents"
			add_child(events)

	elif is_dungeon:
		if not DungeonPace.plan_of(map_id).is_empty():
			var pace := DungeonPace.new()
			pace.setup(self, map_id)
			add_child(pace)
		var framing := BossCamera.new()
		framing.name = "BossCamera"
		add_child(framing)
		var architecture := preload("res://scripts/world/architecture.gd")
		var ground := get_ground()
		if ground and ground.has_node("../Objects") and architecture.MATERIALS.has(FinaleMap.material(map_id)):
			# Mesma ordenação do mundo aberto (ver depth_order.gd).
			y_sort_enabled = true
			var relief := architecture.new()
			relief.name = "DungeonRelief"
			add_child(relief)
			relief.setup(ground, FinaleMap.material(map_id))
	# Por último: o relevo e os moradores já leram a cena como ela é.
	var story := StoryWorld.new()
	story.name = "StoryWorld"
	add_child(story)

## TileMapLayer de chão (primeiro do grupo `minimap_ground` dentro do mapa).
func get_ground() -> TileMapLayer:
	if not is_inside_tree():
		return null
	for n in get_tree().get_nodes_in_group("minimap_ground"):
		if n is TileMapLayer and is_ancestor_of(n):
			return n
	return null

## Tira o arbusto da célula (volta quando o mapa carregar de novo). false = não há.
func burn_bush(cell: Vector2i) -> bool:
	var ground := get_ground()
	var objects := ground.get_node_or_null("../Objects") as TileMapLayer if ground else null
	if objects == null or objects.tile_set.get_custom_data_layer_by_name("name") < 0:
		return false
	var data := objects.get_cell_tile_data(cell)
	if data == null or not String(data.get_custom_data("name")).begins_with("bush"):
		return false
	objects.erase_cell(cell)
	get_tree().call_group("overworld_relief", "forget", cell)
	return true

## Retângulo do mapa em pixels globais (área pintada do chão). Usado pra
## limitar a câmera.
func get_world_rect() -> Rect2:
	var ground := get_ground()
	if ground == null:
		return Rect2()
	var used := ground.get_used_rect()
	var ts := ground.tile_set.tile_size if ground.tile_set else Vector2i(32, 32)
	var top_left := ground.to_global(Vector2(used.position * ts))
	return Rect2(top_left, Vector2(used.size * ts))

## Spawn point pelo nome (ou null).
func get_spawn_point(spawn_name: String) -> Node2D:
	if not is_inside_tree():
		return null
	for n in get_tree().get_nodes_in_group("spawn_point"):
		if n is Node2D and is_ancestor_of(n) and String(n.name) == spawn_name:
			return n
	return null
