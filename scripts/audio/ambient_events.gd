extends AudioStreamPlayer
## Eventos avulsos por ambiente. Repetições na lista dão peso sem repetir
## a mesma fonte duas vezes seguidas.
const PROFILES := {
	"village_forest": "crowd timber crowd horse forge timber",
	"village_plains": "horse forge crowd horse crowd forge",
	"village_desert": "crowd forge crowd horse crowd timber",
	"village_snow": "timber forge horse timber forge crowd",
	"harbor": "timber crowd timber forge crowd chains",
	"cave": "drops bats drops groan fracture",
	"roots": "timber drops bats drops groan",
	"mine": "fracture chains drops bats timber",
	"crypt": "chains groan drops bats groan",
	"fort": "chains timber bats fracture",
	"lighthouse": "timber drops chains groan",
	"tomb": "groan fracture bats chains groan",
	"nest": "bats fracture bats groan",
	"glacier": "fracture drops fracture groan",
	"abyss": "groan chains fracture groan bats",
}

var _rng := RandomNumberGenerator.new()
var _choices := PackedStringArray()
var _profile := ""
var _last := ""
var _delay := 0.0
var _gain := 0.0
var _leaving := false

func configure(id: String, biome: String) -> void:
	var key := "village_" + biome if id == "village" else id
	if _profile == key:
		return
	_profile = key
	_choices = String(PROFILES.get(key, "")).split(" ", false)
	_leaving = playing
	_delay = _rng.randf_range(1.2, 3.2)
	_last = ""

func advance(delta: float, fade: float, paused: bool) -> void:
	if playing:
		if _leaving:
			_gain = move_toward(_gain, 0, delta * .7)
			if _gain <= 0:
				stop()
				return
		volume_linear = _gain * fade
		return
	if paused or _choices.is_empty():
		return
	_delay -= delta
	if _delay > 0:
		return
	var town := _profile.begins_with("village_") or _profile == "harbor"
	var night := town and GameClock.period() == "noite"
	var pool := _choices.duplicate()
	for i in range(pool.size() - 1, -1, -1):
		if pool[i] == _last or (night and pool[i] == "forge"):
			pool.remove_at(i)
	_last = pool[_rng.randi_range(0, pool.size() - 1)]
	stream = load("res://assets/audio/events/%s_%d.ogg" % [_last, _rng.randi_range(0, 1)])
	pitch_scale = _rng.randf_range(.91, 1.07)
	if _profile in ["abyss", "tomb"]:
		pitch_scale *= .82
	_gain = _rng.randf_range(.17, .25) * (.52 if night else 1.0)
	volume_linear = _gain * fade
	_leaving = false
	play()
	_delay = _rng.randf_range(2.0, 5.5) if town else _rng.randf_range(3.0, 8.0)
	if night:
		_delay *= 2.2
