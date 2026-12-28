extends RefCounted
## Passivas de área e de efeitos que ficam no chão, aplicadas num lugar só.
## `PerkSystem.ranked_spell` chama `apply` depois do rank: todo script que lê
## `radius`, `pulses`, `duration`… da magia já recebe o valor aumentado.
##
## Modificadores (Stats.get_mod), com teto na soma de todas as árvores:
##   area_radius_pct    raio (também `hit_radius`, `sub_radius` e a largura)
##   zone_duration_pct  tempo no chão (zonas, selos e estrepes)
##   zone_power_pct     dano, cura e veneno das zonas e dos selos
##   zone_rate_pct      pulsos mais frequentes (mais pulsos no mesmo tempo)

const CAPS := {"area_radius_pct": 0.6, "zone_duration_pct": 0.75, "zone_power_pct": 0.6, "zone_rate_pct": 0.4}
const RADIUS_KEYS := ["radius", "hit_radius", "sub_radius", "width"]
## Blocos visuais ou de alvo único: o alcance do salto da corrente não é área.
const SKIP := ["vfx", "ranged", "summon", "color"]
const SEAL_INTERVAL := 0.85

static func factors(stats: Node) -> Dictionary:
	var out := {}
	for key in CAPS:
		out[key] = clampf(float(stats.call("get_mod", key)), 0.0, CAPS[key]) if stats else 0.0
	return out

static func is_zone(spell: Dictionary) -> bool:
	return bool(spell.get("zone", false)) or spell.has("pulses")

## Cópia da magia com os fatores aplicados (a própria, se nada muda).
static func apply(spell: Dictionary, f: Dictionary) -> Dictionary:
	if f.values().all(func(v): return v <= 0.0):
		return spell
	var area := 1.0 + float(f.area_radius_pct)
	var out := _grow(spell, area)
	# Giros usam os 8 quadrados em volta; o golpe lê este fator.
	out["area_mult"] = area
	var time := 1.0 + float(f.zone_duration_pct)
	if out.has("lifetime"):
		out["lifetime"] = float(out["lifetime"]) * time
	if not is_zone(out):
		return out
	var force := 1.0 + float(f.zone_power_pct)
	var pace := 1.0 + float(f.zone_rate_pct)
	for key in ["damage", "heal"]:
		if out.has(key):
			out[key] = float(out[key]) * force
	if out.has("dot"):
		out["dot"]["dps"] = float(out["dot"]["dps"]) * force
	out["rank_power"] = float(out.get("rank_power", 1.0)) * force
	if out.has("pulses"):
		out["pulses"] = maxi(1, roundi(int(out["pulses"]) * time * pace))
		out["interval"] = SEAL_INTERVAL / pace
	else:
		out["duration"] = float(out["duration"]) * time
		out["every"] = float(out["every"]) / pace
	return out

static func _grow(d: Dictionary, area: float) -> Dictionary:
	var out := {}
	for key in d:
		var v: Variant = d[key]
		if v is Dictionary and not SKIP.has(key) and String(v.get("mode", "")) != "chain":
			out[key] = _grow(v, area)
		elif RADIUS_KEYS.has(key) and (v is float or v is int):
			out[key] = float(v) * area
		else:
			out[key] = v
	return out

## Maior raio da magia em px, inclusive o de um bloco (cura, maldição…). 0 = sem área.
static func reach(spell: Dictionary) -> float:
	var best := float(spell.get("radius", 0.0))
	for key in spell:
		if spell[key] is Dictionary and not SKIP.has(key) and String(spell[key].get("mode", "")) != "chain":
			best = maxf(best, float(spell[key].get("radius", 0.0)))
	return best

## Segundos que o efeito passa no chão (0 = não fica).
static func ground_time(spell: Dictionary) -> float:
	if spell.has("pulses"):
		return int(spell.pulses) * float(spell.get("interval", SEAL_INTERVAL))
	return float(spell.get("duration", 0.0)) if is_zone(spell) else 0.0

## Texto curto: "raio 2,6 quadrados, 7 s no chão" ("" sem área).
static func describe(spell: Dictionary) -> String:
	var parts: Array[String] = []
	var r := reach(spell)
	if r > 0.0:
		var shape := String(spell.get("shape", ""))
		parts.append(Lang.t("%s %s quadrados") % [Lang.t("alcance") if shape in ["cone", "line"] else Lang.t("raio"), _num(r / 32.0)])
	var t := ground_time(spell)
	if t > 0.0:
		parts.append(Lang.t("%s s no chão") % _num(t))
	return ", ".join(parts)

static func _num(v: float) -> String:
	return String.num(v, 1).trim_suffix(".0").replace(".", ",")
