class_name NameTag
extends Node2D
## Nome do jogador acima da cabeça, como o dos moradores.

const COLOR := Color("ffe9a8")
const BASE_Y := -38.0
const HEIGHT := 14.0
## Acima da penumbra da noite, como os outros nomes (ver day_light.gd).
const LABEL_Z := 60

var _player: Node2D
var _tag: Label
var _queued := false

func _init(player: Node2D) -> void:
	name = "NameTag"
	_player = player
	z_index = LABEL_Z

func _ready() -> void:
	_tag = RoadActor.plate("", COLOR, 0.0)
	add_child(_tag)
	GameState.name_changed.connect(_later)
	GameState.appearance_changed.connect(func(_app: Dictionary) -> void: _later())
	(_player.get_node("Equipment") as Equipment).changed.connect(_later)
	_later()
	# A montaria nasce depois, no mesmo _ready do jogador.
	_watch_mount.call_deferred()

func _watch_mount() -> void:
	_player.riding.toggled.connect(func(_mounted: bool) -> void: _later())

func _later() -> void:
	if not _queued:
		_queued = true
		_refresh.call_deferred()

## O topo da arte muda com elmo e montaria.
func _refresh() -> void:
	_queued = false
	_tag.text = GameState.hero_name()
	var visual := _player.get_node_or_null("Visual") as CharacterVisual
	var top := visual.visual_top() if visual else NAN
	position.y = BASE_Y if is_nan(top) else minf(BASE_Y, floorf(top) - HEIGHT)
