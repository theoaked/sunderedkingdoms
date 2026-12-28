extends Control
class_name Minimap
## Minimapa (canto superior direito do HUD).
##
## Fundo: o TileMapLayer de chão do mapa atual (grupo "minimap_ground";
## fallback: TileMapLayer "Ground" da cena) vira uma Image com 1 pixel por
## tile (v7 parte 2: cor MÉDIA do tile, via `MapRender` — o mesmo pré-render
## do mapa-múndi; as camadas irmãs, ex. "Objects", são misturadas por cima).
## Fica em cache por mapa, então trocar de mapa e voltar é grátis. Sem a
## imagem do atlas, cai nas cores por tipo (`classify_tile`: custom data
## "name" do tileset; sem custom data, tile com colisão = parede).
##
## Desempenho (mapa grande, ex. overworld 900 × 600): o pré-render é feito
## uma vez; a cada frame só o pedaço visível da imagem é desenhado
## (`draw_texture_rect_region`) e só os mobs dentro da moldura viram ponto.
##
## Desenho: player (seta na direção do movimento), inimigos (ponto do grupo
## "enemy", cor por rank), saídas (grupo "map_exit"), lojas, serviços e
## missões disponíveis (MapIcons; os demais NPCs não aparecem) e os
## marcadores de quest (QuestTarget; área translúcida nas caçadas, losango
## nos demais, ou seta presa na borda quando o alvo está fora da área
## visível). Quest focada = 1ª do tracker (maior).
##
## Modos (tecla N / L3, ação "toggle_minimap"): MINI (zoom fixo centrado no
## player) → BIG (mapa inteiro no centro da tela) → HIDDEN → MINI...
## (v7 parte 2: a tecla M passou para o mapa-múndi, `scenes/ui/world_map.*`.)
## No modo BIG a névoa do MapFog cobre o que ainda não foi visitado (como no
## mapa-múndi) e as saídas escondidas na névoa não aparecem.

enum Mode { MINI, BIG, HIDDEN }

const MINI_SIZE := Vector2(200, 200)
const MINI_PX_PER_TILE := 5.0
const BIG_SIZE := Vector2(760, 520)
const TARGET_REFRESH := 0.25

const C_BG := Color(0.05, 0.06, 0.08, 0.85)
const C_BORDER := Color(0.85, 0.78, 0.55, 0.95)
const C_PLAYER := Color(1, 1, 1)
const C_FOG := Color(0.06, 0.05, 0.04, 1.0)
const C_ENEMY := {
	"normal": Color(0.95, 0.25, 0.2),
	"elite": Color(0.85, 0.88, 0.95),
	"boss": Color(1.0, 0.75, 0.1),
}

## Cores do terreno por categoria (ver classify_tile).
const TILE_COLORS := {
	"grass": Color(0.27, 0.46, 0.22),
	"bush": Color(0.2, 0.38, 0.17),
	"dirt": Color(0.47, 0.37, 0.24),
	"road": Color(0.62, 0.6, 0.53),
	"floor": Color(0.36, 0.34, 0.31),
	"shallow_water": Color(0.32, 0.58, 0.82),
	"water": Color(0.14, 0.3, 0.66),
	"wall": Color(0.16, 0.14, 0.13),
	"house": Color(0.5, 0.33, 0.22),
	"tree": Color(0.1, 0.27, 0.1),
	"object": Color(0.42, 0.32, 0.22),
}

# Cache de imagens por mapa: chave -> {tex: ImageTexture, origin: Vector2i}
static var _cache: Dictionary = {}

