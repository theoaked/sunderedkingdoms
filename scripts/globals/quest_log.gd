extends Node
## Mantém o estado das quests do player. Status por quest:
##  - "not_started" (default — quest nem foi oferecida)
##  - "active"      (player aceitou; conta progresso)
##  - "completable" (objetivo atingido; falta entregar pro NPC)
##  - "completed"   (entregue, reward dado)
##
## A missão é uma lista de etapas (`QuestDB.steps`); a atual sai de
## `objective(id)`. Quem cumpre cada tipo:
##  - "kill":    `EventBus.enemy_killed` com `target` (ou um de `also`).
##  - "collect": quantos `target` o jogador tem agora. Só como última etapa:
##               vender os itens volta a missão para active, e a entrega os
##               remove.
##  - "talk", "deliver", "choice": conversa (scripts/npcs/quest_talk.gd e as
##               páginas antigas com `talk_quest_target`).
##  - "visit", "use", "defend", "escort", "bounty", "boss", "decide":
##               scripts/world/quest_world.gd.
##  - "event":   algo que o jogador fez (`EVENT_TEXT`): dormir, viajar, abrir
##               baú ou mapa, travar a mira, equipar, usar poção ou habilidade,
##               gastar talento, comprar, vender, revistar um corpo. `detail`
##               exige um slot, habilidade, talento ou missão ("quest") certa. O que já está
##               feito (`_already`) vale na hora, em vez de prender a missão.
## `period` limita a etapa a um período do dia, `limit` dá um prazo em
## minutos do jogo e `if` faz a etapa existir só para uma decisão.
##
## Campos opcionais da quest:
##  - `requires`: quest_id (ou array de ids) que precisa estar "completed"
##    antes desta poder começar.
##  - `on_start.give_items`: [{item_id, count}] entregues ao aceitar (ex:
##    a carta que deve ser levada).
##  - `reward.items`: [{item_id, count}] além de `gold`/`xp`.
##
## Várias quests podem estar ativas ao mesmo tempo (ver get_active_ids).

enum Status { NOT_STARTED, ACTIVE, COMPLETABLE, COMPLETED }

signal restored
signal tracking_changed
## Algo que muda os destinos nos mapas: aceite, progresso, meta cumprida,
## entrega, missão em destaque ou save carregado. Emitido com o estado pronto.
signal markers_changed
## A etapa mudou (ou voltou ao começo): o mundo refaz pontos e lutas.
signal step_changed(quest_id: String)

const TRACKER_LIMIT := 3
var _tracked := ""

func is_retired_item(item_id: String) -> bool:
	var quest := String(ItemDB.get_item(item_id).get("quest_until", ""))
	return not quest.is_empty() and get_status(quest) == Status.COMPLETED

## Só a coleta exige missão ativa. Na entrega, os itens continuam na mochila.
func can_loot_item(item_id: String) -> bool:
	var quest := String(ItemDB.get_item(item_id).get("quest_until", ""))
	return quest.is_empty() or is_live(quest)

# quest_id -> { status, progress, step, done: [pontos usados], choice,
#               deadline: minuto do jogo (0 = sem prazo), failed: motivo }
var _state: Dictionary = {}
## Contratos entregues por cidade, e os do dia já aceitos.
var contracts_done: Dictionary = {}
var contracts_taken: Array = []

func _ready() -> void:
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.inventory_changed.connect(_refresh_collect_quests)
	EventBus.world_event.connect(_on_world_event)
	EventBus.chest_opened.connect(func(id: String, _items: Array) -> void: _on_world_event("chest", id))
	EventBus.loot_requested.connect(func(_corpse: Node) -> void: _on_world_event("loot"))
	EventBus.perk_purchased.connect(func(id: String, _rank: int) -> void: _on_world_event("learn", id))
	EventBus.equipment_changed.connect(func(slot: String, item_id: String) -> void:
		if not item_id.is_empty():
			_on_world_event("equip", slot))
	EventBus.quest_completed.connect(func(id: String) -> void: _on_world_event("quest", id))
	EventBus.spell_cast.connect(func(id: String, caster: Node) -> void:
		if caster and caster.is_in_group("player"):
			_on_world_event("cast", id))
	var timer := Timer.new()
	timer.timeout.connect(_check_deadlines)
	add_child(timer)
	timer.start(0.5)

