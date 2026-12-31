extends Node
class_name SpellCaster
## Componente que lança magias/ranged do dono. Filho de uma entidade que
## tenha um `Stats` irmão. Mantém cooldowns por slot e despacha pelo
## `type` da spell (`projectile` | `self_heal` | `area` | `buff`).
##
## Slots e tecla são configurados via `loadout` (array de spell_id, ordem).
## O dono lê o input e chama `cast(slot)`. A direção sai de
## `dono.get_aim_direction()` se existir (player: mouse, analógico direito
## ou última direção de movimento), senão do dono em direção ao mouse.
##
## O loadout é a BARRA (5 espaços; o 6º abre com o talento Sexto Sentido). As magias conhecidas vêm da classe + perks
## ativos (PerkSystem.known_spells); comprar um perk ativo chama
## `learn_spell` (primeiro slot vazio) ou, com a barra cheia, a UI da árvore
## usa `set_slot` pra substituir. O loadout vai no save.
##
## Se o dono tiver um `Equipment` irmão, os bônus entram no dano/cura:
## `magic_power` soma em magias da trilha magic (dano e cura); `attack`
## soma nas trilhas melee/ranged (ver Equipment.get_attack). Modificadores
## do Stats (perks/buffs) entram via Stats.compute_damage e cost_multiplier.
##
## v8 — ATAQUE PADRÃO (`primary`): um slot à parte, disparado pelo clique
## esquerdo / RT (ação `attack`). Guarda um spell_id como os da barra; o
## jogador escolhe entre os ataques básicos da classe (`"basic": true` no
## spells.json: Golpe, Flecha Simples, Faísca do Vento) e as magias que
## conhece (`primary_options`). Padrão = `primary_attack` da classe
## (classes.json); save antigo sem o campo fica com o padrão. Magia do tipo
## `melee` (Golpe) não é lançada aqui: o player faz o golpe corpo a corpo
## (`cast_primary` devolve false e o player trata — ver player.gd). Se o
## ataque padrão também está na barra, os dois dividem o cooldown do slot.
##
## v9 — SKILLS: sem classe e sem skill-up por uso. Toda magia tem `skill`
## (id de Stats.SKILL_IDS; Array = usa a mais alta do player; "weapon" = a
## skill da arma equipada) e o dano sai de `Stats.compute_damage(base,
## track, true, skill)`. Curas (`self_heal`) multiplicam por
## `Stats.skill_mult(skill)`. Qualquer ataque básico/magia pode ser usado
## por qualquer personagem (o campo `classes` das magias é ignorado).
##
## v12 — ARMA EXIGIDA (`requires_weapon` no spells.json, lista de tipos de
## data/weapon_types.json, ex. `["bow"]` nas magias de flecha): sem uma arma
## desses tipos na mão principal a magia fica INDISPONÍVEL — some da barra
## (o id continua no `loadout`, então o slot é lembrado e ela volta sozinha
## ao reequipar um arco), do seletor de ataque padrão (`primary_options`) e
## de "fora da barra" na árvore; `cast`/`cast_primary` recusam. O ataque
## padrão que exige arco cai no Golpe (`FALLBACK_PRIMARY`) sem apagar a
## escolha: com o arco de volta, ele volta a ser o ataque padrão (e vai
## assim no save). Dono sem `Equipment` irmão não tem trava.

const States := preload("res://scripts/combat/states.gd")
const Summon := preload("res://scripts/abilities/summon.gd")
const Rhythm := preload("res://scripts/combat/rhythm.gd")
const Dodge := preload("res://scripts/player/dodge.gd")
const Shout := preload("res://scripts/abilities/shout.gd")
const Pierce := preload("res://scripts/abilities/pierce.gd")
const BowDraw := preload("res://scripts/vfx/bow_draw.gd")
const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")
## Espaços da barra (teclas 1..MAX_SLOTS no Input Map). Os que passam de
## BASE_SLOTS dependem do mod `bar_slots` (ver `open_slots`).
const MAX_SLOTS := 6
const BASE_SLOTS := 5
## Vida paga por ponto de mana ou vigor que falta (mod `blood_cost`).
const BLOOD_PER_POINT := 1.0
## Distância padrão do alvo de magias `at_aim` quando a mira não é o mouse.
const DEFAULT_AIM_DISTANCE := 150.0
## v12: ataque padrão quando o escolhido exige uma arma que não está na mão.
const FALLBACK_PRIMARY := "melee_strike"
## `counter` de quem prefere o golpe padrão depois da esquiva perfeita.
const COUNTER_BASIC := "basic"

@export var loadout: Array[String] = ["magic_bolt", "arrow_shot", "heal_self", "", ""]

## Ataque padrão (spell_id). Vazio = padrão da classe (ver `get_primary`).
var primary: String = ""
## Contragolpe escolhido (ver `get_counter`). Vazio = o liberado, se houver.
var counter: String = ""

# Cooldown atual por slot (segundos restantes).
var _cooldowns: Array[float] = []
# Cooldown do ataque padrão quando ele NÃO está na barra.
var _primary_cd: float = 0.0
# Duração da descarga (chain_bolt), compartilhada pela barra e ataque padrão.
const DISCHARGE_DURATION := 0.28
const ArcaneUtil := preload("res://scripts/abilities/arcane_util.gd")
var _discharge_left := 0.0
## Elemento da última habilidade (mods `element_shift_pct` / `element_repeat_pct`).
var _last_element := ""
## Cache de `_try_toggle_off`: caminho do script → Script com toggle_off (ou null).
var _toggle_scripts: Dictionary = {}

func _ready() -> void:
	set_loadout(loadout)

# --- Arma exigida (v12) -----------------------------------------------------------

## Tipos de arma exigidos pela magia (`requires_weapon`; vazio = nenhum).
static func required_weapons(spell_id: String) -> Array[String]:
	var out: Array[String] = []
	var req: Variant = SpellDB.get_spell(spell_id).get("requires_weapon", []) if SpellDB.has_spell(spell_id) else []
	if req is String:
		req = [req]
	if req is Array:
		for t in req:
			out.append(String(t))
	return out