var mode: int = Mode.MINI
## v8: retângulo do modo BIG (coordenadas da tela do HUD), calculado pelo
## HUD para não cobrir orbes, barra de magias, tracker etc. Vazio = o antigo
## BIG_SIZE centralizado.
var big_rect := Rect2()
var ground: TileMapLayer
var map_key: String = ""
var texture: ImageTexture
var _origin := Vector2i.ZERO        # célula do canto superior esquerdo da imagem
var _tile_size := Vector2(32, 32)
var _player: Node2D
var _facing := Vector2.DOWN
## QuestTarget.tracked_markers: [{quest_id, pos, color, focused, kind, …}]
var markers: Array = []
## Lojas, serviços e missões à vista (MapIcons.points).
var points: Array = []
var _refresh_t: float = 0.0
var _mini_offsets: Array = []
## Névoa do modo BIG (MapFog.fog_image), refeita quando algo é descoberto.
var _fog_tex: ImageTexture
var _fog_origin := Vector2i.ZERO
var _fog_size := Vector2i.ZERO
var _fog_dirty := true
var _fog_map := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	custom_minimum_size = MINI_SIZE
	_mini_offsets = [offset_left, offset_top, offset_right, offset_bottom]
	if EventBus.has_signal("map_changed"):
		EventBus.connect("map_changed", _on_map_changed)
	reload.call_deferred()
	MapFog.revealed.connect(func(_m: String) -> void: _fog_dirty = true)
	if EventBus.has_signal("game_loaded"):
		EventBus.connect("game_loaded", func() -> void: _fog_dirty = true)
	# Aceitar, abater, cumprir, entregar, carregar: atualiza no próximo quadro
	# (os spawners ainda vão registrar o abate neste).
	QuestLog.markers_changed.connect(func() -> void: _refresh_t = 0.0)

func _on_map_changed(_map_id: Variant = null) -> void:
	# O mapa novo entra na árvore no mesmo frame; espera ele montar.
	reload.call_deferred()

## (Re)carrega o fundo do mapa atual (usa o cache se já gerado).
func reload() -> void:
	_refresh_t = 0.0
	QuestTarget.prepare_index(get_tree())
	ground = QuestTarget.find_ground(get_tree())
	if ground == null or ground.tile_set == null:
		texture = null
		map_key = ""
		return
	_tile_size = Vector2(ground.tile_set.tile_size)
	map_key = QuestTarget.current_map_id(get_tree()) + "|" + str(ground.get_path())
	if not _cache.has(map_key):
		_cache[map_key] = MapRender.get_map(ground, map_key)
	var entry: Dictionary = _cache[map_key]
	texture = entry["tex"]
	_origin = entry["origin"]
	_fog_dirty = true
	queue_redraw()

static func clear_cache() -> void:
	_cache.clear()
	MapRender.clear_cache()

## Gera {tex, origin} com 1 px por tile a partir do chão + camadas irmãs
## (ver MapRender).
static func build_map_image(ground_layer: TileMapLayer) -> Dictionary:
	return MapRender.build(ground_layer)

## Categoria do tile: pelo custom data "name" (se o tileset tiver), senão
## pela colisão (sólido = parede).
static func classify_tile(td: TileData, ts: TileSet) -> String:
	var tile_name := ""
	if ts and ts.get_custom_data_layers_count() > 0 and ts.get_custom_data_layer_by_name("name") >= 0:
		tile_name = str(td.get_custom_data("name"))
	if not tile_name.is_empty() and tile_name != "<null>":
		return classify_name(tile_name)
	if ts and ts.get_physics_layers_count() > 0 and td.get_collision_polygons_count(0) > 0:
		return "wall"
	return "floor"

static func classify_name(n: String) -> String:
	if n.begins_with("deep_water"):
		return "water"
	if n.contains("water"):
		return "shallow_water"
	if n.begins_with("house_wall"):
		return "house"
	if n.contains("wall") or n == "door_closed":
		return "wall"
	if n.contains("tree") or n == "stump":
		return "tree"
	if n.begins_with("bush"):
		return "bush"
	if n in ["fountain"]:
		return "shallow_water"
	if n in ["statue", "crate", "chest"]:
		return "object"
	if n.begins_with("paving") or n.begins_with("wood") or n == "limestone" or n == "door_open":
		return "road"
	if n.begins_with("dirt"):
		return "dirt"
	if n.begins_with("grass"):
		return "grass"
	if n.contains("floor"):
		return "floor"
	if n == "torch":
		return ""
	return "floor"