func get_status(quest_id: String) -> int:
	return int(_state.get(quest_id, {}).get("status", Status.NOT_STARTED))

func get_status_string(quest_id: String) -> String:
	match get_status(quest_id):
		Status.ACTIVE: return "active"
		Status.COMPLETABLE: return "completable"
		Status.COMPLETED: return "completed"
		_: return "not_started"

func get_progress(quest_id: String) -> int:
	return int(_state.get(quest_id, {}).get("progress", 0))

func get_total(quest_id: String) -> int:
	return total_of(objective(quest_id))

static func total_of(step: Dictionary) -> int:
	match String(step.get("type", "")):
		"use": return int(step.get("count", step.points.size()))
		"defend": return step.waves.size()
		"deliver", "talk", "choice", "visit", "escort", "chase", "bounty", "boss", "decide": return 1
	return int(step.get("count", 1))

## Etapa atual (a última, depois de cumprida).
func objective(quest_id: String) -> Dictionary:
	var steps := QuestDB.steps(quest_id)
	return steps[clampi(step_index(quest_id), 0, steps.size() - 1)] if not steps.is_empty() else {}

func step_index(quest_id: String) -> int:
	return int(_state.get(quest_id, {}).get("step", 0))

func choice_of(quest_id: String) -> String:
	return String(_state.get(quest_id, {}).get("choice", ""))

func failure(quest_id: String) -> String:
	return String(_state.get(quest_id, {}).get("failed", ""))

func used_points(quest_id: String) -> Array:
	return _state.get(quest_id, {}).get("done", [])

## A etapa está valendo agora (ativa, sem falha)?
func is_live(quest_id: String) -> bool:
	return get_status(quest_id) == Status.ACTIVE and failure(quest_id).is_empty()

## Quem recebe a entrega.
func ender(quest_id: String) -> String:
	var q := QuestDB.get_quest(quest_id)
	return String(q.get("end_npc_id", q.get("giver_npc_id", "")))

static func period_ok(step: Dictionary) -> bool:
	var period := String(step.get("period", ""))
	return period.is_empty() or period == GameClock.period()

## Minutos do jogo até o prazo (-1 = sem prazo).
func time_left(quest_id: String) -> float:
	var deadline := float(_state.get(quest_id, {}).get("deadline", 0.0))
	return maxf(0.0, deadline - GameClock.minutes) if deadline > 0.0 and is_live(quest_id) else -1.0

## A missão escolhida no diário tem prioridade sobre as demais.
func get_active_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in _state.keys():
		var s: int = _state[id].get("status", Status.NOT_STARTED)
		if s == Status.ACTIVE or s == Status.COMPLETABLE:
			if id == _tracked:
				ids.push_front(String(id))
			else:
				ids.append(String(id))
	return ids

func track(quest_id: String) -> void:
	if quest_id != _tracked and get_status(quest_id) in [Status.ACTIVE, Status.COMPLETABLE]:
		_tracked = quest_id
		tracking_changed.emit()
		markers_changed.emit()

## Compat: primeira quest em andamento ("" se nenhuma).
func get_active_id() -> String:
	var ids := get_active_ids()
	return ids[0] if not ids.is_empty() else ""

