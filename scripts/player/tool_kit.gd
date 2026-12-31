extends Node2D
## O que as ferramentas fazem no corpo do jogador (nó filho "ToolKit"): a
## travessia do gancho, a passagem pela fenda, o calor da lava e o rastro de
## fogo das botas. As ferramentas em si estão em scripts/world/tools.gd.

const Tools := preload("res://scripts/world/tools.gd")
const Trail := preload("res://scripts/world/ash_trail.gd")
const FLY_SPEED := 620.0
## Segundos na lava antes de queimar, e o dano por segundo depois (% da vida).
const LAVA_TIME := 5.0
const LAVA_BURN := 0.08
const ROPE := Color("c9a56a")

var _player: Node2D
var _stats: Stats
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _fly := 0.0
var _heat := 0.0
var _burn := 0.0
var _last := Vector2i.ZERO

func _ready() -> void:
	_player = get_parent()
	_stats = _player.get_node("Stats")
	_stats.died.connect(_stop)
	z_index = 1

func is_flying() -> bool:
	return _fly > 0.0

func heat() -> float:
	return _heat

## Voa pela corda até o outro mourão.
func swing_across(post: Node2D) -> void:
	if is_flying() or _stats.is_dead or _player.riding.is_mounted():
		return
	var goal := Grid.nearest_free(post.at, _player, 2)
	_from = _player.global_position
	_to = Grid.cell_to_world(goal)
	_fly = _from.distance_to(_to) / FLY_SPEED
	_player.set_physics_process(false)
	Grid.release_all(_player)
	_stats.invulnerable = true
	GameAudio.play_fx("dodge", -2)

## Passa para a outra ponta da fenda.
func slip_through(crack: Node2D) -> void:
	if _stats.is_dead:
		return
	VFX.spawn("dash_dust", _player.global_position, {"dir": Vector2(crack._wall)})
	_player.global_position = Grid.cell_to_world(Grid.nearest_free(crack.at, _player, 2))
	_player.grid_sync()
	VFX.spawn("dash_dust", _player.global_position, {"dir": -Vector2(crack._wall)})
	GameAudio.play_fx("dodge", -4)

func _stop() -> void:
	if is_flying():
		_land()
	_heat = 0.0

func _land() -> void:
	_fly = 0.0
	_player.global_position = _to
	_player.set_physics_process(true)
	_player.grid_sync()
	_stats.invulnerable = false
	queue_redraw()

func _physics_process(delta: float) -> void:
	if is_flying():
		_player.global_position = _player.global_position.move_toward(_to, FLY_SPEED * delta)
		queue_redraw()
		if _player.global_position.is_equal_approx(_to):
			_land()
		return
	var cell: Vector2i = _player.get_cell()
	if cell != _last:
		if _player.is_dashing() and Tools.has("boots"):
			Trail.leave(_player, _last)
		_last = cell
	_tick_lava(delta, cell)

func _tick_lava(delta: float, cell: Vector2i) -> void:
	var before := _heat
	if Grid.is_lava(cell) and not _stats.is_dead:
		if _heat <= 0.0:
			EventBus.toast_requested.emit(Lang.t("As botas aguentam %d s na lava.") % int(LAVA_TIME))
		_heat += delta
	else:
		_heat = maxf(0.0, _heat - delta * 3.0)
		_burn = 0.0
	if _heat > LAVA_TIME:
		_burn += delta
		if _burn >= 1.0:
			_burn -= 1.0
			_stats.take_damage(maxi(1, roundi(_stats.max_hp * LAVA_BURN)), null, false, "fire")
	if before > 0.0 or _heat > 0.0:
		queue_redraw()

func _draw() -> void:
	if is_flying():
		draw_line(Vector2(0, -8), to_local(_to) + Vector2(0, -6), Color("3a2415"), 4.0)
		draw_line(Vector2(0, -8), to_local(_to) + Vector2(0, -6), ROPE, 2.0)
	elif _heat > 0.0:
		# O anel se fecha: quanto resta antes de queimar.
		var left := clampf(1.0 - _heat / LAVA_TIME, 0.0, 1.0)
		draw_arc(Vector2(0, 8), 15.0, -PI / 2.0, -PI / 2.0 + TAU, 28, Color(0, 0, 0, 0.5), 4.0)
		draw_arc(Vector2(0, 8), 15.0, -PI / 2.0, -PI / 2.0 + TAU * left, 28, Color(1.0, 0.35 + 0.5 * left, 0.2), 3.0)
