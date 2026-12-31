extends "res://tools/check_build.gd"
## Gera data/dungeon_pace.json, o ritmo de cada masmorra (passos 4.2, 4.5 e 5.2):
## entrada calma, altares no caminho, uma criatura campeã no meio e uma sala de
## descanso antes do chefe. Rodar de novo depois de tools/build_dungeons_v7.gd.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/build_dungeon_pace.gd -- --save-path=<tmp>/
##
## Por mapa: altars [[x, y], …] (o último fica na porta do chefe), quiet (nós de
## criatura que saem) e champion (o ponto que vira campeão).

const OUT := "res://data/dungeon_pace.json"
## Passos em volta: da entrada, de cada altar e da porta do chefe.
const CALM := 9
const NEAR := 5
const REST := 13

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	await _new_game("mage")
	P = _player()
	G = _g("Grid")
	var out := {}
	var world := _g("WorldManager")
	for id: String in world.MAPS:
		if id == "overworld":
			continue
		var file := FileAccess.open(OUT, FileAccess.WRITE)
		file.store_string("{}\n")
		file.close()
		load("res://scripts/world/dungeon_pace.gd")._data = {}
		world.load_map_now(id)
		await _wait(6)
		out[id] = _plan(world.get_current_map(), id)
	var lines := []
	for id: String in out:
		lines.append("\t\"%s\": %s" % [id, JSON.stringify(out[id])])
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("{\n%s\n}\n" % ",\n".join(lines))
	f.close()
	print("gravado: ", OUT)
	quit()

func _steps(a: Vector2i, b: Vector2i) -> int:
	var p: Array = G.find_path(a, b, null, true)
	return p.size() if not p.is_empty() else 9999

func _plan(map: Node, id: String) -> Dictionary:
	var spawners := map.find_children("*", "EnemySpawner", true, false)
	var boss: Node = null
	for sp in spawners:
		if sp.get_rank() == "boss" and (boss == null or sp.get_level() > boss.get_level()):
			boss = sp
	if boss == null:
		return {}
	var start: Vector2i = G.cell_of(P)
	var goal: Vector2i = G.world_to_cell(boss.global_position)
	var path: Array = G.find_path(start, goal, null, true)
	var regions: Node = _g("WorldRegions")
	var last := path.size() - 8
	for i in path.size():
		if String(regions.region_at(id, path[i]).get("id", "")).ends_with("_boss"):
			last = i - 3
			break
	last = clampi(last, 6, path.size() - 6)
	var marks := [last]
	if last > 70:
		marks = [int(last * 0.32), int(last * 0.66), last]
	elif last > 34:
		marks = [int(last * 0.5), last]
	var altars := []
	for m: int in marks:
		altars.append(_aside(path, m))
	var quiet := []
	var left := []
	for sp in spawners:
		if sp.get_rank() == "boss":
			continue
		var c: Vector2i = G.world_to_cell(sp.global_position)
		var gone := _steps(start, c) <= CALM or _steps(altars.back(), c) <= REST and not String(regions.region_at(id, c).get("id", "")).ends_with("_boss")
		for a: Vector2i in altars.slice(0, -1):
			gone = gone or _steps(a, c) <= NEAR
		if gone:
			quiet.append(String(sp.name))
		else:
			left.append(sp)
	# Nunca esvazia a masmorra: no máximo um terço sai.
	while quiet.size() > spawners.size() / 3:
		quiet.pop_back()
	var champion := ""
	var best := 9999
	for sp in left:
		var c: Vector2i = G.world_to_cell(sp.global_position)
		var gap := absi(_steps(start, c) - last / 2)
		if gap < best and String(sp.get_rank()) == "normal":
			best = gap
			champion = String(sp.name)
	print("%s: caminho %d, altares %s, saem %d de %d, campeão %s" % [id, path.size(), altars, quiet.size(), spawners.size(), champion])
	return {"altars": altars.map(func(c: Vector2i) -> Array: return [c.x, c.y]), "quiet": quiet, "champion": champion, "boss": String(boss.name)}

## Célula livre ao lado do caminho, para o altar não tapar a passagem.
func _aside(path: Array, i: int) -> Vector2i:
	for r in [1, 2]:
		for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			var c: Vector2i = path[i] + d * r
			if not c in path and G.can_enter(c) and [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].filter(func(o: Vector2i) -> bool: return G.is_walkable(c + o)).size() >= 2:
				return c
	return path[i]
