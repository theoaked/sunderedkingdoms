extends Node
## Talentos. Autoload `PerkSystem`.
##
## Uma roda só, em `data/perks/wheel.json` (gerada por
## tools/build_skill_wheel.py): as 16 classes são os ramos da borda, e quanto
## mais perto do centro, mais forte e menos ligado a uma classe é o talento.
##
## Regras:
##  - o personagem nasce numa ORIGEM (`set_origin`), o nó inicial de uma classe;
##  - só se compra o vizinho de um talento já comprado (`links`). A origem de
##    outra classe não serve de passagem: só a pedra-chave Segunda Origem abre
##    mais uma;
##  - cada anel abre com um total de pontos gastos na roda (`rings`);
##  - `POINTS_PER_LEVEL` pontos por nível. Pequeno custa 1, notável 2, técnica 2
##    por rank, pedra-chave 3.
##
## Campos do nó:
##  - name, description, price (o preço da pedra-chave), area (nome do trecho)
##  - kind: "start" | "small" | "notable" | "active" | "keystone"
##  - type: "active" (concede a magia `spell`) ou "passive" (soma `effects`,
##    chaves lidas por Stats.get_mod)
##  - ring (1 na borda a 5 no centro), pos [x, y], cost, max_rank (padrão 1)
##  - origins: classes de onde o talento veio; skill: a que ele mais usa
##  - element: elemento da técnica (pedra-chave Elementos em Choque)
##  - rank_scaling {power_pct, duration_pct, cooldown_pct}: por rank acima de 1
##  - traits (textos) e rank_spell {rank: trecho da magia}: o que a técnica
##    herdou das que foram unidas a ela
##  - cooldown_perks: talentos que encurtam só esta técnica
##
## Estado (vai no save, em `player.perks`): origem, ranks e pontos livres.
##
## Magias conhecidas = as da base (classes.json) + as das técnicas compradas +
## as dos focos mágicos equipados. A barra (SpellCaster.loadout) é um
## subconjunto; se ela está cheia, `spell_needs_slot` pede um espaço à tela.
##
## `compute_modifiers()` soma os efeitos e SUBSTITUI os modificadores do Stats a
## cada compra, reset ou load: nada acumula.

signal points_changed(points: int)
signal perks_changed
## Técnica comprada com a barra cheia: a tela oferece a escolha do espaço.
signal spell_needs_slot(spell_id: String)

const WHEEL_PATH := "res://data/perks/wheel.json"
## Custo do reset no Mestre Arcano: max(RESET_MIN_COST, level * RESET_COST_PER_LEVEL).
const RESET_COST_PER_LEVEL := 40
const RESET_MIN_COST := 100
const POINTS_PER_LEVEL := 2
const SECOND_ORIGIN := "key_origin"
## O rank sozinho não reduz mais que 50%. Especialização e equipamento
## multiplicam o tempo restante, com piso de 30% da recarga original.
const MIN_COOLDOWN_MULT := 0.5
const MIN_FINAL_COOLDOWN := 0.30
## O que o poder do rank escala dentro da magia (em qualquer nível do
## dicionário): dano, cura, dano por segundo, vida de invocação, frações de
## dano/cura (com teto 1.0) e enfraquecimento.
const POWER_KEYS := ["damage", "amount", "heal", "dps", "flat", "hot", "hp", "mana_flat"]
const POWER_FRACTION_KEYS := ["pct", "heal_pct", "weaken", "weaken_pct", "bonus_pct", "punch_pct"]
## Blocos de modificador (buff/forma): valores positivos escalam com o poder.
const BUFF_BLOCKS := ["buff", "self_buff", "party_buff", "mods"]
## Durações escaladas por `duration_pct`.
const DURATION_KEYS := ["duration", "buff_duration", "hot_duration", "slow_duration"]
## Blocos que nunca escalam (visual, cores, regras fixas).
const SKIP_BLOCKS := ["vfx", "color", "tint", "requires_weapon", "bonus_vs_tag", "bonus_vs", "steal_gold", "execute", "pulse", "ranged", "portal", "enchant_slow"]
## Chaves de modificador "liga/desliga" que nunca escalam.
const NO_SCALE_KEYS := ["untargetable"]
## Tetos (frações) dos modificadores de buff escalados.
const BUFF_CAPS := {"damage_reduction_pct": 0.75, "dodge_chance": 0.75, "mana_shield_pct": 0.9, "crit_chance": 0.6}

## Passivas que aumentam raio, duração, força e ritmo das magias em área.
const AreaMods := preload("res://scripts/abilities/area_mods.gd")

var _wheel: Dictionary = {}
var _nodes: Dictionary = {}
var _around: Dictionary = {}    # perk_id -> Array[String] de vizinhos
var _by_spell: Dictionary = {}  # spell_id -> perk_id
## Anel mais fundo permitido -> {nó -> anterior no caminho mais barato}.
## Refeito quando os ranks mudam.
var _routes := {}