## Pré-requisitos (`requires`) cumpridos? Aceita string ou array.
func requirements_met(quest_id: String) -> bool:
	var quest := QuestDB.get_quest(quest_id)
	if quest.has("bag_capacity"):
		var inv := _player_inventory()
		if not inv or inv.slots.size() < int(quest.bag_capacity):
			return false
	if quest.has("min_level"):
		var player := get_tree().get_first_node_in_group("player")
		var stats := player.get_node_or_null("Stats") as Stats if player else null
		if stats == null or stats.level < int(quest.min_level):
			return false
	if quest.has("when") and not Story.check(quest.when):
		return false
	var past: Dictionary = quest.get("requires_choice", {})
	if not past.is_empty() and choice_of(past.quest) != String(past.option):
		return false
	var req = quest.get("requires", null)
	if req == null:
		return true
	var reqs: Array = req if req is Array else [req]
	for r in reqs:
		if get_status(String(r)) != Status.COMPLETED:
			return false
	return true

## Quest pode ser oferecida agora? (not_started + requisitos cumpridos)
func is_available(quest_id: String) -> bool:
	return QuestDB.has_quest(quest_id) and get_status(quest_id) == Status.NOT_STARTED and requirements_met(quest_id)

## Inicia a quest. Retorna true se conseguiu (estava not_started e com
## requisitos cumpridos).
func start_quest(quest_id: String) -> bool:
	if not is_available(quest_id):
		return false
	_state[quest_id] = {"status": Status.ACTIVE, "progress": 0, "step": 0}
	var quest := QuestDB.get_quest(quest_id)
	for entry in quest.get("on_start", {}).get("give_items", []):
		_give_item(String(entry.get("item_id", "")), int(entry.get("count", 1)))
	EventBus.quest_started.emit(quest_id)
	_enter_step(quest_id, 0)
	EventBus.toast_requested.emit(Lang.t("Nova quest: %s") % quest.get("name", quest_id))
	markers_changed.emit()
	return true

## A etapa vale para este jogador? `if` traz o id de uma decisão da própria
## missão ou uma condição do Story (com ":", lista ou {"any"}).
func step_applies(quest_id: String, step: Dictionary) -> bool:
	var cond: Variant = step.get("if", "")
	if cond is String and not cond.contains(":"):
		return cond.is_empty() or cond == choice_of(quest_id)
	return Story.check(cond)

## Começa a etapa `index`, ou a próxima que valha para a decisão tomada.
func _enter_step(quest_id: String, index: int) -> void:
	var steps := QuestDB.steps(quest_id)
	var entry: Dictionary = _state[quest_id]
	while index < steps.size() and not step_applies(quest_id, steps[index]):
		index += 1
	if index >= steps.size():
		entry["status"] = Status.COMPLETABLE
		entry.erase("deadline")
		EventBus.quest_completable.emit(quest_id)
		step_changed.emit(quest_id)
		return
	var step: Dictionary = steps[index]
	entry["step"] = index
	entry["progress"] = 0
	entry["done"] = []
	entry.erase("failed")
	entry.erase("deadline")
	if step.has("limit"):
		entry["deadline"] = GameClock.minutes + float(step.limit)
	_reveal(step)
	EventBus.quest_progress.emit(quest_id, 0, total_of(step))
	# O jogador pode já ter os itens na mochila.
	if step.get("type") == "collect":
		_refresh_collect_quest(quest_id)
	step_changed.emit(quest_id)
	if step.get("type") == "event" and _already(step):
		_add_progress(quest_id, total_of(step))

## `reveal` da etapa: caminho (células) que alguém riscou no mapa do jogador.
func _reveal(step: Dictionary) -> void:
	var path: Array = step.get("reveal", [])
	for i in range(1, path.size()):
		var a := Vector2(path[i - 1][0], path[i - 1][1])
		var b := Vector2(path[i][0], path[i][1])
		for k in range(0, ceili(a.distance_to(b)) + 1, 4):
			MapFog.reveal(String(step.get("map", "overworld")), Vector2i(a.move_toward(b, k)), 6)

