extends Node2D
## Altar de masmorra. Passar perto acende: quem cai pode renascer aqui. Usar
## abre o bônus da expedição (dungeon_pace.gd): receber ou arriscar. Não cura.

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
	_label.scale = Vector2(0.5, 0.5)
	_label.size.x = 400
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-100, -62)
	_label.z_index = 5
	add_child(_label)

func is_lit() -> bool:
	return pace.lit == self

func _process(delta: float) -> void:
	_t += delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var gap := player.global_position.distance_to(global_position) if player else INF
	_label.visible = gap <= interact_range
	if _label.visible:
		_label.text = Lang.t("Altar já usado") if pace.is_used(index) else InputHints.adapt(Lang.t("Altar: bônus de XP e ouro (E / A)"))
	if gap <= LIGHT_RANGE and (pace.lit == null or pace.lit.index < index):
		pace.light(self)
		VFX.spawn("heal_glow", global_position)
		EventBus.toast_requested.emit(Lang.t("Altar aceso. Se você cair nesta masmorra, pode recomeçar daqui."))
	queue_redraw()

func _draw() -> void:
	if is_lit():
		for i in 3:
			var r := 20.0 + i * 7.0 + sin(_t * 2.0 + i) * 2.0
			draw_circle(Vector2(0, 2), r, Color(GLOW, 0.1))

func interact(_player: Node = null) -> void:
	if pace.is_used(index):
		var bet: Dictionary = pace.prize(pace.offer())
		EventBus.toast_requested.emit(Lang.t("Você já usou este altar.") if not pace.is_risking()
			else Lang.t("Você já usou este altar. Bônus em jogo: +%d XP e %d de ouro.") % [bet.xp, bet.gold])
		return
	var now: float = pace.offer()
	var here: Dictionary = pace.prize(now)
	if int(here.xp) <= 0:
		EventBus.toast_requested.emit(Lang.t("O altar paga um bônus pelas criaturas que você derruba nesta masmorra. Derrube alguma e volte."))
		return
	var next: float = pace.next_offer()
	var then: Dictionary = pace.prize(next)
	var last: bool = index == pace.altars.size() - 1
	Choice.open(get_tree(), Lang.t("Bônus da expedição"),
		Lang.t("O altar paga um bônus de XP e ouro pelas criaturas que você derrubou aqui dentro. Receba agora ou arrisque por um maior. O que você já ganhou nas lutas é seu nos dois casos."), [
		{"title": Lang.t("Receber agora: +%d XP e %d de ouro") % [here.xp, here.gold],
			"text": Lang.t("Bônus de %d%%, sem risco. Depois disso, um novo bônus começa em %d%% e conta só as próximas criaturas.") % [roundi(now * 100.0), roundi(pace.RATES[0] * 100.0)],
			"color": Color("a9e08f"),
			"call": func() -> void: pace.bank(index)},
		{"title": (Lang.t("Arriscar: +%d XP e %d de ouro ao vencer o chefe") if last
				else Lang.t("Arriscar: +%d XP e %d de ouro no próximo altar")) % [then.xp, then.gold],
			"text": Lang.t("O bônus sobe para %d%% e cresce com o que você derrubar até lá. Se você cair antes, fica sem bônus. Se sair da masmorra, recebe os %d%% de agora.") % [roundi(next * 100.0), roundi(now * 100.0)],
			"color": Color("ffb45e"),
			"call": func() -> void:
				pace.press_on(index)
				EventBus.toast_requested.emit(Lang.t("Bônus em jogo: %d%%. Vença o chefe para receber.") % roundi(next * 100.0) if last
					else Lang.t("Bônus em jogo: %d%%. Receba no próximo altar ou ao vencer o chefe.") % roundi(next * 100.0))},
	])