## Classe de origem ("" antes da criação do personagem).
var origin: String = ""
## perk_id -> rank (só os comprados; a origem conta como rank 1)
var ranks: Dictionary = {}
## Pontos livres pra gastar.
var points: int = 0

func _ready() -> void:
	load_wheel(Lang.json(WHEEL_PATH))
	perks_changed.connect(func(): _routes = {})
	EventBus.player_leveled_up.connect(_on_player_leveled_up)

func load_wheel(data: Dictionary) -> void:
	_wheel = data
	_nodes = data.get("nodes", {})
	_around = {}
	_by_spell = {}
	_routes = {}
	for id: String in _nodes:
		_around[id] = [] as Array[String]
		if _nodes[id].has("spell"):
			_by_spell[_nodes[id].spell] = id
	for pair: Array in data.get("links", []):
		_around[pair[0]].append(pair[1])
		_around[pair[1]].append(pair[0])

# --- Dados -------------------------------------------------------------------

func get_nodes() -> Dictionary:
	return _nodes

func get_perk(perk_id: String) -> Dictionary:
	return _nodes.get(perk_id, {})

func has_perk(perk_id: String) -> bool:
	return _nodes.has(perk_id)

func neighbors(perk_id: String) -> Array[String]:
	return _around.get(perk_id, [] as Array[String])

func links() -> Array:
	return _wheel.get("links", [])

func labels() -> Array:
	return _wheel.get("labels", [])

## As classes na ordem da borda, no sentido horário.
func all_class_ids() -> Array:
	return _wheel.get("classes", [])

func start_of(class_id: String) -> String:
	return class_id + "_start"

func kind(perk_id: String) -> String:
	return String(get_perk(perk_id).get("kind", ""))

func ring_of(perk_id: String) -> int:
	return int(get_perk(perk_id).get("ring", 1))

# --- Estado ------------------------------------------------------------------

func get_rank(perk_id: String) -> int:
	return int(ranks.get(perk_id, 0))

func max_rank(perk_id: String) -> int:
	return maxi(1, int(get_perk(perk_id).get("max_rank", 1)))

func perk_cost(perk_id: String) -> int:
	return maxi(0, int(get_perk(perk_id).get("cost", 1)))

## Pontos já gastos (soma rank × custo).
func spent_points() -> int:
	var total := 0
	for id: String in ranks:
		total += int(ranks[id]) * perk_cost(id)
	return total

# --- Anéis -------------------------------------------------------------------

## [{ring, points, name}] da borda ao centro.
func rings() -> Array:
	return _wheel.get("rings", [])

func ring_def(ring: int) -> Dictionary:
	for r: Dictionary in rings():
		if int(r.ring) == ring:
			return r
	return {"ring": ring, "points": 0, "name": ""}

func ring_open(ring: int) -> bool:
	return spent_points() >= int(ring_def(ring).points)

## Pontos que faltam gastar na roda para abrir o anel do nó (0 = aberto).
func ring_points_missing(perk_id: String) -> int:
	return maxi(0, int(ring_def(ring_of(perk_id)).points) - spent_points())

# --- Origem ------------------------------------------------------------------

## Nasce em `class_id`. Só antes de gastar o primeiro ponto.
func set_origin(class_id: String) -> bool:
	if not has_perk(start_of(class_id)) or spent_points() > 0:
		return false
	origin = class_id
	ranks = {start_of(class_id): 1}
	_changed()
	return true

## Origens que o personagem tem (duas com a Segunda Origem).
func owned_starts() -> Array[String]:
	var out: Array[String] = []
	for id: String in ranks:
		if kind(id) == "start":
			out.append(id)
	return out

# --- Compra ------------------------------------------------------------------

func _start_block_reason() -> String:
	if get_rank(SECOND_ORIGIN) > 0:
		return "" if owned_starts().size() < 2 else Lang.t("A Segunda Origem já foi escolhida.")
	return Lang.t("Outra origem: só a pedra-chave Segunda Origem abre mais uma.")

## Tem por onde chegar: algum vizinho comprado.
func is_connected_to_owned(perk_id: String) -> bool:
	return neighbors(perk_id).any(func(n: String) -> bool: return get_rank(n) > 0)

## "" se pode comprar 1 rank agora; senão o motivo (texto pro jogador).
func buy_block_reason(perk_id: String) -> String:
	if not has_perk(perk_id):
		return Lang.t("Talento desconhecido.")
	if get_rank(perk_id) >= max_rank(perk_id):
		return Lang.t("Já no máximo.")
	if kind(perk_id) == "start":
		return _start_block_reason()
	var missing := ring_points_missing(perk_id)
	if missing > 0:
		return ring_block_reason(perk_id, missing)
	if get_rank(perk_id) == 0 and not is_connected_to_owned(perk_id):
		return Lang.t("Compre antes um talento ligado a este.")
	if points < perk_cost(perk_id):
		return Lang.t("Pontos insuficientes.")
	return ""

