extends Node2D
class_name ItemTriggers
## Efeitos condicionais dos itens equipados (peças dos postos 3 a 6 das cortes
## e guildas). Nó filho "ItemTriggers" do player. Lê os blocos do campo
## `effects` dos itens que o ItemEffects não resolve sozinho:
##
## `while`: modificadores do Stats enquanto a condição vale.
##   {"type": "while", "hp_below": 0.5, "mods": {"healing_received_pct": 0.08}}
##   Condições: `hp_below`, `mana_below` (fração), `ally_near` (px, aliado
##   invocado; com `"share": true` ele recebe os mesmos modificadores).
##
## `strike`: muda o próprio golpe direto.
##   {"type": "strike", "full_hp": true, "pct": 0.08}
##   Condições: `full_hp` (alvo com a vida cheia), `every: n` (todo enésimo
##   golpe direto), `after_dodge: s` (até s segundos depois de escapar de um
##   golpe), `still: s` + `projectile` (parado há s segundos, vale no
##   lançamento do projétil).
##   Resultado: `pct` (dano), `crit` (pontos de chance), `repeat` (repete a
##   fração do dano no mesmo alvo).
##
## `trigger`: algo acontece e o portador ganha alguma coisa.
##   {"type": "trigger", "on": "hurt", "hp_below": 0.3, "do": {"barrier": 22, "time": 5}, "cooldown": 45}
##   `on`:
##     hit       golpe direto acertou (`crit`, `kill`: só esses)
##     hurt      perdeu vida (`hp_below`: só ao cruzar a fração)
##     crit_taken, block (escudo na mão e o atacante do lado da mira)
##     safe      `after` s sem perder vida; uma vez até a próxima perda
##     healed    cura recebida (`direct`; `hp_below`: vida antes da cura)
##     potion    poção de vida
##     heal_cast lançou uma cura direta
##     spend     gastou mana com habilidades
##     dash      fim de avanço ou rolamento (`roll`: só rolamento)
##     rooted, slowed, stunned  recebeu o efeito (com `do.shorten_pct`)
##     stun_end  o atordoamento acabou
##   Contagem: `every: n` (soma acertos ou mana gasta) ou `targets: n` +
##     `within: s` (alvos distintos).
##   Travas: `in_combat`, `once` (uma vez por combate), `cooldown` (s).
##   `do`: `mana`, `stamina`, `heal_pct` (da vida máxima; com `over`, aos
##     poucos), `barrier` + `time`, `mods` + `time` (com `"until": "skill"`,
##     acaba na próxima habilidade), `echo` + `after` (repete a fração da
##     cura), `cure: "poison"`, `shorten_pct`.
##
## Regras: dois itens iguais contam uma vez. Trocar de peça apaga o que ela
## tinha em andamento, menos a recarga. A morte apaga tudo, menos a recarga.
## Dano periódico, corrente e repetições não contam como golpe direto
## (`"direct": false` no `ItemEffects.deal_hit`).

const Rhythm := preload("res://scripts/combat/rhythm.gd")
const TYPES: Array[String] = ["while", "strike", "trigger"]
## Sem dar nem levar golpe por este tempo, o combate acabou.
const COMBAT_TIME := 6.0
const SHIELD_TYPES: Array[String] = ["shield", "heavy_shield"]

var _player: Node2D
var _stats: Stats
var _blocks: Array[Dictionary] = []  # {key, item, fx}
var _clock := 0.0
var _combat := 0.0
var _still := 0.0
var _safe := 0.0
var _dodged := INF
var _ready_at := {}   # chave → hora em que a recarga acaba
var _once := {}       # chave → já usou neste combate
var _count := {}      # chave → contador
var _seen := {}       # chave → {id do alvo: hora}
var _buffs := {}      # chave → {mods, left, until}
var _later: Array[Dictionary] = []  # curas marcadas {key, left, every, wait, heal}
var _shared: Array[Node] = []
var _barrier_keys: Array = []
var _rested := {}     # chave → `safe` já rendeu desde a última perda de vida
var _cast_buffs := {} # descontos que já valiam quando a habilidade começou
var _refunded := false
## A última técnica de vigor ainda não acertou ninguém (Rhythm.stamina_back).
var _owed := false

