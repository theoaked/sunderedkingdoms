extends Node2D
## Papel de uma criatura num grupo de três: quem protege, quem atira e quem
## cura. Nó filho do Enemy, posto pelo EnemySpawner; os trios saem de `plan`,
## que olha os pontos do mapa e dá sempre o mesmo resultado.
##
##  - guard    (escudo azul)   os companheiros a GUARD_RANGE células levam
##                             GUARD_CUT a menos de dano; ele não se protege;
##  - shooter  (seta laranja)  ataca de longe, com menos vida;
##  - support  (cruz verde)    prepara um canto: cura o mais ferido ou, com
##                             todos inteiros, fortalece. Atordoar interrompe.
##
## Por isso a ordem importa: sem o suporte ninguém volta, sem o escudo todos
## caem mais rápido.

const Tether := preload("res://scripts/vfx/tether.gd")

const REACH := 11
const GUARD_RANGE := 4
const GUARD_CUT := 0.45
const HP := {"guard": 1.3, "shooter": 0.8, "support": 0.75}
const SONG_EVERY := 6.0
const SONG_TIME := 1.6
const SONG_RANGE := 6
const HEAL := 0.25
const RALLY := 1.3
const RALLY_TIME := 6.0
const COLORS := {"guard": Color(0.4, 0.68, 1.0), "shooter": Color(1.0, 0.62, 0.2), "support": Color(0.45, 0.95, 0.5)}
## Papéis que cada espécie sabe fazer, do preferido ao aceitável.
const CAN := {
	"spider": ["shooter", "support"], "wolf": ["support", "guard"], "bat": ["support", "shooter"],
	"blighted_treant": ["guard", "support"], "goblin": ["support", "guard"], "goblin_archer": ["shooter"],
	"orc": ["guard", "support"], "troll": ["guard"], "skeleton": ["guard", "shooter"], "bandit": ["shooter", "guard"],
	"plains_goblin": ["support", "shooter"], "plains_wolf": ["support", "guard"], "slime": ["support", "guard"],
	"mummy": ["guard", "support"], "sand_skeleton": ["shooter", "guard"], "sand_spider": ["shooter", "support"],
	"giant_scorpion": ["guard", "shooter"], "jackal": ["support", "guard"], "frost_skeleton": ["guard", "shooter"],
	"frost_wraith": ["shooter", "support"], "ice_slime": ["support", "guard"], "snow_wolf": ["support", "guard"],
	"frost_spider": ["shooter", "support"], "ice_troll": ["guard"], "yeti": ["guard"], "magma_golem": ["guard"],
	"lava_slime": ["support", "shooter"], "hellhound": ["support", "guard"], "ember_bat": ["shooter", "support"],
	"void_horror": ["shooter"], "ash_skeleton": ["guard", "shooter"], "ash_troll": ["guard"],
	"tribal_warrior": ["guard", "shooter"], "tribal_shaman": ["support", "shooter"],
	"nomad_raider": ["shooter", "support"], "desert_orc": ["guard", "support"], "orc_shaman": ["support", "shooter"],
}
## Tiro de quem não atirava: pelo elemento da espécie.
const SHOTS := {
	"": {"projectile_speed": 230.0, "projectile_range": 250.0, "color": [0.95, 0.85, 0.6], "fx": "enemy_arrow"},
	"fire": {"projectile_speed": 220.0, "projectile_range": 250.0, "color": [1.0, 0.5, 0.15], "fx": "fire_bolt"},
	"ice": {"projectile_speed": 220.0, "projectile_range": 250.0, "color": [0.6, 0.93, 1.0], "fx": "ice_lance"},
	"shadow": {"projectile_speed": 220.0, "projectile_range": 250.0, "color": [0.7, 0.35, 0.95], "fx": "dark_bolt"},
}
const SHOT_REACH := 180.0

var role := ""
var team := ""
var _enemy: Enemy
var _song := 0.0
var _wait := 3.0
var _tick := 0.0
var _t := 0.0

## Reparte os pontos do mapa em trios. Masmorras inteiras; no mundo aberto,
## só os acampamentos. Passando de três trios, um sim, um não: nem toda luta é
## de grupo.
static func plan(map: Node, map_id: String, dungeon: bool) -> void:
	var free: Array[EnemySpawner] = []
	for sp: Node in map.find_children("*", "EnemySpawner", true, false):
		if not CAN.has(sp.mob_id) or not sp.role.is_empty():
			continue
		if dungeon or String(sp.get_meta("mob_pool", "")).ends_with("_tribe"):
			free.append(sp)
	free.sort_custom(func(a: EnemySpawner, b: EnemySpawner) -> bool:
		return a.position.y < b.position.y or (a.position.y == b.position.y and a.position.x < b.position.x))
	var trios: Array[Dictionary] = []
	while free.size() >= 3:
		var first: EnemySpawner = free.pop_front()
		var here := Grid.world_to_cell(first.position)
		var near := free.filter(func(s: EnemySpawner) -> bool:
			return Grid.cell_distance(Grid.world_to_cell(s.position), here) <= REACH)
		near.sort_custom(func(a: EnemySpawner, b: EnemySpawner) -> bool:
			return a.position.distance_squared_to(first.position) < b.position.distance_squared_to(first.position))
		var found := _trio(first, near)
		if found.is_empty():
			continue
		trios.append(found)
		for who: EnemySpawner in found:
			free.erase(who)
	for i in trios.size():
		if not dungeon or trios.size() <= 3 or i % 2 == 0:
			for who: EnemySpawner in trios[i]:
				who.role = trios[i][who]
				who.team = "%s#%d" % [map_id, i]

