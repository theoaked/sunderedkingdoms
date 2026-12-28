extends CanvasLayer
## Painel de diálogo. Escuta `EventBus.dialogue_requested(npc)` e abre. Mostra
## todas as `lines` da entrada do dialogue + botões de `choices` filtrados
## por `condition`. Pausa o jogo enquanto aberto (UIPause).
##
## Choice fields:
##  - label  (str)  texto do botão
##  - action (str)  "close" | "goto" | "open_shop" | "open_bank" | "start_quest" | "turn_in_quest"
##                  | "talk_quest_target" | "reset_perks" | "travel_menu" | "ride"
##  - next   (str)  id da próxima entrada (para `goto`/após `start_quest`/
##                  após `turn_in_quest`/após `talk_quest_target`)
##  - shop_id (str) usado por `open_shop`
##  - quest_id (str) usado por `start_quest` / `turn_in_quest` /
##                  `talk_quest_target` (este avisa o QuestLog que o player
##                  falou com ESTE NPC — objetivo `talk`)
##  - condition (str ou array): ver `Story.check`, em scripts/globals/story.gd
##  - `reset_perks` (Mestre Arcano): cobra PerkSystem.reset_cost() em ouro e
##    devolve todos os pontos da árvore; sucesso segue pra `next`, falha
##    (sem ouro/sem talentos) fecha com toast.
##  - Placeholders no `label` e nas `lines`: {reset_cost}, {perk_points}.
##  - Página por código: a entrada `{"page": "res://…gd"}` pede o conteúdo ao
##    script com `page(npc) -> {lines, choices}` (estático). A escolha
##    `{"action": "page", "arg": …}` chama `choose(npc, arg) -> bool`; true
##    redesenha a página, false fecha o diálogo.
##  - `"house": "<cidade>"` (líderes das cortes) soma às opções a escritura
##    da casa à venda, ver scripts/world/house_deed.gd.
##  - `travel_menu` (v7 parte 5, cocheiros/barqueiros): troca a página por
##    uma lista de destinos montada por `Travel.options()` com a rede e a
##    parada do NPC (metadados `travel_net`/`travel_stop`). Destino não
##    visitado aparece desabilitado; escolher um destino chama `Travel.go()`
##    (cobra, fade e teleporte) e fecha o diálogo.
##  - `ride`: carona de graça oferecida por alguém da história. `to` = parada
##    (nome mostrado na chegada) e `cell` = onde o jogador desce.
##
## Navegação por foco: o primeiro botão recebe foco (gamepad: d-pad + A).

@onready var name_label: Label = $Root/Margin/VBox/Name
@onready var lines_label: RichTextLabel = $Root/Margin/VBox/Lines
@onready var choices_box: VBoxContainer = $Root/Margin/VBox/Choices

## Costura final do coureiro Baltar (Duna Partida), de 80 para 100 espaços.
const MASTER_CONTRACT := "crow_satchel"

var _current_npc: NPC = null
## Entrada mostrada agora (pode não ser a inicial do NPC, depois de `goto`).
var _shown_id := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	EventBus.dialogue_requested.connect(_on_dialogue_requested)
	EventBus.note_requested.connect(_show_note)
	EventBus.decision_requested.connect(_show_decision)

func _on_dialogue_requested(npc: NPC) -> void:
	if not is_instance_valid(npc) or npc.dialogue_id.is_empty():
		return
	_current_npc = npc
	_show_dialogue(npc.dialogue_id)

func _show_dialogue(dialogue_id: String, confirm_bag := false) -> void:
	var data := DialogueDB.get_dialogue(dialogue_id)
	if data.is_empty():
		_close()
		return
	_shown_id = dialogue_id
	name_label.text = _current_npc.npc_name if _current_npc else ""
	if data.has("page"):
		data = load(data.page).page(_current_npc)
	if data.get("leatherworker", false):
		data = _leather_page(data, confirm_bag)
	if data.has("contracts"):
		# A sede oferece o primeiro contrato pendente da facção.
		# As que têm fala própria entram pelo QuestTalk.
		data = data.duplicate()
		for contract: String in data.contracts:
			if QuestDB.is_scripted(contract):
				data.erase("quest")
				break
			data.quest = contract
			if QuestLog.get_status_string(contract) != "completed":
				break
		if data.contracts.all(func(id: String) -> bool: return QuestLog.get_status_string(id) == "completed"):
			data.lines = [data.thanks] + data.get("more", [])
	var home_city := String(data.get("house", ""))
	if data.has("quest"):
		data = _request_page(dialogue_id, data)
	if not home_city.is_empty():
		data = HouseDeed.add_offer(home_city, data)
	if _current_npc and dialogue_id == _current_npc.dialogue_id and not confirm_bag:
		data = QuestTalk.add_choices(_current_npc.npc_id, data)
	_render(data)

