extends VBoxContainer
## O que está valendo no jogador agora, ao lado do orbe de vida: barreira,
## efeitos dos inimigos (com o tempo que falta) e bônus passageiros dos itens.
## Uma linha por efeito; some quando não há nada.

const BAD := Color(1.0, 0.62, 0.5)
const GOOD := Color(0.75, 0.93, 1.0)
const States := preload("res://scripts/combat/states.gd")
static var KINDS := Lang.dict({"stun": "Atordoado", "root": "Preso", "slow": "Lento", "poison": "Envenenado"})

var player: Node

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	alignment = ALIGNMENT_END
	add_theme_constant_override("separation", -2)
	set_anchors_preset(PRESET_BOTTOM_LEFT)
	offset_left = 130.0
	offset_right = 330.0
	offset_top = -128.0
	offset_bottom = -20.0
	grow_vertical = GROW_DIRECTION_BEGIN

func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	var lines := lines_of(player)
	while get_child_count() < lines.size():
		var l := Label.new()
		l.mouse_filter = MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.08, 0.9))
		add_child(l)
	for i in get_child_count():
		var label: Label = get_child(i)
		label.visible = i < lines.size()
		if label.visible:
			label.text = lines[i][0]
			label.modulate = lines[i][1]

static func lines_of(who: Node) -> Array:
	var out: Array = []
	for kind: String in KINDS:
		if who.ailments.has(kind):
			out.append(["%s · %d s" % [KINDS[kind], ceili(who.ailments.left(kind))], BAD])
	for state in States.list(who):
		if state != "poisoned":
			out.append(["%s · %d s" % [States.NAMES[state], ceili(States.time_left(who, state))], BAD])
	var shield: int = who.stats.barrier()
	if shield > 0:
		out.append([Lang.t("Barreira %d · %d s") % [shield, ceili(who.stats.barrier_left())], GOOD])
	for r: Dictionary in who.triggers.running():
		out.append(["%s · %d s" % [ItemDB.get_item(r.item).name, ceili(r.left)], GOOD])
	return out