## {ponto: papel} com os três papéis, ou vazio.
static func _trio(first: EnemySpawner, near: Array) -> Dictionary:
	for i in near.size():
		for j in range(i + 1, near.size()):
			var three := [first, near[i], near[j]]
			for order in [["guard", "shooter", "support"], ["guard", "support", "shooter"], ["shooter", "guard", "support"],
					["shooter", "support", "guard"], ["support", "guard", "shooter"], ["support", "shooter", "guard"]]:
				if range(3).all(func(k: int) -> bool: return order[k] in CAN[three[k].mob_id]):
					return {three[0]: order[0], three[1]: order[1], three[2]: order[2]}
	return {}

static func of(who: Node) -> Node2D:
	return who.get_node_or_null("Squad") if is_instance_valid(who) else null

func _ready() -> void:
	_enemy = get_parent()
	z_index = 4
	set_physics_process(false)
	if not _enemy.is_node_ready():
		await _enemy.ready
	set_physics_process(true)
	var life := _enemy.stats
	life.max_hp = maxi(1, roundi(life.max_hp * float(HP[role])))
	life.hp = life.max_hp
	if role == "shooter":
		_enemy.take_bow(SHOTS.get(String(MobDB.get_mob(_enemy.enemy_id).get("element", "")), SHOTS[""]), SHOT_REACH)
	_wait = randf_range(2.0, 4.0)

func mates(cells: int) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e: Node in get_tree().get_nodes_in_group("enemy"):
		var other := of(e)
		if other and e != _enemy and other.team == team and Grid.cell_distance(Grid.cell_of(e), Grid.cell_of(_enemy)) <= cells:
			out.append(e)
	return out

func _physics_process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _enemy._dying:
		visible = false
		set_physics_process(false)
		return
	if role == "guard":
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.2
		var safe := mates(GUARD_RANGE).any(func(e: Enemy) -> bool: return of(e).role == "guard")
		_enemy.stats.set_state_modifiers({"damage_reduction_pct": GUARD_CUT} if safe else {})
	if role == "support":
		_sing(delta)

func _sing(delta: float) -> void:
	if _enemy.is_stunned():
		_song = 0.0
		_wait = SONG_EVERY
		return
	if _song > 0.0:
		_song -= delta
		if _song <= 0.0:
			_wait = SONG_EVERY
			_bless()
		return
	_wait -= delta
	if _wait <= 0.0 and _enemy._engaged and not mates(SONG_RANGE).is_empty():
		_song = SONG_TIME

func is_singing() -> bool:
	return _song > 0.0

func _bless() -> void:
	var worst: Enemy = null
	for mate in mates(SONG_RANGE):
		if worst == null or mate.stats.hp * worst.stats.max_hp < worst.stats.hp * mate.stats.max_hp:
			worst = mate
	if worst == null:
		return
	var line := Tether.new()
	line.from = _enemy
	line.to = worst
	line.ink = COLORS.support
	_enemy.get_parent().add_child(line)
	if worst.stats.hp < worst.stats.max_hp:
		worst.stats.heal(maxi(1, roundi(worst.stats.max_hp * HEAL)))
		VFX.spawn("heal_glow", worst.global_position, {"target": worst})
	else:
		worst.rally(RALLY, RALLY_TIME)

func _draw() -> void:
	var c: Color = COLORS[role]
	var dark := Color(0.05, 0.04, 0.09, 0.9)
	# Anel aos pés e brasão acima da cabeça: a forma diz o papel.
	draw_set_transform(Vector2(0, 11), 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 24, Color(c, 0.75), 2.0)
	if role == "guard":
		draw_arc(Vector2.ZERO, 18.0 + sin(_t * 3.0), 0.0, TAU, 28, Color(c, 0.35), 1.5)
	elif is_singing():
		draw_arc(Vector2.ZERO, 14.0 + 26.0 * (1.0 - _song / SONG_TIME), 0.0, TAU, 32, Color(c, 0.8), 2.5)
	draw_set_transform(Vector2(17, -17 + roundf(sin(_t * 2.0))))
	match role:
		"guard":
			draw_colored_polygon(PackedVector2Array([Vector2(-6, -7), Vector2(6, -7), Vector2(6, 1), Vector2(0, 8), Vector2(-6, 1)]), dark)
			draw_colored_polygon(PackedVector2Array([Vector2(-4, -5), Vector2(4, -5), Vector2(4, 0), Vector2(0, 5), Vector2(-4, 0)]), c)
		"shooter":
			draw_line(Vector2(-6, 6), Vector2(5, -5), dark, 5.0)
			draw_colored_polygon(PackedVector2Array([Vector2(8, -8), Vector2(-2, -7), Vector2(7, 2)]), dark)
			draw_line(Vector2(-5, 5), Vector2(4, -4), c, 2.0)
			draw_colored_polygon(PackedVector2Array([Vector2(7, -7), Vector2(0, -6), Vector2(6, 0)]), c)
		"support":
			draw_rect(Rect2(-3.5, -7, 7, 14), dark)
			draw_rect(Rect2(-7, -3.5, 14, 7), dark)
			draw_rect(Rect2(-1.5, -5, 3, 10), c)
			draw_rect(Rect2(-5, -1.5, 10, 3), c)
	draw_set_transform(Vector2.ZERO)