## O que a etapa `event` pede já é verdade (item vestido, talento comprado) ou
## não tem como acontecer (barra vazia, nenhuma poção de vida na mochila).
func _already(step: Dictionary) -> bool:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return false
	var detail := String(step.get("detail", ""))
	match String(step.event):
		"equip":
			var worn := player.get_node_or_null("Equipment") as Equipment
			if worn == null:
				return false
			return Equipment.SLOTS.any(func(s: String) -> bool: return not worn.get_item(s).is_empty()) if detail.is_empty() \
				else not worn.get_item(detail).is_empty()
		"learn":
			return PerkSystem.spent_points() > 0 if detail.is_empty() else PerkSystem.get_rank(detail) > 0
		"quest":
			return get_status(detail) == Status.COMPLETED
		"potion":
			# Quem gastou todas lutando já aprendeu, e não fica preso aqui.
			var bag := player.get_node_or_null("Inventory") as Inventory
			return bag != null and bag.quick_count(0) <= 0
		"cast":
			var caster := player.get_node_or_null("SpellCaster") as SpellCaster
			return caster != null and detail.is_empty() and range(SpellCaster.MAX_SLOTS).all(func(i: int) -> bool: return caster.get_spell_id(i).is_empty())
	return false

func _add_progress(quest_id: String, amount := 1) -> void:
	var entry: Dictionary = _state[quest_id]
	var total := get_total(quest_id)
	entry["progress"] = mini(int(entry["progress"]) + amount, total)
	EventBus.quest_progress.emit(quest_id, int(entry["progress"]), total)
	if int(entry["progress"]) >= total:
		_step_done(quest_id)
	markers_changed.emit()

func _step_done(quest_id: String) -> void:
	var before := step_index(quest_id)
	_enter_step(quest_id, before + 1)
	if get_status(quest_id) == Status.ACTIVE:
		EventBus.toast_requested.emit(describe_progress(quest_id))

## Fecha a etapa atual de uma vez (visita, escolta, caça única, conversa).
func finish_step(quest_id: String) -> bool:
	if not is_live(quest_id):
		return false
	_add_progress(quest_id, get_total(quest_id))
	return true

## Progresso parcial vindo do mundo (ondas da defesa). `value` é absoluto.
func set_progress(quest_id: String, value: int) -> void:
	if is_live(quest_id) and value != get_progress(quest_id):
		_state[quest_id]["progress"] = 0
		_add_progress(quest_id, value)

## Ponto `index` da etapa `use`. "" = valeu; senão o motivo da recusa.
func use_point(quest_id: String, index: int) -> String:
	var step := objective(quest_id)
	if not is_live(quest_id) or step.get("type") != "use":
		return Lang.t("Isso não serve agora.")
	var done: Array = _state[quest_id].get_or_add("done", [])
	if index in done:
		return Lang.t("Já está feito.")
	if not period_ok(step):
		return Lang.t("Só %s.") % PERIOD_WHEN[step.period]
	if step.get("ordered", false) and index != done.size():
		done.clear()
		_state[quest_id]["progress"] = 0
		EventBus.quest_progress.emit(quest_id, 0, get_total(quest_id))
		step_changed.emit(quest_id)
		markers_changed.emit()
		return String(step.get("wrong", Lang.t("Ordem errada. Tudo volta ao começo.")))
	done.append(index)
	_add_progress(quest_id)
	return ""

## Entrega itens ou ouro da etapa `deliver`.
func can_deliver(quest_id: String) -> bool:
	var step := objective(quest_id)
	var inv := _player_inventory()
	if inv == null or not is_live(quest_id):
		return false
	return inv.gold >= int(step.gold) if step.has("gold") else inv.has_item(String(step.item), int(step.get("count", 1)))

func deliver(quest_id: String) -> bool:
	if not can_deliver(quest_id):
		return false
	var step := objective(quest_id)
	var inv := _player_inventory()
	if step.has("gold"):
		inv.spend_gold(int(step.gold))
	else:
		inv.remove_item(String(step.item), int(step.get("count", 1)))
	return finish_step(quest_id)