## Pista, carta ou placa: texto sem NPC.
func _show_note(title: String, lines: Array) -> void:
	_current_npc = null
	_shown_id = ""
	name_label.text = title
	_render({"lines": lines, "choices": [{"label": Lang.t("Continuar."), "action": "close"}]})

## Etapa `decide`: as opções, ou a confirmação da que está neste objeto.
func _show_decision(quest_id: String, option: int) -> void:
	var step := QuestLog.objective(quest_id)
	if step.get("type") != "decide" or not QuestLog.is_live(quest_id):
		return
	_current_npc = null
	_shown_id = ""
	name_label.text = String(step.get("label", QuestDB.get_quest(quest_id).name))
	var choices: Array = []
	for i: int in (range(step.options.size()) if option < 0 else [option]):
		var o: Dictionary = step.options[i]
		choices.append({"label": o.label, "action": "decide", "quest_id": quest_id, "option": o.id})
	choices.append({"label": Lang.t("Preciso pensar."), "action": "close"})
	_render({"lines": step.lines if option < 0 else step.options[option].get("lines", step.lines), "choices": choices})

func _render(data: Dictionary) -> void:
	var lines: Array = data.get("lines", [])
	lines_label.text = _format("\n\n".join(lines))
	_clear_choices()
	var choices: Array = data.get("choices", [])
	for c in choices:
		if not _check_condition(c.get("condition", "")):
			continue
		var btn := _make_choice(_format(String(c.get("label", "..."))))
		btn.pressed.connect(_on_choice_pressed.bind(c))
		choices_box.add_child(btn)
	# Garantia: se nenhuma choice passou pelo filtro, oferece um "Tchau".
	if choices_box.get_child_count() == 0:
		var btn := _make_choice(Lang.t("Tchau."))
		btn.pressed.connect(_close)
		choices_box.add_child(btn)
	show()
	UIPause.acquire(self)
	UIFocus.focus_first(choices_box)

func _leather_page(data: Dictionary, confirm := false) -> Dictionary:
	var inv := _player_inventory()
	var price := inv.expansion_price()
	var leave := {"label": Lang.t("Até logo."), "action": "close"}
	var capacity := inv.slots.size()
	if price == 0:
		if data.has("master_contract"):
			return {"quest": data.master_contract, "lines": data.lines, "choices": [leave], "thanks": data.thanks}
		return {"lines": [Lang.t("Mochila com %d espaços. %s") % [capacity, _master_hint(inv)]], "choices": [leave]}
	var line := Lang.t("Posso reforçar o fundo e acrescentar bolsos laterais. Sua mochila passa de %d para %d espaços.\nVocê tem %d de ouro.") % [capacity, capacity + Inventory.EXPANSION_SIZE, inv.gold]
	if not data.has("master_contract"):
		line += Lang.t("\nA oficina de Baltar, em Duna Partida, reconhece os reforços feitos aqui.")
		if not confirm and not data.lines.is_empty():
			line = "%s\n\n%s" % ["\n".join(data.lines), line]
	if inv.gold < price:
		return {"lines": [line, Lang.t("O reforço custa %d de ouro. Faltam %d.") % [price, price - inv.gold]], "choices": [leave]}
	var label := Lang.t("Confirmar compra por %d de ouro") if confirm else Lang.t("Ampliar mochila · %d de ouro")
	return {"lines": [line], "choices": [{"label": label % price, "action": "buy_bag" if confirm else "offer_bag", "price": price}, leave]}

## Com a mochila no limite, os outros coureiros mandam o jogador a Baltar.
## Quem aceitou o contrato no Bastião (saves antigos) também recebe aqui o
## novo destino, sem precisar repetir a luta.
func _master_hint(inv: Inventory) -> String:
	if inv.slots.size() > Inventory.PAID_CAPACITY:
		return Lang.t("A dobra do Corvo está perfeita.")
	match QuestLog.get_status_string(MASTER_CONTRACT):
		"completable":
			return Lang.t("Essa é a Bolsa das Mil Dobras! Leve-a a Baltar, em Duna Partida, a leste de Solmorto. Só ele sabe costurar esse forro.")
		"active":
			var item := String(QuestDB.get_quest(MASTER_CONTRACT).objective.target)
			if inv.bank.has(item):
				return Lang.t("A Bolsa das Mil Dobras está no seu banco. Retire-a e leve-a a Baltar, em Duna Partida, a leste de Solmorto.")
			return Lang.t("Baltar espera a bolsa roubada pelo Barão Corvo. A oficina dele fica em Duna Partida, a leste de Solmorto.")
	return Lang.t("Procure Baltar em Duna Partida, a leste de Solmorto. Ele conhece uma última costura.")