# --- Modos -------------------------------------------------------------------

func cycle_mode() -> void:
	set_mode((mode + 1) % 3)

func set_mode(m: int) -> void:
	mode = m
	visible = mode != Mode.HIDDEN
	_fog_dirty = true  # load/partida nova trocam a névoa sem sinal
	if mode == Mode.BIG and big_rect.has_area():
		set_anchors_preset(Control.PRESET_TOP_LEFT)
		offset_left = big_rect.position.x
		offset_top = big_rect.position.y
		offset_right = big_rect.end.x
		offset_bottom = big_rect.end.y
	elif mode == Mode.BIG:
		set_anchors_preset(Control.PRESET_CENTER)
		offset_left = -BIG_SIZE.x / 2.0
		offset_right = BIG_SIZE.x / 2.0
		offset_top = -BIG_SIZE.y / 2.0
		offset_bottom = BIG_SIZE.y / 2.0
	else:
		set_anchors_preset(Control.PRESET_TOP_RIGHT)
		offset_left = _mini_offsets[0]
		offset_top = _mini_offsets[1]
		offset_right = _mini_offsets[2]
		offset_bottom = _mini_offsets[3]
	queue_redraw()

# --- Atualização -------------------------------------------------------------

func _process(delta: float) -> void:
	if not visible:
		return
	if ground == null or not is_instance_valid(ground) or not ground.is_inside_tree():
		reload()
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player:
		var v = _player.get("velocity")
		if v is Vector2 and (v as Vector2).length() > 1.0:
			_facing = (v as Vector2).normalized()
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = TARGET_REFRESH
		refresh_markers()
	queue_redraw()

## Recalcula os alvos das quests ativas (ordem do tracker).
func refresh_markers() -> void:
	var here := _player.global_position if _player else Vector2.ZERO
	markers = QuestTarget.tracked_markers(get_tree(), here)
	var map_id := QuestTarget.current_map_id(get_tree())
	if mode == Mode.MINI:
		points = MapIcons.points(get_tree(), map_id, false, here, (MINI_SIZE.x / 2.0 / MINI_PX_PER_TILE + 2.0) * _tile_size.x)
	elif mode == Mode.BIG:
		points = MapIcons.points(get_tree(), map_id, true)

## Pixels de tela por tile no modo atual.
func px_per_tile() -> float:
	if mode == Mode.BIG and texture:
		var ts := Vector2(texture.get_size())
		# Mundo inteiro na moldura, mesmo com menos de 1 pixel por célula.
		return maxf(0.05, minf((size.x - 16.0) / ts.x, (size.y - 16.0) / ts.y))
	return MINI_PX_PER_TILE

## Mundo -> coordenada na imagem (em tiles, fracionado).
func world_to_img(world: Vector2) -> Vector2:
	if ground == null or not is_instance_valid(ground):
		return world / _tile_size
	return ground.to_local(world) / _tile_size - Vector2(_origin)

## Mundo -> posição local do minimapa.
func world_to_map(world: Vector2) -> Vector2:
	var s := px_per_tile()
	return size / 2.0 + (world_to_img(world) - _view_center_img()) * s

func _view_center_img() -> Vector2:
	if mode == Mode.BIG and texture:
		return Vector2(texture.get_size()) / 2.0
	return world_to_img(_player.global_position) if _player else Vector2.ZERO