## A arma da mão principal satisfaz o `requires_weapon` da magia? Sem
## Equipment irmão (ou sem exigência), sempre true.
func weapon_ok(spell_id: String) -> bool:
	var req := required_weapons(spell_id)
	if req.is_empty():
		return true
	var equipment := get_parent().get_node_or_null("Equipment") as Equipment if get_parent() else null
	if equipment == null:
		return true
	return req.has(WeaponTypes.of_item(equipment.get_item("weapon")))

## Magia utilizável agora (existe e a arma exigida está na mão). A barra, o
## seletor e a árvore usam isto para esconder o que não dá para lançar.
func is_spell_available(spell_id: String) -> bool:
	return not spell_id.is_empty() and SpellDB.has_spell(spell_id) and weapon_ok(spell_id)

## "" se pode lançar; senão o motivo ("Precisa de um arco equipado.").
func weapon_block_reason(spell_id: String) -> String:
	if weapon_ok(spell_id):
		return ""
	var names: Array[String] = []
	for t in required_weapons(spell_id):
		names.append(String(WeaponTypes.get_type(t).get("name", t)).to_lower())
	return Lang.t("Precisa de %s equipado.") % ((Lang.t("um ") + Lang.t(" ou ").join(names)) if not names.is_empty() else Lang.t("outra arma"))

# --- Ataque padrão (v8) ---------------------------------------------------------

## Ataque padrão quando nada foi escolhido. v9: o do kit da skill mais alta
## do player (Golpe/Flecha Simples/Faísca do Vento — classes.json
## `skill_kits`); sem skills, o `primary_attack` da base. `class_id` ficou só
## por compatibilidade (o arquétipo não muda nada).
func class_default_primary(_class_id: String = "") -> String:
	var stats := get_parent().get_node_or_null("Stats") as Stats if get_parent() else null
	var id := ""
	if stats and stats.total_skill_points() > 0:
		id = String(PlayerClassDB.starting_kit(stats.get_skills()).get("primary", ""))
	if id.is_empty():
		id = String(PlayerClassDB.base_def().get("primary_attack", "melee_strike"))
	return id if SpellDB.has_spell(id) else "melee_strike"

## O que pode ir no ataque padrão: todos os ataques básicos (v9: sem trava
## de classe) + magias que o player conhece (base + perks ativos). Ordem:
## básicos primeiro.
## v12: sem as que exigem uma arma que não está na mão (ver `weapon_ok`).
func primary_options() -> Array[String]:
	var out: Array[String] = []
	for sid in _primary_candidates():
		if weapon_ok(sid):
			out.append(sid)
	return out

## Opções sem o filtro da arma (o que o jogador PODE ter escolhido).
func _primary_candidates() -> Array[String]:
	var out: Array[String] = []
	for id in SpellDB.all_ids():
		var sid := String(id)
		var sp := SpellDB.get_spell(sid)
		if bool(sp.get("basic", false)):
			out.append(sid)
	for sid in PerkSystem.known_spells():
		if not out.has(sid):
			out.append(sid)
	return out

## Ataque padrão atual. Se o escolhido deixou de ser válido (reset da
## árvore tirou a magia, troca de classe no debug), volta pro da classe.
## v9: o padrão NÃO é gravado em `primary` (as skills podem ainda não ter
## sido carregadas no meio do load); vazio = calcula na hora.
## v12: escolhido (ou padrão) que exige arma ausente → Golpe, sem apagar a
## escolha (volta com a arma).
func get_primary() -> String:
	if not primary.is_empty() and (not SpellDB.has_spell(primary) or not _primary_candidates().has(primary)):
		primary = ""
	var id := primary if not primary.is_empty() else class_default_primary(GameState.player_class)
	if not weapon_ok(id):
		return FALLBACK_PRIMARY if SpellDB.has_spell(FALLBACK_PRIMARY) else id
	return id

## v12: ataque padrão escolhido pelo jogador, mesmo que a arma exigida não
## esteja na mão agora ("" = padrão da classe). É o que vai no save.
func chosen_primary() -> String:
	if not primary.is_empty() and SpellDB.has_spell(primary) and _primary_candidates().has(primary):
		return primary
	return get_primary()

## Troca o ataque padrão. Retorna false se `spell_id` não está entre as
## opções. Emite loadout_changed (a barra redesenha o slot do ataque).
func set_primary(spell_id: String) -> bool:
	if not primary_options().has(spell_id):
		return false
	primary = spell_id
	_primary_cd = 0.0
	EventBus.loadout_changed.emit()
	return true

## Dados do ataque padrão no spells.json ({} se nada).
func get_primary_spell() -> Dictionary:
	var id := get_primary()
	return SpellDB.get_spell(id) if SpellDB.has_spell(id) else {}

## true se o ataque padrão é o golpe corpo a corpo (tipo `melee`).
func primary_is_melee() -> bool:
	return String(get_primary_spell().get("type", "")) == "melee"

## Cooldown restante do ataque padrão (o do slot, se ele está na barra).
func get_primary_cooldown() -> float:
	var id := get_primary()
	var slot := loadout.find(id)
	return _cooldowns[slot] if slot != -1 else _primary_cd

## Lança o ataque padrão (não-melee). Retorna false em cooldown, sem
## recurso ou se o ataque é `melee` (o player faz o golpe).
func cast_primary() -> bool:
	if Riding.blocks(get_parent()) or Ailments.blocks(get_parent()):
		return false
	# Segurar o ataque não desfaz a técnica que se prepara.
	if _channel.get("skill", false):
		return false
	var id := get_primary()
	if primary_is_melee():
		return false
	var slot := loadout.find(id)
	if slot != -1:
		return cast(slot, false)
	if _try_toggle_off(id):
		return true
	if _primary_cd > 0.0:
		return false
	var cd := _cast_spell(id, false)
	if cd < 0.0:
		return false
	_primary_cd = cd
	return true

