extends CanvasLayer
## Um lendário apareceu: facho de luz no lugar e o nome dele no alto da tela,
## por SECONDS. O jogo segue, e qualquer tecla ou botão dispensa.

const SECONDS := 1.9
const GOLD := Color("ffb347")
var _at := Vector2.ZERO
var _item := ""
var _age := 0.0
var _beam := Control.new()
var _card := VBoxContainer.new()

static func show_item(tree: SceneTree, item_id: String, at: Vector2) -> void:
	var me: CanvasLayer = load("res://scenes/ui/legendary_reveal.gd").new()
	me._item = item_id
	me._at = at
	me.layer = 24
	tree.root.add_child(me)

func _ready() -> void:
	add_to_group("legendary_reveal")
	_beam.set_anchors_preset(Control.PRESET_FULL_RECT)
	_beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_beam.draw.connect(_draw_beam)
	add_child(_beam)
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_card.offset_top = 150
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var path := "res://assets/sprites/items/%s.png" % _item
	if ResourceLoader.exists(path):
		var icon := TextureRect.new()
		icon.texture = load(path)
		icon.custom_minimum_size = Vector2(96, 96)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_card.add_child(icon)
	_line(Lang.t("Lendário"), 22, GOLD)
	_line(String(ItemDB.get_item(_item).get("name", _item)), 36, Color("fff0cb"))
	GameAudio.play_fx("chest")

func _line(text: String, px: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("1c0d08"))
	l.add_theme_constant_override("outline_size", 8)
	_card.add_child(l)

func _process(delta: float) -> void:
	_age += delta
	if _age >= SECONDS:
		queue_free()
		return
	_card.modulate.a = minf(1.0, _age / 0.15) * clampf((SECONDS - _age) / 0.35, 0.0, 1.0)
	_beam.queue_redraw()

## Só dispensa: a tecla continua valendo para o jogo.
func _input(event: InputEvent) -> void:
	if _age > 0.4 and event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventJoypadButton):
		queue_free()

func _draw_beam() -> void:
	var to := get_viewport().get_canvas_transform() * _at
	var fade := minf(1.0, _age / 0.2) * clampf((SECONDS - _age) / 0.5, 0.0, 1.0)
	for i in 4:
		var half := (30.0 - i * 7.0) * (1.0 + 0.08 * sin(_age * 9.0 + i))
		_beam.draw_rect(Rect2(to.x - half, -20, half * 2.0, to.y + 24), Color(GOLD, 0.13 * fade))
	_beam.draw_set_transform(to, 0.0, Vector2(1, 0.4))
	_beam.draw_arc(Vector2.ZERO, 26.0 + _age * 34.0, 0, TAU, 32, Color(GOLD, 0.8 * fade), 4.0)
	_beam.draw_set_transform(Vector2.ZERO)
