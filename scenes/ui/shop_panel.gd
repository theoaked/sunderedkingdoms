extends CanvasLayer
## Painel de loja. Escuta `EventBus.shop_requested(shop_id)`. Lista o stock
## com botão "Comprar"; lista o inventário do player com botão "Vender" pelo
## `value` * `sell_price_ratio`. Pausa o jogo (UIPause) igual ao diálogo.
##
## Linhas: ícone | nome (cortado com "…") + preço embaixo | botão. Só há
## scroll vertical; à direita, o painel de detalhes (ItemDetails) mostra o
## item em foco/hover com a comparação com o equipado.
##
## Gamepad: d-pad navega, A compra/vende 1, B fecha. Comprar/vender
## reconstrói as listas; a reconstrução é ADIADA e agrupada (vender = tirar
## o item + somar o ouro = 2 sinais `changed`) e o foco volta pro mesmo item
## (ou pro vizinho, se ele acabou) — ver UIFocus.remember/restore.
##
## v7 parte 5: vender um item LENDÁRIO pede confirmação (caixa "Vender X
## por N de ouro?" com Vender / Cancelar, criada em código por cima do
## painel). Esc / B cancelam só a confirmação. Testes: `pending_legendary()`,
## `confirm_legendary_sale(true|false)`.

##
## O modo banco também serve aos baús e armários da casa do jogador
## (`Housing.storage_requested`): mesmo painel, com o conteúdo do móvel.

const ICON_SIZE := Vector2(32, 32)

@onready var shop_name_label: Label = $Root/Margin/VBox/Header/ShopName
@onready var gold_label: Label = $Root/Margin/VBox/Header/Gold
@onready var buy_list: VBoxContainer = $Root/Margin/VBox/Cols/BuyCol/Frame/Scroll/BuyList
@onready var sell_list: VBoxContainer = $Root/Margin/VBox/Cols/SellCol/Frame/Scroll/SellList
@onready var close_button: Button = $Root/Margin/VBox/CloseRow/Close
@onready var _cols: HBoxContainer = $Root/Margin/VBox/Cols

var _shop_data: Dictionary = {}
var _bank_mode := false
## Móvel aberto no modo banco ({} = o cofre do banco) e a casa em que está.
var _piece := {}
var _piece_city := ""
var _sort_sell := OptionButton.new()
const SELL_ORDER := ["type", "name", "rarity", "value"]
var _all_units := CheckButton.new()
var _player_inventory: Inventory = null
var _refresh_queued := false
var details: ItemDetails
## Confirmação de venda de lendário (overlay criado em _build_confirm).
var _confirm: Control
var _confirm_label: Label
var _confirm_yes: Button
var _confirm_no: Button
var _pending_item := ""
var _pending_price := 0

func _write_hint() -> void:
	$Root/Margin/VBox/CloseRow/Hint.text = InputHints.pick(Lang.t("Clique para transferir · Esc para fechar"), Lang.t("A para transferir · B para fechar")) if _bank_mode \
		else InputHints.pick(Lang.t("Clique: comprar ou vender 1 · Esc: fechar"), Lang.t("A: comprar ou vender 1 · B: fechar"))