func choose(quest_id: String, option: String) -> bool:
	if not is_live(quest_id) or objective(quest_id).get("type") not in ["choice", "decide"]:
		return false
	_state[quest_id]["choice"] = option
	return finish_step(quest_id)

func fail(quest_id: String, reason: String) -> void:
	if not is_live(quest_id):
		return
	_state[quest_id]["failed"] = reason
	_state[quest_id].erase("deadline")
	EventBus.toast_requested.emit("%s: %s" % [QuestDB.get_quest(quest_id).get("name", quest_id), reason])
	EventBus.quest_progress.emit(quest_id, 0, get_total(quest_id))
	step_changed.emit(quest_id)
	markers_changed.emit()

## Recomeça a etapa que falhou (ou a indicada em `retry`).
func retry(quest_id: String) -> bool:
	if failure(quest_id).is_empty():
		return false
	_enter_step(quest_id, int(objective(quest_id).get("retry", step_index(quest_id))))
	markers_changed.emit()
	return true

## Só contratos: as demais nunca se perdem.
func abandon(quest_id: String) -> bool:
	if not QuestDB.get_quest(quest_id).get("dynamic", false) or not _state.has(quest_id):
		return false
	_forget(quest_id)
	return true

func _forget(quest_id: String) -> void:
	_state.erase(quest_id)
	if _tracked == quest_id:
		_tracked = ""
	step_changed.emit(quest_id)
	tracking_changed.emit()
	markers_changed.emit()
	QuestDB.unregister(quest_id)

func _check_deadlines() -> void:
	for id in get_active_ids():
		if time_left(id) == 0.0:
			fail(id, String(objective(id).get("late", Lang.t("o prazo acabou"))))

func _on_world_event(event: String, detail := "") -> void:
	for id in get_active_ids():
		var step := objective(id)
		if is_live(id) and step.get("type") == "event" and step.event == event and period_ok(step) \
				and String(step.get("detail", detail)) == detail:  # sem `detail`, qualquer um vale
			_add_progress(id)

## Entrega a quest e aplica reward no player. Retorna true se entregou.
## Para `collect`, confere e remove os itens do inventário antes.
func complete_quest(quest_id: String) -> bool:
	if get_status(quest_id) != Status.COMPLETABLE:
		return false
	var obj := objective(quest_id)
	if String(obj.get("type", "")) == "collect":
		var inv := _player_inventory()
		var item_id := String(obj.get("target", ""))
		var total := int(obj.get("count", 1))
		if inv == null or not inv.has_item(item_id, total):
			# Itens sumiram entre o diálogo abrir e a entrega — volta pra active.
			_refresh_collect_quest(quest_id)
			return false
		# Marca COMPLETED antes de remover: remove_item emite
		# inventory_changed e o refresh de collect ignora quests completed.
		_state[quest_id]["status"] = Status.COMPLETED
		if is_retired_item(item_id):
			inv.bank.erase(item_id)
			total = inv.count_item(item_id)
		inv.remove_item(item_id, total)
	_state[quest_id]["status"] = Status.COMPLETED
	if _tracked == quest_id:
		_tracked = ""
	_apply_reward(quest_id)
	EventBus.quest_completed.emit(quest_id)
	var message := Lang.t("Quest concluída: %s") % QuestDB.get_quest(quest_id).get("name", quest_id)
	var faction := Reputation.faction_for_quest(quest_id)
	if not faction.is_empty():
		var level := Reputation.rank(faction)
		message += "\n%s · %s\n%s" % [
			Reputation.title(faction), Reputation.rank_name(faction, level), Reputation.promotion_text(faction, level)]
	EventBus.toast_requested.emit(message)
	if QuestDB.get_quest(quest_id).get("dynamic", false):
		var city := String(QuestDB.get_quest(quest_id).get("city", ""))
		contracts_done[city] = int(contracts_done.get(city, 0)) + 1
		_forget(quest_id)
	step_changed.emit(quest_id)
	markers_changed.emit()
	return true

