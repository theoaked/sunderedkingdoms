extends RefCounted
class_name QuestTarget
## Resolve PARA ONDE o marcador de uma quest deve apontar (minimapa). Sem
## campo novo de JSON — regra do contrato (docs/historico/roadmaps/v3.md):
##  - status `completable`     → NPC `giver_npc_id` (grupo "npc");
##  - objetivo `talk`          → NPC `objective.target`;
##  - objetivo `kill` (chefe)  → spawner do chefe (sem spawner: inimigo vivo
##                               mais próximo);
##  - objetivo `kill` (comum e elite) → ÁREA aproximada de um grupo de caça
##                               (ver "Grupos de caça" abaixo);
##  - objetivo `collect`       → item no chão com `item_id` alvo OU spawner
##                               de mob que dropa o item (o mais próximo);
##  - etapa `use` em ordem      → pontos juntos: uma área com todos eles;
##                               espalhados: o próximo da sequência;
##  - masmorra sem mais alvos  → a saída, se a espécie também vive fora;
##  - etapa `event`            → o NPC `target`, a caça de `mob` ou a célula
##                               `cell` da etapa, se houver um deles;
##  - alvo em outro mapa       → `MapExit` (grupo "map_exit") cujo
##                               `target_map` leva até lá. Usa o campo
##                               opcional `marker_map` da quest; se o alvo
##                               (NPC etc.) não existe no mapa atual e não há
##                               `marker_map`, aponta para a saída rumo à
##                               cidade (overworld; era "town").
##
## Grupos de caça: os spawners da espécie são agrupados por
## `metadata/hunt_site` (nomes e missões em data/hunt_sites.json) ou, sem
## metadados, por proximidade em chão ligado. O índice é montado uma vez por
## mapa (`prepare_index`). O grupo escolhido fica guardado por missão: só
## muda quando se esgota e há outro com alvos, ou quando o jogador se afasta
## muito dele (`_should_move`), então andar não alterna o destino.
## Minimapa e mapa-múndi usam a mesma lista (`tracked_markers`) e o mesmo
## desenho (`draw_area`, `draw_arrow`, `draw_label`).
## Tudo estático pra poder ser chamado pelos mapas e por testes.

const HOME_MAP := "overworld"
const HUNT_SITES_PATH := "res://data/hunt_sites.json"
## Agrupamento sem metadados: alcance (células) a partir do ponto central.
const GROUP_REACH := 24
## Folga (células) entre o ponto mais externo e a borda da área.
const AREA_MARGIN := 4.0
const AREA_MIN := 7.0
## Tamanho nativo da fonte pixel do HUD (outros ficam com letras falhadas).
const LABEL_FONT := 20
## Trocar um grupo que ainda tem alvos exige outro bem mais perto.
const MOVE_RATIO := 2.0
const MOVE_SLACK := 40.0

## Índice do mapa atual: mob_id -> [spawners] e mob_id -> [grupos].
static var _index_key := ""
static var _by_mob: Dictionary = {}
static var _groups: Dictionary = {}
static var _grouping: Dictionary = {}
## quest_id -> id do grupo indicado.
static var _choice: Dictionary = {}
static var _sites: Variant = null

## Cores por posição no tracker (a 1ª = quest focada).
const COLORS := [
	Color(1.0, 0.85, 0.2),   # dourado
	Color(0.35, 0.85, 1.0),  # ciano
	Color(1.0, 0.45, 0.85),  # rosa
	Color(0.55, 1.0, 0.45),  # verde-lima
	Color(1.0, 0.6, 0.3),    # laranja
]

static func color_for_index(i: int) -> Color:
	return COLORS[i % COLORS.size()]

