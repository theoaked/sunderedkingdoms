extends Node
## Casas do jogador, quartos de estalagem e taverna, e a residência (para onde
## o Retorno leva, scripts/world/recall.gd): o que é dele, o que está mobiliado
## e em quais camas ele pode dormir.
##
## Os lotes vêm de data/house_furniture.json (gerado por build_overworld).
## Uma casa por cidade com corte; a escritura exige as missões da corte.

signal changed(city: String)
## Móvel colocado, movido ou recolhido, ou conteúdo alterado.
signal furnished(city: String)
## Pedidos de tela feitos por um móvel (loja/banco e painel de exposição).
signal storage_requested(city: String, piece: Dictionary)
signal display_requested(city: String, piece: Dictionary)

const LOTS_PATH := "res://data/house_furniture.json"
const CITIES := ["bastiao", "altarrubra", "porto_bruma", "solmorto", "fortefrio"]
const PRICES := {"bastiao": 12000, "altarrubra": 20000, "porto_bruma": 25000, "solmorto": 35000, "fortefrio": 50000}
const RENTS := {"bastiao": 40, "altarrubra": 70, "porto_bruma": 90, "solmorto": 120, "fortefrio": 160}
const CHECKOUT_HOUR := 12
## Ordem ao girar um móvel (sentido horário).
const FACINGS := ["s", "w", "n", "e"]
const IN_THE_WAY := "Há algo no caminho."
const NEIGHBORS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

## Cidade -> {"furniture": [móvel]}. Móvel = {kind, style, cell: Vector2i,
## facing, items: {id: n} (guardados), shown: [id ou ""] (expostos)}.
var owned: Dictionary = {}
## Itens que não couberam em lugar nenhum ao carregar (móvel ou item que o
## jogo não conhece mais). Voltam ao banco assim que for possível.
var lost: Dictionary = {}
## Cidade -> minuto do GameClock em que o quarto vence.
var rents: Dictionary = {}
## Assentamento cuja taverna é a residência ("" = nenhuma escolhida ainda).
var residence := ""
## Segundos de jogo até o Retorno ficar pronto.
var recall_left := 0.0

var _lots: Dictionary = {}

func _ready() -> void:
	if FileAccess.file_exists(LOTS_PATH):
		var data = Lang.json(LOTS_PATH)
		if data is Dictionary:
			_lots = data
	furnished.connect(func(_city): Grid.refresh_furniture())
	changed.connect(func(_city): Grid.refresh_furniture())

# ------------------------------------------------------------------ lotes

## {interior: Rect2i, door: Vector2i, sign: Vector2i} ou {} sem casa à venda.
func house(city: String) -> Dictionary:
	var lot: Dictionary = _lots.get("houses", {}).get(city, {})
	if lot.is_empty():
		return {}
	return {"interior": _rect(lot.interior), "door": _cell(lot.door), "sign": _cell(lot.sign)}

## {rect: Rect2i, beds: Array[Vector2i], door: Vector2i} ou {} sem estalagem
## nem taverna.
func inn(city: String) -> Dictionary:
	var lot: Dictionary = _lots.get("inns", {}).get(city, {})
	if lot.is_empty():
		return {}
	return {"rect": _rect(lot.rect), "beds": lot.beds.map(_cell), "door": _cell(lot.door)}

## Cidades e vilas com estalagem ou taverna.
func inns() -> Array:
	return _lots.get("inns", {}).keys()

## Cidade cuja casa à venda contém a célula ("" = nenhuma).
func house_at(cell: Vector2i) -> String:
	for city: String in CITIES:
		var lot := house(city)
		if not lot.is_empty() and lot.interior.has_point(cell):
			return city
	return ""

func inn_at(cell: Vector2i) -> String:
	for place: String in inns():
		if inn(place).rect.has_point(cell):
			return place
	return ""