## Substitui o loadout em runtime (ex: aplicação de classe) e zera todos os
## cooldowns. Slots com string vazia ficam reservados mas não disparam.
## Sempre normaliza pra MAX_SLOTS entradas (completa com "" ou corta).
func set_loadout(new_loadout: Array[String]) -> void:
	var normalized: Array[String] = []
	for i in MAX_SLOTS:
		normalized.append(new_loadout[i] if i < new_loadout.size() else "")
	loadout = normalized
	_cooldowns.resize(loadout.size())
	for i in loadout.size():
		_cooldowns[i] = 0.0

func open_slots() -> int:
	var stats := get_parent().get_node_or_null("Stats") as Stats if get_parent() else null
	return mini(MAX_SLOTS, BASE_SLOTS + (int(stats.get_mod("bar_slots")) if stats else 0))

func _free_slot() -> int:
	var slot := loadout.find("")
	return slot if slot < open_slots() else -1

## Magia está na barra?
func knows_spell(spell_id: String) -> bool:
	return loadout.has(spell_id)

func has_free_slot() -> bool:
	return _free_slot() != -1

## Coloca a magia no primeiro slot vazio. Retorna false (e avisa via toast,
## a menos que `silent`) se a magia não existe, a classe não pode usá-la,
## já está na barra ou a barra está cheia. Sucesso sempre avisa.
func learn_spell(spell_id: String, silent: bool = false) -> bool:
	if not SpellDB.has_spell(spell_id):
		push_warning("SpellCaster.learn_spell: spell_id desconhecido: %s" % spell_id)
		return false
	var spell_name := String(SpellDB.get_spell(spell_id).get("name", spell_id))
	if knows_spell(spell_id):
		if not silent:
			EventBus.toast_requested.emit(Lang.t("%s já está na barra.") % spell_name)
		return false
	var slot := _free_slot()
	if slot == -1:
		if not silent:
			EventBus.toast_requested.emit(Lang.t("Barra de magias cheia."))
		return false
	set_slot(slot, spell_id)
	EventBus.toast_requested.emit(Lang.t("Nova magia: %s (slot %d)") % [spell_name, slot + 1])
	EventBus.spell_learned.emit(spell_id)
	return true

## Põe `spell_id` (ou "" pra esvaziar) no slot. Se a magia já estava em
## outro slot, os dois trocam (assim a barra nunca tem duplicata).
## Emite loadout_changed.
func set_slot(slot: int, spell_id: String) -> void:
	if slot < 0 or slot >= open_slots():
		return
	var prev := loadout.find(spell_id) if not spell_id.is_empty() else -1
	if prev != -1 and prev != slot:
		loadout[prev] = loadout[slot]
		_cooldowns[prev] = _cooldowns[slot]
	loadout[slot] = spell_id
	_cooldowns[slot] = 0.0
	EventBus.loadout_changed.emit()

## Troca dois slots de lugar (reorganizar a barra).
func swap_slots(a: int, b: int) -> void:
	if a == b or a < 0 or b < 0 or a >= loadout.size() or b >= loadout.size() or maxi(a, b) >= open_slots():
		return
	var tmp := loadout[a]
	loadout[a] = loadout[b]
	loadout[b] = tmp
	var cd := _cooldowns[a]
	_cooldowns[a] = _cooldowns[b]
	_cooldowns[b] = cd
	EventBus.loadout_changed.emit()

func _physics_process(delta: float) -> void:
	_discharge_left = maxf(0.0, _discharge_left - delta)
	_tick_channel(delta)

# --- Conjuração (campo `cast_time`) ---------------------------------------------

## Passo de quem conjura, em parte do normal (`cast_walk` da magia muda).
const CAST_WALK := 0.4
## Maior parte da recarga que a conjuração ocupa (recarga reduzida a encurta).
const CAST_SHARE := 0.67

## {id, skill, left, serial, glow}; vazio = nada em curso.
var _channel := {}
var _releasing := false

func is_channeling() -> bool:
	return not _channel.is_empty()

## Fator do passo do dono agora.
func walk_factor() -> float:
	return float(_channel.walk) if is_channeling() else 1.0

## O gesto começa já; o efeito sai em `_tick_channel`, para onde se mirar então.
func _begin_channel(spell_id: String, spell: Dictionary, skill: bool) -> void:
	# Trocar uma técnica que se preparava por outra não custa a recarga dela.
	cancel_channel(bool(_channel.get("skill", false)))
	var who := get_parent() as Node2D
	var cd := float(spell.get("cooldown", 0.5))
	var wait := minf(float(spell.cast_time), cd * CAST_SHARE)
	var dir := _aim_direction(who)
	_play_visual(who, String(spell.get("skill_track", "magic")), String(spell.get("type", "")), dir)
	var glow: Node2D
	if spell.get("pierce", false):
		var visual := who.get_node_or_null("Visual")
		if visual and visual.has_method("play_draw"):
			visual.play_draw(dir, wait)
		GameAudio.play_fx("cast_string", -5.0, 0.62)
		glow = BowDraw.start(who, _aim_direction, wait, float(spell.get("range", 300)))
	else:
		if not skill and spell.get("basic", false) and who.has_method("link_basic"):
			who.link_basic(spell_id, cd, dir, wait)
		glow = _hand_glow(who, spell, dir, wait)
	_channel = {"id": spell_id, "skill": skill, "left": wait, "serial": VFX.map_serial(), "glow": glow, "walk": float(spell.get("cast_walk", CAST_WALK))}

func _hand_glow(who: Node2D, spell: Dictionary, dir: Vector2, wait: float) -> Node2D:
	var arrow := String(spell.get("skill_track", "")) == "ranged"
	var glow := Sprite2D.new()
	glow.texture = VFX.texture("glow")
	glow.material = VFX.additive_material()
	# A flecha simples só acende de leve na ponta; o brilho forte é do tiro pesado.
	glow.modulate = Color(ArcaneUtil.color_of(spell.get("color", [])), 0.45 if arrow else 0.9)
	glow.scale = Vector2.ONE * 0.06
	glow.position = dir * 13.0 + Vector2(0, -8)
	var visual := who.get_node_or_null("Visual")
	if arrow and visual and visual.has_method("bow_release_point"):
		glow.position = visual.bow_release_point(dir) - who.global_position
	glow.z_index = 1
	who.add_child(glow)
	glow.create_tween().tween_property(glow, "scale", Vector2.ONE * (0.2 if arrow else 0.42), wait).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	return glow

