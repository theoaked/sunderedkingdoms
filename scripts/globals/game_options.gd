extends Node
## Preferências compartilhadas entre os espaços. As vantagens de teste
## ficam fora deste arquivo para o godmode sempre iniciar desligado.

signal changed
## O menu anda de 5% em 5%. O valor é guardado como fração (0.25 = 25%).
const XP_STEP := 0.05
const XP_MIN := 0.05
const XP_MAX := 10.0
const DEFAULT_XP := 0.25
const DEFAULT_VOLUMES := {"master": 80, "effects": 85, "interface": 65, "ambience": 60}
var volumes := DEFAULT_VOLUMES.duplicate()
var xp_multiplier := DEFAULT_XP
var show_crosshair := true
## Idioma dos textos ("pt" ou "en"). Quem traduz é `Lang`.
var language := Lang.DEFAULT
var path := "user://options.cfg"

func _ready() -> void:
	path = SaveLocation.options()
	load_preferences()
	get_tree().root.title = Lang.game_title()

func load_preferences() -> void:
	var config := ConfigFile.new()
	if FileAccess.file_exists(path) and config.load(path) != OK:
		config.clear()
	var rate = config.get_value("game", "xp_multiplier", DEFAULT_XP)
	xp_multiplier = clean_rate(rate) if rate is float or rate is int else DEFAULT_XP
	show_crosshair = config.get_value("game", "show_crosshair", true) != false
	var saved_language: Variant = config.get_value("game", "language", Lang.DEFAULT)
	language = saved_language if saved_language is String and Lang.NAMES.has(saved_language) else Lang.DEFAULT
	for key in DEFAULT_VOLUMES:
		var value = config.get_value("audio", key, DEFAULT_VOLUMES[key])
		volumes[key] = clampi(value, 0, 100) if value is int else DEFAULT_VOLUMES[key]
	changed.emit()

func save_preferences() -> bool:
	changed.emit()
	var config := ConfigFile.new()
	config.set_value("game", "xp_multiplier", xp_multiplier)
	config.set_value("game", "show_crosshair", show_crosshair)
	config.set_value("game", "language", language)
	for key in volumes:
		config.set_value("audio", key, volumes[key])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	return config.save(path) == OK

## Encaixa no passo de 5%, sem sobras de ponto flutuante.
static func clean_rate(rate: float) -> float:
	return roundi(clampf(rate, XP_MIN, XP_MAX) / XP_STEP) * 5 / 100.0

func change_xp(steps: int) -> void:
	xp_multiplier = clean_rate(xp_multiplier + steps * XP_STEP)

func rate_label() -> String:
	return "%d%%" % roundi(xp_multiplier * 100)
