class_name MapIcons
extends RefCounted
## Ícones do mapa-múndi e do minimapa (arte: tools/build_map_icons.py) e o que
## cada NPC representa neles.
##
## Só entra no mapa quem serve para alguma coisa: loja, serviço, viagem,
## taverna, haras ou missão. Morador, guarda e viajante sem missão não têm
## ícone. Uma pessoa pode ter um serviço e uma missão ao mesmo tempo: a missão
## vai no canto do ícone.

const SHEET := preload("res://assets/ui/map_icons.png")
const CELL := 20
## Ordem das células da folha e da legenda.
static var NAMES := Lang.dict({
	"city": "Cidade", "port": "Cidade portuária", "village": "Vilarejo", "ruin": "Ruína", "camp": "Acampamento hostil",
	"dungeon": "Masmorra", "exit": "Saída",
	"home": "Sua residência", "house": "Sua casa", "coach": "Cocheiro (viagem rápida)", "boat": "Barco (viagem rápida)",
	"stable": "Haras", "tavern": "Taverna", "store": "Loja geral", "weapons": "Armas", "armor": "Armaduras",
	"potions": "Poções", "magic": "Magia", "bank": "Banco", "guild": "Guilda", "leather": "Coureiro",
	"carpentry": "Carpintaria", "court": "Corte",
	"star": "A estrela caída", "main": "Missão principal", "available": "Missão disponível", "turn_in": "Falar ou entregar", "active": "Missão ativa",
	"pin": "Seu marcador",
})
const MARKETS := {
	"armas": "weapons", "armaduras": "armor", "pocoes": "potions", "magia": "magic", "banco": "bank",
	"guilda": "guild", "couro": "leather", "carpintaria": "carpentry",
}
## Lojas de fora do mercado: pedaço do `shop_id` -> ícone.
const SHOPS := {
	"forja": "weapons", "blacksmith": "weapons", "porto_armas": "weapons", "botica": "potions", "ervas": "potions",
	"alquimia": "potions", "healer": "potions", "runas": "magic", "mage": "magic",
}
const QUESTS := {"!": "available", "?": "turn_in"}
## Até onde um serviço conta como parte do lugar (células).
const REACH := {"village": 45.0, "city": 72.0, "port": 72.0}

static func region(kind: String) -> Rect2:
	return Rect2(NAMES.keys().find(kind) * CELL, 0, CELL, CELL)

static func draw(ci: CanvasItem, kind: String, center: Vector2, scale := 1.0, tint := Color.WHITE) -> void:
	var size := Vector2.ONE * CELL * scale
	ci.draw_texture_rect_region(SHEET, Rect2((center - size / 2.0).round(), size), region(kind), tint)

static func texture(kind: String) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = SHEET
	tex.region = region(kind)
	return tex

## Serviço do NPC no mapa ("" = nenhum).
static func service_of(npc: Node) -> String:
	var id := String(npc.get("npc_id"))
	if npc.has_meta("travel_net"):
		return "boat" if npc.get_meta("travel_net") == "boat" else "coach"
	if id.begins_with("inn_keeper_"):
		return "home" if Housing.residence == id.trim_prefix("inn_keeper_") else "tavern"
	if id.begins_with("stable_"):
		return "stable"
	if id.begins_with("court_"):
		return "court"
	if id.begins_with("market_"):
		return MARKETS.get(id.get_slice("_", 1), "store")
	var shop := String(npc.get("shop_id"))
	for part: String in SHOPS:
		if part in shop:
			return SHOPS[part]
	return "" if shop.is_empty() and not id.begins_with("inn_trader_") else "store"