func ring_block_reason(perk_id: String, missing: int) -> String:
	return Lang.t("O anel %s abre com mais %d pontos gastos na roda.") % [String(ring_def(ring_of(perk_id)).name), missing]

func can_buy(perk_id: String) -> bool:
	return buy_block_reason(perk_id).is_empty()

## Alcançável agora, tirando os pontos livres e o rank máximo.
func is_unlocked(perk_id: String) -> bool:
	if not has_perk(perk_id):
		return false
	if get_rank(perk_id) > 0:
		return true
	if kind(perk_id) == "start":
		return _start_block_reason().is_empty()
	return ring_points_missing(perk_id) == 0 and is_connected_to_owned(perk_id)

## Estado de cada talento para a tela: "maxed" | "partial" | "available" (dá
## para comprar) | "unlocked" (alcançável, sem pontos) | "locked".
func states() -> Dictionary:
	var spent := spent_points()
	var open := {}
	for r: Dictionary in rings():
		open[int(r.ring)] = spent >= int(r.points)
	var starts_open := _start_block_reason().is_empty()
	var out := {}
	for id: String in _nodes:
		var rank := get_rank(id)
		var state := "locked"
		if rank >= max_rank(id):
			state = "maxed"
		elif starts_open if kind(id) == "start" else (open[ring_of(id)] and (rank > 0 or is_connected_to_owned(id))):
			state = "available" if points >= perk_cost(id) else "partial" if rank > 0 else "unlocked"
		elif rank > 0:
			state = "partial"
		out[id] = state
	return out

## O que dá pra comprar agora, da borda ao centro.
func available_perks() -> Array[String]:
	var out: Array[String] = []
	for id: String in _nodes:
		if can_buy(id):
			out.append(id)
	return out

## Compra 1 rank. Aplica passivos; técnica nova ensina a magia (se a barra
## estiver cheia, emite `spell_needs_slot`). Retorna false com toast.
func buy(perk_id: String) -> bool:
	var reason := buy_block_reason(perk_id)
	if not reason.is_empty():
		EventBus.toast_requested.emit(reason)
		return false
	points -= perk_cost(perk_id)
	ranks[perk_id] = get_rank(perk_id) + 1
	_routes = {}
	apply_to_player()
	var def := get_perk(perk_id)
	if String(def.type) == "active" and get_rank(perk_id) == 1:
		_grant_spell(String(def.spell))
	else:
		var perk_name := String(def.name)
		EventBus.toast_requested.emit(Lang.t("Talento: %s (%d/%d)") % [perk_name, get_rank(perk_id), max_rank(perk_id)] if max_rank(perk_id) > 1 \
			else Lang.t("Talento: %s") % perk_name)
	EventBus.perk_purchased.emit(perk_id, get_rank(perk_id))
	if perk_id in ["key_sixth", SECOND_ORIGIN]:
		EventBus.loadout_changed.emit()
	points_changed.emit(points)
	perks_changed.emit()
	return true

# --- Caminho até um talento ----------------------------------------------------

## Talentos a comprar, na ordem, para chegar a `perk_id` pelo caminho mais
## barato (ele incluso). Não passa por anel fechado mais fundo que o dele, a não
## ser que só haja esse jeito. Vazio = já comprado ou sem caminho.
func path_to(perk_id: String) -> Array[String]:
	var out: Array[String] = []
	if get_rank(perk_id) > 0 or not has_perk(perk_id) or kind(perk_id) == "start":
		return out
	var deepest := ring_of(perk_id)
	for r: Dictionary in rings():
		if ring_open(int(r.ring)):
			deepest = maxi(deepest, int(r.ring))
	var back := {}
	while not back.has(perk_id) and deepest <= rings().size():
		if not _routes.has(deepest):
			_routes[deepest] = _find_routes(deepest)
		back = _routes[deepest]
		deepest += 1
	var at := perk_id
	while back.has(at) and get_rank(at) == 0:
		out.push_front(at)
		at = back[at]
	return out

## Os custos são pequenos: uma fila por custo dispensa ordenar.
func _find_routes(deepest: int) -> Dictionary:
	var routes := {}
	var cost := {}
	var queues: Array[Array] = [[]]
	for id: String in ranks:
		cost[id] = 0
		routes[id] = id
		queues[0].append(id)
	var d := 0
	while d < queues.size():
		for id: String in queues[d]:
			if cost[id] < d:
				continue
			for to in neighbors(id):
				if get_rank(to) > 0 or kind(to) == "start" or ring_of(to) > deepest:
					continue
				var total := d + perk_cost(to)
				if total < int(cost.get(to, 1 << 30)):
					cost[to] = total
					routes[to] = id
					while queues.size() <= total:
						queues.append([])
					queues[total].append(to)
		d += 1
	return routes