static func of(who: Node) -> ItemTriggers:
	return who.get_node_or_null("ItemTriggers") as ItemTriggers if is_instance_valid(who) else null

func _ready() -> void:
	_player = get_parent()
	_stats = _player.get_node("Stats")
	z_index = 1
	_stats.hit_taken.connect(_on_hit_taken)
	_stats.avoided.connect(func(_source: Node) -> void: _dodged = 0.0)
	_stats.mended.connect(_on_mended)
	_stats.died.connect(clear)
	_stats.barrier_changed.connect(func(_total: int) -> void: queue_redraw())
	_stats.hp_changed.connect(func(_now: int, _full: int) -> void: _sync())
	_stats.mana_changed.connect(func(_now: float, _full: float) -> void: _sync())
	Ailments.of(_player).ended.connect(func(kind: String) -> void:
		if kind == "stun":
			_fire("stun_end"))
	_player.get_node("Equipment").changed.connect(refresh)
	refresh()

## Relê os itens equipados.
func refresh() -> void:
	_blocks.clear()
	var eq := _player.get_node("Equipment") as Equipment
	var worn := {}
	for slot in Equipment.SLOTS:
		var item := eq.get_item(slot)
		if item.is_empty() or worn.has(item):
			continue
		worn[item] = true
		var effects := ItemDB.get_effects(item)
		for i in effects.size():
			if String(effects[i].get("type", "")) in TYPES:
				_blocks.append({"key": "%s:%d" % [item, i], "item": item, "fx": effects[i]})
	var keys := _blocks.map(func(b: Dictionary) -> String: return b.key)
	for box: Dictionary in [_count, _seen, _buffs]:
		for key: String in box.keys():
			if key not in keys:
				box.erase(key)
	_later = _later.filter(func(l: Dictionary) -> bool: return l.key in keys)
	for key: String in _barrier_keys:
		if key not in keys:
			_stats.clear_barrier(key)
	_barrier_keys = _barrier_keys.filter(func(k: String) -> bool: return k in keys)
	_sync()

## Apaga tudo o que está em andamento. As recargas continuam.
func clear() -> void:
	for box: Dictionary in [_count, _seen, _buffs, _once, _rested]:
		box.clear()
	_later.clear()
	for key: String in _barrier_keys:
		_stats.clear_barrier(key)
	_barrier_keys.clear()
	_combat = 0.0
	_stats.fighting = false
	_owed = false
	_still = 0.0
	_safe = 0.0
	_dodged = INF
	_sync()

## Partida nova ou carregada: nem as recargas ficam.
func reset() -> void:
	clear()
	_ready_at.clear()

func in_combat() -> bool:
	return _combat > 0.0

func cooldown_left(item: String) -> float:
	var left := 0.0
	for key: String in _ready_at:
		if key.begins_with(item + ":"):
			left = maxf(left, float(_ready_at[key]) - _clock)
	return left

## O que está valendo agora, para a tela: [{item, left}].
func running() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in _blocks:
		if _buffs.has(b.key):
			out.append({"item": b.item, "left": float(_buffs[b.key].left)})
	return out

