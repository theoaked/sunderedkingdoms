class_name QuestTalk
extends RefCounted
## Conversas das missões por etapas (data/quests/*.json). O DialoguePanel
## pede `add_choices` para a página inicial de qualquer NPC e, ao escolher uma
## missão, mostra `page`. Nenhum NPC precisa de diálogo próprio para isso.
##
## Página = {lines, choices}. As escolhas daqui usam `action: "quest"` com
## `do` (o que fazer) e `quest_id`.

static var LEAVE := Lang.dict({"label": "Até logo.", "action": "close"})

## Soma à conversa do NPC tudo que ele tem a tratar com o jogador.
static func add_choices(npc_id: String, data: Dictionary) -> Dictionary:
	# Entregas e etapas vêm antes; ofertas e contratos, depois do assunto que
	# a página já traz e antes da despedida.
	var first: Array = []
	var later: Array = []
	for entry: Dictionary in topics(npc_id):
		var name := String(QuestDB.get_quest(entry.quest_id).get("name", ""))
		var label: String = {
			"done": Lang.t("Concluir: %s"), "step": "%s", "retry": Lang.t("Tentar de novo: %s"),
			"offer": Lang.t("Missão: %s"), "about": Lang.t("Sobre: %s"),
		}[entry.do] % name
		if entry.do == "step":
			label = String(QuestLog.objective(entry.quest_id).get("ask", name))
		var group := later if entry.do in ["offer", "about"] else first
		group.append({"label": label, "action": "quest", "do": entry.do, "quest_id": entry.quest_id})
	if npc_id.begins_with(Contracts.GIVER):
		later.append({"label": Contracts.menu_label(npc_id), "action": "quest", "do": "contracts", "quest_id": ""})
	if first.is_empty() and later.is_empty():
		return data
	data = data.duplicate()
	var own: Array = data.get("choices", [])
	var cut := maxi(0, own.size() - 1)
	data["choices"] = first + own.slice(0, cut) + later + own.slice(cut)
	return data

## Assuntos em ordem: entregar, etapa atual, falha, oferta e lembrete.
static func topics(npc_id: String) -> Array:
	var out: Array = []
	var about: Array = []
	for id in QuestLog.get_active_ids():
		var giver := String(QuestDB.get_quest(id).get("giver_npc_id", ""))
		var step := QuestLog.objective(id)
		if QuestLog.get_status(id) == QuestLog.Status.COMPLETABLE:
			if QuestLog.ender(id) == npc_id and QuestDB.is_scripted(id):
				out.push_front({"do": "done", "quest_id": id})
		elif not QuestLog.failure(id).is_empty():
			if giver == npc_id:
				out.append({"do": "retry", "quest_id": id})
		elif step.get("type") in ["talk", "deliver", "choice"] and step.get("target") == npc_id and step.has("lines"):
			if QuestLog.period_ok(step):
				out.append({"do": "step", "quest_id": id})
		elif giver == npc_id and QuestDB.is_scripted(id):
			about.append({"do": "about", "quest_id": id})
	for id: String in QuestDB.given_by(npc_id):
		if QuestDB.is_scripted(id) and QuestLog.is_available(id):
			out.append({"do": "offer", "quest_id": id})
	return out + about