## Retorna {pos: Vector2, kind: String, node: Node} ou {} se nada encontrado.
## `kind`: "npc" | "spawner" | "enemy" | "item" | "exit".
## Caçadas trazem também {radius (células; `pos` é o centro da área), group,
## group_name, available (alvos vivos ou prontos), total, next_respawn
## (segundos até a próxima reposição; 0 se há alvos)}.
static func find_target(tree: SceneTree, quest_id: String, from: Vector2) -> Dictionary:
	var q := QuestDB.get_quest(quest_id)
	if q.is_empty():
		return {}
	var status := QuestLog.get_status_string(quest_id)
	if status != "active":
		_choice.erase(quest_id)
	var obj := QuestLog.objective(quest_id)
	var otype := String(obj.get("type", ""))
	var target := String(obj.get("target", ""))
	var cur_map := current_map_id(tree)
	var marker_map := String(obj.get("map", q.get("marker_map", "")))
	var found := {}
	if status == "completable":
		found = _npc(tree, QuestLog.ender(quest_id))
		if found.is_empty():
			return _exit_to(tree, HOME_MAP, from) if cur_map != HOME_MAP else {}
		return found
	if not QuestLog.failure(quest_id).is_empty():
		found = _npc(tree, String(q.get("giver_npc_id", "")))
		return found if not found.is_empty() else _exit_to(tree, HOME_MAP, from)
	if otype in PLACE_STEPS:
		var home := String(obj.get("map", HOME_MAP))
		return _place(tree, quest_id, obj, from) if home == cur_map else _exit_to(tree, home if cur_map == HOME_MAP else HOME_MAP, from)
	if status != "active":
		return {}
	# Coleta já feita e guardada no banco: o destino é o cofre, não outra luta.
	if otype == "collect" and _in_bank(tree, target, int(obj.get("count", 1))):
		found = _nearest_bank(tree, from)
		return found if not found.is_empty() else _exit_to(tree, HOME_MAP, from)
	# Objetivo em outro mapa (dica explícita na quest).
	if not marker_map.is_empty() and marker_map != cur_map:
		var ex := _exit_to(tree, marker_map, from)
		if not ex.is_empty():
			return ex
	if otype == "deliver" and not obj.has("gold") and not QuestLog.can_deliver(quest_id):
		if _in_bank(tree, String(obj.item), int(obj.get("count", 1))):
			found = _nearest_bank(tree, from)
			return found if not found.is_empty() else _exit_to(tree, HOME_MAP, from)
		otype = "collect"
		target = String(obj.item)
	if otype == "event":
		if obj.has("cell"):
			return {"pos": Grid.cell_to_world(QuestWorld.cell_of(obj)), "kind": "place", "node": null}
		otype = "kill" if obj.has("mob") else "talk"
		target = String(obj.get("mob", target))
	match otype:
		"talk", "choice", "deliver":
			found = _npc(tree, target)
		"kill":
			if String(MobDB.get_mob(target).get("rank", "normal")) == "boss":
				found = _nearest(from, spawners_of(tree, target), "spawner")
			else:
				found = _hunt(tree, quest_id, target, from)
				# Masmorra limpa: os alvos que restam estão lá fora.
				if int(found.get("available", 1)) == 0 and cur_map != HOME_MAP and marker_map != cur_map:
					found = {}
			if found.is_empty():
				found = _nearest(from, _enemies_of(tree, target), "enemy")
		"collect":
			var items := _nearest(from, _ground_items(tree, target), "item")
			var droppers := _spawners_for(tree, func(mob_id: String) -> bool: return _drops_item(mob_id, target))
			if cur_map != HOME_MAP and marker_map != cur_map:
				droppers = droppers.filter(func(sp: Node) -> bool: return sp.availability()["state"] != "waiting")
			found = _closer(from, items, _nearest(from, droppers, "spawner"))
	# Item da entrega sem origem no mapa (carta perdida): quem recebe orienta.
	if found.is_empty() and obj.get("type") == "deliver":
		found = _npc(tree, String(obj.get("target", "")))
	if found.is_empty() and cur_map != HOME_MAP and marker_map != cur_map:
		found = _exit_to(tree, HOME_MAP, from)
	return found

## Etapas com lugar marcado: `pos` no centro e `radius` quando é uma área.
const PLACE_STEPS := ["visit", "use", "defend", "escort", "chase", "bounty", "boss", "decide"]
## Pontos em ordem que cabem neste raio (células) viram uma área só. Mais
## espalhados que isso, a área não ajuda a achar nenhum.
const PUZZLE_RADIUS := 12.0

## Área que cobre todos os pontos de uma etapa `use`: {cell, radius}.
static func _points_area(points: Array) -> Dictionary:
	var box := Rect2(Vector2(QuestWorld.cell_of(points[0])), Vector2.ZERO)
	for p: Dictionary in points:
		box = box.expand(Vector2(QuestWorld.cell_of(p)))
	return {"cell": Vector2i(box.get_center().round()), "radius": box.size.length() / 2.0 + 3.0}