func _process(delta: float) -> void:
	_clock += delta
	_safe += delta
	_dodged += delta
	_still = 0.0 if _player.is_moving() or _player.is_dashing() else _still + delta
	if _combat > 0.0:
		_combat -= delta
		if _combat <= 0.0:
			_leave_combat()
	for key: String in _buffs.keys():
		_buffs[key].left -= delta
		if _buffs[key].left <= 0.0:
			_buffs.erase(key)
	for l in _later.duplicate():
		l.wait -= delta
		if l.wait <= 0.0:
			_stats.mend(l.heals.pop_front())
			l.wait += l.every
			if l.heals.is_empty():
				_later.erase(l)
	for b in _blocks:
		if b.fx.get("on") == "safe" and _safe >= float(b.fx.after) and not _rested.has(b.key):
			_rested[b.key] = true
			_run(b)
	_sync()
	if _stats.barrier() > 0:
		queue_redraw()

func _enter_combat() -> void:
	_combat = COMBAT_TIME
	_stats.fighting = true

func _leave_combat() -> void:
	_stats.fighting = false
	_once.clear()
	for b in _blocks:
		if b.fx.get("in_combat", false):
			_count.erase(b.key)

# --- Modificadores ----------------------------------------------------------------

func _sync() -> void:
	var mods := {}
	var near: Array[Node] = []
	var shared := {}
	if not _stats.is_dead:
		for b in _blocks:
			if b.fx.type != "while" or not _holds(b.fx):
				continue
			_sum(mods, b.fx.mods)
			if b.fx.get("share", false):
				_sum(shared, b.fx.mods)
				for ally in _allies(float(b.fx.ally_near)):
					if ally not in near:
						near.append(ally)
		for buff: Dictionary in _buffs.values():
			_sum(mods, buff.mods)
		# Preço da pedra-chave Ressurreição: vale só durante a luta.
		var fighting := _stats.get_mod("combat_healing_pct") if in_combat() else 0.0
		if fighting != 0.0:
			_sum(mods, {"healing_received_pct": fighting})
	_stats.set_state_modifiers(mods)
	for ally: Variant in _shared:
		if is_instance_valid(ally) and ally not in near:
			ally.stats.set_state_modifiers({})
	for ally in near:
		ally.stats.set_state_modifiers(shared)
	_shared = near

static func _sum(into: Dictionary, mods: Dictionary) -> void:
	for k: String in mods:
		into[k] = float(into.get(k, 0.0)) + float(mods[k])

func _holds(fx: Dictionary) -> bool:
	if fx.has("hp_below") and _stats.hp >= _stats.max_hp * float(fx.hp_below):
		return false
	if fx.has("mana_below") and _stats.mana >= _stats.max_mana * float(fx.mana_below):
		return false
	return not fx.has("ally_near") or not _allies(float(fx.ally_near)).is_empty()

## Aliados invocados por este jogador, vivos e perto.
func _allies(reach: float) -> Array:
	return get_tree().get_nodes_in_group("ally").filter(func(a: Node) -> bool:
		return a.get("owner_player") == _player and a.is_alive() and a.global_position.distance_to(_player.global_position) <= reach)

# --- Golpes ------------------------------------------------------------------------

## Antes de um golpe direto: devolve o dano já com os blocos `strike`. Em
## `hit` ficam `crit` (o golpe é crítico) e `repeat` (fração a repetir).
func before_hit(target: Node, damage: int, hit: Dictionary) -> int:
	var life := target.get_node("Stats") as Stats
	var bonus := 0.0
	for b in _blocks:
		var fx: Dictionary = b.fx
		if fx.type != "strike" or fx.get("projectile", false) or not _is_ready(b.key):
			continue
		if fx.get("full_hp", false) and life.hp < life.max_hp:
			continue
		if fx.has("after_dodge") and _dodged > float(fx.after_dodge):
			continue
		if fx.has("every") and int(_count.get(b.key, 0)) < int(fx.every) - 1:
			continue
		bonus += float(fx.get("pct", 0.0))
		if fx.has("crit") and not hit.crit:
			# O sorteio normal já falhou: esta segunda chance soma exatamente
			# `crit` pontos à chance total.
			var base := clampf(_stats.get_mod("crit_chance") + float(hit.get("crit_chance", 0.0)), 0.0, 0.99)
			if ItemEffects.force_procs or randf() < float(fx.crit) / maxf(1.0 - base, float(fx.crit)):
				hit.crit = true
				var mult := float(hit.get("crit_mult", 0.0))
				bonus += (mult if mult > 0.0 else Stats.CRIT_MULTIPLIER) - 1.0
				VFX.mark_hit_crit(target, true)
		if fx.has("repeat"):
			hit.repeat = {"block": b, "pct": float(fx.repeat)}
	return roundi(damage * (1.0 + bonus))

