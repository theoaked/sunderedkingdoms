class_name AutoSave
extends Timer
## Save automático a cada 5 minutos de jogo. Filho do Main: a pausa também para
## a contagem. Em combate, espera a luta acabar (no máximo LONGEST_WAIT).

const EVERY := 300.0
const RETRY := 3.0
const LONGEST_WAIT := 120.0

## Nos testes por script fica desligado; quem quer, liga.
static var enabled := not "--script" in OS.get_cmdline_args()
var _waited := 0.0

func _ready() -> void:
	name = "AutoSave"
	one_shot = true
	timeout.connect(_due)
	EventBus.game_loaded.connect(_restart)
	_restart()

func _restart() -> void:
	_waited = 0.0
	start(EVERY)

func _due() -> void:
	if not enabled:
		_restart()
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.stats.is_dead or WorldManager.is_changing() \
			or (player.triggers.in_combat() and _waited < LONGEST_WAIT):
		_waited += RETRY
		start(RETRY)
		return
	if SaveSystem.autosave():
		EventBus.toast_requested.emit(Lang.t("Jogo salvo automaticamente."))
	elif SaveSystem.active_slot == 0 and SaveSystem.free_slot() == 0:
		EventBus.toast_requested.emit(Lang.t("Sem espaço para o save automático. Apague um personagem em Carregar."))
	else:
		EventBus.toast_requested.emit(Lang.t("Não foi possível salvar o jogo."))
	_restart()