func _tick_channel(delta: float) -> void:
	if _channel.is_empty():
		return
	var who := get_parent()
	if Riding.blocks(who) or Ailments.blocks(who) or _channel.serial != VFX.map_serial() \
			or (who.get_node("Stats") as Stats).is_dead:
		cancel_channel()
		return
	_channel.left -= delta
	if _channel.left > 0.0:
		return
	var now := _channel
	cancel_channel()
	_releasing = true
	_cast_spell(now.id, now.skill)
	_releasing = false
	var spell := SpellDB.get_spell(now.id)
	if spell.get("pierce", false):
		GameAudio.play_fx("heavy", -5.0, 1.15)
		var visual := who.get_node_or_null("Visual")
		if visual and visual.has_method("play_loose"):
			visual.play_loose(_aim_direction(who))
	if not now.skill and spell.get("basic", false) and who.has_method("finish_basic"):
		who.finish_basic()

## Interrompe sem soltar nada. `refund` devolve a recarga: a esquiva não pune.
func cancel_channel(refund := false) -> void:
	if _channel.is_empty():
		return
	if is_instance_valid(_channel.glow):
		_channel.glow.queue_free()
		var visual := get_parent().get_node_or_null("Visual")
		if _channel.glow is BowDraw and visual:
			visual.end_draw()
	if refund:
		var slot := loadout.find(_channel.id)
		if slot != -1:
			_cooldowns[slot] = 0.0
		else:
			_primary_cd = 0.0
	_channel = {}

func _process(delta: float) -> void:
	if _primary_cd > 0.0:
		_primary_cd = maxf(0.0, _primary_cd - delta)
	for i in _cooldowns.size():
		if _cooldowns[i] > 0.0:
			_cooldowns[i] = maxf(0.0, _cooldowns[i] - delta)

func get_cooldown(slot: int) -> float:
	if slot < 0 or slot >= _cooldowns.size():
		return 0.0
	return _cooldowns[slot]

func get_spell_id(slot: int) -> String:
	if slot < 0 or slot >= loadout.size():
		return ""
	return loadout[slot]

## v14: a magia como este dono a lança — no player, com o rank da ativa da
## árvore aplicado (PerkSystem.ranked_spell: dano, cura, buffs, duração e
## recarga). Outros donos (mobs, invocações) usam a magia crua.
func ranked_spell(spell_id: String, spell: Dictionary = {}) -> Dictionary:
	var sp := spell if not spell.is_empty() else SpellDB.get_spell(spell_id)
	var owner_node := get_parent()
	if owner_node == null or not owner_node.is_in_group("player"):
		return sp
	return PerkSystem.ranked_spell(spell_id, sp)

## Custo efetivo (com redução de custo dos perks) — usado também pela UI.
## `skill` = false no ataque padrão, que não usa o desconto `skill_cost_pct`.
func effective_cost(spell: Dictionary, skill := true) -> float:
	if bool(spell.get("after_perfect", false)) and Dodge.ready(get_parent()):
		return 0.0
	var stats := get_parent().get_node_or_null("Stats") as Stats
	if stats == null:
		return float(spell.get("cost", 0))
	var mult := stats.cost_multiplier()
	if skill:
		mult *= 1.0 - stats.get_mod("skill_cost_pct")
	var cost := float(spell.get("cost", 0))
	return (Rhythm.attack_cost(cost, stats.level) if spell.get("basic", false) else cost) * mult

## Esquiva perfeita: as magias `after_perfect` da barra ficam prontas na hora.
func refresh_after_perfect() -> void:
	for i in loadout.size():
		if not loadout[i].is_empty() and bool(SpellDB.get_spell(loadout[i]).get("after_perfect", false)):
			_cooldowns[i] = 0.0

# --- Contragolpe --------------------------------------------------------------

## O que o golpe padrão solta depois da esquiva perfeita: uma habilidade
## `after_perfect` ou "" = o próprio golpe. Escolhido no menu de talentos.
func get_counter() -> String:
	if counter == COUNTER_BASIC:
		return ""
	var options := counter_options()
	if options.has(counter):
		return counter
	return options[0] if not options.is_empty() else ""

## Habilidades `after_perfect` liberadas, a de maior rank primeiro.
func counter_options() -> Array[String]:
	var out: Array[String] = []
	for id in PerkSystem.known_spells():
		if is_counter(id):
			out.append(id)
	out.sort_custom(func(a: String, b: String) -> bool:
		var ra := PerkSystem.spell_rank(a)
		var rb := PerkSystem.spell_rank(b)
		return a < b if ra == rb else ra > rb)
	return out

static func is_counter(spell_id: String) -> bool:
	return SpellDB.has_spell(spell_id) and bool(SpellDB.get_spell(spell_id).get("after_perfect", false))

## `spell_id` = COUNTER_BASIC deixa o golpe padrão. false = não liberada.
func set_counter(spell_id: String) -> bool:
	if spell_id != COUNTER_BASIC and not counter_options().has(spell_id):
		return false
	counter = spell_id
	EventBus.loadout_changed.emit()
	return true

## A ordem das invocações (ver summon.gd), escolhida no menu de talentos.
func set_order(order: String) -> void:
	Summon.order = order
	EventBus.loadout_changed.emit()

## Há alguma magia de invocar entre as conhecidas?
func has_summons() -> bool:
	for id in PerkSystem.known_spells():
		var spell := SpellDB.get_spell(id)
		if spell.has("summon") and not spell.summon.get("static", false):
			return true
	return false