## Pedido simples de um morador. Mantém as falas e opções originais
## intactas no banco de diálogos para a próxima conversa.
func _request_page(dialogue_id: String, data: Dictionary) -> Dictionary:
	var id := String(data.quest)
	var q := QuestDB.get_quest(id)
	var status := QuestLog.get_status_string(id)
	if status == "completed":
		# As perguntas e as falas somadas pela história continuam valendo.
		return {"lines": [data.thanks] + data.get("more", []), "choices": data.choices}
	var lines: Array = data.lines.duplicate()
	var choices: Array = data.choices.duplicate()
	var task := "[b]%s[/b]\n%s" % [q.name, q.description]
	var reward := QuestDB.reward_text(id)
	if status == "completable":
		lines = [task, Lang.t("Recompensa de ") + reward]
		var label := Lang.t("Entregar o pedido") if q.objective.type == "collect" else Lang.t("Informar a vitória")
		choices.push_front({"label": label, "action": "turn_in_quest", "quest_id": id, "next": dialogue_id})
	elif status == "active":
		lines = [task, QuestLog.describe_progress(id)]
		var inv := _player_inventory()
		if q.objective.type == "collect" and inv and inv.bank.has(q.objective.target):
			lines.append(Lang.t("Há %s no seu banco. Retire para entregar.") % ItemDB.get_item(q.objective.target).get("name", q.objective.target))
	elif QuestLog.is_available(id):
		lines.append(task)
		choices.push_front({"label": Lang.t("Aceitar missão · ") + reward, "action": "start_quest", "quest_id": id})
	return {"lines": lines, "choices": choices}

## Botão de escolha: texto alinhado à esquerda e quebrando linha (escolhas
## longas não alargam o painel).
func _make_choice(text: String) -> Button:
	var btn := Button.new()
	btn.text = "› " + text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return btn

## Substitui placeholders dinâmicos nos textos do diálogo.
func _format(text: String) -> String:
	if not text.contains("{"):
		return text
	return InputHints.fill(text).replace("{reset_cost}", str(PerkSystem.reset_cost())).replace("{perk_points}", str(PerkSystem.points)) \
		.replace("{player}", GameState.hero_name())

## Condições em scripts/globals/story.gd.
func _check_condition(cond: Variant) -> bool:
	return Story.check(cond)

func _player_inventory() -> Inventory:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return null
	return player.get_node_or_null("Inventory") as Inventory

