extends Node
## Autoload InputDevice: o que o jogador usou por último, teclado/mouse ou
## controle. As dicas de botão da tela mostram só esse (ver InputHints).

signal changed

## Folga para analógico gasto e esbarrão no mouse não trocarem as dicas.
const STICK := 0.5
const MOUSE_MOVE := 2.0

var pad := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# No sinal da janela o evento chega mesmo que uma tela o consuma.
	get_tree().root.window_input.connect(see)
	Input.joy_connection_changed.connect(_on_joy_connection)

func see(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		if event.pressed:
			use(true)
	elif event is InputEventJoypadMotion:
		if absf(event.axis_value) > STICK:
			use(true)
	elif event is InputEventKey or event is InputEventMouseButton:
		if event.pressed:
			use(false)
	elif event is InputEventMouseMotion:
		if event.relative.length() > MOUSE_MOVE:
			use(false)

func use(new_pad: bool) -> void:
	if new_pad != pad:
		pad = new_pad
		changed.emit()

func _on_joy_connection(_device: int, connected: bool) -> void:
	if not connected and Input.get_connected_joypads().is_empty():
		use(false)