## O contragolpe que sai agora: só na janela da esquiva perfeita e com golpe
## corpo a corpo como ataque padrão. "" = sai o golpe normal.
func follow_up() -> String:
	return get_counter() if Dodge.ready(get_parent()) and primary_is_melee() else ""

## Solta o `follow_up`. false = não há, ou não há quem atravessar: sai o golpe.
func cast_follow_up() -> bool:
	var id := follow_up()
	if id.is_empty():
		return false
	var spell := SpellDB.get_spell(id)
	var body := get_parent() as Node2D
	var target := _aim_point(body, body.global_position, _aim_direction(body), float(spell.get("range", 160)))
	if not Pierce.can_cross(body, spell, target):
		return false
	var cd := _cast_spell(id)
	if cd < 0.0:
		return false
	var slot := loadout.find(id)
	if slot != -1:
		_cooldowns[slot] = cd
	return true

## Tenta lançar a spell do slot. Retorna false se em cooldown ou recurso
## insuficiente. `skill` = false quando é o ataque padrão que está na barra.
func cast(slot: int, skill := true) -> bool:
	if slot < 0 or slot >= loadout.size():
		return false
	var spell_id := loadout[slot]
	if spell_id.is_empty() or Riding.blocks(get_parent()) or Ailments.blocks(get_parent()):
		return false
	# v12: magia de arco sem arco: o slot parece vazio na barra; avisa.
	if not weapon_ok(spell_id):
		EventBus.toast_requested.emit(weapon_block_reason(spell_id))
		return false
	if _try_toggle_off(spell_id):
		return true
	if _cooldowns[slot] > 0.0:
		return false
	var cd := _cast_spell(spell_id, skill)
	if cd < 0.0:
		return false
	_cooldowns[slot] = cd
	return true

## Lança `spell_id` (sem olhar cooldown — quem chama controla). Retorna o
## cooldown da magia, ou -1 se não lançou (sem recurso, magia inválida ou
## do tipo `melee`, que é o golpe do player).
func _cast_spell(spell_id: String, skill := true) -> float:
	if spell_id == "chain_lightning" and _discharge_left > 0.0:
		return -1.0
	var spell := SpellDB.get_spell(spell_id)
	if spell.is_empty() or String(spell.get("type", "")) == "melee":
		return -1.0
	# v14: rank da ativa (talento) escala dano/cura/buff/duração/recarga.
	# Preserva a origem em projéteis, armadilhas e pulsos atrasados.
	spell = ranked_spell(spell_id, spell).duplicate()
	spell["impact_sound"] = spell_id
	if not weapon_ok(spell_id):
		return -1.0
	var owner_node := get_parent()
	var stats: Stats = owner_node.get_node_or_null("Stats") as Stats
	if stats == null:
		push_warning("SpellCaster: dono sem Stats irmão.")
		return -1.0
	if not _releasing:
		if spell.has("cast_time"):
			# Sem recurso, nem começa a preparar.
			if not spell.get("basic", false) and not _can_pay(stats, String(spell.get("resource", "mana")), effective_cost(spell, skill)):
				return -1.0
			_begin_channel(spell_id, spell, skill)
			return float(spell.get("cooldown", 0.5))
		# Uma técnica passa na frente da conjuração em curso.
		cancel_channel(bool(_channel.get("skill", false)))
	if not spell.get("basic", false):
		spell = _clash(spell_id, spell, stats)
	var cost := effective_cost(spell, skill)
	var continuous := spell_id == "chain_lightning" and float(spell.cooldown) == 0.0
	if continuous:
		# Sem alvo, aguarda mantendo a mana e os efeitos de equipamento intactos.
		if not _can_pay(stats, "mana", cost):
			return -1.0
		var source := owner_node as Node2D
		var reach := float(spell.range)
		var aim := _aim_point(source, source.global_position, _aim_direction(source), reach)
		var first := ArcaneUtil.pick_target(source, aim, reach)
		if first == null:
			return -1.0
		spell["chain_target"] = first
	if not _spend_resource(stats, String(spell.get("resource", "mana")), cost):
		if not spell.get("basic", false):
			return -1.0
		# Sem fôlego o básico ainda sai, mais fraco.
		spell = PerkSystem.strengthen(spell, Rhythm.TIRED)
		cost = 0.0
		Rhythm.teach()
	var element := PerkSystem.element_of(spell_id)
	if not element.is_empty():
		_last_element = element
	if continuous:
		_discharge_left = DISCHARGE_DURATION
	var gear := ItemTriggers.of(owner_node)
	if gear:
		gear.begin_cast(spell)
	var track := String(spell.get("skill_track", "magic"))
	var dir := _aim_direction(owner_node)
	# O deslocamento instant?neo precisa do ponto de partida para o rastro.
	VFX.release(spell_id, spell, owner_node, dir)
	match String(spell.get("type", "")):
		"projectile":
			_cast_projectile(spell, owner_node, stats, dir, spell_id)
		"self_heal":
			_cast_self_heal(spell, stats)
		"area":
			_cast_area(spell, owner_node, stats, dir)
		"buff":
			_cast_buff(spell, owner_node, stats)
		"ability":
			_cast_ability(spell_id, spell, owner_node, stats, dir)
		_:
			push_warning("SpellCaster: type desconhecido em %s" % spell_id)
	# A sequência de arquearia já iniciou a animação de tiro no cast.
	# Na conjuração, o gesto e o combo começaram antes.
	if not _releasing and spell.get("script", "") != "res://scripts/abilities/volley.gd":
		_play_visual(owner_node, track, String(spell.get("type", "")), dir)
		_gather(owner_node, spell, dir)
	if not _releasing and not skill and spell.get("basic", false) and owner_node.has_method("link_basic"):
		owner_node.link_basic(spell_id, float(spell.get("cooldown", 0.5)), dir)
	# Efeito de conjuração (círculo/brilho no conjurador) — só visual.
	VFX.spawn(VFX.spell_vfx(spell, "cast"), (owner_node as Node2D).global_position, {"dir": dir, "target": owner_node})
	EventBus.spell_cast.emit(spell_id, owner_node)
	if gear:
		gear.on_cast(spell, cost, skill)
	return float(spell.get("cooldown", 0.5))

