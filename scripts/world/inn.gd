class_name Inn
extends RefCounted
## Estalagens: conversa do estalajadeiro (página de diálogo por script, ver
## dialogue_panel.gd) e estoque do comerciante viajante.
##
## O quarto fica em `Housing.rents`; dormir é com a cama (scripts/world/bed.gd).

const WELCOME := {
	"bastiao": "Bem-vindo ao Galho Dourado. Tem sopa no fogo e lençol limpo nas camas.",
	"altarrubra": "Entre, entre! No Feixe de Trigo ninguém dorme de estômago vazio.",
	"porto_bruma": "A Âncora Seca recebe marujo e andarilho. Só não reclame do barulho do cais.",
	"solmorto": "Sombra, água fresca e almofada. No Oásis de Cedro o sol fica do lado de fora.",
	"fortefrio": "Feche a porta, o frio entra! No Lobo Adormecido a lareira nunca apaga.",
}

## Peças e provisões que o viajante expõe por dia.
const GEAR_COUNT := 8
const GOODS_COUNT := 4
const MARKUP := 1.25
const TRADER_PREFIX := "inn_trader_"

# ------------------------------------------------------------ estalajadeiro

static func page(npc: NPC) -> Dictionary:
	var city := npc.npc_id.trim_prefix("inn_keeper_")
	var leave := {"label": "Até logo.", "action": "close"}
	var lines: Array = [WELCOME[city]]
	if Housing.has_room(city):
		lines.append("Seu quarto está pago até o meio-dia de %s. Escolha uma cama livre e descanse." % _checkout_day(city))
		return {"lines": lines, "choices": [leave]}
	var price := Housing.rent_price(city)
	if price == 0:
		lines.append("Para quem defende a cidade, o quarto é por conta da casa até o meio-dia de amanhã. Dormir numa boa cama dá +10% de XP por 24 horas.")
	else:
		lines.append("O quarto custa %d de ouro e vale até o meio-dia de amanhã. Quem dorme numa boa cama acorda disposto: +10%% de XP por 24 horas." % price)
	if not GameClock.can_sleep():
		lines.append("Mas você acordou faz pouco. O sono só volta 12 horas depois da última cama.")
	var gold := _gold(npc)
	if gold < price:
		lines.append("Faltam %d de ouro." % (price - gold))
		return {"lines": lines, "choices": [leave]}
	return {"lines": lines, "choices": [{"label": "Alugar um quarto · %d de ouro" % price if price > 0 else "Pegar a chave do quarto", "action": "page", "arg": "rent"}, leave]}

static func choose(npc: NPC, arg: Variant) -> bool:
	return arg == "rent" and Housing.rent(npc.npc_id.trim_prefix("inn_keeper_"))

static func _checkout_day(city: String) -> String:
	return "hoje" if Housing.rented_left(city) < GameClock.DAY - fposmod(GameClock.minutes, GameClock.DAY) else "amanhã"

static func _gold(npc: Node) -> int:
	var player := npc.get_tree().get_first_node_in_group("player")
	return player.get_node("Inventory").gold if player else 0

# ------------------------------------------------------ comerciante viajante

## Loja do dia: mercadoria vendida em outras cidades com corte e que os
## mercados desta não têm. O sorteio depende só da cidade e do dia, então
## fechar e abrir a loja, ou recarregar o jogo, não muda o estoque.
static func trader_shop(shop_id: String, shops: Dictionary) -> Dictionary:
	var city := shop_id.trim_prefix(TRADER_PREFIX)
	var local := {}
	var prices := {}
	for id: String in shops:
		var place := _market_city(id)
		if place.is_empty():
			continue
		for entry: Dictionary in shops[id].stock:
			if place == city:
				local[entry.item_id] = true
			else:
				prices[entry.item_id] = maxi(int(entry.price), int(prices.get(entry.item_id, 0)))
	var gear: Array = []
	var goods: Array = []
	for item: String in prices:
		if local.has(item) or not ShopDB.sells(item, shop_id):
			continue
		(gear if ItemDB.is_equipable(item) else goods).append(item)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s/%d" % [city, GameClock.day()])
	var stock: Array = []
	for item: String in _draw(goods, GOODS_COUNT, rng) + _draw(gear, GEAR_COUNT, rng):
		stock.append({"item_id": item, "price": int(ceilf(prices[item] * MARKUP / 5.0)) * 5})
	return {"name": "Mercadorias de longe", "sell_price_ratio": 0.5, "stock": stock}

## Cidade de uma loja de mercado de equipamento ou poções ("" = outra loja).
static func _market_city(shop_id: String) -> String:
	for service in ["armas", "pocoes", "armaduras", "magia"]:
		if shop_id.begins_with("market_%s_" % service):
			return shop_id.trim_prefix("market_%s_" % service)
	return ""

static func _draw(pool: Array, count: int, rng: RandomNumberGenerator) -> Array:
	pool.sort()
	var out: Array = []
	while out.size() < count and not pool.is_empty():
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out