## Depois de um golpe direto que tirou `dealt` de vida.
func after_hit(target: Node, dealt: int, hit: Dictionary) -> void:
	_enter_combat()
	if dealt <= 0:
		return
	var refund := _stats.get_mod("mana_on_hit")
	if hit.get("basic", false):
		if hit.get("resource", "stamina") == "mana":
			refund += Rhythm.mana_back(_stats.max_mana)
	else:
		technique_landed()
	if hit.crit:
		refund += _stats.get_mod("mana_on_crit")
	if refund > 0.0:
		_stats.gain_mana(refund)
	var life := target.get_node("Stats") as Stats
	for b in _blocks:
		if b.fx.type == "strike" and b.fx.has("every"):
			_count[b.key] = (int(_count.get(b.key, 0)) + 1) % int(b.fx.every)
	if hit.has("repeat"):
		_dodged = INF
		_start_cooldown(hit.repeat.block)
		if not life.is_dead:
			VFX.mark_hit_dot(target)
			life.take_damage(life.past_defense(maxi(1, roundi(dealt * hit.repeat.pct))), _player)
	_fire("hit", {"target": target, "crit": hit.crit, "kill": hit.killed})

## Dano de um projétil no momento do lançamento.
func launch(damage: int) -> int:
	for b in _blocks:
		if b.fx.type == "strike" and b.fx.get("projectile", false) and _still >= float(b.fx.still) and _is_ready(b.key):
			_start_cooldown(b)
			damage = roundi(damage * (1.0 + float(b.fx.pct)))
			_glow()
	return damage

# --- O que acontece com o portador ----------------------------------------------------

func _on_hit_taken(info: Dictionary) -> void:
	var foe: Node = info.source
	if foe != null:
		_enter_combat()
		if info.crit:
			_fire("crit_taken")
		if _blocked(foe):
			_fire("block")
	if int(info.lost) <= 0:
		return
	_safe = 0.0
	_rested.clear()
	var refund := _stats.get_mod("mana_on_hurt")
	if refund > 0.0 and is_instance_valid(foe) and foe.is_in_group("enemy"):
		_stats.gain_mana(refund)
	_fire("hurt", {"before": info.before})

## Escudo na mão e o golpe veio do lado para onde o jogador mira.
func _blocked(foe: Node) -> bool:
	var eq := _player.get_node("Equipment") as Equipment
	if WeaponTypes.of_item(eq.get_item("shield")) not in SHIELD_TYPES or not (foe is Node2D):
		return false
	var toward: Vector2 = (foe as Node2D).global_position - _player.global_position
	return toward.is_zero_approx() or toward.dot(_player.get_aim_direction()) > 0.0

func _on_mended(info: Dictionary) -> void:
	_fire("healed", info)

## Uma técnica acertou: devolve vigor, uma vez por uso.
func technique_landed() -> void:
	if _owed:
		_owed = false
		_stats.gain_stamina(Rhythm.stamina_back(_stats.max_stamina))

func begin_cast(spell := {}) -> void:
	_refunded = false
	if not spell.get("basic", false) and spell.get("resource", "mana") == "stamina":
		_owed = true
	_cast_buffs = _buffs.duplicate()

## A habilidade foi recusada e o custo voltou (ArcaneUtil.refund).
func refund() -> void:
	_refunded = true

