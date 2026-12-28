class_name Inn
extends RefCounted
## Estalagens das cidades e tavernas das vilas: conversa do estalajadeiro
## (página de diálogo por script, ver dialogue_panel.gd), que aluga o quarto e
## faz do lugar a residência do jogador, e estoque do comerciante viajante.
##
## O quarto fica em `Housing.rents`; dormir é com a cama (scripts/world/bed.gd).

static var WELCOME := Lang.dict({
	"bastiao": "Bem-vindo ao Galho Dourado. Tem sopa no fogo e lençol limpo nas camas.",
	"altarrubra": "Entre, entre! No Feixe de Trigo ninguém dorme de estômago vazio.",
	"porto_bruma": "A Âncora Seca recebe marujo e andarilho. Só não reclame do barulho do cais.",
	"solmorto": "Sombra, água fresca e almofada. No Oásis de Cedro o sol fica do lado de fora.",
	"fortefrio": "Feche a porta, o frio entra! No Lobo Adormecido a lareira nunca apaga.",
	"musgo": "Entra e limpa os pés. O musgo é bem-vindo em toda a aldeia, menos no meu assoalho.",
	"corvos": "Se algum corvo pedir o seu pão, não dê. Ele volta com a família.",
	"lenhafria": "Senta perto do toco. É o único móvel da casa que já veio pronto.",
	"trigal": "Tem pão, tem caldo e tem cama. Do trigo ninguém reclama enquanto a boca está cheia.",
	"vau_sereno": "Do rio para cá é tudo mais calmo. Pelo menos até o tio Osborne pedir a segunda caneca.",
	"moinho": "A corda solta é só o nome da casa. A outra continua lá em cima, e ninguém mexe.",
	"ponte": "Metade dos fregueses ia para o outro lado. A ponte fez a minha freguesia.",
	"cruz": "Aqui se fala baixo e se bebe devagar. A cama é boa e ninguém pergunta por quem você está de luto.",
	"campo_ossos": "Descanso é só o nome, viajante. Aqui a gente acorda no dia seguinte.",
	"poco": "A água do poço é amarga. A minha eu trago do oásis, e cobro o burro.",
	"oasis": "Tâmara, sombra e uma cama. Quem pede mais do deserto não volta para contar.",
	"duna": "O vento levou metade da vila e deixou a metade que sabe cozinhar.",
	"escorpiao": "Sacuda as botas antes de calçar. É a única regra da casa.",
	"pedra_sol": "Ao meio-dia ninguém anda. Sente, beba e espere a pedra esfriar.",
	"pinhal": "Bata a neve dos ombros. O caldo está no fogo desde a primeira geada.",
	"nevasca": "Aberto? Está. É que a porta só destranca para quem bate três vezes. O frio bate uma.",
	"lareira": "Esta brasa é mais velha que eu. Ninguém nesta casa deixou apagar.",
})

## Peças e provisões que o viajante expõe por dia.
const GEAR_COUNT := 8
const GOODS_COUNT := 4
const MARKUP := 1.25
const TRADER_PREFIX := "inn_trader_"

# ------------------------------------------------------------ estalajadeiro

static func page(npc: NPC) -> Dictionary:
	var city := npc.npc_id.trim_prefix("inn_keeper_")
	var lines: Array = [WELCOME[city]]
	var choices: Array = []
	_offer_room(npc, city, lines, choices)
	if Housing.residence == city:
		lines.append(Lang.t("Sua residência é aqui. Onde quer que esteja, volte com %s.") % InputHints.hint("recall"))
	else:
		choices.append({"label": Lang.t("Fazer de %s a minha residência") % Travel.stop_name(city), "action": "page", "arg": "home"})
	choices.append({"label": Lang.t("Até logo."), "action": "close"})
	return {"lines": lines, "choices": choices}

static func _offer_room(npc: NPC, city: String, lines: Array, choices: Array) -> void:
	if Housing.has_room(city):
		lines.append(Lang.t("Seu quarto está pago até o meio-dia de %s. Escolha uma cama livre e descanse.") % _checkout_day(city))
		return
	var price := Housing.rent_price(city)
	if price == 0:
		lines.append(Lang.t("Para quem defende a cidade, o quarto é por conta da casa até o meio-dia de amanhã. Dormir numa boa cama dá +10% de XP por 24 horas."))
	else:
		lines.append(Lang.t("O quarto custa %d de ouro e vale até o meio-dia de amanhã. Quem dorme numa boa cama acorda disposto: +10%% de XP por 24 horas.") % price)
	if not GameClock.can_sleep():
		lines.append(Lang.t("Mas você acordou faz pouco. O sono só volta 12 horas depois da última cama."))
	var gold := _gold(npc)
	if gold < price:
		lines.append(Lang.t("Para o quarto, faltam %d de ouro.") % (price - gold))
	else:
		choices.append({"label": Lang.t("Alugar um quarto · %d de ouro") % price if price > 0 else Lang.t("Pegar a chave do quarto"), "action": "page", "arg": "rent"})

static func choose(npc: NPC, arg: Variant) -> bool:
	var place := npc.npc_id.trim_prefix("inn_keeper_")
	if arg != "home":
		return arg == "rent" and Housing.rent(place)
	EventBus.toast_requested.emit(Lang.t("Sua residência agora é %s.") % Travel.stop_name(place))
	return Housing.set_residence(place)

static func _checkout_day(city: String) -> String:
	return Lang.t("hoje") if Housing.rented_left(city) < GameClock.DAY - fposmod(GameClock.minutes, GameClock.DAY) else Lang.t("amanhã")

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
	return {"name": Lang.t("Mercadorias de longe"), "sell_price_ratio": 0.5, "stock": stock}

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