# --- Desenho ---------------------------------------------------------------

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, C_BG)
	var s := px_per_tile()
	var show_fog := mode == Mode.BIG and not DebugMode.reveal_map
	if texture:
		# Só o pedaço da imagem que cabe na moldura (mapa grande).
		var top_left := size / 2.0 - _view_center_img() * s
		var full := Rect2(top_left, Vector2(texture.get_size()) * s)
		var vis := full.intersection(r)
		if vis.size.x > 0.0 and vis.size.y > 0.0:
			var src := Rect2((vis.position - top_left) / s, vis.size / s)
			draw_texture_rect_region(texture, vis, src)
		if show_fog:
			_update_fog()
			if _fog_tex:
				var fog_tl := top_left + Vector2(_fog_origin - _origin) * s
				draw_texture_rect(_fog_tex, Rect2(fog_tl, Vector2(_fog_size) * MapFog.CELL * s), false, C_FOG)
	# Áreas de caça sob os pontos; a acompanhada por cima.
	for i in range(markers.size() - 1, -1, -1):
		if markers[i].has("radius"):
			QuestTarget.draw_area(self, world_to_map(markers[i]["pos"]), area_px(markers[i]), markers[i])
	var dot := 2.5 if mode == Mode.MINI else 3.5
	var fog_map := QuestTarget.current_map_id(get_tree()) if show_fog else ""
	for ex in get_tree().get_nodes_in_group("map_exit"):
		if ex is Node2D:
			if not fog_map.is_empty() and not MapFog.is_revealed(fog_map, Vector2i((ex.global_position / _tile_size).floor())):
				continue
			var p := world_to_map(ex.global_position)
			if r.grow(12).has_point(p):
				MapIcons.draw(self, MapIcons.exit_kind(), p)
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node2D):
			continue
		var p := world_to_map(e.global_position)
		if not r.grow(4).has_point(p):
			continue
		if not fog_map.is_empty() and not MapFog.is_revealed(fog_map, Vector2i((e.global_position / _tile_size).floor())):
			continue
		var rank := String(MobDB.get_mob(str(e.get("enemy_id"))).get("rank", "normal"))
		var col: Color = C_ENEMY.get(rank, C_ENEMY["normal"])
		var rad := dot * (1.6 if rank == "boss" else (1.25 if rank == "elite" else 1.0))
		draw_circle(p, rad, col)
		if rank != "normal":
			draw_arc(p, rad + 1.0, 0, TAU, 12, Color(0, 0, 0, 0.8), 1.0)
	_draw_points()
	_draw_player()
	# Marcadores: os não-focados primeiro, focado por cima.
	for m in markers:
		if not m["focused"]:
			_draw_marker(m)
	for m in markers:
		if m["focused"]:
			_draw_marker(m)
	_draw_pin()
	_draw_texts()
	# Moldura de madeira do tema do HUD (assets/ui/medieval_hud_theme.tres);
	# sem tema, a borda simples de antes.
	if has_theme_stylebox("frame", "Minimap"):
		draw_style_box(get_theme_stylebox("frame", "Minimap"), r.grow(4))
	else:
		draw_rect(r, C_BORDER, false, 2.0)

## De perto, um ícone por loja, serviço ou missão; no mapa inteiro, os lugares
## com os selos deles.
func _draw_points() -> void:
	var busy := MapIcons.targets_of(markers)
	if mode == Mode.MINI:
		for point: Dictionary in points:
			MapIcons.draw_point(self, MapIcons.without_quest(point, busy), world_to_map(point.pos))
		return
	var places := MapIcons.known_places(QuestTarget.current_map_id(get_tree()))
	var sum := MapIcons.overview(points, places)
	for i in places.size():
		var at := world_to_map(places[i].cell * _tile_size)
		MapIcons.draw(self, places[i].kind, at)
		MapIcons.draw_badges(self, sum.places[i].filter(func(k: String) -> bool: return k != "coach"), at + Vector2(0, 19))
	for point: Dictionary in sum.loose:
		if point.kind in MapIcons.BADGES or not point.quest.is_empty():
			MapIcons.draw_point(self, MapIcons.without_quest(point, busy), world_to_map(point.pos))