func _ready() -> void:
	Lang.scene(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	EventBus.shop_requested.connect(_on_shop_requested)
	EventBus.bank_requested.connect(_open.bind(true))
	Housing.storage_requested.connect(_open_storage)
	_sort_sell.name = "SellOrder"
	for label in [Lang.t("Tipo"), Lang.t("Nome"), Lang.t("Raridade"), Lang.t("Valor")]:
		_sort_sell.add_item(Lang.t("Ordenar por ") + label.to_lower())
	_sort_sell.item_selected.connect(func(_index: int): _queue_refresh())
	_cols.get_node("SellCol").add_child(_sort_sell)
	_cols.get_node("SellCol").move_child(_sort_sell, 1)
	_all_units.text = Lang.t("Todas as unidades")
	$Root/Margin/VBox/CloseRow.add_child(_all_units)
	$Root/Margin/VBox/CloseRow.move_child(_all_units, 1)
	close_button.pressed.connect(_close)
	InputHints.bind(close_button, func() -> void: close_button.text = InputHints.adapt(Lang.t("Fechar (Esc)")))
	InputHints.bind($Root/Margin/VBox/CloseRow/Hint, _write_hint)
	buy_list.set_meta("focus_list", true)
	sell_list.set_meta("focus_list", true)
	details = ItemDetails.new()
	_cols.add_child(details)
	_build_confirm()

func _on_shop_requested(shop_id: String) -> void:
	_shop_data = ShopDB.get_shop(shop_id)
	if _shop_data.is_empty():
		return
	_open(false)

func _open_storage(city: String, piece: Dictionary) -> void:
	if visible or UIPause.is_blocked(self):
		return
	_piece_city = city
	_piece = piece
	_open(true)

func _open(bank_mode: bool) -> void:
	_bank_mode = bank_mode
	_sort_sell.visible = not bank_mode
	if not _piece.is_empty():
		details.set_hint(Lang.t("O que fica aqui espera por você nesta casa. Uma pilha ocupa um espaço. Itens de missão não podem ser guardados."))
	elif bank_mode:
		details.set_hint(Lang.t("Guarde itens da mochila e retire em qualquer cidade. Marque Todas as unidades para transferir a quantidade inteira do item escolhido."))
	else:
		details.set_hint(Lang.t("Navegue pelos itens para ver detalhes, preço de venda e a comparação com o que você tem equipado."))
	_all_units.visible = bank_mode
	_all_units.button_pressed = false
	_cols.get_node("BuyCol/BuyTitle").text = Lang.t("Guardado") if not _piece.is_empty() else (Lang.t("Cofre") if bank_mode else Lang.t("Comprar"))
	_cols.get_node("SellCol/SellTitle").text = Lang.t("Mochila") if bank_mode else Lang.t("Vender")
	_write_hint()
	_player_inventory = _find_player_inventory()
	if _player_inventory == null:
		push_error("ShopPanel: player.Inventory não encontrado")
		return
	if not _player_inventory.changed.is_connected(_queue_refresh):
		_player_inventory.changed.connect(_queue_refresh)
	shop_name_label.text = Lang.t("Banco · Cofre compartilhado") if bank_mode else _shop_data.get("name", Lang.t("Loja"))
	if not bank_mode and _shop_data.has("faction"):
		var faction: String = _shop_data.faction
		shop_name_label.text += "  ·  " + Reputation.rank_name(faction, Reputation.rank(faction))
		details.set_hint(Lang.t("Entregue missões para subir de rank. Veja as missões e os itens na aba Ranks do personagem."))
	if not bank_mode and _shop_data.has("discount"):
		shop_name_label.text += Lang.t("  ·  %d%% de desconto da corte") % roundi(float(_shop_data.discount) * 100)
	show()
	UIPause.acquire(self)
	_refresh()
	details.clear()
	UIFocus.focus_first($Root)

func _find_player_inventory() -> Inventory:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return null
	return player.get_node_or_null("Inventory") as Inventory

func _sell_ratio() -> float:
	return float(_shop_data.get("sell_price_ratio", 0.5))

## Inventário mudou: reconstrói uma vez só, no fim do frame.
func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_deferred_refresh.call_deferred()

func _deferred_refresh() -> void:
	_refresh_queued = false
	if visible and _player_inventory != null:
		_refresh()

func _refresh() -> void:
	var memo := UIFocus.remember($Root)
	gold_label.text = Lang.t("Ouro: %d") % _player_inventory.gold
	if not _piece.is_empty():
		var limit: int = Housing.storage_of(_piece.kind)
		shop_name_label.text = Housing.name_of(_piece)
		gold_label.text = Lang.t("%d / %d espaços") % [Housing.used_slots(_piece), limit]
		_bank_list(buy_list, _piece.items, true)
		var bag := _bag_totals()
		for id: String in bag.keys():
			if not Housing.can_leave(id):
				bag.erase(id)
		_bank_list(sell_list, bag, false)
	elif _bank_mode:
		_bank_list(buy_list, _player_inventory.bank, true)
		_bank_list(sell_list, _bag_totals(), false)
	else:
		_rebuild_buy_list()
		_rebuild_sell_list()
	UIFocus.restore($Root, memo)
	details.refresh()

func _clear(list: Container) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()

func _rebuild_buy_list() -> void:
	_clear(buy_list)
	var faction := String(_shop_data.get("faction", ""))
	var catalog: Array = _shop_data.get("stock", [])
	if not faction.is_empty():
		catalog = Reputation.stock(faction)
	for entry in catalog:
		var item_id := String(entry["item_id"])
		var price := int(entry["price"])
		var sub := "%d g" % price
		if ItemDB.get_item(item_id).get("type") == "furniture":
			sub += "  ·  " + HousePiece.describe(ItemDB.get_item(item_id).kind)
		var sub_color := ""
		var btn := _make_button(Lang.t("Comprar"), item_id)
		btn.disabled = _player_inventory.gold < price
		if not faction.is_empty() and Reputation.rank(faction) < int(entry.rank):
			btn.disabled = true
			btn.text = "Rank %d" % int(entry.rank)
			btn.add_theme_color_override("font_disabled_color", Color("fff0c8"))
			btn.add_theme_color_override("font_outline_color", Color("2a170c"))
			btn.add_theme_constant_override("outline_size", 6)
			sub += "  ·  exige " + Reputation.rank_name(faction, int(entry.rank))
			sub_color = ItemDB.COLOR_BAD
		elif btn.disabled:
			sub += Lang.t("  ·  faltam %d g") % (price - _player_inventory.gold)
			sub_color = ItemDB.COLOR_BAD
		UIFocus.set_key(btn, "buy:" + item_id)
		btn.pressed.connect(_on_buy_pressed.bind(item_id, price))
		buy_list.add_child(_make_row(item_id, String(ItemDB.get_item(item_id).get("name", item_id)), sub, sub_color, btn))

func _bank_list(list: VBoxContainer, items: Dictionary, stored: bool) -> void:
	_clear(list)
	if items.is_empty():
		var empty := Label.new()
		empty.theme_type_variation = &"MutedLabel"
		empty.text = Lang.t("Mochila vazia.") if not stored else (Lang.t("Cofre vazio.") if _piece.is_empty() else Lang.t("Nada guardado."))
		list.add_child(empty)
	for id: String in items:
		var btn := _make_button(Lang.t("Retirar") if stored else Lang.t("Guardar"), id)
		UIFocus.set_key(btn, ("bank:" if stored else "bag:") + id)
		btn.pressed.connect(_transfer.bind(id, stored))
		var title := String(ItemDB.get_item(id).get("name", id))
		list.add_child(_make_row(id, title, Lang.t("Quantidade: %d") % items[id], "", btn))

func _transfer(id: String, stored: bool) -> void:
	var inv := _player_inventory
	if not _bank_mode or inv == null:
		return
	if not _piece.is_empty():
		var have := int(_piece.items.get(id, 0)) if stored else inv.count_item(id)
		var count := have if _all_units.button_pressed else 1
		var problem := Housing.take(_piece_city, _piece, id, count) if stored else Housing.store(_piece_city, _piece, id, count)
		if not problem.is_empty():
			EventBus.toast_requested.emit(problem)
		return
	if stored:
		var amount := int(inv.bank.get(id, 0)) if _all_units.button_pressed else 1
		if not inv.withdraw(id, amount):
			EventBus.toast_requested.emit(Lang.t("Sem espaço na mochila para essa quantidade."))
	else:
		inv.deposit(id, inv.count_item(id) if _all_units.button_pressed else 1)

func _bag_totals() -> Dictionary:
	# Agrega inventário por item_id pra mostrar 1 linha por tipo.
	var totals: Dictionary = {}
	for slot: Dictionary in _player_inventory.slots:
		if slot.has("item_id"):
			var id: String = slot["item_id"]
			totals[id] = int(totals.get(id, 0)) + int(slot["count"])
	return totals

func _rebuild_sell_list() -> void:
	_clear(sell_list)
	var ratio := _sell_ratio()
	var totals := _bag_totals()
	var ids := totals.keys()
	var mode: String = SELL_ORDER[_sort_sell.selected]
	ids.sort_custom(func(a: String, b: String): return ItemDB.sort_before(a, b, mode))
	for item_id: String in ids:
		var item := ItemDB.get_item(item_id)
		# Ouro e itens de quest não são vendáveis.
		if item.get("type") == "currency" or item.get("type") == "quest":
			continue
		var unit_price: int = ItemDB.sell_price(item_id, ratio)
		var count: int = totals[item_id]
		var btn := _make_button(Lang.t("Vender 1"), item_id)
		UIFocus.set_key(btn, "sell:" + item_id)
		btn.pressed.connect(_on_sell_pressed.bind(item_id, unit_price))
		# A quantidade fica na 2ª linha: no nome, os compridos a escondiam.
		var sub := Lang.t("%d g cada") % unit_price
		if count > 1:
			sub = "%s · x%d" % [sub, count]
		sell_list.add_child(_make_row(item_id, String(item.get("name", item_id)), sub, "", btn))
	if sell_list.get_child_count() == 0:
		var empty := Label.new()
		empty.theme_type_variation = &"MutedLabel"
		empty.text = Lang.t("Nada para vender.")
		sell_list.add_child(empty)

func _make_button(text: String, item_id: String) -> ItemButton:
	var btn := ItemButton.new()
	btn.text = text
	btn.item_id = item_id
	btn.sell_ratio = _sell_ratio()
	btn.custom_minimum_size = Vector2(96, 0)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.item_hovered.connect(_on_item_hovered)
	return btn

## Linha: [ícone] [nome / preço] [botão]. O ícone é sempre o 1º filho (as
## suítes de teste conferem isso).
func _make_row(item_id: String, title: String, sub: String, sub_color: String, btn: Button) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.texture = SpriteLookup.for_item(item_id)
	icon.custom_minimum_size = ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	var name_l := ItemLabel.new()
	name_l.item_id = item_id
	name_l.sell_ratio = _sell_ratio()
	name_l.text = title
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.add_theme_color_override("font_color", Color(ItemDB.tier_color(item_id)))
	name_l.item_hovered.connect(_on_item_hovered)
	texts.add_child(name_l)
	var sub_l := Label.new()
	sub_l.theme_type_variation = &"MutedLabel"
	sub_l.text = sub
	sub_l.clip_text = true
	sub_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not sub_color.is_empty():
		sub_l.add_theme_color_override("font_color", Color(sub_color))
	texts.add_child(sub_l)
	row.add_child(texts)
	row.add_child(btn)
	return row

func _on_item_hovered(item_id: String) -> void:
	details.show_item(item_id, _sell_ratio())

func _on_buy_pressed(item_id: String, price: int) -> void:
	if not visible or _bank_mode or _player_inventory == null:
		return
	var stock: Array = _shop_data.get("stock", [])
	if _shop_data.has("faction"):
		stock = ShopDB.get_shop("rank_" + String(_shop_data.faction)).stock
	if not stock.any(func(e): return e.item_id == item_id and int(e.price) == price):
		return
	if not _player_inventory.spend_gold(price):
		return
	var leftover := _player_inventory.add_item(item_id, 1)
	if leftover > 0:
		# Inventário cheio — devolve o ouro.
		_player_inventory.add_item("gold_coin", price)
		push_warning("Inventário cheio: compra cancelada.")
		EventBus.toast_requested.emit(Lang.t("Inventário cheio — compra cancelada."))
		return
	EventBus.world_event.emit("buy")

func _on_sell_pressed(item_id: String, unit_price: int) -> void:
	if ItemDB.is_legendary(item_id):
		_ask_legendary(item_id, unit_price)
		return
	_sell(item_id, unit_price)

func _sell(item_id: String, unit_price: int) -> void:
	if _player_inventory == null or not _player_inventory.remove_item(item_id, 1):
		return
	_player_inventory.add_item("gold_coin", unit_price)
	EventBus.world_event.emit("sell")

# --- confirmação de venda de lendário -----------------------------------------

func _build_confirm() -> void:
	_confirm = Control.new()
	_confirm.name = "LegendaryConfirm"
	_confirm.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm.visibility_changed.connect(func(): details.set_process(not _confirm.visible))
	_confirm.hide()
	add_child(_confirm)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(center)
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(440, 0)
	center.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	box.add_child(v)
	var title := Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = Lang.t("Vender item lendário?")
	v.add_child(title)
	_confirm_label = Label.new()
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_confirm_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_confirm_no = Button.new()
	_confirm_no.text = Lang.t("Cancelar")
	_confirm_no.pressed.connect(confirm_legendary_sale.bind(false))
	row.add_child(_confirm_no)
	_confirm_yes = Button.new()
	_confirm_yes.text = Lang.t("Vender")
	_confirm_yes.pressed.connect(confirm_legendary_sale.bind(true))
	row.add_child(_confirm_yes)

func _ask_legendary(item_id: String, unit_price: int) -> void:
	_pending_item = item_id
	_pending_price = unit_price
	var item_name := String(ItemDB.get_item(item_id).get("name", item_id))
	_confirm_label.text = Lang.t("%s é único: depois de vendido, não volta a cair neste jogo.\nVender por %d de ouro?") % [item_name, unit_price]
	_confirm.show()
	_confirm_no.grab_focus()  # padrão seguro: Cancelar

## Item lendário esperando confirmação ("" = nenhum).
func pending_legendary() -> String:
	return _pending_item if _confirm and _confirm.visible else ""

## Responde a confirmação: true vende, false cancela.
func confirm_legendary_sale(yes: bool) -> void:
	var item_id := _pending_item
	var price := _pending_price
	_pending_item = ""
	_pending_price = 0
	if _confirm:
		_confirm.hide()
	if yes and not item_id.is_empty():
		_sell(item_id, price)
	if visible:
		for btn in sell_list.find_children("*", "Button", true, false):
			if btn.get_meta("focus_key", "") == "sell:" + item_id:
				btn.grab_focus()
				return
		UIFocus.focus_first($Root)

func _close() -> void:
	if _player_inventory and _player_inventory.changed.is_connected(_queue_refresh):
		_player_inventory.changed.disconnect(_queue_refresh)
	_player_inventory = null
	_shop_data = {}
	_piece = {}
	_pending_item = ""
	if _confirm:
		_confirm.hide()
	hide()
	get_viewport().gui_release_focus()
	UIPause.release(self)
	EventBus.shop_closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _confirm and _confirm.visible:
		if event.is_action_pressed("ui_cancel"):
			confirm_legendary_sale(false)
			get_viewport().set_input_as_handled()
		return
	# `interact` só fecha pelo teclado (E): no gamepad ele é o botão A, que
	# confirma o botão focado.
	if event.is_action_pressed("ui_cancel") or (event.is_action_pressed("interact") and not UIFocus.is_joypad(event)):
		_close()
		get_viewport().set_input_as_handled()
