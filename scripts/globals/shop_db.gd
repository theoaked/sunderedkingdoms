extends Node
## Carrega data/shops.json no boot. Cada loja tem `name`, `sell_price_ratio`
## (fração do `value` do item ao vender, ex: 0.5) e `stock` (array de
## `{item_id, price}`).
##
## Bastião vende equipamento comum. As demais lojas podem oferecer
## equipamento incomum e raro do próprio estoque. O comerciante viajante das
## estalagens (`inn_trader_<cidade>`) monta o estoque do dia em inn.gd.

const SHOPS_PATH := "res://data/shops.json"
const SHOPS_DIR := "res://data/shops"
const STARTING_SHOPS := ["general_store", "blacksmith_shop", "healer_shop", "mage_shop"]

var _shops: Dictionary = {}
var _filtered: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open(SHOPS_PATH, FileAccess.READ)
	if f == null:
		push_error("ShopDB: não consegui abrir %s" % SHOPS_PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ShopDB: %s não é um JSON object válido" % SHOPS_PATH)
		return
	_shops = parsed
	JsonDir.merge_into(_shops, SHOPS_DIR)

func get_shop(shop_id: String) -> Dictionary:
	if shop_id.begins_with(Inn.TRADER_PREFIX):
		return Inn.trader_shop(shop_id, _shops)
	if not _shops.has(shop_id):
		push_warning("ShopDB: shop_id desconhecido: %s" % shop_id)
		return {}
	if shop_id.begins_with("rank_"):
		# Só o catálogo é permanente. O estoque depende da partida atual.
		var faction := shop_id.trim_prefix("rank_")
		var level := Reputation.rank(faction)
		var offer: Dictionary = _shops[shop_id].duplicate()
		offer["faction"] = faction
		var off := Reputation.discount(faction.trim_prefix("court_").trim_prefix("market_guilda_"))
		if off > 0.0:
			offer["discount"] = off
		offer["stock"] = rank_catalog(faction).filter(func(e): return int(e.rank) <= level)
		return offer
	if not _filtered.has(shop_id):
		_filtered[shop_id] = true
		var shop: Dictionary = _shops[shop_id]
		shop["stock"] = shop.get("stock", []).filter(func(e): return sells(String(e.get("item_id", "")), shop_id))
	return _discounted(shop_id)

## Preço de quem tem posto na corte da cidade.
func _discounted(shop_id: String) -> Dictionary:
	var city := Reputation.city_of_shop(shop_id)
	var off := Reputation.discount(city) if not city.is_empty() else 0.0
	if off <= 0.0:
		return _shops[shop_id]
	var shop: Dictionary = _shops[shop_id].duplicate(true)
	shop["discount"] = off
	for entry: Dictionary in shop.stock:
		entry["price"] = _with_discount(entry.price, off)
	return shop

## Todas as ofertas do intendente. As que o posto já abre saem com o desconto
## da corte da cidade, também no arsenal da guilda; as trancadas, no preço de
## tabela. É a mesma lista na loja, na aba Ranks e na hora de cobrar.
func rank_catalog(faction: String) -> Array:
	var shop_id := "rank_" + faction
	var level := Reputation.rank(faction)
	var off := Reputation.discount(faction.trim_prefix("court_").trim_prefix("market_guilda_"))
	var out: Array = []
	for entry: Dictionary in _shops.get(shop_id, {}).get("stock", []):
		if not sells(entry.item_id, shop_id):
			continue
		var offer := entry.duplicate()
		if int(entry.rank) <= level:
			offer.price = _with_discount(entry.price, off)
		out.append(offer)
	return out

static func _with_discount(price: float, off: float) -> int:
	return maxi(1, ceili(price * (1.0 - off) - 0.0001))

static func sells(item_id: String, shop_id := "") -> bool:
	var faction := String(ItemDB.get_item(item_id).get("faction", ""))
	if not faction.is_empty():
		return shop_id == "rank_" + faction
	if shop_id.begins_with("rank_"):
		return false
	if not ItemDB.is_equipable(item_id):
		return true
	var tier := ItemDB.tier(item_id)
	if shop_id.is_empty() or shop_id in STARTING_SHOPS or shop_id.ends_with("_bastiao"):
		return tier == "common"
	return tier in ["common", "uncommon", "rare"]

func has_shop(shop_id: String) -> bool:
	return _shops.has(shop_id) or shop_id.begins_with(Inn.TRADER_PREFIX)
