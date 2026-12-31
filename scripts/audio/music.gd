extends Node
## Música por intensidade: a faixa do lugar, a de combate e a de chefe, com
## passagem suave entre elas (tools/build_music.py compõe as nove).
##
## A luta começa quando uma criatura ataca por perto e só acaba depois de CALM s
## sem nenhuma: a música não pisca a cada inimigo. A faixa do lugar volta de onde
## parou e, depois de LOOPS voltas, cala por REST s: silêncio também é ritmo.

const DIR := "res://assets/audio/music/%s.ogg"
const NEAR := 460.0
const BOSS_NEAR := 820.0
const CALM := 5.0
const LOOPS := 2
const REST := 40.0
## Segundos para entrar e para sair, por tipo.
const FADE := {"place": [4.0, 1.4], "combat": [0.9, 3.5], "boss": [0.5, 4.0]}
const PLACES := {"forest": "forest", "plains": "plains", "desert": "desert", "snow": "snow", "crater": "crater", "abyss": "crater",
	"village": "city", "harbor": "city"}
const TICK := 0.25

var bus := &"Música"
var place := ""
## "" (fora do jogo), "place", "combat" ou "boss".
var mood := ""
var _voices := {}
var _calm := 0.0
var _wait := 0.0
var _rest := 0.0
var _duck := 1.0

func track_of(landscape: String) -> String:
	return "" if landscape.is_empty() else String(PLACES.get(landscape, "dungeon"))

## Troca a faixa do lugar (GameAudio chama a cada mudança de região).
func enter(landscape: String) -> void:
	var next := track_of(landscape)
	if next != place:
		place = next
		_rest = 0.0

func stop_all() -> void:
	for v: AudioStreamPlayer in _voices.values():
		v.stop()
		v.queue_free()
	_voices.clear()
	mood = ""

func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = TICK
		_listen()
	_duck = move_toward(_duck, 0.45 if get_tree().paused else 1.0, delta * 1.6)
	_rest = maxf(0.0, _rest - delta)
	var wanted := wanted_track()
	if not wanted.is_empty() and not _voices.has(wanted):
		_start(wanted)
	for id: String in _voices.keys():
		_mix(id, id == wanted, delta)

## A faixa que deve soar agora ("" = silêncio).
func wanted_track() -> String:
	match mood:
		"boss", "combat": return mood
		"place": return "" if _rest > 0.0 else place
	return ""

func _kind(id: String) -> String:
	return id if id in ["combat", "boss"] else "place"

func _start(id: String) -> void:
	if not ResourceLoader.exists(DIR % id):
		return
	var stream := load(DIR % id) as AudioStreamOggVorbis
	stream.loop = true
	var v := AudioStreamPlayer.new()
	v.stream = stream
	v.bus = bus
	v.volume_linear = 0.0
	v.set_meta("gain", 0.0)
	v.set_meta("age", 0.0)
	add_child(v)
	_voices[id] = v
	v.play()

func _mix(id: String, on: bool, delta: float) -> void:
	var v: AudioStreamPlayer = _voices[id]
	var fade: Array = FADE[_kind(id)]
	var gain: float = move_toward(v.get_meta("gain"), 1.0 if on else 0.0, delta / float(fade[0 if on else 1]))
	v.set_meta("gain", gain)
	# Curva de potência igual: a troca não afunda no meio.
	v.volume_linear = sin(gain * PI / 2.0) * _duck
	v.stream_paused = gain <= 0.0
	if on and _kind(id) == "place":
		var age: float = v.get_meta("age") + delta
		v.set_meta("age", age)
		if age >= v.stream.get_length() * LOOPS:
			v.set_meta("age", 0.0)
			_rest = REST
	elif gain <= 0.0 and id != place:
		# A do lugar fica parada, para voltar de onde estava.
		_voices.erase(id)
		v.queue_free()

## Quem está lutando com o jogador agora?
func _listen() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not player.is_inside_tree():
		mood = ""
		return
	if get_tree().paused:
		return
	var now := "place"
	if not player.stats.is_dead:
		for e: Node2D in get_tree().get_nodes_in_group("enemy"):
			if not e.get("_engaged") or e.get("_dying"):
				continue
			var gap := e.global_position.distance_to(player.global_position)
			if e.get("rank") == "boss" and gap <= BOSS_NEAR:
				now = "boss"
				break
			if gap <= NEAR:
				now = "combat"
	_calm = 0.0 if now != "place" else _calm + TICK
	if now != "place":
		# Uma criatura perto do chefe não tira a música dele.
		if not (mood == "boss" and now == "combat" and _calm < CALM):
			mood = now
	elif mood == "" or _calm >= CALM or player.stats.is_dead:
		mood = "place"