## Talento comprado de onde sai o caminho que começa em `first`.
func entry_of(first: String) -> String:
	for id in neighbors(first):
		if get_rank(id) > 0:
			return id
	return first

func path_cost(perk_id: String) -> int:
	var total := 0
	for id in path_to(perk_id):
		total += perk_cost(id)
	return total

## "" se dá para comprar o caminho inteiro agora.
func path_block_reason(perk_id: String) -> String:
	var path := path_to(perk_id)
	if path.is_empty():
		return buy_block_reason(perk_id)
	var spent := spent_points()
	for id in path:
		var need := int(ring_def(ring_of(id)).points)
		if spent < need:
			return ring_block_reason(id, need - spent)
		spent += perk_cost(id)
	var lack := path_cost(perk_id) - points
	return Lang.t("Faltam %d pontos para o caminho.") % lack if lack > 0 else ""

func buy_path(perk_id: String) -> bool:
	var reason := path_block_reason(perk_id)
	if not reason.is_empty():
		EventBus.toast_requested.emit(reason)
		return false
	return path_to(perk_id).all(buy)

# --- Rank das técnicas ---------------------------------------------------------

## Nó que concede `spell_id` ("" se nenhum).
func spell_perk(spell_id: String) -> String:
	return String(_by_spell.get(spell_id, ""))

## Rank comprado da técnica que concede a magia (0 = não vem de talento).
func spell_rank(spell_id: String) -> int:
	return get_rank(spell_perk(spell_id))

func element_of(spell_id: String) -> String:
	return String(get_perk(spell_perk(spell_id)).get("element", ""))

## Escala por rank do nó ativo ({power_pct, duration_pct, cooldown_pct}).
func rank_scaling(perk_id: String) -> Dictionary:
	return get_perk(perk_id).get("rank_scaling", {})

## Fatores de um nó num rank: {power, duration, cooldown} (1.0 = sem mudança).
func rank_mods_for(perk_id: String, rank: int) -> Dictionary:
	var sc := rank_scaling(perk_id)
	var extra := maxi(0, rank - 1)
	var cooldown := maxf(MIN_COOLDOWN_MULT, 1.0 + float(sc.get("cooldown_pct", 0.0)) * extra)
	# Com todos os talentos vinculados a recarga some, sem o piso.
	var reduction := 0.0
	for pid: String in get_perk(perk_id).get("cooldown_perks", []):
		reduction += float(get_perk(pid).effects.technique_cooldown_pct) * get_rank(pid)
	return {
		"power": maxf(0.0, 1.0 + float(sc.get("power_pct", 0.0)) * extra),
		"duration": maxf(0.0, 1.0 + float(sc.get("duration_pct", 0.0)) * extra),
		"cooldown": 0.0 if is_equal_approx(reduction, 1.0) else effective_cooldown_mult(cooldown * (1.0 - reduction)),
	}

func effective_cooldown_mult(mult: float) -> float:
	var stats := _player_stats()
	var reduction := stats.get_mod("cooldown_reduction_pct") if stats else 0.0
	return maxf(MIN_FINAL_COOLDOWN, mult * (1.0 - reduction))

## Fatores atuais da magia pelo rank comprado (todos 1.0 sem talento/rank 1).
func rank_mods(spell_id: String) -> Dictionary:
	var pid := spell_perk(spell_id)
	if pid.is_empty():
		return {"power": 1.0, "duration": 1.0, "cooldown": effective_cooldown_mult(1.0)}
	return rank_mods_for(pid, get_rank(pid))

## Multiplicador de poder da magia pelo rank (1.0 sem bônus). Para a UI.
func rank_power(spell_id: String) -> float:
	return float(rank_mods(spell_id)["power"])

## Magia como o jogador a lança: rank, o que ela herdou, `skill_power_pct` (ou
## `basic_damage_pct` nos ataques básicos) e as passivas de área. Cópia.
func ranked_spell(spell_id: String, spell: Dictionary) -> Dictionary:
	var out := spell_at(spell_perk(spell_id), spell_rank(spell_id), spell, rank_mods(spell_id))
	var stats := _player_stats()
	if stats:
		var force := stats.basic_mult() if spell.get("basic", false) else stats.technique_mult(spell)
		if not is_equal_approx(force, 1.0):
			out = strengthen(out, force)
	return AreaMods.apply(out, area_factors())

## A magia do nó num rank qualquer, sem os bônus do personagem.
func spell_at(perk_id: String, rank: int, spell: Dictionary, mods := {}) -> Dictionary:
	var m: Dictionary = mods if not mods.is_empty() else rank_mods_for(perk_id, rank)
	var out := spell
	if m.values().any(func(v: float) -> bool: return not is_equal_approx(v, 1.0)):
		out = scale_spell(spell, m)
	var gains: Dictionary = get_perk(perk_id).get("rank_spell", {})
	for need: String in gains:
		if rank >= int(need):
			out = _merged(out, gains[need])
	return out