## Objetivo `talk`: player falou com o NPC `npc_id`. Se `quest_id` vier
## vazio, avança todas as quests talk ativas com esse alvo. Retorna true se
## alguma avançou. Se o objetivo exige `item` e o player não tem, falha.
func talk_to(npc_id: String, quest_id: String = "") -> bool:
	var advanced := false
	for id in get_active_ids():
		if not quest_id.is_empty() and id != quest_id:
			continue
		if not is_live(id):
			continue
		var obj := objective(id)
		if String(obj.get("type", "")) != "talk" or String(obj.get("target", "")) != npc_id or not period_ok(obj):
			continue
		var item_id := String(obj.get("item", ""))
		if not item_id.is_empty():
			var inv := _player_inventory()
			if inv == null or not inv.remove_item(item_id, 1):
				var item_name := String(ItemDB.get_item(item_id).get("name", item_id))
				EventBus.toast_requested.emit(Lang.t("Você não tem: %s.") % item_name)
				continue
		advanced = finish_step(id) or advanced
	return advanced

static var PERIOD_WHEN := Lang.dict({"manha": "de manhã", "tarde": "à tarde", "noite": "à noite"})
static var EVENT_TEXT := Lang.dict({
	"sleep": "Durma numa cama", "travel": "Viaje de carroça ou barco", "chest": "Abra um baú",
	"map": "Abra o mapa ({key:world_map})", "lock": "Trave a mira num inimigo ({key:target_lock})",
	"loot": "Reviste um inimigo caído ({key:interact})", "equip": "Vista um equipamento ({key:toggle_inventory})",
	"potion": "Beba uma poção ({key:potion_1})", "cast": "Use uma habilidade da barra ({key:cast_1})",
	"learn": "Gaste um ponto de talento ({key:toggle_perks})", "buy": "Compre algo numa loja", "sell": "Venda algo numa loja",
	"quest": "Conclua outra missão",
})

## Texto curto do progresso para o rastreador e o diário.
func describe_progress(quest_id: String) -> String:
	if get_status(quest_id) == Status.COMPLETABLE:
		return Lang.t("Concluído — entregar!")
	if not failure(quest_id).is_empty():
		var q := QuestDB.get_quest(quest_id)
		return Lang.t("Falhou: %s. Fale com %s para tentar de novo.") % [failure(quest_id), String(q.get("return_to", Lang.t("quem pediu"))).get_slice(",", 0)]
	var step := objective(quest_id)
	var cur := get_progress(quest_id)
	var total := get_total(quest_id)
	var text := step_name(step)
	if step.get("type") == "deliver":
		var inv := _player_inventory()
		var need := int(step.get("gold", step.get("count", 1)))
		var have := 0
		if inv:
			have = inv.gold if step.has("gold") else inv.count_item(String(step.item))
		if need > 1 or have < need:
			text += ": %d / %d" % [mini(have, need), need]
	elif total > 1 or step.get("type") in ["kill", "collect"]:
		text += ": %d / %d" % [cur, total]
	if step.has("period"):
		text += " (%s)" % PERIOD_WHEN[step.period]
	var left := time_left(quest_id)
	if left >= 0.0:
		text += Lang.t(" · resta %s") % duration_text(left)
	return text

## O que a etapa pede, sem o progresso. `{key:ação}` vira o botão da ação.
func step_name(step: Dictionary) -> String:
	return InputHints.fill(String(step.get("text", _default_text(step))))

## Rótulo da decisão tomada ("" se não houve).
func choice_text(quest_id: String) -> String:
	for step: Dictionary in QuestDB.steps(quest_id):
		for option: Dictionary in step.get("options", []):
			if String(option.id) == choice_of(quest_id):
				return String(option.label)
	return ""

