extends CanvasLayer
## Avisos das casas, acima da barra de magias: o que diz a placa perto do
## jogador e, dentro da casa dele, o botão de decorar.

signal pressed

var _button := Button.new()
var _sign := PanelContainer.new()
var _text := Label.new()

var _keys := false

func _ready() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_bottom = -88
	box.alignment = BoxContainer.ALIGNMENT_END
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_button.name = "Decorate"
	# Sem foco: o controle continua andando com o personagem.
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size.x = 240
	_button.pressed.connect(func(): pressed.emit())
	_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sign.custom_minimum_size.x = 420
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sign.add_child(_text)
	for control: Control in [_button, _sign]:
		control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(control)
	InputHints.device().changed.connect(func() -> void:
		if visible and _button.visible:
			_write_button())
	hide()

func _write_button() -> void:
	_button.text = Lang.t("Decorar a casa") + ("  (%s)" % InputHints.hint("interact") if _keys else "")

## `keys`: a tecla de interagir abre a decoração (nenhum móvel por perto).
func show_home(keys: bool) -> void:
	_keys = keys
	_write_button()
	_button.show()
	_sign.hide()
	show()

func show_sign(text: String) -> void:
	_text.text = text
	_button.hide()
	_sign.show()
	show()

## Texto da placa na tela ("" = nenhuma).
func sign_text() -> String:
	return _text.text if visible and _sign.visible else ""
