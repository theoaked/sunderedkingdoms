extends Node2D
## Altar de masmorra. Passar perto acende: quem cai pode renascer aqui. Usar
## abre a aposta da expedição (dungeon_pace.gd). Não cura.

const Art := preload("res://scripts/world/prop_art.gd")
const Choice := preload("res://scenes/ui/choice_panel.gd")
const LIGHT_RANGE := 110.0
const GLOW := Color(1.0, 0.8, 0.4)

var index := 0
var pace: Node
var interact_range := 60.0
var _t := 0.0
var _label := Label.new()

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("altar")
	var s := Sprite2D.new()
	add_child(s)
	Art.sprite(s, "altar")
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_constant_override("outline_size", 7)
	_label.add_theme_color_override("font_color", Color("fff0cb"))
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.08))
	_label.text = Lang.t("Altar (E / A)")
	_label.scale = Vector2(0.5, 0.5)
	_label.size.x = 200
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-50, -62)
	_label.z_index = 5
	add_child(_label)

func is_lit() -> bool:
	return pace.lit == self

func _process(delta: float) -> void:
	_t += delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var gap := player.global_position.distance_to(global_position) if player else INF
	_label.visible = gap <= interact_range
	if gap <= LIGHT_RANGE and (pace.lit == null or pace.lit.index < index):
		pace.light(self)
		VFX.spawn("heal_glow", global_position)
		EventBus.toast_requested.emit(Lang.t("O altar se acende: se cair, você pode voltar daqui."))
	queue_redraw()

func _draw() -> void:
	if is_lit():
		for i in 3:
			var r := 20.0 + i * 7.0 + sin(_t * 2.0 + i) * 2.0
			draw_circle(Vector2(0, 2), r, Color(GLOW, 0.1))

func interact(_player: Node = null) -> void:
	if pace.is_used(index):
		EventBus.toast_requested.emit(Lang.t("Você já fez a sua escolha neste altar."))
		return
	var now: float = pace.offer()
	var here: Dictionary = pace.prize(now)
	if int(here.xp) <= 0:
		EventBus.toast_requested.emit(Lang.t("O altar está aceso. Ele cobra coragem: derrube algo antes de apostar."))
		return
	var next: float = pace.next_offer()
	var then: Dictionary = pace.prize(next)
	var last: bool = index == pace.altars.size() - 1
	Choice.open(get_tree(), Lang.t("Altar da expedição"),
		Lang.t("O que você já ganhou é seu e não entra na aposta. Só o prêmio extra corre risco."), [
		{"title": Lang.t("Guardar agora: +%d XP e %d de ouro") % [here.xp, here.gold],
			"text": Lang.t("%d%% do que ganhou aqui dentro. A conta recomeça do zero.") % roundi(now * 100.0),
			"call": func() -> void: pace.bank(index)},
		{"title": Lang.t("Seguir com ele crescendo: +%d XP e %d de ouro, ou mais") % [then.xp, then.gold],
			"text": (Lang.t("Vencer o chefe paga %d%%. Se cair, perde %d XP e %d de ouro de extra.") if last
				else Lang.t("O próximo altar oferece %d%%. Se cair, perde %d XP e %d de ouro de extra.")) % [roundi(next * 100.0), here.xp, here.gold],
			"call": func() -> void: pace.press_on(index)},
	])