## v10: habilidade "liga/desliga" (ex: transmutação). Se o script da
## habilidade tem `static func toggle_off(caster, spell) -> bool` e ele
## devolve true, o lançamento só desligou o efeito: sem custo e sem recarga.
func _try_toggle_off(spell_id: String) -> bool:
	var spell := SpellDB.get_spell(spell_id)
	if String(spell.get("type", "")) != "ability":
		return false
	var path := String(spell.get("script", ""))
	if not _toggle_scripts.has(path):
		var script: Script = load(path) as Script if ResourceLoader.exists(path) else null
		var has := false
		if script:
			for m in script.get_script_method_list():
				if String(m.get("name", "")) == "toggle_off":
					has = true
					break
		_toggle_scripts[path] = script if has else null
	var s: Script = _toggle_scripts[path]
	return s != null and bool(s.call("toggle_off", get_parent(), spell))

## v9: habilidade com lógica própria. A magia tem `"type": "ability"` e
## `"script": "res://scripts/abilities/<nome>.gd"`; o script expõe
## `static func cast(caster: Node, spell: Dictionary, stats: Stats, dir: Vector2,
## target: Vector2) -> void` (caster = dono do SpellCaster; target = ponto
## mirado, já considerando a mira travada). Cada habilidade nova é só um
## script + entrada em data/spells/*.json — sem mexer aqui.
func _cast_ability(spell_id: String, spell: Dictionary, owner_node: Node, stats: Stats, dir: Vector2) -> void:
	var path := String(spell.get("script", ""))
	var script: Script = load(path) as Script if ResourceLoader.exists(path) else null
	if script == null:
		push_warning("SpellCaster: habilidade %s sem script válido (%s)" % [spell_id, path])
		return
	var origin := (owner_node as Node2D).global_position
	var target := _aim_point(owner_node, origin, dir, float(spell.get("range", 260.0)))
	script.call("cast", owner_node, spell, stats, dir, target)

## Animação do dono (CharacterVisual, se existir): arco/flecha = shoot,
## golpe (trilha melee, área/projétil) = attack, resto (inclusive buffs da
## trilha melee, ex: Grito de Guerra / Pele de Ferro) = cast.
func _play_visual(owner_node: Node, track: String, type: String, dir: Vector2) -> void:
	var visual := owner_node.get_node_or_null("Visual")
	if visual == null:
		return
	var method := "play_cast"
	if track == "ranged" and type == "projectile":
		method = "play_shoot"
	elif track == "melee" and type in ["area", "projectile"]:
		method = "play_attack"
	if visual.has_method(method):
		visual.call(method, dir)

## Magia que demora a cair (`impact_delay`): o corpo recua e empurra. Só visual.
func _gather(owner_node: Node, spell: Dictionary, dir: Vector2) -> void:
	var visual := owner_node.get_node_or_null("Visual")
	if float(spell.get("impact_delay", 0.0)) > 0.0 and visual and visual.has_method("gather"):
		visual.gather(dir)

func _aim_direction(owner_node: Node) -> Vector2:
	if owner_node.has_method("get_aim_direction"):
		var d: Vector2 = owner_node.get_aim_direction()
		if d.length() > 0.001:
			return d.normalized()
	var origin: Vector2 = (owner_node as Node2D).global_position
	var direction: Vector2 = owner_node.get_global_mouse_position() - origin
	if direction.length() < 1.0:
		direction = Vector2.RIGHT
	return direction.normalized()

## Pedra-chave Elementos em Choque: trocar de elemento fortalece, repetir enfraquece.
func _clash(spell_id: String, spell: Dictionary, stats: Stats) -> Dictionary:
	var element := PerkSystem.element_of(spell_id)
	if element.is_empty() or _last_element.is_empty():
		return spell
	var change := stats.get_mod("element_repeat_pct" if element == _last_element else "element_shift_pct")
	return PerkSystem.strengthen(spell, 1.0 + change) if change != 0.0 else spell

func _can_pay(stats: Stats, resource: String, cost: float) -> bool:
	var have := stats.mana if resource == "mana" else stats.stamina
	return have >= cost or (stats.get_mod("blood_cost") > 0.0 and stats.hp > ceili((cost - have) * BLOOD_PER_POINT))

func _spend_resource(stats: Stats, resource: String, cost: float) -> bool:
	if not _can_pay(stats, resource, cost):
		return false
	var have := stats.mana if resource == "mana" else stats.stamina
	if have < cost and not DebugMode.godmode:
		stats.hp -= ceili((cost - have) * BLOOD_PER_POINT)
		stats.hp_changed.emit(stats.hp, stats.max_hp)
		cost = have
	match resource:
		"mana": return stats.spend_mana(cost)
		"stamina": return stats.spend_stamina(cost)
	return false