## Habilidade lançada. `skill` = saiu da barra (não é o ataque padrão).
func on_cast(spell: Dictionary, cost: float, skill: bool) -> void:
	if _refunded:
		return
	if skill:
		for key: String in _cast_buffs:
			# Um desconto ganho pelos acertos desta mesma habilidade fica.
			if _cast_buffs[key].until == "skill" and is_same(_buffs.get(key), _cast_buffs[key]):
				_buffs.erase(key)
		_sync()
	if String(spell.get("resource", "mana")) == "mana" and cost > 0.0:
		_fire("spend", {"amount": cost})
	if heals_directly(spell):
		_fire("heal_cast")

func on_potion(effect: Dictionary) -> void:
	if effect.has("heal"):
		_fire("potion")

func on_dash(roll: bool) -> void:
	_fire("dash", {"roll": roll})

## Parte da duração que sobra de um efeito recebido (`rooted`, `slowed`…).
func shorten(event: String) -> float:
	var part := 1.0
	for b in _blocks:
		if b.fx.get("on") == event and _open(b, {}):
			_start_cooldown(b)
			part *= 1.0 - float(b.fx.do.shorten_pct)
	return part

## Cura inteira na hora, em vez de pulsos ou regeneração.
static func heals_directly(spell: Dictionary) -> bool:
	if spell.get("type") == "self_heal":
		return true
	var heal: Variant = spell.get("heal")
	if heal is Dictionary:
		return float(heal.get("amount", 0)) > 0.0 or float(heal.get("flat", 0)) > 0.0
	return heal != null and not spell.has("every") and not spell.has("pulses")

# --- Gatilhos -----------------------------------------------------------------------

func _fire(event: String, info := {}) -> void:
	if _stats.is_dead:
		return
	for b in _blocks.duplicate():
		if b.fx.get("on") == event and _open(b, info) and _counted(b, info):
			_run(b, info)

func _open(b: Dictionary, info: Dictionary) -> bool:
	var fx: Dictionary = b.fx
	if fx.get("in_combat", false) and not in_combat():
		return false
	if fx.get("once", false) and _once.has(b.key):
		return false
	for flag in ["crit", "kill", "roll", "direct"]:
		if fx.get(flag, false) and not info.get(flag, false):
			return false
	if fx.has("hp_below"):
		var line := _stats.max_hp * float(fx.hp_below)
		if fx.on == "hurt" and (info.before < line or _stats.hp >= line):
			return false
		if fx.on == "healed" and info.before >= line:
			return false
	if fx.do.has("cure") and not Ailments.of(_player).has(fx.do.cure):
		return false
	# Quem conta continua contando durante a recarga, até encher.
	return fx.has("every") or _is_ready(b.key)

func _counted(b: Dictionary, info: Dictionary) -> bool:
	var fx: Dictionary = b.fx
	if fx.has("every"):
		var total := minf(float(_count.get(b.key, 0.0)) + float(info.get("amount", 1.0)), float(fx.every))
		_count[b.key] = total
		if total < float(fx.every) or not _is_ready(b.key):
			return false
		_count.erase(b.key)
	elif fx.has("targets"):
		var seen: Dictionary = _seen.get_or_add(b.key, {})
		seen[info.target.get_instance_id()] = _clock
		for id: int in seen.keys():
			if _clock - float(seen[id]) > float(fx.within):
				seen.erase(id)
		if seen.size() < int(fx.targets):
			return false
		seen.clear()
	return true

