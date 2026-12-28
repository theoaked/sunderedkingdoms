extends RefCounted
## A pergunta diária da Batedora Bea: o que o cozinheiro queimou ontem. A
## resposta muda com o dia e está na lousa ao lado da estalagem do Bastião
## (crônica bastiao_lousa). Página por código, ver dialogue_panel.gd.

static var WEEK := Lang.list(["domingo", "segunda", "terça", "quarta", "quinta", "sexta", "sábado"])
static var BURNT := Lang.list(["O arroz.", "Nada, milagre.", "O feijão.", "As cebolas.", "As maçãs.", "A sopa.", "A panela."])
static var LEAVE := Lang.dict({"label": "Até logo.", "action": "close"})

## Dia da última resposta e se foi certa (some ao fechar o jogo).
static var _day := -1
static var _right := false

static func page(_npc: Node) -> Dictionary:
	var today := GameClock.day()
	if _day == today:
		var said := Lang.t("É você mesmo. Passe. E leve casaco, que a trilha de baixo está úmida.") if _right \
			else Lang.t("Errou. Não quer dizer que não seja você, só que não vou lhe dar as costas hoje. A lousa fica ao lado da estalagem do Bastião.")
		return {"lines": [said], "choices": [LEAVE]}
	var lines: Array = []
	if Story.check("done:final_guilda_bastiao"):
		lines.append(Lang.t("O seu nome está ao lado do meu na escala. A trilha, você escolhe. Mas a pergunta continua valendo."))
	else:
		lines.append(Lang.t("Voltaram os cinco da patrulha, e agora confiro cada voz. Não leve a mal: um peixe já desejou bom dia à Nell com a voz do marido."))
	lines.append(Lang.t("Hoje é %s. O que o cozinheiro queimou ontem?") % WEEK[today % 7])
	var choices: Array = []
	for k: int in [0, 2, 5]:
		var i := (today + 6 + k) % 7
		choices.append({"label": BURNT[i], "action": "page", "arg": i})
	# A certa não fica sempre no mesmo lugar.
	for n in today % 3:
		choices.push_back(choices.pop_front())
	choices.append(LEAVE)
	return {"lines": lines, "choices": choices}

static func choose(_npc: Node, arg: Variant) -> bool:
	_day = GameClock.day()
	_right = int(arg) == (_day + 6) % 7
	return true
