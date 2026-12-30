extends Node
## Modo da janela, proporção e resolução da renderização. Filho do
## GameOptions (`GameOptions.screen`), que grava os três valores.
##
## A tela lógica tem sempre pelo menos 1280 × 720: proporções mais largas
## ganham largura, as mais altas ganham altura (ver `_fit`). Os menus e o HUD
## se ancoram nela, então nenhuma resolução corta a interface.
##
## O Godot desenha 2D no tamanho da janela. Para desenhar em outra resolução,
## `_fit` troca o tamanho da textura da tela direto no RenderingServer; o
## Window continua achando que é o dele, e por isso o mouse não muda.

const MODES: Array[String] = ["fullscreen", "borderless", "window"]
## Proporção -> resoluções. "auto" segue a forma da tela.
const SHAPES := {
	"auto": [],
	"16:9": [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)],
	"16:10": [Vector2i(960, 600), Vector2i(1280, 800), Vector2i(1440, 900), Vector2i(1680, 1050), Vector2i(1920, 1200), Vector2i(2560, 1600)],
	"21:9": [Vector2i(1280, 540), Vector2i(1720, 720), Vector2i(2560, 1080), Vector2i(3440, 1440), Vector2i(5120, 2160)],
	"4:3": [Vector2i(800, 600), Vector2i(1024, 768), Vector2i(1280, 960), Vector2i(1400, 1050), Vector2i(1600, 1200), Vector2i(1920, 1440)],
}
const BASE := Vector2i(1280, 720)
## Resolução automática: a da própria janela, sem reescalar.
const AUTO := Vector2i.ZERO
## Formas de janela aceitas sem tarja preta na proporção automática.
const NARROWEST := 4.0 / 3.0
const WIDEST := 2.4
## Diferença de forma que não vale uma tarja (1366 × 768 não é 16:9 exato).
const SAME_SHAPE := 0.01
## Bordas e título de uma janela, para quando ela ainda está em tela cheia.
const FRAME := Vector2i(16, 40)

var mode := "window"
var shape := "auto"
var resolution := AUTO

func _ready() -> void:
	get_window().min_size = BASE / 2
	# Adiado: mexer na escala dentro do próprio aviso deixaria o Window
	# terminar a atualização antiga por cima da nova.
	get_window().size_changed.connect(_fit, CONNECT_DEFERRED)

# --- Preferências ------------------------------------------------------------

func read(config: ConfigFile) -> void:
	var saved: Variant = config.get_value("display", "mode", "window")
	mode = saved if saved is String and saved in MODES else "window"
	saved = config.get_value("display", "shape", "auto")
	shape = saved if saved is String and SHAPES.has(saved) else "auto"
	saved = config.get_value("display", "resolution", AUTO)
	resolution = saved if saved is Vector2i and _known(saved) else AUTO

func write(config: ConfigFile) -> void:
	config.set_value("display", "mode", mode)
	config.set_value("display", "shape", shape)
	config.set_value("display", "resolution", resolution)

func _known(size: Vector2i) -> bool:
	return SHAPES.values().any(func(sizes: Array) -> bool: return size in sizes)

# --- Escolhas do menu ----------------------------------------------------------

