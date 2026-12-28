extends PanelContainer
## Relógio do HUD: hora, sol ou lua com o período e, com o bônus de descanso
## ativo, uma cama com o tempo restante. Fica logo abaixo do minimapa; com ele
## grande ou oculto, sobe para o canto.

const ICONS := preload("res://assets/ui/textures/clock_icons.png")
const ICON := 20
const COLUMN := {"manha": 0, "tarde": 1, "noite": 2}
const REST_COLUMN := 3
## Topo com o minimapa pequeno e sem ele.
const BELOW_MAP := 214.0
const CORNER := 8.0

var _icon := TextureRect.new()
var _hour := Label.new()
var _period := Label.new()
var _bed := TextureRect.new()
var _rest := Label.new()
var _shown := ""
var _last := 0.0

func _ready() -> void:
	# PASS mostra o tooltip; o retângulo é pequeno e fica fora da área de luta.
	mouse_filter = Control.MOUSE_FILTER_PASS
	var style := get_theme_stylebox("panel").duplicate() as StyleBox
	style.content_margin_top = 1
	style.content_margin_bottom = 2
	style.content_margin_left = 8
	style.content_margin_right = 8
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	add_child(row)
	for c: Control in [_icon, _hour, _period, _bed, _rest]:
		row.add_child(c)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for t: TextureRect in [_icon, _bed]:
		t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		t.custom_minimum_size = Vector2(ICON, ICON)
	_bed.texture = _cell(REST_COLUMN)
	_hour.add_theme_color_override("font_color", Color(1, 0.86, 0.45))
	_period.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for l: Label in [_period, _rest]:
		l.add_theme_font_size_override("font_size", 16)
	_last = GameClock.minutes
	GameClock.period_changed.connect(_on_period_changed)
	refresh()

func _process(_delta: float) -> void:
	refresh()
	_last = GameClock.minutes

func _cell(column: int) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = ICONS
	t.region = Rect2(column * ICON, 0, ICON, ICON)
	return t

## "13 h" ou "40 min".
static func rest_text(minutes: float) -> String:
	return "%d h" % ceili(minutes / 60.0) if minutes >= 60.0 else "%d min" % ceili(minutes)

func refresh() -> void:
	var rest := rest_text(GameClock.rested_left()) if GameClock.is_rested() else ""
	var key := GameClock.clock_text() + GameClock.period() + rest
	if key == _shown:
		return
	_shown = key
	_hour.text = GameClock.clock_text()
	if _period.text != GameClock.period_name():
		_period.text = GameClock.period_name()
		_icon.texture = _cell(COLUMN[GameClock.period()])
	_bed.visible = not rest.is_empty()
	_rest.visible = _bed.visible
	_rest.text = rest
	tooltip_text = Lang.t("Dia %d, %s (%s)") % [GameClock.day(), GameClock.clock_text(), GameClock.period_name().to_lower()]
	if _bed.visible:
		tooltip_text += Lang.t("\nDescansado: +10%% de XP por mais %s.") % rest

## Encosta no minimapa pequeno ou sobe para o canto.
func dock(below_map: bool) -> void:
	offset_top = BELOW_MAP if below_map else CORNER
	offset_bottom = offset_top + 26.0

## Só avisa quando o período muda com o tempo passando, não em saltos e cargas.
func _on_period_changed(period: String) -> void:
	if GameClock.minutes - _last > 5.0 or GameClock.minutes < _last or WorldManager.current_map_id != "overworld":
		return
	match period:
		"manha": EventBus.toast_requested.emit(Lang.t("O dia amanhece."))
		"noite": EventBus.toast_requested.emit(Lang.t("A noite começa a cair."))