## Refaz a textura da névoa (só no modo BIG, quando algo mudou).
func _update_fog() -> void:
	var map_id := QuestTarget.current_map_id(get_tree())
	if not _fog_dirty and map_id == _fog_map and _fog_tex != null:
		return
	_fog_dirty = false
	_fog_map = map_id
	if texture == null or map_id.is_empty():
		_fog_tex = null
		return
	var f: Dictionary = MapFog.fog_image(map_id, _origin, texture.get_size())
	var img: Image = f["image"]
	_fog_tex = ImageTexture.create_from_image(img)
	_fog_origin = f["origin_cells"]
	_fog_size = img.get_size()

func _draw_player() -> void:
	if _player == null:
		return
	var c := world_to_map(_player.global_position)
	var f := _facing
	var side := Vector2(-f.y, f.x)
	var k := 6.0 if mode == Mode.MINI else 8.0
	var pts := PackedVector2Array([c + f * k, c - f * k * 0.6 + side * k * 0.6, c - f * k * 0.3, c - f * k * 0.6 - side * k * 0.6])
	draw_colored_polygon(pts, C_PLAYER)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(0, 0, 0, 0.9), 1.0)

## Raio da área em pixels do minimapa (no mapa inteiro, nunca minúsculo).
func area_px(m: Dictionary) -> float:
	return maxf(9.0, float(m["radius"]) * px_per_tile())

func _inner_rect() -> Rect2:
	return Rect2(Vector2.ZERO, size).grow(-8.0)

## O alvo está fora da vista? Áreas: quando nem a borda entra na moldura.
func is_offscreen(m: Dictionary) -> bool:
	var p := world_to_map(m["pos"])
	if _inner_rect().has_point(p):
		return false
	var inside := p.clamp(_inner_rect().position, _inner_rect().end)
	return not m.has("radius") or p.distance_to(inside) > area_px(m) - 12.0

func _draw_marker(m: Dictionary) -> void:
	var p := world_to_map(m["pos"])
	if is_offscreen(m):
		QuestTarget.draw_arrow(self, _inner_rect(), p, m)
		return
	if m.has("radius"):
		return  # já desenhada como área
	var focused: bool = m["focused"]
	MapIcons.draw(self, "active", p, 1.0, m["color"])

## O marcador que o jogador pôs no mapa-múndi (MapPin).
func _draw_pin() -> void:
	if not MapPin.is_on(QuestTarget.current_map_id(get_tree())):
		return
	var p := world_to_map(MapPin.world_pos(_tile_size))
	if _inner_rect().has_point(p):
		MapPin.draw(self, p)
	else:
		MapPin.draw_away(self, _inner_rect(), p)

## Pequeno: só o aviso de reposição da missão acompanhada, no rodapé.
## Grande: nome do alvo e progresso junto de cada área.
func _draw_texts() -> void:
	var font := get_theme_default_font()
	var used: Array[Rect2] = []
	for m in markers:
		if mode == Mode.BIG:
			if not is_offscreen(m):
				var r := area_px(m) + 5.0 * int(m["stack"]) if m.has("radius") else 7.0
				var p := world_to_map(m["pos"])
				QuestTarget.draw_label(self, font, _inner_rect(), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), m, QuestTarget.LABEL_FONT, used)
		elif m["focused"] and not String(m["notice"]).is_empty():
			var txt := String(m["notice"])
			var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, QuestTarget.LABEL_FONT).x
			var box := Rect2((size.x - w) / 2.0 - 6.0, size.y - 30.0, w + 12.0, 23.0)
			draw_rect(box, Color(0.05, 0.04, 0.03, 0.82))
			draw_string(font, box.position + Vector2(6.0, 17.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, QuestTarget.LABEL_FONT, Color(m["color"]).lightened(0.35))

## Posição (local do minimapa) do marcador da quest, ou null. Para testes.
func marker_for(quest_id: String) -> Variant:
	for m in markers:
		if m["quest_id"] == quest_id:
			return m
	return null
