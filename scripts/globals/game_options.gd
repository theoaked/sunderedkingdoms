extends Node
## Preferências compartilhadas entre os espaços. As vantagens de teste
## ficam fora deste arquivo para o godmode sempre iniciar desligado.

signal changed
## O menu anda de 5% em 5%. O valor é guardado como fração (0.25 = 25%).
const XP_STEP := 0.05
const XP_MIN := 0.05
const XP_MAX := 10.0
const DEFAULT_XP := 1.0
## Campo de visão: quanto do mapa cabe na tela, em % do normal.
const VIEW_STEP := 10
const VIEW_MIN := 50
const VIEW_MAX := 150
## 100% mostra 30 × 17 células em 1280 × 720.
const BASE_ZOOM := 4.0 / 3.0
const DEFAULT_VOLUMES := {"master": 80, "effects": 85, "interface": 65, "ambience": 60, "music": 45}
var volumes := DEFAULT_VOLUMES.duplicate()
var xp_multiplier := DEFAULT_XP
var show_crosshair := true
## Tremor da câmera e a pausa curta da esquiva perfeita.
var impact := true
var view := 100
## Andar clicando no chão (só com mouse e teclado, ver ClickMove).
var click_move := false
## Idioma dos textos ("pt" ou "en"). Quem traduz é `Lang`.
var language := Lang.DEFAULT
var path := "user://options.cfg"
## Modo da janela, proporção e resolução.
var screen := preload("res://scripts/globals/screen_options.gd").new()

func _ready() -> void:
	path = SaveLocation.options()
	add_child(screen)
	load_preferences()
	screen.start()
	get_tree().root.title = Lang.game_title()

func load_preferences() -> void:
	var config := ConfigFile.new()
	if FileAccess.file_exists(path) and config.load(path) != OK:
		config.clear()
	# "xp_multiplier", das versões anteriores, partia de 25%: a escolha vale na
	# escala nova, em que o ritmo normal é 100%.
	var old_rate: Variant = config.get_value("game", "xp_multiplier", 0.25)
	var rate: Variant = config.get_value("game", "xp_rate", float(old_rate) * 4.0 if old_rate is float or old_rate is int else DEFAULT_XP)
	xp_multiplier = clean_rate(rate) if rate is float or rate is int else DEFAULT_XP
	show_crosshair = config.get_value("game", "show_crosshair", true) != false
	impact = config.get_value("game", "impact", true) != false
	click_move = config.get_value("game", "click_move", false) == true
	# "view", das versões anteriores, media por outra escala: não vale mais.
	var saved_view: Variant = config.get_value("game", "fov", 100)
	view = clean_view(saved_view) if saved_view is int else 100
	var saved_language: Variant = config.get_value("game", "language", Lang.DEFAULT)
	language = saved_language if saved_language is String and Lang.NAMES.has(saved_language) else Lang.DEFAULT
	for key in DEFAULT_VOLUMES:
		var value = config.get_value("audio", key, DEFAULT_VOLUMES[key])
		volumes[key] = clampi(value, 0, 100) if value is int else DEFAULT_VOLUMES[key]
	screen.read(config)
	changed.emit()

func save_preferences() -> bool:
	changed.emit()
	var config := ConfigFile.new()
	config.set_value("game", "xp_rate", xp_multiplier)
	config.set_value("game", "show_crosshair", show_crosshair)
	config.set_value("game", "impact", impact)
	config.set_value("game", "fov", view)
	config.set_value("game", "click_move", click_move)
	config.set_value("game", "language", language)
	for key in volumes:
		config.set_value("audio", key, volumes[key])
	screen.write(config)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	return config.save(path) == OK

## Encaixa no passo de 5%, sem sobras de ponto flutuante.
static func clean_rate(rate: float) -> float:
	return roundi(clampf(rate, XP_MIN, XP_MAX) / XP_STEP) * 5 / 100.0

func change_xp(steps: int) -> void:
	xp_multiplier = clean_rate(xp_multiplier + steps * XP_STEP)

static func clean_view(percent: int) -> int:
	return clampi(roundi(percent / float(VIEW_STEP)) * VIEW_STEP, VIEW_MIN, VIEW_MAX)

func change_view(steps: int) -> void:
	view = clean_view(view + steps * VIEW_STEP)

func camera_zoom() -> Vector2:
	return Vector2.ONE * BASE_ZOOM * 100.0 / view

func rate_label() -> String:
	return "%d%%" % roundi(xp_multiplier * 100)