func _run(b: Dictionary, info := {}) -> void:
	var out: Dictionary = b.fx.do
	_start_cooldown(b)
	if out.has("mana"):
		_stats.gain_mana(float(out.mana))
	if out.has("stamina"):
		_stats.gain_stamina(float(out.stamina))
	if out.has("heal_pct"):
		var total := maxi(1, roundi(_stats.max_hp * float(out.heal_pct)))
		if out.has("over"):
			_drip(b.key, total, int(out.over))
		else:
			_stats.heal(total, false)
	if out.has("barrier"):
		if b.key not in _barrier_keys:
			_barrier_keys.append(b.key)
		_stats.set_barrier(b.key, int(out.barrier), float(out.time))
	if out.has("mods"):
		_buffs[b.key] = {"mods": out.mods, "left": float(out.time), "until": out.get("until", "")}
		_sync()
	if out.has("echo"):
		_later.append({"key": b.key, "wait": float(out.after), "every": 0.0, "heals": [maxi(1, roundi(info.amount * float(out.echo)))]})
	if out.has("cure"):
		Ailments.of(_player).cure_poison()
	_glow()

## `total` de vida em uma parte por segundo; a soma fecha certinho.
func _drip(key: String, total: int, seconds: int) -> void:
	var parts: Array = []
	for i in seconds:
		parts.append(total * (i + 1) / seconds - total * i / seconds)
	_later.append({"key": key, "wait": 1.0, "every": 1.0, "heals": parts})

func _is_ready(key: String) -> bool:
	return _clock >= float(_ready_at.get(key, 0.0))

func _start_cooldown(b: Dictionary) -> void:
	if b.fx.has("cooldown"):
		_ready_at[b.key] = _clock + float(b.fx.cooldown)
	if b.fx.get("once", false):
		_once[b.key] = true

func _glow() -> void:
	VFX.spawn("item_proc", _player.global_position, {"target": _player})

## Anel da barreira: a parte cheia encolhe com o que ela já absorveu.
func _draw() -> void:
	var total := _stats.barrier()
	if total <= 0:
		return
	var at := Vector2(0, -8)
	var pulse := 0.5 + 0.5 * sin(_clock * 5.0)
	draw_circle(at, 19.0, Color(0.55, 0.8, 1.0, 0.10 + 0.05 * pulse))
	for i in 6:
		var turn := _clock * 0.9 + TAU * i / 6.0
		draw_arc(at, 19.0, turn, turn + TAU * 0.13, 6, Color(0.72, 0.9, 1.0, 0.85), 2.0)

# --- Texto (tooltip) ------------------------------------------------------------------

## Uma linha por bloco, em português, montada só com os dados.
static func describe(fx: Dictionary) -> String:
	var text := ""
	match String(fx.type):
		"while":
			var when: Array[String] = []
			if fx.has("hp_below"):
				when.append(Lang.t("Com menos de %s da vida") % _pct(fx.hp_below))
			if fx.has("mana_below"):
				when.append(Lang.t("Com menos de %s da mana") % _pct(fx.mana_below))
			if fx.has("ally_near"):
				when.append(Lang.t("Com um aliado invocado a até %d passos") % roundi(float(fx.ally_near) / Grid.TILE))
			text = Lang.t(" e ").join(when) + ": " + _mods(fx.mods)
			if fx.get("share", false):
				text += Lang.t(", para os dois")
		"strike":
			if fx.get("full_hp", false):
				text = Lang.t("Golpe em alvo com a vida cheia: ")
			elif fx.has("every"):
				text = Lang.t("A cada %dº golpe direto: ") % int(fx.every)
			elif fx.has("after_dodge"):
				text = Lang.t("Até %s s depois de escapar de um golpe: ") % _num(fx.after_dodge)
			elif fx.has("still"):
				text = Lang.t("Parado há %s s: ") % _num(fx.still)
			var who := Lang.t("o próximo projétil causa ") if fx.get("projectile", false) else ""
			if fx.has("pct"):
				text += who + Lang.t("+%s de dano") % _pct(fx.pct)
			if fx.has("crit"):
				text += Lang.t("+%s de chance de crítico") % _pct(fx.crit)
			if fx.has("repeat"):
				text += Lang.t("o próximo golpe repete %s do dano") % _pct(fx.repeat)
		"trigger":
			text = _when(fx) + ": " + _result(fx.do)
	var locks: Array[String] = []
	if fx.get("once", false):
		locks.append(Lang.t("uma vez por combate"))
	if fx.has("cooldown"):
		locks.append(Lang.t("recarga %s s") % _num(fx.cooldown))
	return text if locks.is_empty() else "%s (%s)" % [text, ", ".join(locks)]