## Resoluções que cabem no monitor, com a automática na frente.
func sizes(for_mode: String, for_shape: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = [AUTO]
	var room := _room(for_mode)
	for size: Vector2i in SHAPES[_screen_shape() if for_shape == "auto" else for_shape]:
		# Sem tamanho de monitor (sistema que não informa), oferece todas.
		if room.x <= 0 or (size.x <= room.x and size.y <= room.y):
			out.append(size)
	return out

## `size` se ela existe nesse modo e proporção; senão, a de altura mais próxima.
func closest(size: Vector2i, for_mode: String, for_shape: String) -> Vector2i:
	var best := AUTO
	if size == AUTO:
		return best
	for option in sizes(for_mode, for_shape):
		if option != AUTO and (best == AUTO or absi(option.y - size.y) < absi(best.y - size.y)):
			best = option
	return best

func _room(for_mode: String) -> Vector2i:
	var index := get_window().current_screen
	if for_mode != "window":
		return DisplayServer.screen_get_size(index)
	return DisplayServer.screen_get_usable_rect(index).size - FRAME

func _screen_shape() -> String:
	var ratio := Vector2(DisplayServer.screen_get_size(get_window().current_screen)).aspect()
	var best := "16:9"
	for id: String in SHAPES:
		if id != "auto" and absf(_ratio_of(id) - ratio) < absf(_ratio_of(best) - ratio):
			best = id
	return best

func _ratio_of(id: String) -> float:
	return Vector2(SHAPES[id][-1]).aspect()

# --- Janela --------------------------------------------------------------------

func use(new_mode: String, new_shape: String, new_resolution: Vector2i) -> void:
	mode = new_mode
	shape = new_shape
	resolution = new_resolution
	await apply()

## Ao abrir o jogo: sem preferência gravada, a janela fica como o sistema
## (ou a linha de comando) a abriu.
func start() -> void:
	if mode == "window" and shape == "auto" and resolution == AUTO:
		_fit()
	else:
		apply()

func apply() -> void:
	if DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor():
		var window := get_window()
		var wanted: Window.Mode = {
			"fullscreen": Window.MODE_EXCLUSIVE_FULLSCREEN,
			"borderless": Window.MODE_FULLSCREEN,
			"window": Window.MODE_WINDOWED,
		}[mode]
		if window.mode != wanted:
			window.mode = wanted
			# O sistema leva um instante para devolver as bordas.
			for i in 3:
				await get_tree().process_frame
		if mode == "window":
			_place(window)
	_fit()

## Janela do tamanho escolhido, no meio da área livre do monitor.
func _place(window: Window) -> void:
	var size := Vector2(resolution)
	if resolution == AUTO:
		size = Vector2(BASE) if shape == "auto" else Vector2(BASE.y * _ratio_of(shape), BASE.y)
	var free := DisplayServer.screen_get_usable_rect(window.current_screen)
	var frame := window.get_size_with_decorations() - window.size
	var room := Vector2(free.size - frame)
	size *= minf(1.0, minf(room.x / size.x, room.y / size.y))
	window.size = Vector2i(size.round())
	var border := frame.x / 2
	window.position = free.position + (free.size - frame - window.size) / 2 + Vector2i(border, frame.y - border)

# --- Desenho -------------------------------------------------------------------

## Forma da imagem numa janela deste tamanho.
func _ratio(size: Vector2) -> float:
	if shape == "auto":
		return clampf(size.aspect(), NARROWEST, WIDEST)
	return _ratio_of(shape) if resolution == AUTO else Vector2(resolution).aspect()

func _fit() -> void:
	var window := get_window()
	if window.size.x <= 0 or window.size.y <= 0:
		return  # minimizada
	var ratio := _ratio(window.size)
	var fills := absf(ratio / Vector2(window.size).aspect() - 1.0) < SAME_SHAPE
	var logical := BASE
	if not fills:
		logical = Vector2i(maxi(BASE.x, roundi(BASE.y * ratio)), maxi(BASE.y, roundi(BASE.x / ratio)))
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if fills else Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_size = logical
	# Tamanho com que o Window desenharia, sem as tarjas.
	var visible := window.get_visible_rect().size
	var drawn := Vector2i((window.get_final_transform().get_scale() * visible).round())
	var size := drawn if resolution == AUTO or resolution.y >= drawn.y else resolution
	var scale := Vector2(size) / visible
	window.oversampling_override = 0.0 if size == drawn else scale.y
	var id := window.get_viewport_rid()
	RenderingServer.viewport_set_size(id, size.x, size.y)
	RenderingServer.viewport_set_global_canvas_transform(id, Transform2D().scaled(scale))
