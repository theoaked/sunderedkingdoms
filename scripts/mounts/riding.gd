class_name Riding
extends Node
## Montar e desmontar. Filho do jogador, com o nome "Riding".
##
## Montado o jogador só anda, conversa e bebe poções: ataque padrão e magias
## são recusados. Qualquer dano desmonta na hora e assusta o animal por
## CALM_TIME segundos. Montar desfaz a transformação em curso.

signal toggled(mounted: bool)

const CALM_TIME := 3.0
const REMIND_TIME := 1.6
const Transmutation := preload("res://scripts/abilities/transmutation.gd")

var mount_id := ""
var _startled := 0.0
var _reminded := 0.0
var _rooms: Array[Rect2i] = []
var _rooms_of: Node

static func of(who: Node) -> Riding:
	return who.get_node_or_null("Riding") as Riding if who else null

## Montado agora? Quem ataca ou conjura pergunta aqui.
static func blocks(who: Node) -> bool:
	var riding := of(who)
	if riding == null or not riding.is_mounted():
		return false
	riding.remind()
	return true

func _ready() -> void:
	var player := get_parent()
	player.stats.damaged.connect(func(_amount: int, _source: Node) -> void: _on_hit())
	player.stats.died.connect(dismount)
	player.stepped.connect(func(_cell: Vector2i) -> void: _check_place())
	EventBus.map_changed.connect(func(_id: String) -> void: _check_place())
	Mounts.changed.connect(_on_mounts_changed)

func _process(delta: float) -> void:
	_startled = maxf(0.0, _startled - delta)
	_reminded = maxf(0.0, _reminded - delta)

func is_mounted() -> bool:
	return not mount_id.is_empty()

func bonus() -> float:
	return Mounts.speed(mount_id) if is_mounted() else 0.0

func calm_left() -> float:
	return _startled

func toggle() -> void:
	if is_mounted():
		dismount()
	else:
		call_mount()

## Por que não dá para montar agora ("" = pode).
func refusal() -> String:
	var player := get_parent()
	if Mounts.active.is_empty():
		return Lang.t("Você ainda não tem montaria. Procure um haras.")
	if player.stats.is_dead or player.is_dashing():
		return Lang.t("Agora não dá.")
	var map := WorldManager.get_current_map() as GameMap
	if map and map.is_dungeon:
		return Lang.t("Nenhuma montaria entra em masmorra.")
	if indoors(player.get_cell()):
		return Lang.t("Dentro de casa, não.")
	if _startled > 0.0:
		return Lang.t("%s ainda está de longe, com medo da briga.") % Mounts.mount_name(Mounts.active)
	return ""

func call_mount() -> bool:
	var why := refusal()
	if not why.is_empty():
		EventBus.toast_requested.emit(why)
		return false
	var player := get_parent()
	var form := Transmutation.active_on(player)
	if form:
		form.call("end")
	mount_id = Mounts.active
	player.get_node("Visual").mount(mount_id)
	VFX.spawn("dash_dust", player.global_position, {"dir": Vector2.UP})
	GameAudio.play_fx("whistle", -8.0)
	toggled.emit(true)
	return true

func dismount() -> void:
	if not is_mounted():
		return
	var player := get_parent() as Node2D
	var id := mount_id
	mount_id = ""
	player.get_node("Visual").unmount()
	VFX.spawn("dash_dust", player.global_position, {"dir": Vector2.UP})
	# O animal vai embora sozinho e volta quando for chamado.
	var world := player.get_parent()
	if world and player.is_inside_tree():
		var animal := MountSprite.new()
		world.add_child(animal)
		animal.global_position = player.global_position
		animal.setup(id)
		animal.run_off(Vector2(player.get("_facing")))
	toggled.emit(false)

func remind() -> void:
	if _reminded > 0.0:
		return
	_reminded = REMIND_TIME
	EventBus.toast_requested.emit(Lang.t("Não dá para lutar montado. Desmonte com %s.") % InputHints.hint("mount"))

func _on_hit() -> void:
	_startled = CALM_TIME
	dismount()

func _on_mounts_changed() -> void:
	if is_mounted() and Mounts.active != mount_id:
		mount_id = ""
		get_parent().get_node("Visual").unmount()
		toggled.emit(false)

func _check_place() -> void:
	if not is_mounted():
		return
	var map := WorldManager.get_current_map() as GameMap
	if (map and map.is_dungeon) or indoors(get_parent().get_cell()):
		dismount()

## Célula dentro de uma construção (a cocheira do haras não conta).
func indoors(cell: Vector2i) -> bool:
	var relief := get_tree().get_first_node_in_group("overworld_relief")
	if relief == null:
		return false
	if relief != _rooms_of:
		_rooms_of = relief
		_rooms.clear()
		for origin: Vector2i in relief._houses:
			_rooms.append(Rect2i(origin, Vector2i(relief._houses[origin].size / 32)))
		for lot: Dictionary in relief._lots:
			if lot.kind != "stable":
				_rooms.append(lot.rect)
	for room in _rooms:
		if room.has_point(cell):
			return true
	return false
