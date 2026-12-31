class_name Recall
extends Node
## Retorno à residência: habilidade de todo personagem, sem classe, custo nem
## slot da barra (ação `recall`). Filho do jogador, com o nome "Recall".
##
## A residência é a taverna escolhida com quem cuida dela (`Housing.residence`,
## scripts/world/inn.gd). O jogador concentra por CHANNEL segundos, parado, e
## chega à porta dela, de qualquer mapa. Andar, apanhar, atacar ou conjurar
## interrompe sem gastar a recarga, que só começa na chegada
## (`Housing.recall_left`, vai no save).

const CHANNEL := 5.0
const COOLDOWN := 600.0
## Quanto o corpo pode balançar sem contar como passo (px).
const SLACK := 6.0
const Portal := preload("res://scripts/abilities/portal.gd")

## Segundos que faltam da concentração (0 = parado).
var channel_left := 0.0
var _from := Vector2.ZERO
var _ring: Ring

static func of(who: Node) -> Recall:
	return who.get_node_or_null("Recall") as Recall if who else null

func _ready() -> void:
	var player := get_parent()
	player.stats.damaged.connect(func(_amount: int, _source: Node) -> void: cancel(Lang.t("Você foi atingido e perdeu a concentração.")))
	player.stats.died.connect(cancel)
	EventBus.spell_cast.connect(func(_id: String, caster: Node) -> void:
		if caster == player:
			cancel())
	EventBus.map_changed.connect(func(_id: String) -> void: cancel())
	EventBus.game_loaded.connect(cancel)

func is_channeling() -> bool:
	return channel_left > 0.0

func toggle() -> void:
	if is_channeling():
		cancel()
	else:
		start()

## Por que não dá para voltar agora ("" = pode).
func refusal() -> String:
	var player := get_parent()
	if Housing.residence.is_empty():
		return Lang.t("Você ainda não tem residência. Fale com quem cuida da taverna de uma vila ou cidade.")
	if player.stats.is_dead or player.is_dashing():
		return Lang.t("Agora não dá.")
	if Housing.recall_left > 0.0:
		return Lang.t("O retorno estará pronto em %s.") % time_text(Housing.recall_left)
	if Bed.in_danger(get_tree()):
		return Lang.t("Há inimigos por perto. Não dá para se concentrar.")
	return ""

func start() -> bool:
	var why := refusal()
	if not why.is_empty():
		EventBus.toast_requested.emit(why)
		return false
	channel_left = CHANNEL
	_from = get_parent().global_position
	_ring = Ring.new()
	_ring.recall = self
	get_parent().add_child(_ring)
	GameAudio.play_fx("recall", -3.0)
	return true

func cancel(why := "") -> void:
	if not is_channeling():
		return
	_stop()
	if not why.is_empty():
		EventBus.toast_requested.emit(why)

func _stop() -> void:
	channel_left = 0.0
	if is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null

func _process(delta: float) -> void:
	Housing.recall_left = maxf(0.0, Housing.recall_left - delta)
	if not is_channeling():
		return
	var player := get_parent() as Node2D
	if player.is_moving() or player.global_position.distance_to(_from) > SLACK:
		cancel()
		return
	channel_left -= delta
	if channel_left <= 0.0:
		_stop()
		go()

## Vai para a porta da taverna escolhida e começa a recarga.
func go() -> void:
	var player := get_parent() as Node2D
	var place := Housing.residence
	var cell := Housing.doorstep(place)
	Portal.U.spawn_fx("portal_open", player.global_position)
	Portal.go_to_map(player, Portal.OVERWORLD, func() -> void:
		Portal.place_player(player, cell)
		Housing.recall_left = COOLDOWN
		GameAudio.play_fx("portal", -4.0)
		EventBus.toast_requested.emit(Lang.t("Você está em casa: %s") % Travel.stop_name(place)))

## "9 min" ou "40 s".
static func time_text(seconds: float) -> String:
	return "%d min" % ceili(seconds / 60.0) if seconds > 60.0 else "%d s" % ceili(seconds)

## Círculo no chão que se fecha com a concentração.
class Ring extends Node2D:
	const GOLD := Color(1.0, 0.82, 0.42)
	const SQUASH := Vector2(1.0, 0.62)
	const RADIUS := 26.0
	var recall: Recall
	var _t := 0.0

	func _ready() -> void:
		show_behind_parent = true
		position = Vector2(0, 8)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var done := clampf(1.0 - recall.channel_left / CHANNEL, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, SQUASH)
		draw_circle(Vector2.ZERO, RADIUS, Color(GOLD, 0.08 + 0.16 * done))
		draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 40, Color(0.1, 0.06, 0.02, 0.6), 4.0)
		draw_arc(Vector2.ZERO, RADIUS, -PI / 2.0, -PI / 2.0 + TAU * done, 40, GOLD, 2.5)
		for i in 6:
			var u := Vector2.from_angle(TAU * i / 6.0 + _t * 0.8)
			var side := u.orthogonal() * 3.0
			draw_polyline(PackedVector2Array([u * 15.0 + side, u * 20.0, u * 15.0 - side]), Color(GOLD, 0.35 + 0.5 * done), 1.5)
		draw_set_transform(Vector2.ZERO)
		for i in 10:
			var k := fposmod(_t * 0.55 + i * 0.618, 1.0)
			var at := Vector2.from_angle(i * 2.4) * RADIUS * 0.8 * SQUASH + Vector2(0, -44.0 * k)
			draw_rect(Rect2(at, Vector2(2, 2)), Color(GOLD.lightened(0.3), sin(k * PI) * (0.4 + 0.6 * done)))