## Projétil. Opcionais: `count` + `spread_deg` (leque, ex: Tiro Triplo),
## `fx` (sprite de outro id), `slow`, `bonus_vs`.
func _cast_projectile(spell: Dictionary, owner_node: Node, stats: Stats, direction: Vector2, spell_id := "") -> void:
	var origin: Vector2 = (owner_node as Node2D).global_position
	var color_arr: Array = spell.get("color", [1.0, 1.0, 1.0])
	var color := Color(color_arr[0], color_arr[1], color_arr[2])
	var count := maxi(1, int(spell.get("count", 1)))
	var spread := deg_to_rad(float(spell.get("spread_deg", 0.0)))
	for i in count:
		var offset := 0.0
		if count > 1:
			offset = spread * (float(i) - float(count - 1) / 2.0)
		var damage := _spell_damage(spell, stats)
		var proj := PROJECTILE_SCENE.instantiate() as Projectile
		# Visual: rastro/impacto do campo `vfx` e se este dano foi crítico
		# (o número flutuante sai no acerto, bem depois do sorteio).
		proj.vfx = spell.get("vfx", {})
		proj.crit = stats.last_hit_crit
		if spell.get("skill_track", "") == "ranged":
			proj.bow_aim = direction
		proj.global_position = origin
		proj.setup(direction.rotated(offset), damage, float(spell.get("speed", 300)), float(spell.get("range", 300)), owner_node, color)
		# Efeitos extras opcionais (ice_lance / holy_arrow).
		var slow: Dictionary = spell.get("slow", {})
		if not slow.is_empty():
			proj.slow_factor = float(slow.get("factor", 1.0))
			proj.slow_duration = float(slow.get("duration", 0.0))
		proj.pierce = spell.get("pierce", false)
		proj.homing = deg_to_rad(float(spell.get("homing", 0.0)))
		proj.bonus_vs = spell.get("bonus_vs", {})
		proj.impact_sound = String(spell.get("impact_sound", ""))
		proj.info = States.spell_hit(spell)
		if proj.info.element == "fire" and owner_node.is_in_group("player"):
			proj.bush = _aimed_bush(owner_node)
		if spell_id == "fire_bolt":
			proj.flames = damage * stats.get_mod("fire_bolt_ground_pct")
		elif spell_id == "ice_lance" and stats.get_mod("ice_lance_ground") > 0.0:
			proj.frost = stats.get_mod("ice_lance_ground") * (1.0 + stats.get_mod("zone_duration_pct"))
		if spell.get("basic", false):
			proj.basic = String(spell.get("resource", "mana"))
		proj.fx_id = String(spell.get("fx", ""))
		owner_node.get_tree().current_scene.add_child(proj)

## Com o ponteiro, o arbusto sob ele; sem ponteiro, o primeiro do caminho.
## Com a mira travada o alvo é a criatura, e o mato fica em paz.
func _aimed_bush(who: Node) -> Vector2i:
	if not who.has_method("get_locked_target") or who.get_locked_target() != null:
		return Projectile.NO_BUSH
	return Grid.world_to_cell(who.mouse_world_position()) if who.is_aiming_with_mouse() else Projectile.FIRST_BUSH

func _cast_self_heal(spell: Dictionary, stats: Stats) -> void:
	# Poder mágico do equipamento também fortalece curas; v9: × skill da
	# magia (Sagrada na Cura) — Stats.heal_mult (curas escalam metade do dano).
	var mult := stats.heal_mult(stats.resolve_skill(spell_skill(spell), "holy"))
	stats.heal(int(round((int(spell.get("amount", 0)) + _magic_power()) * mult)))
	var who := stats.get_parent() as Node2D
	if who:
		VFX.spawn(VFX.spell_vfx(spell, "self"), who.global_position, {"target": who})

## Dano em área. Padrão: ao redor do dono (Redemoinho). Com `"at_aim": true`
## o centro é o ponto mirado (Meteoro, Chuva de Flechas), limitado a `range`.
## Acerta todos os inimigos do grupo "enemy" dentro de `radius` — por
## distância, sem física. `slow` opcional deixa os atingidos lentos.
## `impact_delay` (s) opcional: o dano espera a queda visual (meteoro cai
## ~0,35 s) — quem estiver no raio NA HORA do impacto é atingido. O timer
## pausa junto com o jogo; troca de mapa no meio (VFX.map_serial) cancela.
func _cast_area(spell: Dictionary, owner_node: Node, stats: Stats, direction: Vector2) -> void:
	var origin: Vector2 = (owner_node as Node2D).global_position
	if bool(spell.get("at_aim", false)):
		origin = _aim_point(owner_node, origin, direction, float(spell.get("range", 200)))
	var radius := float(spell.get("radius", 64))
	var delay := float(spell.get("impact_delay", 0.0))
	if delay > 0.0:
		# Conectado a um método deste nó: se o player sumir, a conexão cai junto.
		var timer := get_tree().create_timer(delay, false)
		timer.timeout.connect(_area_impact.bind(spell, origin, radius, VFX.map_serial()))
	else:
		_apply_area_damage(spell, owner_node, stats, origin, radius)
	# Visual da área: efeito do campo `vfx.area`; sem ele, o anel simples.
	if VFX.spawn(VFX.spell_vfx(spell, "area"), origin, {"radius": radius, "dir": direction, "target": null if spell.get("at_aim", false) else owner_node}) != null:
		return
	var color_arr: Array = spell.get("color", [1.0, 1.0, 1.0])
	var fx := AreaFX.new()
	fx.global_position = origin
	fx.radius = radius
	fx.color = Color(color_arr[0], color_arr[1], color_arr[2])
	owner_node.get_tree().current_scene.add_child(fx)

## Impacto atrasado (`impact_delay`): só aplica se ainda estamos no mesmo
## mapa e o dono continua vivo na árvore.
func _area_impact(spell: Dictionary, origin: Vector2, radius: float, serial: int) -> void:
	if serial != VFX.map_serial() or not is_inside_tree():
		return
	var owner_node := get_parent()
	if owner_node == null:
		return
	var stats := owner_node.get_node_or_null("Stats") as Stats
	if stats == null or stats.is_dead:
		return
	GameAudio.at("volley" if spell.get("skill_track", "") == "ranged" else "meteor", origin)
	_apply_area_damage(spell, owner_node, stats, origin, radius)

func _apply_area_damage(spell: Dictionary, owner_node: Node, stats: Stats, origin: Vector2, radius: float) -> void:
	var slow: Dictionary = spell.get("slow", {})
	var status_fx := VFX.spell_vfx(spell, "status")
	States.strike_ground(owner_node, States.spell_hit(spell).element, _spell_damage(spell, stats), origin, radius)
	for enemy in owner_node.get_tree().get_nodes_in_group("enemy"):
		if not (enemy is Node2D) or not is_instance_valid(enemy) or not enemy.has_node("Stats"):
			continue
		var est := enemy.get_node("Stats") as Stats
		if est.is_dead:
			continue
		if (enemy as Node2D).global_position.distance_to(origin) <= radius:
			var dmg := _spell_damage(spell, stats)
			# Crítico sorteado por alvo (o número usa o desta conta, não o
			# do último alvo da corrente). v7: efeitos dos itens equipados
			# (elemental/on_hit dos lendários), igual ao melee e ao projétil.
			VFX.mark_hit_crit(enemy, stats.last_hit_crit)
			var info := States.spell_hit(spell)
			info.impact = spell.get("impact_sound", "arcane")
			ItemEffects.deal_hit(owner_node, enemy, dmg, info)
			if not slow.is_empty() and enemy.has_method("apply_slow"):
				enemy.apply_slow(float(slow.get("factor", 1.0)), float(slow.get("duration", 0.0)))
				VFX.spawn(status_fx, (enemy as Node2D).global_position, {"target": enemy, "duration": float(slow.get("duration", 0.0))})

