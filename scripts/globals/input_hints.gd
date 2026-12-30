class_name InputHints
## v10: texto curto dos botões de uma ação do Input Map (teclado/mouse e
## controle), lido do projeto — se o mapa mudar, as dicas acompanham.
## Ex.: `InputHints.hint("cast_3")` → "3 · LT".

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
			shown = Lang.t("%s · analógico esquerdo") % "".join(["move_up", "move_left", "move_down", "move_right"].map(key))
		text = text.substr(0, at) + shown + text.substr(end + 1)
		at = text.find("{key:", at + shown.length())
	return text

## "tecla · controle" (o que existir).
static func hint(action: String) -> String:
	var parts: Array[String] = []
	for s in [key(action), pad(action)]:
		if not String(s).is_empty():
			parts.append(String(s))
	return " · ".join(parts)