## Tudo que o mapa atual mostra além de lugares e inimigos, só o que já foi
## visto (`fog`): [{pos: Vector2 do mundo, kind, name, quest: "" ou kind da missão}].
## `kind` vazio = pessoa que só tem a missão. `near` limita a busca em volta
## de um ponto (0 = o mapa inteiro).
static func points(tree: SceneTree, map_id: String, fog: bool, near := Vector2.ZERO, radius := 0.0) -> Array:
	var out: Array = []
	for npc in tree.get_nodes_in_group("npc"):
		if not npc is Node2D or not npc.visible:
			continue
		var pos: Vector2 = npc.global_position
		if radius > 0.0 and maxf(absf(pos.x - near.x), absf(pos.y - near.y)) > radius:
			continue
		if fog and not seen(map_id, pos):
			continue
		var kind := service_of(npc)
		var quest := String(QUESTS.get(NameplateLayer.npc_quest_icon(String(npc.get("npc_id"))), ""))
		if quest == "available":
			var line := NameplateLayer.npc_story(String(npc.get("npc_id")))
			quest = quest if line.is_empty() else line
		if not kind.is_empty() or not quest.is_empty():
			out.append({"pos": pos, "kind": kind, "name": String(npc.get("npc_name")), "quest": quest, "node": npc})
	if map_id == QuestTarget.HOME_MAP:
		for city: String in Housing.owned:
			var lot := Housing.house(city)
			if not lot.is_empty():
				out.append({"pos": Vector2(lot.door * Grid.TILE) + Vector2(16, 16), "kind": "house", "name": Lang.t("Sua casa"), "quest": "", "node": null})
	return out

static func seen(map_id: String, world: Vector2) -> bool:
	return DebugMode.reveal_map or MapFog.is_revealed(map_id, Grid.world_to_cell(world))

## Escada das masmorras; no mundo, toda saída é a entrada de uma.
static func exit_kind() -> String:
	return "dungeon" if WorldManager.current_map_id == QuestTarget.HOME_MAP else "exit"

static var _places: Array = Lang.cache([])

## Lugares já visitados do mundo: [{id, name, kind, cell: Vector2}]. O mapa-múndi
## tem a própria lista, com as mesmas entradas do layout.
static func known_places(map_id: String) -> Array:
	if map_id != QuestTarget.HOME_MAP:
		return []
	if _places.is_empty():
		var layout: Dictionary = Lang.json("res://data/world_layout.json", false)
		for s: Dictionary in layout.settlements:
			_places.append({"id": s.id, "name": s.name, "kind": s.type, "cell": Vector2(s.cell[0] + 0.5, s.cell[1] + 0.5)})
	return _places.filter(func(p: Dictionary) -> bool: return DebugMode.reveal_map or MapFog.is_revealed(map_id, Vector2i(p.cell.floor())))

## Pessoas para quem as missões acompanhadas apontam: o losango colorido já
## diz tudo, sem o "?" por cima.
static func targets_of(markers: Array) -> Array:
	return markers.map(func(m: Dictionary) -> Variant: return m.get("node"))

static func without_quest(point: Dictionary, busy: Array) -> Dictionary:
	if point.quest != "turn_in" or not point.node in busy:
		return point
	return point.merged({"quest": ""}, true)

## Selos que resumem um lugar visto de longe, na ordem em que aparecem.
const BADGES := ["home", "house", "coach", "boat", "turn_in", "star", "main", "available"]

## Junta os pontos aos lugares: {places: [[kind…] por lugar], loose: [pontos
## fora de qualquer lugar]}. `places` = [{kind, cell: Vector2}].
static func overview(all: Array, places: Array) -> Dictionary:
	var badges: Array = places.map(func(_p: Dictionary) -> Array: return [])
	var loose: Array = []
	for point: Dictionary in all:
		var best := -1
		var best_d := INF
		for i in places.size():
			var d: float = (point.pos / float(Grid.TILE)).distance_to(places[i].cell)
			if d < best_d and d <= float(REACH.get(places[i].kind, 0.0)):
				best = i
				best_d = d
		if best < 0:
			loose.append(point)
			continue
		for kind: String in [point.kind, point.quest]:
			if kind in BADGES and not kind in badges[best]:
				badges[best].append(kind)
	for list: Array in badges:
		list.sort_custom(func(a: String, b: String) -> bool: return BADGES.find(a) < BADGES.find(b))
	return {"places": badges, "loose": loose}

## Um ponto: o serviço, com a missão no canto, ou só a missão.
static func draw_point(ci: CanvasItem, point: Dictionary, at: Vector2, scale := 1.0) -> void:
	if point.kind.is_empty():
		if not point.quest.is_empty():
			draw(ci, point.quest, at, scale)
		return
	draw(ci, point.kind, at, scale)
	if not point.quest.is_empty():
		draw(ci, point.quest, at + Vector2(8, -8) * scale, scale)

## Fileira de selos centrada em `at`.
static func draw_badges(ci: CanvasItem, badges: Array, at: Vector2, scale := 1.0) -> void:
	var step := (CELL - 3) * scale
	for i in badges.size():
		draw(ci, badges[i], at + Vector2((i - (badges.size() - 1) / 2.0) * step, 0), scale)