static func _merged(base: Dictionary, patch: Dictionary) -> Dictionary:
	var out := base.duplicate()
	for key: String in patch:
		out[key] = _merged(out[key], patch[key]) if out.get(key) is Dictionary and patch[key] is Dictionary else patch[key]
	return out

## Dano e cura × `force`, sem mexer em buffs, frações nem durações.
static func strengthen(spell: Dictionary, force: float) -> Dictionary:
	var out := {}
	for key: Variant in spell:
		var v: Variant = spell[key]
		if v is Dictionary and not SKIP_BLOCKS.has(key) and not BUFF_BLOCKS.has(key):
			out[key] = strengthen(v, force)
		elif POWER_KEYS.has(key) and (v is float or v is int):
			out[key] = float(v) * force
		else:
			out[key] = v
	out["rank_power"] = float(spell.get("rank_power", 1.0)) * force
	return out

## Bônus de raio, duração, força e ritmo das áreas do player.
func area_factors() -> Dictionary:
	return AreaMods.factors(_player_stats())

## Aplica {power, duration, cooldown} num dicionário de magia (puro; serve ao
## SpellCaster e ao sim_balance). Poder: POWER_KEYS (+ frações com teto 1.0)
## em qualquer nível e valores positivos dos blocos de buff/forma (com
## BUFF_CAPS). Duração: DURATION_KEYS. Recarga: `cooldown` do topo.
static func scale_spell(spell: Dictionary, m: Dictionary) -> Dictionary:
	var out: Dictionary = _scale_dict(spell, float(m.get("power", 1.0)), float(m.get("duration", 1.0)), false)
	if out.has("cooldown"):
		out["cooldown"] = float(out["cooldown"]) * float(m.get("cooldown", 1.0))
	# Poder do rank para quem calcula o dano fora das chaves acima (ex.: as
	# ativas de monge com `punch_base` — ability_util.damage multiplica).
	out["rank_power"] = float(m.get("power", 1.0))
	return out

static func _scale_dict(d: Dictionary, power: float, duration: float, buff_block: bool) -> Dictionary:
	var out := {}
	for key in d.keys():
		var k := String(key)
		var v: Variant = d[key]
		if SKIP_BLOCKS.has(k):
			out[key] = v
		elif v is Dictionary:
			out[key] = _scale_dict(v, power, duration, BUFF_BLOCKS.has(k))
		elif v is Array:
			var arr: Array = []
			for e in v:
				arr.append(_scale_dict(e, power, duration, false) if e is Dictionary else e)
			out[key] = arr
		elif (v is float or v is int) and k != "cooldown":
			var s := _scale_value(k, float(v), power, duration, buff_block)
			out[key] = v if s == float(v) else s
		else:
			out[key] = v
	return out

static func _scale_value(k: String, v: float, power: float, duration: float, buff_block: bool) -> float:
	if DURATION_KEYS.has(k):
		return v * duration
	if buff_block:
		if NO_SCALE_KEYS.has(k) or v <= 0.0:
			return v
		var s := v * power
		return minf(s, float(BUFF_CAPS[k])) if BUFF_CAPS.has(k) else s
	if POWER_KEYS.has(k):
		return v * power
	if POWER_FRACTION_KEYS.has(k):
		return minf(1.0, v * power) if v <= 1.0 else v * power
	return v

func _grant_spell(spell_id: String) -> void:
	var caster := _player_caster()
	if caster == null or spell_id.is_empty() or not SpellDB.has_spell(spell_id):
		return
	# Contragolpe: vai para o espaço dele, sem ocupar a barra.
	if caster.is_counter(spell_id):
		caster.set_counter(spell_id)
		EventBus.toast_requested.emit(Lang.t("Contragolpe: %s") % String(SpellDB.get_spell(spell_id).get("name", spell_id)))
		return
	if caster.knows_spell(spell_id):
		return
	if caster.learn_spell(spell_id, true):
		return
	# Barra cheia: a UI escolhe o slot a substituir.
	var spell_name := String(SpellDB.get_spell(spell_id).get("name", spell_id))
	EventBus.toast_requested.emit(Lang.t("Nova magia: %s — escolha um slot da barra.") % spell_name)
	spell_needs_slot.emit(spell_id)

