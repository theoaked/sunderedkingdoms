extends StaticBody2D
class_name NPC
## NPC no mundo. Player chama `interact(player)` ao apertar E perto
## (grupo "interactable", ver Player._try_interact).
## Emite `EventBus.dialogue_requested(self)` — o DialoguePanel ouve e abre.
## - `npc_id`: identificador estável (ex: "villager"); usado por quests.
## - `npc_name`: rótulo exibido (ex: "Aldeã"); pode ser traduzido.
## - `dialogue_id`: chave em data/dialogues.json — o DialoguePanel decide a
##   árvore final via condições (status de quest etc), começando dessa raiz.
## - `shop_id`: opcional, repassado em choice action `open_shop`.

@export var npc_id: String = ""
@export var npc_name: String = "Aldeão"
@export var dialogue_id: String = ""
@export var shop_id: String = ""

@onready var name_label: Label = $NameLabel

func _ready() -> void:
	npc_name = Lang.t(npc_name)
	add_to_group("npc")
	add_to_group("interactable")
	if has_meta("resident"):
		# Pessoas nas ruas conversam sem ocupar portas nem células do Grid.
		collision_layer = 0
		name_label.hide()
		return
	# Layer 1 (World) pra bloquear o player como qualquer obstáculo. A
	# descoberta de NPC pra interagir é via grupo `"npc"`, não por física,
	# então não precisamos do layer Interactable aqui.
	# O elenco da história entra e sai: quem o bloqueia é Grid.set_story_solids.
	collision_layer = 0 if has_meta("cast") else 1
	collision_mask = 0
	# Grade (v4): NPC fica no centro do tile (bloqueia o tile inteiro na
	# walkability do Grid, calculada a partir dos corpos estáticos do mapa).
	position = Grid.snap(position)
	if name_label:
		name_label.text = npc_name
	# São mais de cem pelo mundo: só anima quem está na tela.
	var visual := get_node_or_null("Visual")
	if visual:
		var seen := VisibleOnScreenNotifier2D.new()
		seen.rect = Rect2(-64, -96, 128, 128)
		seen.screen_entered.connect(visual.set_process.bind(true))
		# Só ao aparecer: medir a arte de todos pesaria na carga do mapa.
		seen.screen_entered.connect(fit_name, CONNECT_ONE_SHOT)
		seen.screen_exited.connect(visual.set_process.bind(false))
		add_child(seen)
		visual.set_process(false)

## Sobe o nome até o topo da arte (chapéus e elmos altos). Quem já tem o nome
## mais acima, como atrás das bancas, fica como está.
func fit_name() -> void:
	var visual := get_node_or_null("Visual") as CharacterVisual
	var top := visual.visual_top() if visual else NAN
	if name_label and not is_nan(top):
		name_label.position.y = minf(name_label.position.y, floorf(top) - name_label.size.y)

func _draw() -> void:
	# A luz vem do alto à esquerda, como nas fachadas.
	draw_set_transform(Vector2(6, 12), -0.22, Vector2(1.0, 0.37))
	draw_circle(Vector2.ZERO, 14.0, Color(0.054, 0.035, 0.12, 0.34))
	draw_set_transform(Vector2(0, 11), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 10.0, Color(0.048, 0.026, 0.09, 0.54))

## Texto curto de prompt ("Falar com Ferreiro") — interface `interactable`.
func get_interact_label() -> String:
	if npc_id.begins_with("market_"):
		match npc_id.get_slice("_", 1):
			"couro":
				var player := get_tree().get_first_node_in_group("player")
				var inv := player.get_node_or_null("Inventory") as Inventory if player else null
				return Lang.t("Ampliar mochila") if inv and inv.expansion_price() else Lang.t("Falar com %s") % npc_name
			"banco": return Lang.t("Acessar o banco")
			"guilda": return Lang.t("Consultar a guilda")
		# "Armaduras · Hugh" vira "Ver armaduras · Hugh".
		var trade := npc_name.get_slice(" · ", 0)
		return Lang.t("Ver %s") % (trade.to_lower() + npc_name.trim_prefix(trade))
	if npc_id.begins_with("stable_"):
		return Lang.t("Ver montarias · %s") % npc_name.get_slice(" · ", 1)
	return Lang.t("Falar com %s") % npc_name

func interact(_player: Node = null) -> void:
	if dialogue_id.is_empty():
		push_warning("NPC %s sem dialogue_id." % npc_name)
		return
	EventBus.dialogue_requested.emit(self)