static func page(what: String, quest_id: String, npc_id: String) -> Dictionary:
	if what == "contracts":
		return Contracts.board(npc_id)
	var q := QuestDB.get_quest(quest_id)
	var step := QuestLog.objective(quest_id)
	var task := "[b]%s[/b]\n%s" % [q.name, q.description]
	var back := {"label": Lang.t("Voltar."), "action": "quest", "do": "root", "quest_id": ""}
	match what:
		"offer":
			return {"lines": q.offer + [task, Lang.t("Recompensa: ") + QuestDB.reward_text(quest_id)], "choices": [
				{"label": Lang.t("Aceito."), "action": "quest", "do": "accept", "quest_id": quest_id},
				{"label": Lang.t("Agora não."), "action": "quest", "do": "root", "quest_id": ""}]}
		"done":
			return {"lines": q.get("done", [Lang.t("Obrigado pela ajuda.")]) + [Lang.t("Recompensa: ") + QuestDB.reward_text(quest_id, QuestLog.choice_of(quest_id))],
				"choices": [{"label": Lang.t("Receber a recompensa."), "action": "quest", "do": "finish", "quest_id": quest_id}]}
		"retry":
			return {"lines": q.get("again", [Lang.t("Não deu certo desta vez. Quer tentar de novo?")]) + [task], "choices": [
				{"label": Lang.t("Vou tentar de novo."), "action": "quest", "do": "restart", "quest_id": quest_id}, back]}
		"about":
			return {"lines": [task, QuestLog.describe_progress(quest_id)], "choices": [back]}
		"step":
			match String(step.type):
				"choice":
					var options: Array = []
					for o: Dictionary in step.options:
						options.append({"label": o.label, "action": "quest", "do": "choose", "quest_id": quest_id, "option": o.id})
					options.append({"label": Lang.t("Preciso pensar."), "action": "quest", "do": "root", "quest_id": ""})
					return {"lines": step.lines, "choices": options}
				"deliver":
					if not QuestLog.can_deliver(quest_id):
						return {"lines": step.get("missing", [Lang.t("Volte quando tiver tudo.")]) + [QuestLog.describe_progress(quest_id)], "choices": [back]}
					var what_text := Lang.t("%d de ouro") % int(step.gold) if step.has("gold") \
						else "%d× %s" % [int(step.get("count", 1)), ItemDB.get_item(String(step.item)).name]
					return {"lines": step.lines, "choices": [
						{"label": Lang.t("Entregar %s.") % what_text, "action": "quest", "do": "deliver", "quest_id": quest_id}, back]}
				_:
					return {"lines": step.lines, "choices": [
						{"label": step.get("reply", Lang.t("Entendido.")), "action": "quest", "do": "talk", "quest_id": quest_id}]}
	return {}

## Executa a escolha e devolve a próxima página ({} fecha; {"root": true}
## volta para a conversa inicial do NPC).
static func act(choice: Dictionary, npc_id: String) -> Dictionary:
	var id := String(choice.quest_id)
	match String(choice.do):
		"root":
			return {"root": true}
		"accept":
			if not QuestLog.start_quest(id):
				return {}
			return _next(id, npc_id)
		"restart":
			QuestLog.retry(id)
			return _next(id, npc_id)
		"talk":
			var step := QuestLog.objective(id)
			if String(step.get("item", "")).is_empty():
				QuestLog.finish_step(id)
			elif not QuestLog.talk_to(npc_id, id):
				return {}
			return _next(id, npc_id)
		"deliver":
			return _next(id, npc_id) if QuestLog.deliver(id) else {}
		"choose":
			var reply: Array = []
			for o: Dictionary in QuestLog.objective(id).get("options", []):
				if o.id == choice.option:
					reply = o.get("reply", [])
			if not QuestLog.choose(id, choice.option):
				return {}
			var next := _next(id, npc_id)
			if reply.is_empty() or next.has("lines"):
				if next.has("lines"):
					next["lines"] = reply + next.lines
				return next
			return {"lines": reply, "choices": [LEAVE]}
		"finish":
			if not QuestLog.complete_quest(id):
				return {}
			# Quem ainda tem algo a pedir continua a conversa.
			return {"root": true} if topics(npc_id).any(func(e: Dictionary) -> bool: return e.do != "about") else {}
		"contract":
			return page("contracts", "", npc_id) if Contracts.accept(npc_id, id) else {}
		"contract_info":
			return Contracts.info(npc_id, id)
	return page(String(choice.do), id, npc_id)

## A missão continua com este mesmo NPC, ou espera outra que ele oferece?
## Então a conversa segue direto.
static func _next(id: String, npc_id: String) -> Dictionary:
	for entry: Dictionary in topics(npc_id):
		if entry.quest_id == id and entry.do in ["step", "done"]:
			return page(entry.do, id, npc_id)
	var step := QuestLog.objective(id)
	if step.get("event") == "quest" and QuestLog.is_live(id) and QuestLog.is_available(step.detail) \
			and QuestDB.get_quest(step.detail).giver_npc_id == npc_id:
		return page("offer", step.detail, npc_id)
	return {}