## Magias que o player conhece: as da base (todo personagem) + perks ativos.
## v11: + as dos focos equipados (`equip.grants_spells`) enquanto estiverem
## equipados (Equipment.granted_spells).
func known_spells() -> Array[String]:
	var out: Array[String] = []
	for id in PlayerClassDB.base_known_spells():
		if not id.is_empty() and not out.has(id):
			out.append(id)
	for perk_id in ranks.keys():
		var p := get_perk(String(perk_id))
		if String(p.get("type", "")) == "active" and int(ranks[perk_id]) > 0:
			var sid := String(p.get("spell", ""))
			if not sid.is_empty() and not out.has(sid):
				out.append(sid)
	var p := _player()
	var eq := p.get_node_or_null("Equipment") as Equipment if p else null
	if eq:
		for sid in eq.granted_spells():
			if not out.has(sid):
				out.append(sid)
	out.append_array(preload("res://scripts/world/tools.gd").spells())
	return out

## Põe na barra uma habilidade que não vem de talento (ferramentas).
func put_on_bar(spell_id: String) -> void:
	_grant_spell(spell_id)

## Soma dos efeitos dos passivos comprados (por rank).
func compute_modifiers() -> Dictionary:
	var mods: Dictionary = {}
	for perk_id in ranks.keys():
		var p := get_perk(String(perk_id))
		if String(p.get("type", "")) != "passive":
			continue
		var r := int(ranks[perk_id])
		var effects: Dictionary = p.get("effects", {})
		for key in effects.keys():
			if key == "technique_cooldown_pct":
				continue # Só a técnica vinculada recebe este bônus (rank_mods_for).
			mods[key] = float(mods.get(key, 0.0)) + float(effects[key]) * r
	return mods

## Empurra os modificadores pro Stats do player (substitui, não soma).
func apply_to_player() -> void:
	var player := _player()
	if player == null:
		return
	var stats := player.get_node_or_null("Stats") as Stats
	if stats:
		stats.set_modifiers(compute_modifiers())

## Tira da barra magias que o player não conhece mais (reset, save antigo
## com magia de pergaminho). Não emite nada se não mudou.
func sanitize_loadout() -> void:
	var caster := _player_caster()
	if caster == null:
		return
	var known := known_spells()
	var changed := false
	var lo: Array[String] = caster.loadout.duplicate()
	for i in lo.size():
		if not lo[i].is_empty() and (not known.has(lo[i]) or i >= caster.open_slots()):
			lo[i] = ""
			changed = true
	if changed:
		caster.set_loadout(lo)
		EventBus.loadout_changed.emit()

# --- Reset (Mestre Arcano) ---------------------------------------------------

func reset_cost() -> int:
	return maxi(RESET_MIN_COST, _player_level() * RESET_COST_PER_LEVEL)

## Devolve todos os pontos e tira da barra as magias que vinham de talentos.
## A origem fica, mas sem pontos gastos dá para escolher outra.
func reset_tree() -> void:
	points += spent_points()
	ranks = {start_of(origin): 1} if not origin.is_empty() else {}
	_changed()
	sanitize_loadout()
	EventBus.loadout_changed.emit()

## Reset pago (ação de diálogo `reset_perks`). false + toast se não há
## nada pra resetar ou falta ouro.
func reset_with_gold() -> bool:
	if spent_points() == 0:
		EventBus.toast_requested.emit(Lang.t("Você não tem talentos para esquecer."))
		return false
	var player := _player()
	var inv: Inventory = player.get_node_or_null("Inventory") as Inventory if player else null
	var cost := reset_cost()
	if inv == null or not inv.spend_gold(cost):
		EventBus.toast_requested.emit(Lang.t("Ouro insuficiente (%d g).") % cost)
		return false
	reset_tree()
	EventBus.toast_requested.emit(Lang.t("Talentos esquecidos: %d pontos devolvidos.") % points)
	return true

# --- Ciclo de vida -----------------------------------------------------------

func _changed() -> void:
	_routes = {}
	apply_to_player()
	points_changed.emit(points)
	perks_changed.emit()

## Partida nova: zera tudo, inclusive a origem.
func reset_state() -> void:
	ranks = {}
	points = 0
	origin = ""
	_changed()

func _on_player_leveled_up(_level: int) -> void:
	points += POINTS_PER_LEVEL
	points_changed.emit(points)

## Pontos que o jogador deveria ter no total.
func earned_points(level: int) -> int:
	return maxi(0, level - 1) * POINTS_PER_LEVEL

func serialize() -> Dictionary:
	return {"origin": origin, "ranks": ranks.duplicate(), "points": points}

## Talento que saiu da roda ou ficou sem ligação até a origem é ignorado e o
## custo dele volta. Garante pontos + gastos >= os ganhos até `level`. Sem
## origem no save, quem chama a escolhe depois (`set_origin`).
func deserialize(data: Dictionary, level: int) -> void:
	ranks = {}
	origin = String(data.get("origin", ""))
	if not has_perk(start_of(origin)):
		origin = ""
	var saved: Dictionary = data.get("ranks", {})
	var queue: Array[String] = []
	if not origin.is_empty():
		queue.append(start_of(origin))
	if int(saved.get(SECOND_ORIGIN, 0)) > 0:
		for id: String in saved:
			if kind(id) == "start" and id not in queue and queue.size() < 2:
				queue.append(id)
	while not queue.is_empty():
		var id: String = queue.pop_back()
		ranks[id] = clampi(int(saved.get(id, 1)), 1, max_rank(id))
		for to in neighbors(id):
			if int(saved.get(to, 0)) > 0 and not ranks.has(to) and to not in queue and kind(to) != "start":
				queue.append(to)
	points = maxi(0, int(data.get("points", 0)))
	points += maxi(0, earned_points(level) - points - spent_points())
	_changed()