static func _place(tree: SceneTree, quest_id: String, step: Dictionary, from: Vector2) -> Dictionary:
	var cell := Vector2i.ZERO
	var radius := 0.0
	match String(step.type):
		"use":
			var used := QuestLog.used_points(quest_id)
			if step.get("ordered", false):
				var area := _points_area(step.points)
				if area.radius <= PUZZLE_RADIUS:
					# Tudo no mesmo lugar: o mapa mostra o conjunto, sem dar a ordem.
					cell = area.cell
					radius = area.radius
				else:
					cell = QuestWorld.cell_of(step.points[mini(used.size(), step.points.size() - 1)])
			else:
				var best := INF
				for i: int in step.points.size():
					var c := QuestWorld.cell_of(step.points[i])
					var d := from.distance_squared_to(Grid.cell_to_world(c))
					if not i in used and d < best:
						best = d
						cell = c
		"escort":
			cell = QuestWorld.cell_of(step, "to" if QuestWorld.escort_running(tree, quest_id) else "cell")
		"chase":
			cell = QuestWorld.cell_of(step)
			for runner: Node2D in tree.get_nodes_in_group("quest_chase"):
				cell = runner.cell()
		"bounty", "boss":
			cell = QuestWorld.cell_of(step)
			radius = 8.0
		"decide" when not step.has("cell"):
			# Um objeto por opção: aponta o mais perto.
			var near := INF
			for o: Dictionary in step.options.filter(func(it: Dictionary) -> bool: return it.has("cell")):
				var c := QuestWorld.cell_of(o)
				var d := from.distance_squared_to(Grid.cell_to_world(c))
				if d < near:
					near = d
					cell = c
		_:
			cell = QuestWorld.cell_of(step)
			radius = float(step.get("radius", 4)) if step.type == "defend" or int(step.get("radius", 4)) > 5 else 0.0
	# Em corredores estreitos a peça pode ter sido posta na primeira
	# reentrância segura. O marcador aponta o piso de onde se interage.
	if step.type in ["use", "decide", "defend"]:
		var quests := tree.get_first_node_in_group("quest_world") as QuestWorld
		if quests:
			for p: QuestPoint in quests.state_of(quest_id).get("nodes", []):
				if p.anchor_cell == cell:
					cell = p.approach_cell
					break
	var out := {"pos": Grid.cell_to_world(cell), "kind": "place", "node": null}
	if radius > 0.0:
		out["radius"] = radius
	return out

# --- Mapa atual / chão -----------------------------------------------------

## TileMapLayer de chão do mapa atual: grupo "minimap_ground" (contrato B);
## fallback: TileMapLayer chamado "Ground" na cena (town_tiles.tscn).
static func find_ground(tree: SceneTree) -> TileMapLayer:
	for n in tree.get_nodes_in_group("minimap_ground"):
		if n is TileMapLayer and n.is_inside_tree():
			return n
	var root: Node = tree.current_scene if tree.current_scene else tree.root
	var g := root.find_child("Ground", true, false)
	if g is TileMapLayer:
		return g
	return null

## map_id atual: WorldManager (se existir) → ancestral do chão com `map_id`
## → "overworld".
static func current_map_id(tree: SceneTree) -> String:
	var wm := tree.root.get_node_or_null("WorldManager")
	if wm:
		for prop in ["current_map_id", "map_id", "current_map"]:
			var v = wm.get(prop)
			if v is String and not String(v).is_empty():
				return v
			if v is StringName and not String(v).is_empty():
				return String(v)
	var n: Node = find_ground(tree)
	while n:
		var v = n.get("map_id")
		if v != null and not String(v).is_empty():
			return String(v)
		n = n.get_parent()
	return HOME_MAP

## Nó raiz do mapa atual (pai do chão subindo até o filho direto da cena).
static func map_root(tree: SceneTree) -> Node:
	var g := find_ground(tree)
	var scene: Node = tree.current_scene if tree.current_scene else tree.root
	if g == null:
		return scene
	var n: Node = g
	while n.get_parent() and n.get_parent() != scene and n.get_parent() != tree.root:
		n = n.get_parent()
	return n