static func duration_text(minutes: float) -> String:
	var m := ceili(minutes)
	@warning_ignore("integer_division")
	return "%dh%02d" % [m / 60, m % 60] if m >= 60 else "%d min" % m

func _default_text(step: Dictionary) -> String:
	var target := String(step.get("target", ""))
	match String(step.get("type", "")):
		"kill": return String(MobDB.get_mob(target).get("name", target))
		"collect": return String(ItemDB.get_item(target).get("name", target))
		"talk", "choice": return Lang.t("Falar com %s") % step.get("target_name", target)
		"deliver":
			var what := "ouro" if step.has("gold") else String(ItemDB.get_item(String(step.item)).get("name", step.item))
			return Lang.t("Levar %s a %s") % [what, step.get("target_name", target)]
		"chase": return Lang.t("Alcançar %s") % step.get("name", Lang.t("o fugitivo"))
		"bounty", "boss": return Lang.t("Derrotar %s") % step.get("name", Lang.t("a criatura"))
		"event": return EVENT_TEXT.get(step.event, "")
	return ""

func _objective_type(quest_id: String) -> String:
	return String(objective(quest_id).get("type", ""))

func _apply_reward(quest_id: String) -> void:
	var reward := QuestDB.reward(quest_id, choice_of(quest_id))
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if reward.get("special_bag", false):
		_player_inventory().fit_special_bag()
	if reward.has("tool"):
		preload("res://scripts/world/tools.gd").give(reward.tool)
	if reward.has("gold"):
		_give_item("gold_coin", int(reward["gold"]))
	for entry in reward.get("items", []):
		_give_item(String(entry.get("item_id", "")), int(entry.get("count", 1)))
	if reward.has("xp"):
		var stats: Stats = player.get_node_or_null("Stats") as Stats
		if stats:
			stats.reward_xp(int(reward["xp"]))

## Dá item ao player. Se o inventário estiver cheio, o que sobrar cai no
## chão aos pés dele (melhor que perder item de quest).
func _give_item(item_id: String, count: int) -> void:
	if item_id.is_empty() or count <= 0:
		return
	var inv := _player_inventory()
	if inv == null:
		return
	var leftover := inv.add_item(item_id, count)
	if leftover > 0:
		var player := inv.get_parent() as Node2D
		var pickup := (load("res://scenes/world/item_pickup.tscn") as PackedScene).instantiate()
		pickup.item_id = item_id
		pickup.count = leftover
		pickup.position = player.global_position + Vector2(0, 20)
		player.get_parent().add_child.call_deferred(pickup)
		EventBus.toast_requested.emit(Lang.t("Inventário cheio — item deixado no chão."))

func _player_inventory() -> Inventory:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return null
	return player.get_node_or_null("Inventory") as Inventory

func _refresh_collect_quests() -> void:
	for quest_id in get_active_ids():
		if _objective_type(quest_id) == "deliver":
			EventBus.quest_progress.emit(quest_id, 0, 1)
		if _objective_type(quest_id) == "collect":
			_refresh_collect_quest(quest_id)

## Recalcula progresso de uma quest collect a partir do inventário. Só
## emite signals se algo mudou (inventário muda muito — ex: cada pickup).
func _refresh_collect_quest(quest_id: String) -> void:
	var entry: Dictionary = _state.get(quest_id, {})
	var status := int(entry.get("status", Status.NOT_STARTED))
	if status != Status.ACTIVE and status != Status.COMPLETABLE:
		return
	var inv := _player_inventory()
	if inv == null:
		return
	var obj := objective(quest_id)
	var total := int(obj.get("count", 1))
	var have := mini(inv.count_item(String(obj.get("target", ""))), total)
	var new_status := Status.COMPLETABLE if have >= total else Status.ACTIVE
	if have == int(entry["progress"]) and new_status == status:
		return
	entry["progress"] = have
	entry["status"] = new_status
	EventBus.quest_progress.emit(quest_id, have, total)
	if new_status == Status.COMPLETABLE and status != Status.COMPLETABLE:
		entry.erase("deadline")
		EventBus.quest_completable.emit(quest_id)
	markers_changed.emit()