# --- Helpers -----------------------------------------------------------------

func _player() -> Node:
	return get_tree().get_first_node_in_group("player")

func _player_stats() -> Stats:
	var p := _player()
	return p.get_node_or_null("Stats") as Stats if p else null

func _player_caster() -> SpellCaster:
	var p := _player()
	return (p.get_node_or_null("SpellCaster") as SpellCaster) if p else null

func _player_level() -> int:
	var stats := _player_stats()
	return stats.level if stats else 1

## Texto legível dos efeitos de um passivo (por rank), ex: "+5% dano corpo a corpo".
func describe_effects(effects: Dictionary, rank_mult: int = 1) -> String:
	var parts: Array[String] = []
	for key in effects.keys():
		var v := float(effects[key]) * rank_mult
		parts.append(_describe_effect(String(key), v))
	return ", ".join(parts)

static var EFFECT_LABELS := Lang.dict({
	# Estados e reações (scripts/combat/states.gd)
	"vs_burning_pct": "dano em quem está queimando",
	"vs_cold_pct": "dano em quem está gelado",
	"vs_wet_pct": "dano em quem está molhado",
	"vs_poisoned_pct": "dano em quem está envenenado",
	"vs_bleeding_pct": "dano em quem está sangrando",
	"vs_marked_pct": "dano em quem está marcado",
	"vs_slowed_pct": "dano em quem está lento ou atordoado",
	"far_mark_time": "s de marca em quem sua flecha acerta a 5 passos ou mais",
	"react_heal_pct": "da vida ao causar uma reação",
	"react_barrier_pct": "da vida em barreira por 5 s ao causar uma reação",
	"react_mana_pct": "da mana ao causar uma reação",
	"react_stamina_pct": "do vigor ao causar uma reação",
	"react_speed_pct": "de velocidade por 3 s ao causar uma reação",
	"react_power_pct": "de força nas reações",
	"state_duration_pct": "de duração nos estados que você deixa",
	"ice_lance_ground": "s de gelo no chão onde a Lança de Gelo termina",
	"fire_bolt_ground_pct": "do dano da Seta de Fogo por segundo em chamas no chão",
	# Área e efeitos que ficam no chão (scripts/abilities/area_mods.gd)
	"area_radius_pct": "raio das habilidades em área",
	"zone_duration_pct": "duração dos efeitos no chão",
	"zone_power_pct": "força dos efeitos no chão",
	"zone_rate_pct": "ritmo dos efeitos no chão",
	"technique_cooldown_pct": "recarga da técnica vinculada",
	"skill_power_pct": "dano e cura das habilidades",
	"basic_damage_pct": "dano do ataque básico",
	"all_damage_pct": "seu próprio dano",
	"defense_to_damage": "da defesa somada ao dano",
	"ally_cap": "no limite de invocações",
	"healing_received_pct": "cura recebida",
	"combat_healing_pct": "cura recebida em combate",
	"perfect_dodge_pct": "dano do golpe depois da esquiva perfeita",
	"dodge_cost_pct": "vigor gasto na esquiva",
	"dodge_tiles": "passo na esquiva",
	"after_dodge_speed_pct": "velocidade por 1,5 s depois de esquivar",
	"after_dodge_guard_pct": "dano recebido por 1,5 s depois de esquivar",
	"bar_slots": "espaço na barra",
	"element_shift_pct": "dano ao trocar de elemento",
	"element_repeat_pct": "dano ao repetir o elemento",
	"max_hp_pct": "vida máxima",
	"mana_on_hit": "mana por acerto direto",
	"mana_on_crit": "mana por crítico direto",
	"mana_on_hurt": "mana ao perder vida por dano inimigo",
	"cooldown_reduction_pct": "recarga das habilidades",
	"melee_damage_pct": "dano corpo a corpo",
	"ranged_damage_pct": "dano à distância",
	"magic_damage_pct": "dano mágico",
	"crit_chance": "chance de crítico",
	"cost_reduction_pct": "custo de magias/golpes",
	"move_speed_pct": "velocidade",
	"defense": "defesa",
	"max_hp": "HP máximo",
	"max_mana": "mana máxima",
	"max_stamina": "stamina máxima",
	"hp_regen": "HP/s",
	"mana_regen": "mana/s",
	"stamina_regen": "stamina/s",
	"damage_reduction_pct": "dano recebido",
	# v9 — ramos físicos (T1)
	"stealth_duration": "s de invisibilidade",
	"stealth_speed_pct": "velocidade invisível",
	"stealth_bonus_pct": "dano do 1º golpe ao sair da invisibilidade",
	"enchant_power_pct": "força dos encantamentos de arma",
	"enchant_duration": "s de encantamento de arma",
	"trap_max": "armadilha simultânea",
	"trap_power_pct": "dano/efeito das armadilhas",
	"multishot_extra": "flecha no Disparo Múltiplo",
	"rain_waves": "onda na Chuva de Flechas",
	"taunt_duration": "s de provocação",
	"taunt_weaken_pct": "enfraquecimento da provocação",
	"aura_power_pct": "força das auras, gritos e escudos",
	"whirl_ticks": "giro no Turbilhão",
	"bleed_pct": "dano de sangramento",
	"bleed_chance": "chance de sangrar",
	"backstab_pct": "dano pelas costas",
	"blink_range": "tile de alcance do piscar",
	"counter_pct": "dano do contra-ataque",
	# v14 — Soco (G): dano do Soco e das ativas de monge; recarga do Soco
	"punch_damage_pct": "dano do Soco e das ativas de monge",
	"punch_speed_pct": "velocidade do Soco",
	# v9 — ramos mágicos (T2)
	"summon_power": "força das invocações",
	"summon_limit": "invocação simultânea",
	"summon_duration_pct": "duração das invocações",
	"summon_defense": "defesa das invocações",
	"curse_power": "força das maldições",
	"drain_power": "força dos drenos",
	"chain_jumps": "salto das correntes/raios",
	"form_duration_pct": "duração das transmutações",
	"heal_power": "força das curas",
	"kill_mana": "mana por inimigo morto",
	"kill_heal": "HP por inimigo morto",
	"death_explosion": "chance de inimigo morto explodir",
	"dodge_chance": "chance de esquiva",
	"mana_shield_pct": "dano absorvido pela mana",
	"resurrect_cd_pct": "recarga da ressurreição",
	"resurrect_hp_pct": "vida ao ressuscitar",
})
## Chaves sem `_pct` no nome que também são frações (mostradas em %).
const PERCENT_KEYS := [
	"crit_chance", "summon_power", "curse_power", "drain_power", "heal_power",
	"death_explosion", "dodge_chance", "bleed_chance", "backstab_pct", "defense_to_damage",
]
## Chaves que reduzem algo (sinal de menos no texto).
const NEGATIVE_KEYS := ["cost_reduction_pct", "damage_reduction_pct", "resurrect_cd_pct", "technique_cooldown_pct", "cooldown_reduction_pct", "after_dodge_guard_pct"]
## Chaves "liga/desliga": só o texto, sem número.
static var FLAG_LABELS := Lang.dict({
	"self_resurrect": "ressurreição própria (1× a cada 5 min)",
	"portal_return": "portal de volta ao ponto de partida",
	"blood_cost": "habilidades gastam vida quando falta mana ou vigor",
	"second_origin": "abre uma segunda origem",
	"untargetable": "intangível (inimigos não miram você)",
})