# --- Grupos de caça ----------------------------------------------------------

## Monta o índice de spawners do mapa atual. Barato quando já está pronto (só
## compara o chão e a quantidade de spawners).
static func prepare_index(tree: SceneTree) -> void:
	var g := find_ground(tree)
	var key := "%d|%d" % [g.get_instance_id() if g else 0, tree.get_node_count_in_group("enemy_spawner")]
	if key == _index_key:
		return
	_reset_index()
	_index_key = key
	for n in tree.get_nodes_in_group("enemy_spawner"):
		if n is Node2D and not n.is_queued_for_deletion():
			_by_mob.get_or_add(str(n.mob_id), []).append(n)

## Refaz tudo na próxima consulta (metadados alterados à mão nos testes).
static func clear_index() -> void:
	_reset_index()
	_sites = null

static func _reset_index() -> void:
	_index_key = ""
	_by_mob.clear()
	_groups.clear()
	_grouping.clear()
	_choice.clear()

static func spawners_of(tree: SceneTree, mob_id: String) -> Array:
	prepare_index(tree)
	return _by_mob.get(mob_id, [])

## Grupos da espécie no mapa atual:
## [{id, name, quests, tagged, spawners, center: Vector2 (mundo), radius (células)}].
static func groups_of(tree: SceneTree, mob_id: String) -> Array:
	prepare_index(tree)
	if _groups.has(mob_id):
		return _groups[mob_id]
	var st := _grouping_of(mob_id)
	while not _group_step(st):
		pass
	_groups[mob_id] = st["tagged"] + st["loose"]
	_grouping.erase(mob_id)
	return _groups[mob_id]

## Agrupamento em andamento da espécie: os grupos marcados ficam prontos na
## hora; os soltos (busca a pé, mais cara) saem um por vez em `_group_step`.
static func _grouping_of(mob_id: String) -> Dictionary:
	if _grouping.has(mob_id):
		return _grouping[mob_id]
	var sites := {}
	var points: Array = []
	for sp: Node2D in _by_mob.get(mob_id, []):
		var site := String(sp.get_meta("hunt_site", ""))
		if site.is_empty():
			points.append(sp)
		else:
			sites.get_or_add(site, []).append(sp)
	var tagged: Array = []
	for site: String in sites:
		tagged.append(_make_group(site, sites[site], _site_info(site)))
	_grouping[mob_id] = {"mob": mob_id, "tagged": tagged, "loose": [], "points": points, "near": {}, "order": [], "taken": {}}
	return _grouping[mob_id]

## Grupos a considerar para a missão. Enquanto o local dela tem alvos, os
## grupos soltos não mudam a escolha: são montados aos poucos, um por
## consulta, para aceitar a missão não travar o quadro.
static func _groups_for(tree: SceneTree, quest_id: String, mob_id: String) -> Array:
	prepare_index(tree)
	if not _groups.has(mob_id):
		var st := _grouping_of(mob_id)
		for g: Dictionary in st["tagged"]:
			if quest_id in g["quests"] and group_state(g)["available"] > 0:
				if _group_step(st):
					break
				return st["tagged"]
	return groups_of(tree, mob_id)

static func _site_info(site: String) -> Dictionary:
	if _sites == null:
		_sites = {}
		if FileAccess.file_exists(HUNT_SITES_PATH):
			var data: Variant = Lang.json(HUNT_SITES_PATH)
			if data is Dictionary:
				_sites = data.get("sites", {})
	return _sites.get(site, {})

## Centro e raio saem dos pontos de origem, que não mudam durante o combate.
static func _make_group(id: String, members: Array, info: Dictionary) -> Dictionary:
	var box := Rect2((members[0] as Node2D).global_position, Vector2.ZERO)
	for sp: Node2D in members:
		box = box.expand(sp.global_position)
	var center := box.get_center()
	var far := 0.0
	for sp: Node2D in members:
		far = maxf(far, center.distance_to(sp.global_position))
	return {
		"id": id, "name": String(info.get("name", "")), "quests": info.get("quests", []),
		"tagged": not info.is_empty() or members[0].has_meta("hunt_site"),
		"spawners": members, "center": center,
		"radius": maxf(AREA_MIN, far / Grid.TILE + AREA_MARGIN),
	}

