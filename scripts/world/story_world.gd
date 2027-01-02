class_name StoryWorld
extends Node2D
## O que a história põe no mapa: elenco com condição (data/cast), quem troca
## de papel, crônicas (data/lore), portas e objetos dos finais. Um por mapa,
## refeito a cada `Story.changed`.

const CAST_DIR := "res://data/cast"
const PERSON := preload("res://scenes/npcs/npc.tscn")
const VISUAL := preload("res://scripts/visual/character_visual.gd")
static var _cast: Dictionary = {}

var map_id := ""
## id do elenco -> NPC criado aqui
var people: Dictionary = {}
## id da crônica -> LorePoint
var pieces: Dictionary = {}
var props: Dictionary = {}
## NPC da cena -> papel atual (id do elenco)
var _roles: Dictionary = {}
## npc_id original -> NPC da cena que já trocou de papel. A célula dele passa a
## valer por aqui, e não pelo chão fixo da Grid (ver Grid._build_static).
var _played: Dictionary = {}

static func cast() -> Dictionary:
	if _cast.is_empty():
		JsonDir.merge_into(_cast, CAST_DIR)
	return _cast

func _ready() -> void:
	y_sort_enabled = true
	add_to_group("story_world")
	map_id = String(get_parent().get("map_id"))
	Story.changed.connect(sync)
	sync()

func _here(info: Dictionary) -> bool:
	return String(info.get("map", "overworld")) == map_id

func sync() -> void:
	_sync_people()
	_sync_roles()
	_sync_pieces()
	_sync_props()
	var solid: Array[Vector2i] = []
	for npc: NPC in people.values():
		solid.append(Grid.world_to_cell(npc.position))
	# Quem trocou de papel e de lugar também ocupa a célula nova.
	for npc: NPC in _played.values():
		# Morador que passeia não tem colisão: marcá-lo fecharia a porta onde estava.
		if npc.visible and npc.collision_layer & 1:
			solid.append(Grid.world_to_cell(npc.position))
	for g: Dictionary in FinaleMap.def(map_id).get("gates", []):
		if not Story.check(g.get("when", "")):
			for c: Array in g.cells:
				solid.append(FinaleMap.to_cell(c))
	Grid.set_story_solids(get_parent(), solid)

# ------------------------------------------------------------------ elenco

func _sync_people() -> void:
	for id: String in cast():
		var info: Dictionary = cast()[id]
		if info.has("over") or not _here(info):
			continue
		var wanted := Story.check(info.get("when", ""))
		if wanted and not people.has(id):
			var npc := PERSON.instantiate() as NPC
			npc.name = "Cast_" + id
			npc.npc_id = String(info.get("npc", id))
			npc.npc_name = String(info.name)
			npc.dialogue_id = String(info.dialogue)
			npc.shop_id = String(info.get("shop", ""))
			npc.set_meta("cast", id)
			npc.set_meta("appearance_id", String(info.look))
			npc.position = Grid.cell_to_world(FinaleMap.place(map_id, info.cell))
			people[id] = npc
			add_child(npc)
		elif not wanted and people.has(id):
			people[id].queue_free()
			people[id].remove_from_group("npc")
			people.erase(id)

## Pessoas que já estão na cena e mudam de papel (`over` = npc_id original).
func _sync_roles() -> void:
	var wanted := {}
	for id: String in cast():
		var info: Dictionary = cast()[id]
		if info.has("over") and _here(info) and not wanted.has(info.over) and Story.check(info.get("when", "")):
			wanted[info.over] = id
	if wanted.is_empty() and _roles.is_empty():
		return
	for npc: Node in get_parent().find_children("*", "StaticBody2D", true, false):
		if not npc is NPC or npc.has_meta("cast"):
			continue
		var base: Dictionary = npc.get_meta("cast_base", {})
		var original := String(base.get("npc_id", npc.npc_id))
		var role := String(wanted.get(original, ""))
		if role == String(_roles.get(original, "")):
			continue
		if base.is_empty():
			base = {"npc_id": npc.npc_id, "name": npc.npc_name, "dialogue": npc.dialogue_id, "shop": npc.shop_id,
				"look": npc.get_meta("appearance_id", npc.npc_id), "at": npc.position}
			npc.set_meta("cast_base", base)
		_play_role(npc, base, cast().get(role, {}))
		_played[original] = npc
		if role.is_empty():
			_roles.erase(original)
		else:
			_roles[original] = role

func _play_role(npc: NPC, base: Dictionary, info: Dictionary) -> void:
	var previous_id := npc.npc_id
	npc.npc_id = String(info.get("npc", base.npc_id))
	npc.npc_name = String(info.get("name", base.name))
	npc.dialogue_id = String(info.get("dialogue", base.dialogue))
	npc.shop_id = String(info.get("shop", base.shop))
	npc.name_label.text = npc.npc_name
	var seat: Array = info.get("seat", [0, 0])
	npc.position = base.at + Vector2(float(seat[0]), float(seat[1])) * Grid.TILE
	var gone := bool(info.get("hide", false))
	npc.visible = not gone
	for group in ["npc", "interactable"]:
		if gone:
			npc.remove_from_group(group)
		else:
			npc.add_to_group(group)
	var look := String(info.get("look", base.look))
	if look == String(npc.get_meta("appearance_id", base.npc_id)):
		var outfits := preload("res://scripts/visual/npc_outfit.gd")
		if outfits.lookup(look, previous_id) == outfits.lookup(look, npc.npc_id):
			return
	npc.set_meta("appearance_id", look)
	var old := npc.get_node_or_null("Visual")
	var at := old.get_index() if old else -1
	if old:
		npc.remove_child(old)
		old.queue_free()
	var fresh := VISUAL.new()
	fresh.name = "Visual"
	npc.add_child(fresh)
	npc.move_child(fresh, at)
	npc.fit_name()

# ------------------------------------------------------------------ crônicas

func _sync_pieces() -> void:
	for id: String in Story.lore():
		var e := Story.entry(id)
		if not e.has("cell") or not _here(e):
			continue
		var wanted := Story.is_read(id) or Story.check(e.get("when", ""))
		if wanted and not pieces.has(id):
			var p := LorePoint.new()
			p.setup_lore(id)
			p.position = Grid.cell_to_world(FinaleMap.place(map_id, e.cell))
			pieces[id] = p
			add_child(p)
		elif not wanted and pieces.has(id):
			pieces[id].queue_free()
			pieces.erase(id)

# ------------------------------------------------------------------ finais

## `gates` e `props` do mapa do final. Porta aberta e objeto pronto usam o
## segundo quadro da arte.
func _sync_props() -> void:
	var d := FinaleMap.def(map_id)
	var wanted: Array = []
	for g: Dictionary in d.get("gates", []):
		for c: Array in g.cells:
			wanted.append({"cell": c, "kind": g.get("kind", "gate"), "on": Story.check(g.get("when", ""))})
	for p: Dictionary in d.get("props", []):
		if Story.check(p.get("when", "")):
			wanted.append({"cell": p.cell, "kind": p.kind, "on": p.has("done") and Story.check(p.done)})
	var keys := {}
	for w: Dictionary in wanted:
		var key := str(w)
		keys[key] = true
		if props.has(key):
			continue
		var p := QuestPoint.new()
		p.setup("", -1, {"kind": w.kind, "label": "", "verb": ""})
		p.position = Grid.cell_to_world(FinaleMap.place(map_id, w.cell))
		add_child(p)
		p.settle(bool(w.on))
		props[key] = p
	for key: String in props.keys():
		if not keys.has(key):
			props[key].queue_free()
			props.erase(key)