static func _when(fx: Dictionary) -> String:
	match String(fx.on):
		"hit":
			if fx.has("every"):
				return Lang.t("A cada %d golpes diretos") % int(fx.every)
			if fx.has("targets"):
				return Lang.t("Acertar %d alvos em %s s") % [int(fx.targets), _num(fx.within)]
			return Lang.t("Derrubar um inimigo com golpe direto") if fx.get("kill", false) else (Lang.t("Golpe crítico") if fx.get("crit", false) else Lang.t("Golpe direto"))
		"hurt":
			return Lang.t("Ao cair abaixo de %s da vida") % _pct(fx.hp_below) if fx.has("hp_below") else Lang.t("Ao perder vida")
		"crit_taken": return Lang.t("Ao sofrer um crítico")
		"block": return Lang.t("Aparar com escudo um golpe vindo da frente")
		"safe": return Lang.t("%s s sem perder vida, uma vez até perder de novo") % _num(fx.after)
		"healed":
			if fx.do.has("cure"):
				return Lang.t("Receber cura envenenado")
			var what := Lang.t("Cura direta recebida") if fx.get("direct", false) else Lang.t("Cura recebida")
			return what + (Lang.t(" com menos de %s da vida") % _pct(fx.hp_below) if fx.has("hp_below") else "")
		"potion": return Lang.t("Beber uma poção de vida")
		"heal_cast": return Lang.t("Lançar uma cura direta")
		"spend": return Lang.t("Gastar %s de mana%s") % [_num(fx.every), Lang.t(" em combate") if fx.get("in_combat", false) else ""]
		"dash": return Lang.t("Fim de um rolamento") if fx.get("roll", false) else Lang.t("Fim de um avanço ou rolamento")
		"rooted": return Lang.t("Ao ser imobilizado")
		"slowed": return Lang.t("Ao ficar lento")
		"stunned": return Lang.t("Ao ser atordoado")
		"stun_end": return Lang.t("Fim de um atordoamento")
	return String(fx.on)

static func _result(out: Dictionary) -> String:
	var parts: Array[String] = []
	if out.has("mana"):
		parts.append(Lang.t("recupera %s de mana") % _num(out.mana))
	if out.has("stamina"):
		parts.append(Lang.t("recupera %s de vigor") % _num(out.stamina))
	if out.has("heal_pct"):
		parts.append(Lang.t("recupera %s da vida%s") % [_pct(out.heal_pct), Lang.t(" em %s s") % _num(out.over) if out.has("over") else ""])
	if out.has("barrier"):
		parts.append(Lang.t("barreira de %d por %s s") % [int(out.barrier), _num(out.time)])
	if out.has("mods"):
		parts.append(_mods(out.mods) + (Lang.t(" por até %s s") if out.has("until") else Lang.t(" por %s s")) % _num(out.time))
	if out.has("echo"):
		parts.append(Lang.t("%s dela volta %s s depois") % [_pct(out.echo), _num(out.after)])
	if out.has("cure"):
		parts.append(Lang.t("o veneno sai"))
	if out.has("shorten_pct"):
		parts.append(Lang.t("dura %s menos") % _pct(out.shorten_pct))
	return Lang.t(" e ").join(parts)

static func _mods(mods: Dictionary) -> String:
	var parts: Array[String] = []
	for k: String in mods:
		var name := ItemEffects.mod_text(k, mods[k])
		parts.append(name[0].to_lower() + name.substr(1))
	return ", ".join(parts)

static func _pct(v: Variant) -> String:
	return ItemEffects._pct(v)

static func _num(v: Variant) -> String:
	return ItemEffects._num(v)