static func _cell(n: Node2D) -> Vector2i:
	return Grid.world_to_cell(n.global_position)

## Junta pontos próximos: o ponto com mais vizinhos puxa os que alcança a pé.
## Cada chamada monta um grupo; true = acabou.
static func _group_step(st: Dictionary) -> bool:
	var points: Array = st["points"]
	var near: Dictionary = st["near"]
	var order: Array = st["order"]
	var taken: Dictionary = st["taken"]
	if near.is_empty() and not points.is_empty():
		var cells := points.map(_cell)
		for i in points.size():
			var a: Vector2i = cells[i]
			var close: Array = []
			for j in points.size():
				var d: Vector2i = (cells[j] as Vector2i) - a
				if absi(d.x) <= GROUP_REACH and absi(d.y) <= GROUP_REACH:
					close.append(points[j])
			near[points[i]] = close
		order.append_array(points)
		order.sort_custom(func(a: Node2D, b: Node2D) -> bool: return near[a].size() > near[b].size())
		return false
	while not order.is_empty() and taken.has(order[0]):
		order.pop_front()
	if order.is_empty():
		return true
	var seed_point: Node2D = order.pop_front()
	var wanted := {}
	for b: Node2D in near[seed_point]:
		if b != seed_point and not taken.has(b):
			wanted[_cell(b)] = b
	var members: Array = [seed_point]
	members.append_array(_walk_to(_cell(seed_point), wanted))
	for m in members:
		taken[m] = true
	st["loose"].append(_make_group("%s@%s" % [st["mob"], _cell(seed_point)], members, {}))
	return false

## Quais pontos de `wanted` (célula -> nó) se alcançam a pé sem sair da
## vizinhança de `start` (rio ou parede no meio separa os grupos).
static func _walk_to(start: Vector2i, wanted: Dictionary) -> Array:
	# Janela em volta do começo, com índices inteiros: esta conta roda para
	# dezenas de pontos quando a missão é aceita e não pode travar o quadro.
	var out: Array = []
	if wanted.is_empty():
		return out
	var reach := GROUP_REACH + 4
	var side := reach * 2 + 1
	var origin := start - Vector2i(reach, reach)
	var targets := {}
	for c: Vector2i in wanted:
		targets[(c.y - origin.y) * side + c.x - origin.x] = wanted[c]
	var seen := PackedByteArray()
	seen.resize(side * side)
	# Borda marcada como vista: a busca não sai da janela.
	for k in side:
		for e: int in [k, (side - 1) * side + k, k * side, k * side + side - 1]:
			seen[e] = 1
	var first := reach * side + reach
	seen[first] = 1
	var queue := PackedInt32Array([first])
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		if targets.has(i):
			out.append(targets[i])
			targets.erase(i)
			if targets.is_empty():
				break
		for n: int in [i - side, i + side, i - 1, i + 1]:
			if seen[n] == 0:
				seen[n] = 1
				@warning_ignore("integer_division")
				if targets.has(n) or Grid.is_walkable(origin + Vector2i(n % side, n / side)):
					queue.append(n)
	return out

## {available, next}: alvos vivos ou prontos para surgir e o menor prazo dos
## que esperam.
static func group_state(group: Dictionary) -> Dictionary:
	var available := 0
	var next := INF
	for sp in group["spawners"]:
		if not is_instance_valid(sp):
			continue
		var a: Dictionary = sp.availability()
		if a["state"] == "waiting":
			next = minf(next, float(a["left"]))
		else:
			available += 1
	return {"available": available, "next": 0.0 if available > 0 or next == INF else next}

