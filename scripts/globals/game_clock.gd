extends Node
## Relógio do jogo: hora do dia, períodos (manhã, tarde, noite), saltos de
## tempo (viagem, sono) e o bônus de descanso.
##
## 1 segundo de partida = 1 minuto do jogo, então o dia dura 24 minutos. O
## relógio para com o jogo pausado, igual a `WorldManager.play_time`, e por
## isso um salto de N minutos adianta os renascimentos em N segundos.
##
## A luz do mundo fica em scripts/world/day_light.gd; o indicador, no HUD.

signal period_changed(period: String)
signal time_skipped(hours: float)
signal rested_changed

const DAY := 1440.0
const START := 8.0 * 60.0
## Hora em que cada período começa.
const PERIODS := {"manha": 5, "tarde": 12, "noite": 18}
static var PERIOD_NAMES := Lang.dict({"manha": "Manhã", "tarde": "Tarde", "noite": "Noite"})
const WAKE_HOUR := 6
const NAP_HOURS := 8.0
const REST_HOURS := 24.0
const REST_XP := 0.10
## Impede dormir em sequência só para adiantar renascimentos.
const AWAKE_HOURS := 12.0

## Minutos do jogo desde a meia-noite do dia 1.
var minutes := START
## Momento (em `minutes`) em que o descanso acaba e em que se dormiu.
var rested_until := 0.0
var last_sleep := -DAY

var _period := "manha"

func _process(delta: float) -> void:
	_set_minutes(minutes + delta)

func day() -> int:
	return int(minutes / DAY) + 1

## Hora do dia com fração (13.5 = 13:30).
func hour() -> float:
	return fposmod(minutes, DAY) / 60.0

func period() -> String:
	var h := hour()
	if h < PERIODS.manha or h >= PERIODS.noite:
		return "noite"
	return "tarde" if h >= PERIODS.tarde else "manha"

func period_name() -> String:
	return PERIOD_NAMES[period()]

func clock_text() -> String:
	var m := int(fposmod(minutes, DAY))
	return "%02d:%02d" % [m / 60, m % 60]

## Adianta o relógio e tudo que espera por ele (inimigos, itens do mapa).
func advance(hours: float) -> void:
	if hours <= 0.0:
		return
	WorldManager.skip_time(hours * 60.0)
	_set_minutes(minutes + hours * 60.0)
	time_skipped.emit(hours)

## Horas até acordar: 06:00 para quem deita à noite, 8 h de dia.
func sleep_hours() -> float:
	return fposmod(WAKE_HOUR - hour(), 24.0) if period() == "noite" else NAP_HOURS

func can_sleep() -> bool:
	return minutes - last_sleep >= AWAKE_HOURS * 60.0

## Dorme e acorda descansado. Quem chama confere a cama e recupera as barras.
func sleep() -> void:
	advance(sleep_hours())
	last_sleep = minutes
	rested_until = minutes + REST_HOURS * 60.0
	rested_changed.emit()
	EventBus.world_event.emit("sleep")

func rested_left() -> float:
	return maxf(0.0, rested_until - minutes)

func is_rested() -> bool:
	return rested_left() > 0.0

func xp_bonus() -> float:
	return REST_XP if is_rested() else 0.0

## Troca de hora direta (testes e capturas), sem adiantar o mundo.
func set_hour(value: float) -> void:
	_set_minutes(floorf(minutes / DAY) * DAY + value * 60.0)

func serialize() -> Dictionary:
	return {"minutes": minutes, "rested_until": rested_until, "last_sleep": last_sleep}

func deserialize(data: Dictionary) -> void:
	rested_until = float(data.get("rested_until", 0.0))
	last_sleep = float(data.get("last_sleep", -DAY))
	_set_minutes(maxf(0.0, float(data.get("minutes", START))))
	rested_changed.emit()

func reset() -> void:
	deserialize({})

func _set_minutes(value: float) -> void:
	var was_rested := is_rested()
	minutes = value
	if was_rested and not is_rested():
		rested_changed.emit()
	if period() != _period:
		_period = period()
		period_changed.emit(_period)