## v14: chaves "em degraus" (o jogo usa int() do total): 0,5 por rank vira
## "+1 … a cada 2 ranks".
const STEP_KEYS := ["trap_max", "multishot_extra", "rain_waves", "whirl_ticks", "summon_limit", "chain_jumps"]

func _describe_effect(key: String, v: float) -> String:
	if FLAG_LABELS.has(key):
		return String(FLAG_LABELS[key])
	var label := String(EFFECT_LABELS.get(key, key.replace("_", " ")))
	if STEP_KEYS.has(key) and v > 0.0 and v < 1.0:
		return Lang.t("+1 %s a cada %d ranks") % [label, int(round(1.0 / v))]
	if key.ends_with("_pct") or PERCENT_KEYS.has(key):
		var prefix := "-" if NEGATIVE_KEYS.has(key) != (v < 0.0) else "+"
		var pct := absf(v) * 100.0
		# v14: passivas mais fracas têm frações (1,5%): 1 casa decimal.
		if absf(pct - round(pct)) < 0.05:
			return "%s%d%% %s" % [prefix, int(round(pct)), label]
		return "%s%s%% %s" % [prefix, ("%.1f" % pct).replace(".", ","), label]
	if v < 0.0:
		return "-%s %s" % [("%.1f" % -v).trim_suffix(".0").replace(".", ","), label]
	if is_equal_approx(v, round(v)):
		return "+%d %s" % [int(round(v)), label]
	if absf(v * 10.0 - round(v * 10.0)) > 0.001:
		return "+%s %s" % [("%.2f" % v).replace(".", ","), label]
	return "+%s %s" % [("%.1f" % v).replace(".", ","), label]