static func _hunt(tree: SceneTree, quest_id: String, mob_id: String, from: Vector2) -> Dictionary:
	var groups := _groups_for(tree, quest_id, mob_id)
	if groups.is_empty():
		return {}
	var need := maxi(1, QuestLog.get_total(quest_id) - QuestLog.get_progress(quest_id))
	var current: Dictionary = {}
	var best: Dictionary = {}
	var best_rank: Array = []
	for g: Dictionary in groups:
		if g["id"] == _choice.get(quest_id, ""):
			current = g
		var st := group_state(g)
		# Ordem: tem alvos, local da missão, grupo marcado, dá conta da
		# meta; sem alvos em lugar nenhum, o mesmo critério de local.
		var rank := [
			0 if st["available"] > 0 else 1,
			0 if quest_id in g["quests"] else (1 if g["tagged"] else 2),
			0 if st["available"] >= need else 1,
			from.distance_to(g["center"]),
		]
		if best.is_empty() or rank < best_rank:
			best = g
			best_rank = rank
	if current.is_empty() or _should_move(quest_id, current, best, best_rank, from):
		current = best
		_choice[quest_id] = best["id"]
	var state := group_state(current)
	return {
		"pos": current["center"], "kind": "spawner", "node": _pick_node(current),
		"radius": current["radius"], "group": current["id"], "group_name": current["name"],
		"available": state["available"], "total": current["spawners"].size(),
		"next_respawn": state["next"],
	}

static func _should_move(quest_id: String, current: Dictionary, best: Dictionary, best_rank: Array, from: Vector2) -> bool:
	if best["id"] == current["id"]:
		return false
	if group_state(current)["available"] == 0:
		return best_rank[0] == 0
	# O local da missão não perde a vez para outro só por estar mais longe.
	if best_rank[0] == 1 or (quest_id in current["quests"] and best_rank[1] > 0):
		return false
	return from.distance_to(best["center"]) * MOVE_RATIO + MOVE_SLACK * Grid.TILE < from.distance_to(current["center"])

## Spawner que representa o grupo: o primeiro com alvo, senão o primeiro.
static func _pick_node(group: Dictionary) -> Node:
	var first: Node = null
	for sp in group["spawners"]:
		if not is_instance_valid(sp):
			continue
		if first == null:
			first = sp
		if sp.availability()["state"] != "waiting":
			return sp
	return first

# --- Marcadores (comuns aos dois mapas) --------------------------------------

## Destinos das missões em destaque, na ordem do tracker (a 1ª é a
## acompanhada). `stack`: quantas missões anteriores apontam para o mesmo
## grupo; o desenho as separa em anéis e linhas.
static func tracked_markers(tree: SceneTree, from: Vector2) -> Array:
	var out: Array = []
	var ids := QuestLog.get_active_ids()
	var used := {}
	for i in mini(ids.size(), QuestLog.TRACKER_LIMIT):
		var m := find_target(tree, ids[i], from)
		if m.is_empty():
			continue
		m["quest_id"] = ids[i]
		m["color"] = color_for_index(i)
		m["focused"] = i == 0
		m["label"] = describe(ids[i], m)
		m["notice"] = respawn_notice(m)
		if m["notice"].is_empty():
			m["notice"] = _dungeon_notice(ids[i])
		m["stack"] = 0
		if m.has("group"):
			m["stack"] = int(used.get(m["group"], 0))
			used[m["group"]] = m["stack"] + 1
		out.append(m)
	return out

## Texto do marcador: alvo e progresso, ou quem procurar.
static func describe(quest_id: String, m: Dictionary) -> String:
	var done := QuestLog.get_status_string(quest_id) == "completable"
	match String(m["kind"]):
		"npc":
			var otype := String(QuestLog.objective(quest_id).get("type", ""))
			if otype == "event" and not done:
				return QuestLog.describe_progress(quest_id)
			var verb := Lang.t("Entregar") if done else (Lang.t("Retirar do cofre") if otype == "collect" else (Lang.t("Levar a") if otype == "deliver" else Lang.t("Falar com")))
			return "%s: %s" % [verb, m["node"].get("npc_name")]
		"exit":
			return Lang.t("Entregar: siga pela saída") if done else Lang.t("Siga por aqui")
	return QuestLog.describe_progress(quest_id)

## "" enquanto houver alvos; senão a espera aproximada.
static func respawn_notice(m: Dictionary) -> String:
	if not m.has("group") or int(m["available"]) > 0:
		return ""
	return _wait_text(float(m["next_respawn"]))