static func _cell(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

static func _rect(a: Array) -> Rect2i:
	return Rect2i(int(a[0]), int(a[1]), int(a[2]), int(a[3]))

# ------------------------------------------------------------------ casa

func price(city: String) -> int:
	return PRICES.get(city, 0)

func owns(city: String) -> bool:
	return owned.has(city)

## Missões da corte exigidas pela escritura. Em Altarrubra o regente não vende:
## a casa abre com o trono restaurado, sem exigir mais nada do Herói.
func required_quests(city: String) -> Array:
	if city == "altarrubra":
		if not Story.has_queen():
			return [Story.CROWN_QUEST]
		if Reputation.rank("court_altarrubra") >= 6:
			return []
	return ["court_%s_1" % city, "court_%s_2" % city]

func quests_done(city: String) -> bool:
	return required_quests(city).all(func(id): return QuestLog.get_status_string(id) == "completed")

func can_buy(city: String) -> bool:
	return PRICES.has(city) and not owns(city) and quests_done(city)

func buy(city: String) -> bool:
	var inv := _inventory()
	if not can_buy(city) or inv == null or not inv.spend_gold(price(city)):
		return false
	owned[city] = {"furniture": []}
	changed.emit(city)
	return true

# ---------------------------------------------------------------- mobília

func pieces(city: String) -> Array:
	return owned[city].furniture if owned.has(city) else []

static func rect_of(piece: Dictionary) -> Rect2i:
	return Rect2i(piece.cell, FurnitureArt.size(piece.kind, piece.facing))

## Pilhas que o móvel guarda (0 = não guarda).
static func storage_of(kind: String) -> int:
	return FurnitureArt.info(kind).storage

## Móvel na célula ({} = nenhum). O tapete só responde se não há outro em cima.
func piece_at(city: String, cell: Vector2i) -> Dictionary:
	var found := {}
	for piece: Dictionary in pieces(city):
		if rect_of(piece).has_point(cell) and (found.is_empty() or piece.kind != "rug"):
			found = piece
	return found

## Células sólidas de todas as casas do jogador (ver Grid.refresh_furniture).
func solid_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for city: String in owned:
		out.append_array(_solids(city))
	return out

func _solids(city: String, except := {}) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for piece: Dictionary in pieces(city):
		if not is_same(piece, except) and FurnitureArt.info(piece.kind).solid:
			out.append_array(_cells(rect_of(piece)))
	return out

static func _cells(rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			out.append(Vector2i(x, y))
	return out

## Por que o móvel não pode ficar ali ("" = pode). `except` é o próprio
## móvel quando está mudando de lugar.
func place_refusal(city: String, kind: String, cell: Vector2i, facing: String, except := {}) -> String:
	var lot := house(city)
	if lot.is_empty() or not owns(city):
		return Lang.t("Esta casa não é sua.")
	var interior: Rect2i = lot.interior
	var area := Rect2i(cell, FurnitureArt.size(kind, facing))
	if not interior.encloses(area):
		return Lang.t("Não cabe aqui.")
	for piece: Dictionary in pieces(city):
		if not is_same(piece, except) and (piece.kind == "rug") == (kind == "rug") and rect_of(piece).intersects(area):
			return Lang.t("Já há um móvel aqui.")
	if kind == "rug":
		return ""
	var entry := _entry(lot)
	if area.has_point(entry):
		return Lang.t("Bloqueia a porta.")
	if not FurnitureArt.info(kind).solid:
		return ""
	var blocked := {}
	for c in _solids(city, except):
		blocked[c] = true
	for c in _cells(area):
		if Grid.is_occupied(c) or _pickup_at(c):
			return Lang.t(IN_THE_WAY)
		blocked[c] = true
	var reached := {entry: true}
	var queue: Array[Vector2i] = [entry]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for dir in NEIGHBORS:
			var next := c + dir
			if interior.has_point(next) and not blocked.has(next) and not reached.has(next):
				reached[next] = true
				queue.append(next)
	if reached.size() + blocked.size() < interior.get_area():
		return Lang.t("Fecha a passagem para uma parte da casa.")
	return ""

## Item largado no chão, que ficaria preso debaixo do móvel.
func _pickup_at(cell: Vector2i) -> bool:
	var map := WorldManager.get_current_map()
	return map != null and map.get_children().any(func(n: Node):
		return n is Area2D and "item_id" in n and n.visible and Grid.world_to_cell(n.global_position) == cell)

## Célula do piso colada na porta.
static func _entry(lot: Dictionary) -> Vector2i:
	var interior: Rect2i = lot.interior
	return lot.door.clamp(interior.position, interior.end - Vector2i.ONE)

## Tira o item da mochila e monta o móvel. "" = colocado; senão, o motivo.
func place(city: String, item_id: String, cell: Vector2i, facing: String) -> String:
	var item := ItemDB.get_item(item_id)
	var inv := _inventory()
	if item.get("type") != "furniture" or inv == null or not inv.has_item(item_id):
		return Lang.t("Você não tem este móvel.")
	var refusal := place_refusal(city, item.kind, cell, facing)
	if refusal.is_empty():
		pieces(city).append(_new_piece(item.kind, item.style, cell, facing))
		inv.remove_item(item_id, 1)
		furnished.emit(city)
	return refusal

func move(city: String, piece: Dictionary, cell: Vector2i, facing: String) -> String:
	var refusal := place_refusal(city, piece.kind, cell, facing, piece)
	if refusal.is_empty():
		piece.cell = cell
		piece.facing = facing
		furnished.emit(city)
	return refusal

## Devolve à mochila o móvel e tudo que há nele, ou nada.
func pick_up(city: String, piece: Dictionary) -> String:
	var inv := _inventory()
	var index := index_of(city, piece)
	if inv == null or index < 0:
		return Lang.t("Este móvel não está mais aqui.")
	var load_out: Array = [{"item_id": item_of(piece), "count": 1}]
	load_out.append_array(contents(piece))
	if not inv.can_fit_all(load_out):
		return Lang.t("Falta espaço na mochila para o móvel%s.") % ("" if load_out.size() == 1 else Lang.t(" e o que está nele"))
	pieces(city).remove_at(index)
	for entry: Dictionary in load_out:
		inv.add_item(entry.item_id, entry.count)
	furnished.emit(city)
	return ""

static func item_of(piece: Dictionary) -> String:
	return "furn_%s_%s" % [piece.kind, piece.style]

static func name_of(piece: Dictionary) -> String:
	return ItemDB.get_item(item_of(piece)).get("name", FurnitureArt.info(piece.kind).name)

## Tudo que está guardado ou exposto no móvel: [{item_id, count}].
static func contents(piece: Dictionary) -> Array:
	var out: Array = []
	for id: String in piece.items:
		out.append({"item_id": id, "count": int(piece.items[id])})
	for id: String in piece.shown:
		if not id.is_empty():
			out.append({"item_id": id, "count": 1})
	return out

## O jogador tem o item guardado ou exposto em alguma casa.
func holds(item_id: String) -> bool:
	return lost.has(item_id) or owned.keys().any(func(city): return pieces(city).any(
		func(piece): return piece.items.has(item_id) or item_id in piece.shown))

func index_of(city: String, piece: Dictionary) -> int:
	var list := pieces(city)
	for i in list.size():
		if is_same(list[i], piece):
			return i
	return -1

static func _new_piece(kind: String, style: String, cell: Vector2i, facing: String) -> Dictionary:
	var shown: Array = []
	shown.resize(FurnitureArt.slots(kind).size())
	shown.fill("")
	return {"kind": kind, "style": style, "cell": cell, "facing": facing, "items": {}, "shown": shown}

# ------------------------------------------------------- guardar e expor

## Itens de missão ficam com o jogador; moedas ficam na carteira.
static func can_leave(item_id: String) -> bool:
	return ItemDB.has_item(item_id) and not ItemDB.get_item(item_id).get("type") in ["quest", "currency"]

static func used_slots(piece: Dictionary) -> int:
	var used := 0
	for id: String in piece.items:
		used += ceili(float(piece.items[id]) / _stack(id))
	return used

static func _stack(item_id: String) -> int:
	return Inventory.MAX_STACK if ItemDB.has_item(item_id) and ItemDB.get_item(item_id).get("stack", false) else 1

## Mochila -> móvel. "" = guardado; senão, o motivo.
func store(city: String, piece: Dictionary, item_id: String, count := 1) -> String:
	var inv := _inventory()
	if inv == null or count <= 0 or index_of(city, piece) < 0 or not inv.has_item(item_id, count):
		return Lang.t("Você não tem este item.")
	if not can_leave(item_id):
		return Lang.t("Este item precisa ficar com você.")
	var before := int(piece.items.get(item_id, 0))
	piece.items[item_id] = before + count
	if used_slots(piece) > storage_of(piece.kind):
		if before > 0:
			piece.items[item_id] = before
		else:
			piece.items.erase(item_id)
		return Lang.t("Não há espaço para isso aqui.")
	inv.remove_item(item_id, count)
	furnished.emit(city)
	return ""

## Móvel -> mochila.
func take(city: String, piece: Dictionary, item_id: String, count := 1) -> String:
	var inv := _inventory()
	var stored := int(piece.items.get(item_id, 0))
	if inv == null or index_of(city, piece) < 0 or count <= 0 or count > stored:
		return Lang.t("Este item não está mais aqui.")
	if not inv.can_fit_all([{"item_id": item_id, "count": count}]):
		return Lang.t("Sem espaço na mochila para essa quantidade.")
	if stored == count:
		piece.items.erase(item_id)
	else:
		piece.items[item_id] = stored - count
	inv.add_item(item_id, count)
	furnished.emit(city)
	return ""

## O item pode ir no espaço `slot` do expositor?
static func can_show(piece: Dictionary, slot: int, item_id: String) -> bool:
	var slots := FurnitureArt.slots(piece.kind)
	if slot < 0 or slot >= slots.size() or not can_leave(item_id):
		return false
	return slots[slot].accepts in ["any", ItemDB.get_equip(item_id).get("slot", "")]

## Expõe um item da mochila no lugar do que estava ("" = só retira).
func show_item(city: String, piece: Dictionary, slot: int, item_id: String) -> String:
	var inv := _inventory()
	if inv == null or index_of(city, piece) < 0 or slot < 0 or slot >= piece.shown.size():
		return Lang.t("Este móvel não está mais aqui.")
	if not item_id.is_empty() and (not inv.has_item(item_id) or not can_show(piece, slot, item_id)):
		return Lang.t("Este item não pode ficar aqui.")
	var before: String = piece.shown[slot]
	# A troca libera o espaço do item que sai da mochila.
	var bag := inv.slots.duplicate(true)
	if not item_id.is_empty():
		_take_one(inv.slots, item_id)
	if not before.is_empty() and not inv.can_fit_all([{"item_id": before, "count": 1}]):
		inv.slots = bag
		return Lang.t("Sem espaço na mochila.")
	piece.shown[slot] = item_id
	if before.is_empty():
		inv.changed.emit()
	else:
		inv.add_item(before, 1)
	furnished.emit(city)
	return ""

static func _take_one(slots: Array, item_id: String) -> void:
	for i in slots.size():
		if slots[i].get("item_id", "") == item_id:
			slots[i].count -= 1
			if slots[i].count <= 0:
				slots[i] = {}
			return

# ------------------------------------------------------------------ quarto

func rent_price(city: String) -> int:
	return 0 if Reputation.free_room(city) else int(RENTS.get(city, _lots.get("inns", {}).get(city, {}).get("rent", 0)))

func rented_left(city: String) -> float:
	return maxf(0.0, float(rents.get(city, 0.0)) - GameClock.minutes)

func has_room(city: String) -> bool:
	return rented_left(city) > 0.0

## Aluga até o meio-dia seguinte. Quem chega de manhã fica até o outro dia.
func rent(city: String) -> bool:
	var inv := _inventory()
	if inn(city).is_empty() or has_room(city) or inv == null or not inv.spend_gold(rent_price(city)):
		return false
	rents[city] = GameClock.day() * GameClock.DAY + CHECKOUT_HOUR * 60.0
	changed.emit(city)
	return true

## Cama em `cell`: "" se o jogador pode dormir nela, ou o motivo da recusa.
func bed_refusal(cell: Vector2i) -> String:
	var city := house_at(cell)
	if not city.is_empty():
		return "" if owns(city) else Lang.t("Esta casa está à venda. Fale com quem governa a cidade.")
	city = inn_at(cell)
	if not city.is_empty():
		return "" if has_room(city) else Lang.t("Alugue um quarto com o estalajadeiro para dormir aqui.")
	return Lang.t("Esta cama tem dono.")

# -------------------------------------------------------------- residência

## Muda a residência. Dá para trocar quantas vezes quiser.
func set_residence(place: String) -> bool:
	if inn(place).is_empty():
		return false
	residence = place
	changed.emit(place)
	return true

## Célula da rua em frente à porta da taverna.
func doorstep(place: String) -> Vector2i:
	return inn(place).door + Vector2i.DOWN

# ------------------------------------------------------------------ save

func serialize() -> Dictionary:
	var homes := {}
	for city: String in owned:
		var list: Array = []
		for piece: Dictionary in pieces(city):
			var out: Dictionary = piece.duplicate(true)
			out.cell = [piece.cell.x, piece.cell.y]
			list.append(out)
		homes[city] = {"furniture": list}
	return {"owned": homes, "rents": rents.duplicate(), "lost": lost.duplicate(),
		"residence": residence, "recall_left": recall_left}

## Tolerante: móvel desconhecido, repetido ou fora da casa vira item no
## banco, com tudo que havia nele.
func deserialize(data: Dictionary) -> void:
	owned = {}
	rents = data.get("rents", {}).duplicate()
	lost = data.get("lost", {}).duplicate()
	residence = String(data.get("residence", ""))
	if inn(residence).is_empty():
		residence = ""
	recall_left = maxf(0.0, float(data.get("recall_left", 0.0)))
	var homes: Dictionary = data.get("owned", {})
	for city: String in homes:
		owned[city] = {"furniture": []}
		for entry: Dictionary in homes[city].get("furniture", []):
			_restore_piece(city, entry)
	changed.emit("")
	if not lost.is_empty():
		# O banco é carregado depois, com o jogador.
		_return_lost.call_deferred()

func _restore_piece(city: String, entry: Dictionary) -> void:
	var kind := String(entry.get("kind", ""))
	var known := FurnitureArt.has_kind(kind)
	var facing := String(entry.get("facing", ""))
	var piece := {"kind": kind, "style": String(entry.get("style", "")), "cell": _cell(entry.get("cell", [0, 0])), "facing": facing, "items": {}, "shown": []}
	if known:
		piece = _new_piece(kind, piece.style, piece.cell, facing)
	var items: Dictionary = entry.get("items", {})
	for id: String in items:
		if known and ItemDB.has_item(id) and storage_of(kind) > 0:
			piece.items[id] = int(items[id])
		else:
			_lose(id, int(items[id]))
	var shown: Array = entry.get("shown", [])
	for i in shown.size():
		if known and can_show(piece, i, shown[i]):
			piece.shown[i] = shown[i]
		elif not shown[i].is_empty():
			_lose(shown[i], 1)
	if known and facing in FACINGS \
			and place_refusal(city, kind, piece.cell, facing) in ["", Lang.t(IN_THE_WAY)]:
		pieces(city).append(piece)
		return
	_lose(item_of(piece), 1)
	for item: Dictionary in contents(piece):
		_lose(item.item_id, item.count)

func _lose(item_id: String, count: int) -> void:
	lost[item_id] = int(lost.get(item_id, 0)) + count

func _return_lost() -> void:
	var inv := _inventory()
	if inv == null:
		return
	var returned := false
	for id: String in lost.keys():
		if ItemDB.has_item(id):
			inv.bank[id] = int(inv.bank.get(id, 0)) + int(lost[id])
			lost.erase(id)
			returned = true
	if returned:
		inv.changed.emit()
		EventBus.toast_requested.emit(Lang.t("O que não coube mais na sua casa está no banco."))

func reset() -> void:
	deserialize({})

## Ouro na carteira do jogador.
func gold() -> int:
	var inv := _inventory()
	return inv.gold if inv else 0

func _inventory() -> Inventory:
	var player := get_tree().get_first_node_in_group("player")
	return player.get_node_or_null("Inventory") as Inventory if player else null
