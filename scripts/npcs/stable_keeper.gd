extends RefCounted
## Página do tratador de um haras (`page` em data/dialogues/haras.json).
## A compra e a troca de montaria ficam no StablePanel.

static func page(npc: Node) -> Dictionary:
	var data := DialogueDB.get_dialogue(npc.dialogue_id)
	var lines: Array = data.get("greet", []).duplicate()
	if Mounts.owned.is_empty():
		lines.append(Lang.t("O que você comprar aqui pode ser equipado em qualquer haras do mundo."))
	else:
		lines.append(Lang.t("Sua montaria agora é %s. Você tem %d.") % [Mounts.mount_name(Mounts.active), Mounts.owned.size()])
	return {"lines": lines, "choices": [
		{"label": Lang.t("Ver as montarias"), "action": "page", "arg": "open"},
		{"label": Lang.t("Até logo."), "action": "close"},
	]}

## false = fecha o diálogo. O painel só abre depois: enquanto a conversa
## segura a pausa, nenhum outro painel pode abrir.
static func choose(npc: Node, _arg: Variant) -> bool:
	EventBus.stable_requested.emit.call_deferred(String(npc.npc_id).trim_prefix("stable_"))
	return false