## Chefe de masmorra já abatido: a missão espera ele voltar (dois dias do jogo).
static func _dungeon_notice(quest_id: String) -> String:
	var obj := QuestLog.objective(quest_id)
	var map_id := String(obj.get("map", QuestDB.get_quest(quest_id).get("marker_map", "")))
	if map_id.is_empty() or not QuestLog.is_live(quest_id):
		return ""
	var left := 0.0
	var waiting := WorldManager.waiting_bosses(map_id)
	for mob_id: String in waiting:
		if (obj.get("type") == "kill" and mob_id == obj.target) or (obj.get("type") == "collect" and _drops_item(mob_id, String(obj.target))):
			left = waiting[mob_id]
	return _wait_text(left) if left > 0.0 else ""

static func _wait_text(left: float) -> String:
	if left > 57.5:
		return Lang.t("Reposição em ~%d min") % ceili(left / 60.0)
	return Lang.t("Reposição em ~%d s") % maxi(5, ceili(left / 5.0) * 5)

## Área translúcida com borda. Tracejada enquanto o grupo está esgotado.
static func draw_area(ci: CanvasItem, center: Vector2, radius: float, m: Dictionary) -> void:
	var col: Color = m["color"]
	var waiting := not String(m["notice"]).is_empty()
	var r := radius + 5.0 * int(m["stack"])
	if m["stack"] == 0:
		ci.draw_circle(center, r, Color(col, 0.1 if waiting else (0.24 if m["focused"] else 0.16)))
	var w := 2.5 if m["focused"] else 1.5
	if not waiting:
		ci.draw_arc(center, r, 0, TAU, 64, Color(0, 0, 0, 0.7), w + 2.0, true)
		ci.draw_arc(center, r, 0, TAU, 64, col, w, true)
		return
	var dashes := clampi(int(r * TAU / 14.0), 8, 48)
	for i in dashes:
		var a := TAU * i / dashes
		var b := a + TAU / dashes * 0.6
		ci.draw_arc(center, r, a, b, 6, Color(0, 0, 0, 0.7), w + 2.0, true)
		ci.draw_arc(center, r, a, b, 6, col, w, true)

## Seta na borda de `rect` apontando para um alvo fora dele.
static func draw_arrow(ci: CanvasItem, rect: Rect2, target: Vector2, m: Dictionary) -> void:
	var center := rect.get_center()
	var dir := target - center
	if dir.length() < 0.001:
		return
	dir = dir.normalized()
	var side := Vector2(-dir.y, dir.x)
	var edge := clamp_to_rect(center, dir, rect) + side * 16.0 * int(m["stack"])
	edge = edge.clamp(rect.position, rect.end)
	var a := 8.0 if m["focused"] else 6.5
	var tri := PackedVector2Array([edge + dir * a, edge - dir * a * 0.5 + side * a * 0.8, edge - dir * a * 0.5 - side * a * 0.8])
	ci.draw_colored_polygon(tri, m["color"])
	tri.append(tri[0])
	ci.draw_polyline(tri, Color.WHITE if m["focused"] else Color(0, 0, 0, 0.9), 1.0)

## Etiqueta do marcador acima de `anchor` (abaixo se não couber), dentro de
## `rect` e sem cobrir as já postas em `used`.
static func draw_label(ci: CanvasItem, font: Font, rect: Rect2, anchor: Rect2, m: Dictionary, fsize: int, used: Array[Rect2]) -> void:
	var lines: Array[String] = [String(m["label"])]
	if not String(m["notice"]).is_empty():
		lines.append(String(m["notice"]))
	var line_h := font.get_height(fsize)
	var box := Rect2(Vector2.ZERO, Vector2(0, line_h * lines.size() + 4.0))
	for l in lines:
		box.size.x = maxf(box.size.x, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 12.0)
	box.position = Vector2(anchor.get_center().x - box.size.x / 2.0, anchor.position.y - box.size.y - 4.0)
	var step := -1.0
	if box.position.y < rect.position.y:
		box.position.y = anchor.end.y + 4.0
		step = 1.0
	box.position.x = clampf(box.position.x, rect.position.x, maxf(rect.position.x, rect.end.x - box.size.x))
	box.position.y = clampf(box.position.y, rect.position.y, maxf(rect.position.y, rect.end.y - box.size.y))
	for i in used.size():
		for u in used:
			if box.intersects(u):
				box.position.y = u.position.y - box.size.y - 2.0 if step < 0.0 else u.end.y + 2.0
	used.append(box)
	ci.draw_rect(box, Color(0.05, 0.04, 0.03, 0.82))
	ci.draw_rect(box, Color(m["color"], 0.9), false, 1.0)
	for i in lines.size():
		var p := box.position + Vector2(6.0, 2.0 + line_h * i + font.get_ascent(fsize))
		ci.draw_string(font, p, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(m["color"]).lightened(0.35) if i == 0 else Color(0.95, 0.92, 0.85))

