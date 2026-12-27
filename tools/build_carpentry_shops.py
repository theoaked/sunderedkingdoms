"""Gera data/shops/carpintaria.json: uma carpintaria por cidade com corte,
com toda a mobília daquele estilo. Rode depois de mudar os itens ou preços
em data/items/furniture.json."""
import json
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "data"
NAMES = {
    "bastiao": "Carpintaria do Carvalho",
    "altarrubra": "Carpintaria da Colheita",
    "porto_bruma": "Carpintaria do Estaleiro",
    "solmorto": "Marcenaria das Treliças",
    "fortefrio": "Carpintaria do Pinho",
}

items = json.loads((DATA / "items/furniture.json").read_text(encoding="utf-8"))
shops = {}
for city, name in NAMES.items():
    stock = [{"item_id": id, "price": int(item["value"])} for id, item in items.items() if item["style"] == city]
    shops["market_carpintaria_" + city] = {"name": name, "sell_price_ratio": 0.5, "stock": stock}
text = json.dumps(shops, ensure_ascii=False, indent="\t") + "\n"
(DATA / "shops/carpintaria.json").write_text(text, encoding="utf-8", newline="\n")
print({shop: len(data["stock"]) for shop, data in shops.items()})
