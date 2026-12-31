extends RefCounted
## A peça do baú do chefe: mostra três de tipos diferentes e o jogador leva
## uma. As duas primeiras combinam com as skills dele; a terceira é um convite
## a mudar. As que ficam voltam da próxima vez que o chefe cair.

const TAKEN := "bau_levado_"
const STYLES := {
	"melee": ["blades", "heavy", "unarmed", "stealth"], "ranged": ["archery"],
	"magic": ["elemental", "shadow", "holy", "nature"], "guard": ["defense"],
}
const HINTS := {"melee": ["melee_", "punch_", "bleed", "counter"], "ranged": ["ranged_", "trap_"],
	"magic": ["magic_", "mana", "heal_power", "summon", "curse", "drain"], "guard": ["defense", "max_hp", "damage_reduction", "hp_regen"]}

static func is_boss_chest(chest_id: String) -> bool:
	return chest_id.ends_with("_reward")

static func is_piece(item_id: String) -> bool:
	return not ItemDB.get_item(item_id).get("equip", {}).is_empty()

static func taken(chest_id: String) -> Array:
	return Array(GameState.get_flag(TAKEN + chest_id, []))

static func take(chest_id: String, item_id: String) -> void:
	GameState.set_flag(TAKEN + chest_id, taken(chest_id) + [item_id])

## Tudo o que o baú ainda guarda para escolher.
static func left(chest_id: String) -> Array[String]:
	var def := WorldManager.get_chest(chest_id)
	var out: Array[String] = []
	var gone := taken(chest_id)
	var lists: Array = [def.get("items", [])] + def.get("by_class", {}).values()
	for list: Array in lists:
		for e: Dictionary in list:
			var id := String(e.item_id)
			if is_piece(id) and not id in out and not id in gone:
				out.append(id)
	return out

## Quanto a peça serve a cada estilo: {melee, ranged, magic, guard}, soma 1.
static func styles(item_id: String) -> Dictionary:
	var item := ItemDB.get_item(item_id)
	var equip: Dictionary = item.get("equip", {})
	var out := {"melee": 0.0, "ranged": 0.0, "magic": 0.0, "guard": 0.0}
	if float(equip.get("magic_power", 0)) > 0.0:
		out.magic += 3.0
	if equip.get("ranged", false):
		out.ranged += 4.0
	elif float(equip.get("attack", 0)) > 0.0 and out.magic == 0.0:
		out.melee += 4.0
	if String(equip.get("weapon_type", "")).contains("shield"):
		out.guard += 3.0
	out.guard += minf(3.0, float(equip.get("defense", 0)) / 4.0)
	for fx: Dictionary in item.get("effects", []):
		for mod: String in fx.get("mods", {}):
			for style: String in HINTS:
				if HINTS[style].any(func(h: String) -> bool: return mod.begins_with(h) or mod.contains(h)):
					out[style] += 1.0
	var total := 0.0
	for v: float in out.values():
		total += v
	for style: String in out:
		out[style] = out[style] / total if total > 0.0 else 0.25
	return out

## Afinidade da peça com quem abriu, de 0 a 1.
static func fit(item_id: String, stats: Stats) -> float:
	var mine := {}
	var most := 1.0
	for style: String in STYLES:
		mine[style] = 0.0
		for skill: String in STYLES[style]:
			mine[style] += float(stats.get_skill(skill))
		most = maxf(most, mine[style])
	var s := styles(item_id)
	var out := 0.0
	for style: String in s:
		out += s[style] * mine[style] / most
	return out

## Até três peças: [combina, combina, convite]. Tipos sempre diferentes
## enquanto o baú tiver tipos diferentes.
static func offer(chest_id: String, stats: Stats) -> Array[String]:
	var pool := left(chest_id)
	pool.sort_custom(func(a: String, b: String) -> bool:
		var fa := fit(a, stats)
		var fb := fit(b, stats)
		return fa > fb if not is_equal_approx(fa, fb) else int(ItemDB.get_item(a).get("value", 0)) > int(ItemDB.get_item(b).get("value", 0)))
	var out: Array[String] = []
	var types := {}
	for wanted in 3:
		var order := pool.duplicate()
		if wanted == 2:
			order.reverse()
		var pick := ""
		for id: String in order:
			if not id in out and not types.has(ItemDB.get_item(id).type):
				pick = id
				break
		if pick.is_empty() and types.size() > 1:
			for id: String in order:
				if not id in out:
					pick = id
					break
		if pick.is_empty():
			break
		out.append(pick)
		types[ItemDB.get_item(pick).type] = true
	return out

static func open_choice(tree: SceneTree, chest: Node2D, player: Node) -> void:
	var stats := player.get_node("Stats") as Stats
	var ids := offer(chest.chest_id, stats)
	var options := []
	for i in ids.size():
		var id := ids[i]
		var item := ItemDB.get_item(id)
		var lines: Array = [ItemDB.equip_summary(id)] + Array(ItemEffects.describe_lines(ItemDB.get_effects(id))).map(_plain)
		options.append({"title": String(item.name), "icon": _icon(id),
			"text": "%s\n%s" % [Lang.t("Combina com você") if i < 2 else Lang.t("Um convite a mudar"), "  ·  ".join(lines.filter(func(l: String) -> bool: return not l.is_empty()))],
			"call": func() -> void: chest.take_piece(id)})
	load("res://scenes/ui/choice_panel.gd").open(tree, String(WorldManager.get_chest(chest.chest_id).get("name", "")),
		Lang.t("Leve uma peça. As outras voltam ao baú quando o chefe cair de novo."), options)

static func _icon(id: String) -> Texture2D:
	var path := "res://assets/sprites/items/%s.png" % id
	return load(path) if ResourceLoader.exists(path) else null

## Sem as marcas de cor, que os botões não leem.
static func _plain(line: String) -> String:
	var marks := RegEx.create_from_string("\\[/?color[^\\]]*\\]")
	return marks.sub(line, "", true).replace("◆ ", "")