func serialize() -> Dictionary:
	var packed: Dictionary = {}
	for quest_id: String in _state:
		packed[quest_id] = _state[quest_id].duplicate(true)
		var quest := QuestDB.get_quest(quest_id)
		if quest.get("dynamic", false):
			packed[quest_id]["def"] = quest
	return {"quests": packed, "tracked": _tracked, "contracts_done": contracts_done.duplicate(), "contracts_taken": contracts_taken.duplicate()}

func deserialize(data: Dictionary) -> void:
	for quest_id: String in _state:
		QuestDB.unregister(quest_id)
	_state.clear()
	_tracked = String(data.get("tracked", ""))
	contracts_done = {}
	for city: String in data.get("contracts_done", {}):
		contracts_done[city] = int(data.contracts_done[city])
	contracts_taken = data.get("contracts_taken", []).duplicate()
	for quest_id: String in data.get("quests", {}):
		var entry: Dictionary = data["quests"][quest_id]
		if entry.has("def"):
			QuestDB.register(quest_id, Contracts.refresh(quest_id, entry.def))
		if not QuestDB.has_quest(quest_id):
			continue
		var state := {
			"status": int(entry.get("status", Status.NOT_STARTED)),
			"progress": int(entry.get("progress", 0)),
			"step": clampi(int(entry.get("step", 0)), 0, QuestDB.steps(quest_id).size() - 1),
			"done": entry.get("done", []).map(func(i: float) -> int: return int(i)),
		}
		for key in ["choice", "failed", "deadline"]:
			if entry.has(key):
				state[key] = entry[key]
		_state[quest_id] = state
		# A luta e a escolta recomeçam: os inimigos não vão no save.
		if state.status == Status.ACTIVE and _objective_type(quest_id) in ["defend", "escort"]:
			state.progress = 0
	# Saves antigos podem ter sobras de itens exclusivos de uma missão.
	var inv := _player_inventory()
	if inv:
		# Antes, era possível pegar ervas sem conhecer a Curandeira.
		if get_status("herbal_remedy") == Status.NOT_STARTED and inv.has_item("healing_herb"):
			inv.deposit("healing_herb", inv.count_item("healing_herb"))
		for item_id: String in inv.bank.keys():
			if is_retired_item(item_id):
				inv.bank.erase(item_id)
		for slot: Dictionary in inv.slots:
			var id := String(slot.get("item_id", ""))
			if ItemDB.has_item(id) and is_retired_item(id):
				inv.remove_item(id, inv.count_item(id))
	restored.emit()
	# Re-emite signals pra HUD reconfigurar o tracker e diálogos
	# verificarem `condition` corretamente.
	for quest_id in _state.keys():
		var s: int = _state[quest_id]["status"]
		if s == Status.ACTIVE or s == Status.COMPLETABLE:
			EventBus.quest_started.emit(quest_id)
			EventBus.quest_progress.emit(quest_id, int(_state[quest_id]["progress"]), get_total(quest_id))
			if s == Status.COMPLETABLE:
				EventBus.quest_completable.emit(quest_id)
	# Collect depende do inventário (já restaurado pelo player antes).
	_refresh_collect_quests()
	markers_changed.emit()

func _on_enemy_killed(enemy: Node, _xp_reward: int) -> void:
	if not is_instance_valid(enemy):
		return
	var enemy_id := ""
	if "enemy_id" in enemy:
		enemy_id = String(enemy.enemy_id)
	if enemy_id.is_empty():
		return
	for quest_id in get_active_ids():
		var step := objective(quest_id)
		if step.get("type") != "kill" or not is_live(quest_id) or not period_ok(step):
			continue
		if step.get("target") == enemy_id or enemy_id in step.get("also", []):
			_add_progress(quest_id)