## Ponto mirado pra magias `at_aim`: `dono.get_aim_point(range)` se existir,
## senão `DEFAULT_AIM_DISTANCE` na direção da mira.
func _aim_point(owner_node: Node, origin: Vector2, direction: Vector2, max_range: float) -> Vector2:
	if owner_node.has_method("get_aim_point"):
		return owner_node.get_aim_point(max_range)
	return origin + direction * minf(max_range, DEFAULT_AIM_DISTANCE)

## Buff temporário no próprio dono: o bloco `buff` tem `duration` e chaves
## de modificador do Stats (ex: `defense`, `melee_damage_pct`).
func _cast_buff(spell: Dictionary, owner_node: Node, stats: Stats) -> void:
	var buff: Dictionary = spell.get("buff", {}).duplicate()
	var duration := float(buff.get("duration", 5.0))
	buff.erase("duration")
	if spell.has("party_radius"):
		buff = Shout.boost(buff, stats.get_mod("aura_power_pct"))
	stats.add_timed_modifier(buff, duration)
	# `barrier_hp`: uma barreira do tamanho de parte da vida máxima.
	if spell.has("barrier_hp"):
		stats.set_barrier(String(spell.get("name", "")), roundi(stats.max_hp * float(spell.barrier_hp) * float(spell.get("rank_power", 1.0)) / stats.technique_mult(spell)), duration)
	# `party_radius`: os aliados perto também recebem.
	if spell.has("party_radius"):
		for ally in Shout.party(owner_node, float(spell.party_radius)):
			if ally != owner_node:
				(ally.get_node("Stats") as Stats).add_timed_modifier(buff, duration)
				VFX.spawn(VFX.spell_vfx(spell, "aura"), ally.global_position, {"target": ally, "duration": duration, "mods": buff})
	# Aura enquanto o buff durar (some quando o modificador expira).
	var aura := VFX.spawn(VFX.spell_vfx(spell, "aura"), (owner_node as Node2D).global_position,
		{"target": owner_node, "duration": duration, "mods": buff})
	if aura != null:
		EventBus.toast_requested.emit("%s (%ds)" % [String(spell.get("name", "Buff")), int(duration)])
		return
	var color_arr: Array = spell.get("color", [1.0, 1.0, 1.0])
	var fx := AreaFX.new()
	fx.global_position = (owner_node as Node2D).global_position
	fx.radius = 28.0
	fx.duration = 0.4
	fx.color = Color(color_arr[0], color_arr[1], color_arr[2])
	owner_node.get_tree().current_scene.add_child(fx)
	EventBus.toast_requested.emit("%s (%ds)" % [String(spell.get("name", "Buff")), int(duration)])

## Dano final de uma spell: base + bônus do equipamento da trilha, depois
## multiplicado pelo skill e modificadores (Stats.compute_damage).
func _spell_damage(spell: Dictionary, stats: Stats) -> int:
	var track := String(spell.get("skill_track", "magic"))
	var base := float(spell.get("damage", 0))
	var equipment := get_parent().get_node_or_null("Equipment") as Equipment
	if equipment:
		# `gear_scale` (opcional, v8): fração do bônus do equipamento que
		# entra — ataques básicos baratos (Faísca do Vento, Flecha Simples)
		# não escalam tanto quanto as magias de verdade.
		var gear := equipment.get_magic_power() if track == "magic" else equipment.get_attack(track)
		base += gear * float(spell.get("gear_scale", 1.0))
	return stats.compute_damage(roundi(base), track, true, spell_skill(spell))

## Skill que escala a magia (`skill` do spells.json): String, Array (a mais
## alta) ou "weapon" (a da arma equipada — golpes como Redemoinho). Sem o
## campo: a padrão da trilha (Stats.TRACK_DEFAULT_SKILL).
func spell_skill(spell: Dictionary) -> Variant:
	var sk: Variant = spell.get("skill", "")
	if sk is String and sk == "weapon":
		var equipment := get_parent().get_node_or_null("Equipment") as Equipment
		return equipment.melee_skill() if equipment else "unarmed"
	return sk

func _magic_power() -> int:
	var equipment := get_parent().get_node_or_null("Equipment") as Equipment
	return equipment.get_magic_power() if equipment else 0

## v12: `primary` = o escolhido (`chosen_primary`), mesmo sem o arco na mão
## agora — o loadout já guarda as magias de arco nos slots delas.
func serialize() -> Dictionary:
	return {"loadout": loadout.duplicate(), "primary": chosen_primary(), "counter": counter, "allies": Summon.order}

## Save antigo sem `primary` mantém o que estava (o padrão da classe, posto
## pelo apply_class antes do load).
func deserialize(data: Dictionary) -> void:
	counter = String(data.get("counter", ""))
	Summon.order = String(data.get("allies", "attack"))
	if data.has("primary"):
		var p := String(data["primary"])
		primary = p if SpellDB.has_spell(p) else ""
		_primary_cd = 0.0
	if not data.has("loadout"):
		return
	var restored: Array[String] = []
	for s in data["loadout"]:
		var spell_id := String(s)
		# Spell removida do spells.json desde o save vira slot vazio.
		restored.append(spell_id if SpellDB.has_spell(spell_id) else "")
	set_loadout(restored)
	EventBus.loadout_changed.emit()
