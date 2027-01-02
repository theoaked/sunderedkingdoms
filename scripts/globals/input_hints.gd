class_name InputHints
## Texto curto do botão de uma ação do Input Map, lido do projeto (se o mapa
## mudar, as dicas acompanham). Mostra só o do que o jogador está usando
## (InputDevice): `InputHints.hint("cast_3")` → "3" ou "LT".

const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	# D-pad em texto: a fonte pixel do jogo não tem setas.
	JOY_BUTTON_DPAD_UP: "D^", JOY_BUTTON_DPAD_DOWN: "Dv",
	JOY_BUTTON_DPAD_LEFT: "D<", JOY_BUTTON_DPAD_RIGHT: "D>",
}
static var MOUSE_NAMES := Lang.dict({
	MOUSE_BUTTON_LEFT: "Clique", MOUSE_BUTTON_RIGHT: "Btn dir.",
	MOUSE_BUTTON_MIDDLE: "Btn meio",
})

## Tecla (ou botão do mouse) da ação, "" se não tiver.
static func key(action: String) -> String:
	if not InputMap.has_action(action):
		return ""
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			var k := e as InputEventKey
			var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			return Lang.t("Espaço") if code == KEY_SPACE else OS.get_keycode_string(code)
		if e is InputEventMouseButton:
			return String(MOUSE_NAMES.get((e as InputEventMouseButton).button_index, "Mouse"))
	return ""

## Botão do controle da ação, "" se não tiver.
static func pad(action: String) -> String:
	if not InputMap.has_action(action):
		return ""
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			var i := (e as InputEventJoypadButton).button_index
			return String(PAD_NAMES.get(i, "B%d" % i))
		if e is InputEventJoypadMotion:
			match (e as InputEventJoypadMotion).axis:
				JOY_AXIS_TRIGGER_LEFT:
					return "LT"
				JOY_AXIS_TRIGGER_RIGHT:
					return "RT"
	return ""

## Troca `{key:ação}` pelos botões da ação; `{key:move}` reúne as quatro
## direções. Vale nas etapas das missões, nas falas e nos bilhetes.
static func fill(text: String) -> String:
	var at := text.find("{key:")
	while at >= 0:
		var end := text.find("}", at)
		if end < 0:
			break
		var action := text.substr(at + 5, end - at - 5)
		var shown := hint(action)
		if action == "move":
			shown = pick("".join(["move_up", "move_left", "move_down", "move_right"].map(key)), Lang.t("analógico esquerdo"))
		text = text.substr(0, at) + shown + text.substr(end + 1)
		at = text.find("{key:", at + shown.length())
	return text

## Botão da ação no dispositivo em uso; o outro, se ela só existir nele.
static func hint(action: String) -> String:
	var keys := key(action)
	var button := pad(action)
	var shown := pick(keys, button)
	return shown if not shown.is_empty() else pick(button, keys)

## O autoload InputDevice, sem citar o nome: as checagens compilam este script
## antes de o motor registrar os autoloads.
static func device() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevice")

static func using_pad() -> bool:
	return device().pad

static func pick(keys: String, button: String) -> String:
	return button if InputHints.using_pad() else keys

## Textos fixos que citam os dois ("Fechar (Esc / B)", "E para sair"): deixa só
## o botão em uso. Recebe o texto já traduzido.
static func adapt(text: String) -> String:
	var act := hint("interact")
	var cancel := pick("Esc", "B")
	for pair: Array in [["P / Esc", pick("P / Esc", "B")], ["E / A", act], ["Esc / B", cancel],
			["B / Esc", cancel], ["B/Esc", cancel], ["(Esc)", "(%s)" % cancel], ["(E)", "(%s)" % act],
			["Y / F", pick("F", "Y")], ["R / R3", pick("R", "R3")]]:
		text = text.replace(pair[0], pair[1])
	if text.begins_with("E ") or text.begins_with("E:"):
		text = act + text.substr(1)
	return text

## Escreve agora e de novo a cada troca de dispositivo, enquanto `node` existir.
static func bind(node: Node, update: Callable) -> void:
	node.add_child(Watch.new(update), false, Node.INTERNAL_MODE_BACK)
	update.call()

class Watch extends Node:
	var _update: Callable

	func _init(update: Callable) -> void:
		_update = update

	func _ready() -> void:
		InputHints.device().changed.connect(_run)

	func _run() -> void:
		_update.call()