## Ponto onde o raio center+dir*t sai do retângulo.
static func clamp_to_rect(center: Vector2, dir: Vector2, rect: Rect2) -> Vector2:
	var t := INF
	if dir.x > 0.0001:
		t = minf(t, (rect.end.x - center.x) / dir.x)
	elif dir.x < -0.0001:
		t = minf(t, (rect.position.x - center.x) / dir.x)
	if dir.y > 0.0001:
		t = minf(t, (rect.end.y - center.y) / dir.y)
	elif dir.y < -0.0001:
		t = minf(t, (rect.position.y - center.y) / dir.y)
	return center + dir * t

# --- Buscas ------------------------------------------------------------------

static func _npc(tree: SceneTree, npc_id: String) -> Dictionary:
	if npc_id.is_empty():
		return {}
	for n in tree.get_nodes_in_group("npc"):
		if n is Node2D and str(n.get("npc_id")) == npc_id:
			return {"pos": (n as Node2D).global_position, "kind": "npc", "node": n}
	return {}

static func _in_bank(tree: SceneTree, item_id: String, need: int) -> bool:
	var player := tree.get_first_node_in_group("player")
	var inv := player.get_node_or_null("Inventory") as Inventory if player else null
	if inv == null or int(inv.bank.get(item_id, 0)) <= 0:
		return false
	return int(inv.bank[item_id]) + inv.count_item(item_id) >= need

static func _nearest_bank(tree: SceneTree, from: Vector2) -> Dictionary:
	return _nearest(from, tree.get_nodes_in_group("npc").filter(
		func(n: Node) -> bool: return str(n.get("npc_id")).begins_with("market_banco_")), "npc")

static func _exit_to(tree: SceneTree, map_id: String, from: Vector2) -> Dictionary:
	var exits: Array = []
	for n in tree.get_nodes_in_group("map_exit"):
		if n is Node2D and str(n.get("target_map")) == map_id:
			exits.append(n)
	return _nearest(from, exits, "exit")

static func _spawners_for(tree: SceneTree, pred: Callable) -> Array:
	prepare_index(tree)
	var out: Array = []
	for mob_id: String in _by_mob:
		if pred.call(mob_id):
			out.append_array(_by_mob[mob_id])
	return out

static func _drops_item(mob_id: String, item_id: String) -> bool:
	for entry in MobDB.get_loot(mob_id):
		if String(entry.get("item_id", "")) == item_id:
			return true
	return false

static func _enemies_of(tree: SceneTree, mob_id: String) -> Array:
	var out: Array = []
	for n in tree.get_nodes_in_group("enemy"):
		if n is Node2D and str(n.get("enemy_id")) == mob_id:
			out.append(n)
	return out

## Itens no chão: Area2D com propriedade `item_id` (ItemPickup).
static func _ground_items(tree: SceneTree, item_id: String) -> Array:
	var out: Array = []
	for n in map_root(tree).find_children("*", "Area2D", true, false):
		# Pickup já coletado esperando respawn fica escondido (ItemPickup).
		if n.get("item_id") != null and str(n.get("item_id")) == item_id and (n as CanvasItem).visible:
			out.append(n)
	return out

static func _nearest(from: Vector2, nodes: Array, kind: String) -> Dictionary:
	var best: Node2D = null
	var best_d := INF
	for n in nodes:
		if not is_instance_valid(n):
			continue
		var d := from.distance_squared_to((n as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = n
	if best == null:
		return {}
	return {"pos": best.global_position, "kind": kind, "node": best}

static func _closer(from: Vector2, a: Dictionary, b: Dictionary) -> Dictionary:
	if a.is_empty():
		return b
	if b.is_empty():
		return a
	return a if from.distance_squared_to(a["pos"]) <= from.distance_squared_to(b["pos"]) else b
