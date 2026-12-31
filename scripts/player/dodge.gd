extends Node2D
## Esquiva de todo personagem (ação `dodge`): rolamento curto, invencível
## enquanto dura. Nó filho "Dodge" do player.
##
##  - A recarga é curta, para um erro não custar o golpe seguinte. Quem limita
##    é o vigor: sem os `COST` ainda se esquiva, mas a recarga é `TIRED`.
##  - Esquivar durante a preparação de um golpe leve faz ele errar, mesmo cedo.
##  - ESQUIVA PERFEITA: sair no fim do aviso (`PERFECT` s) não gasta vigor nem
##    recarga e deixa o próximo golpe direto mais forte por `BONUS_TIME` s.
##  - Talentos (Stats.get_mod): `dodge_tiles` (rola mais longe),
##    `after_dodge_speed_pct` e `after_dodge_guard_pct` (por `AFTER` s),
##    `perfect_dodge_pct` (soma ao `BONUS`) e `dodge_cost_pct` (vigor).

const Warnings := preload("res://scripts/combat/ground_warnings.gd")
const TILES := 2
const SPEED := 10.0
const COOLDOWN := 1.0
const TIRED := 3.0
const COST := 12.0
## Igual à duração do rolamento: o golpe cai enquanto se está invencível.
const PERFECT := TILES / SPEED
const BONUS := 0.5
const BONUS_TIME := 2.5
const AFTER := 1.5
## Pausa curta que marca a esquiva perfeita (s reais e ritmo).
const FREEZE := 0.08
const FREEZE_SCALE := 0.1
const GOLD := Color(1.0, 0.86, 0.45)

## Dica dada uma vez por personagem, no primeiro golpe pesado.
const HINT_FLAG := "dica_esquiva"

signal dodged(perfect: bool)

var _player: Node2D
var _stats: Stats
var _cooldown := 0.0
var _bonus := 0.0
## Quadro em que o bônus foi gasto: um golpe em área vale para todos os alvos.
var _spent_at := -1
var _unpaused_at := -1

## A janela do bônus está aberta (ver pierce.gd).
static func ready(who: Node) -> bool:
	var me := of(who)
	return me != null and me._bonus > 0.0

static func of(who: Node) -> Node2D:
	return who.get_node_or_null("Dodge") if is_instance_valid(who) else null

func _ready() -> void:
	_player = get_parent()
	_stats = _player.get_node("Stats")
	_stats.died.connect(reset)
	z_index = 1

func cooldown_left() -> float:
	return _cooldown

func bonus_left() -> float:
	return _bonus

func reset() -> void:
	_cooldown = 0.0
	_bonus = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if _bonus > 0.0:
		_bonus = maxf(0.0, _bonus - delta)
		queue_redraw()

## O Espaço ou o B que fechou um painel não pode virar esquiva.
func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED:
		_unpaused_at = Engine.get_process_frames()

func start() -> bool:
	if _cooldown > 0.0 or _stats.is_dead or _unpaused_at == Engine.get_process_frames():
		return false
	var left := threat()
	if not _roll():
		return false
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy.get("swing") != null:
			enemy.swing.shake(_player)
	var full: float = COST * _stats.cost_multiplier() * (1.0 + _stats.get_mod("dodge_cost_pct"))
	var cost := minf(_stats.stamina, full)
	var perfect := left <= PERFECT
	if perfect:
		_reward()
	else:
		_cooldown = COOLDOWN if cost >= full else TIRED
		if cost > 0.0:
			_stats.spend_stamina(cost)
	var after := {"move_speed_pct": _stats.get_mod("after_dodge_speed_pct"), "damage_reduction_pct": _stats.get_mod("after_dodge_guard_pct")}
	if after.values().any(func(v: float) -> bool: return v > 0.0):
		_stats.add_timed_modifier(after, AFTER)
		VFX.spawn("wind_step_aura", _player.global_position, {"target": _player, "duration": AFTER, "mods": after})
	GameAudio.play_fx("dodge", -4)
	dodged.emit(perfect)
	return true

## Segundos até o próximo golpe anunciado contra o jogador. INF = nenhum.
func threat() -> float:
	var left: float = Warnings.time_left(get_tree(), Grid.world_to_cell(_player.global_position))
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy.get("swing") != null:
			left = minf(left, enemy.swing.light_left(_player))
	return left

## Para onde se anda. Parado: para longe de quem está à frente, ou para o
## cursor no modo de andar com o mouse. Se não couber, tenta os outros lados:
## quem anda contra o inimigo sai de lado, em vez de ficar parado.
func _roll() -> bool:
	var wanted: Vector2i = _player.get_input_dir()
	var away := Grid.move_dir(-_player.get_aim_direction())
	var tries: Array[Vector2i] = [away, Vector2i(away.y, away.x), -Vector2i(away.y, away.x), -away]
	if _player._mouse_walks():
		tries.push_front(Grid.move_dir(_player.mouse_world_position() - _player.global_position))
	if wanted != Vector2i.ZERO:
		tries = [wanted, Vector2i(wanted.y, wanted.x), -Vector2i(wanted.y, wanted.x), -wanted]
	for dir in tries:
		if dir != Vector2i.ZERO and _player.start_dash(TILES + int(_stats.get_mod("dodge_tiles")), SPEED, true, dir):
			return true
	return false

func _reward() -> void:
	_bonus = BONUS_TIME
	_player.get_node("SpellCaster").refresh_after_perfect()
	VFX.spawn("perfect_dodge", _player.global_position, {"target": _player})
	GameAudio.play_fx("perfect", -1)
	queue_redraw()
	if GameOptions.impact and is_equal_approx(Engine.time_scale, 1.0):
		Engine.time_scale = FREEZE_SCALE
		await get_tree().create_timer(FREEZE, true, false, true).timeout
		Engine.time_scale = 1.0

static func teach() -> void:
	if not GameState.get_flag(HINT_FLAG, false):
		GameState.set_flag(HINT_FLAG, true)
		EventBus.toast_requested.emit(Lang.t("Saia da área marcada antes do golpe ou role com %s.") % InputHints.hint("dodge"))

## Dano do golpe direto de `who`, já com o bônus da esquiva perfeita.
static func boost(who: Node, damage: int) -> int:
	var me := of(who)
	if me == null:
		return damage
	var frame := Engine.get_physics_frames()
	if me._bonus > 0.0:
		me._bonus = 0.0
		me._spent_at = frame
		me.queue_redraw()
	return roundi(damage * (1.0 + BONUS + me._stats.get_mod("perfect_dodge_pct"))) if me._spent_at == frame else damage

## Arco dourado aos pés: encolhe com o tempo do bônus.
func _draw() -> void:
	if _bonus > 0.0:
		draw_set_transform(Vector2(0, 11), 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 17.0, -PI / 2, -PI / 2 + TAU * _bonus / BONUS_TIME, 32, GOLD, 3.0)