func _on_choice_pressed(choice: Dictionary) -> void:
	var action := String(choice.get("action", "close"))
	match action:
		"close":
			_close()
		"goto":
			var next_id := String(choice.get("next", ""))
			if next_id.is_empty():
				_close()
			else:
				_show_dialogue(next_id)
		"offer_bag", "buy_bag":
			var id := _current_npc.dialogue_id
			if not DialogueDB.get_dialogue(id).get("leatherworker", false):
				_close()
				return
			var inv := _player_inventory()
			if action == "buy_bag" and inv.expansion_price() == int(choice.price) and inv.expand_bag():
				EventBus.toast_requested.emit(Lang.t("Mochila ampliada para %d espaços.") % inv.slots.size())
			_show_dialogue(id, action == "offer_bag")
		"open_bank":
			_close()
			EventBus.bank_requested.emit()
		"open_shop":
			var shop_id := String(choice.get("shop_id", _current_npc.shop_id if _current_npc else ""))
			_close()
			if shop_id.is_empty():
				push_warning("DialoguePanel: open_shop sem shop_id")
				return
			EventBus.shop_requested.emit(shop_id)
		"start_quest":
			var quest_id := String(choice.get("quest_id", ""))
			if not quest_id.is_empty():
				QuestLog.start_quest(quest_id)
			_advance_or_close(choice)
		"turn_in_quest":
			var quest_id := String(choice.get("quest_id", ""))
			if not quest_id.is_empty() and not QuestLog.complete_quest(quest_id):
				# Ex: vendeu os itens de uma quest collect no meio do caminho.
				_close()
				return
			_advance_or_close(choice)
		"talk_quest_target":
			var quest_id := String(choice.get("quest_id", ""))
			var npc_id := _current_npc.npc_id if _current_npc else ""
			if not QuestLog.talk_to(npc_id, quest_id):
				_close()
				return
			_advance_or_close(choice)
		"reset_perks":
			if not PerkSystem.reset_with_gold():
				_close()
				return
			_advance_or_close(choice)
		"travel_menu":
			_show_travel_menu()
		"ride":
			_close()
			Travel.ride(get_tree(), String(choice.to), Vector2i(int(choice.cell[0]), int(choice.cell[1])))
		"page":
			var npc := _current_npc
			var id := _shown_id
			if load(DialogueDB.get_dialogue(id).page).choose(npc, choice.get("arg")):
				_show_dialogue(id)
			else:
				_close()
		"decide":
			var reply: Array = []
			for o: Dictionary in QuestLog.objective(choice.quest_id).get("options", []):
				if o.id == choice.option:
					reply = o.get("reply", [])
			if not QuestLog.choose(choice.quest_id, choice.option) or reply.is_empty():
				_close()
			else:
				_render({"lines": reply, "choices": [{"label": Lang.t("Continuar."), "action": "close"}]})
		"quest":
			var page := QuestTalk.act(choice, _current_npc.npc_id) if _current_npc else {}
			if page.has("root"):
				_show_dialogue(_current_npc.dialogue_id)
			elif page.is_empty():
				_close()
			else:
				_render(page)
		_:
			push_warning("DialoguePanel: action desconhecida: %s" % action)
			_close()

## Destinos por página da viagem.
const TRAVEL_PAGE := 8

## Página de destinos da viagem (carroça/barco) do NPC atual.
func _show_travel_menu(page := 0) -> void:
	if _current_npc == null or not _current_npc.has_meta("travel_net"):
		_close()
		return
	var net_id := String(_current_npc.get_meta("travel_net"))
	var from_id := String(_current_npc.get_meta("travel_stop", ""))
	var inv := _player_inventory()
	var gold := inv.gold if inv else 0
	lines_label.text = Lang.t("%s — para onde?  (você tem %d de ouro)\nSó levo a lugares que você já conhece.") % [Travel.net_name(net_id), gold]
	_clear_choices()
	var options := Travel.options(get_tree(), net_id, from_id)
	for opt: Dictionary in options.slice(page * TRAVEL_PAGE, (page + 1) * TRAVEL_PAGE):
		var btn: Button
		if not bool(opt["open"]):
			btn = _make_choice(Lang.t("%s — ainda não visitado") % opt["name"])
			btn.disabled = true
		else:
			var cost := int(opt["price"])
			btn = _make_choice(Lang.t("%s — %d de ouro · %s") % [opt["name"], cost, Travel.hours_text(opt["hours"])])
			btn.disabled = gold < cost
			btn.pressed.connect(_on_travel_pressed.bind(net_id, from_id, String(opt["id"])))
		btn.set_meta("travel_to", String(opt["id"]))
		choices_box.add_child(btn)
	var pages := ceili(options.size() / float(TRAVEL_PAGE))
	if pages > 1:
		var more := _make_choice(Lang.t("Outros destinos (%d de %d)") % [page + 1, pages])
		more.name = "MoreStops"
		more.pressed.connect(_show_travel_menu.bind((page + 1) % pages))
		choices_box.add_child(more)
	var back := _make_choice(Lang.t("Fica pra outra hora."))
	back.pressed.connect(_close)
	choices_box.add_child(back)
	UIFocus.focus_first(choices_box)

func _on_travel_pressed(net_id: String, from_id: String, to_id: String) -> void:
	_close()
	Travel.go(get_tree(), net_id, from_id, to_id)

func _advance_or_close(choice: Dictionary) -> void:
	var next_id := String(choice.get("next", ""))
	if next_id.is_empty():
		_close()
	else:
		_show_dialogue(next_id)

func _close() -> void:
	_current_npc = null
	_clear_choices()
	hide()
	get_viewport().gui_release_focus()
	UIPause.release(self)
	EventBus.dialogue_closed.emit()

## Esc / botão B do gamepad fecham o diálogo.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()

func _clear_choices() -> void:
	for child in choices_box.get_children():
		# Remove já (não só no fim do frame) pra o foco ir pros botões novos.
		choices_box.remove_child(child)
		child.queue_free()
