extends Node
## Registro de luta, só no modo de teste: uma linha por combate em
## `lutas.csv`, ao lado do save. Serve para comparar o jogo antes e depois de
## uma mudança. Não sai do computador. Filho do player.
##
## O combate começa e acaba com o do ItemTriggers (6 s sem dar nem levar golpe).

const FILE := "lutas.csv"
const COLUMNS: Array[String] = ["quando", "mapa", "nivel", "inimigos", "segundos", "abates", "ataques_basicos",
	"habilidades", "pocoes", "golpes_levados", "pesados_levados", "vida_perdida", "golpes_evitados",
	"esquivas", "perfeitas", "vida_final_pct", "resultado", "ataque"]

var path := SaveLocation.current().get_base_dir().path_join(FILE)
## Linhas desta sessão, para os testes.
var rows: Array[Dictionary] = []
var _player: Node2D
var _stats: Stats
var _fight: Dictionary = {}
var _clock := 0.0
var _last_cd := 0.0

func _ready() -> void:
	name = "FightLog"
	_player = get_parent()
	_stats = _player.get_node("Stats")
	_stats.hit_taken.connect(_on_hit)
	_stats.died.connect(_close.bind("caiu"))
	_player.dodge.dodged.connect(func(perfect: bool) -> void:
		_add("esquivas")
		if perfect:
			_add("perfeitas"))
	EventBus.enemy_swung.connect(_on_swing)
	EventBus.enemy_killed.connect(func(enemy: Node, _xp: int) -> void:
		_meet(enemy)
		_add("abates"))
	EventBus.spell_cast.connect(_on_cast)
	EventBus.potion_drunk.connect(func(_id: String) -> void: _add("pocoes"))

## Sair do personagem no meio da luta também registra.
func _exit_tree() -> void:
	_close("venceu" if _fight.get("abates", 0) > 0 else "saiu")

func _physics_process(delta: float) -> void:
	_clock += delta
	# O golpe corpo a corpo não passa pelo `spell_cast`: a recarga denuncia.
	if _player._attack_cd > _last_cd:
		_add("ataques_basicos")
	_last_cd = _player._attack_cd
	if not _fight.is_empty() and not _player.triggers.in_combat() and _clock - _fight.last > 1.0:
		_close("venceu" if _fight.abates > 0 else "saiu")

## Só conta o que acontece em combate; golpe no ar não abre luta.
func _add(key: String, amount := 1) -> void:
	if _open():
		_fight[key] += amount

func _open() -> bool:
	if _fight.is_empty():
		if not _player.triggers.in_combat():
			return false
		_fight = {"start": _clock, "last": _clock, "foes": {}, "skills": {}}
		for key in ["abates", "ataques_basicos", "pocoes", "golpes_levados", "pesados_levados", "vida_perdida", "golpes_evitados", "esquivas", "perfeitas"]:
			_fight[key] = 0
	_fight.last = _clock
	return true

func _meet(enemy: Node) -> void:
	if _open() and is_instance_valid(enemy) and enemy.get("enemy_id") != null:
		_fight.foes[String(enemy.enemy_id)] = true

func _on_hit(info: Dictionary) -> void:
	if info.source == null:
		return
	_meet(info.source)
	_add("golpes_levados")
	_add("vida_perdida", int(info.lost))

func _on_swing(enemy: Node, heavy: bool, hit: bool) -> void:
	if enemy.global_position.distance_to(_player.global_position) > 5 * Grid.TILE:
		return
	_meet(enemy)
	if not hit:
		_add("golpes_evitados")
	elif heavy:
		_add("pesados_levados")

func _on_cast(id: String, caster: Node) -> void:
	if caster != _player:
		return
	if id == _player.spell_caster.get_primary():
		_add("ataques_basicos")
	elif _open():
		_fight.skills[id] = int(_fight.skills.get(id, 0)) + 1

func _close(result: String) -> void:
	if _fight.is_empty():
		return
	var f := _fight
	_fight = {}
	var row := {"quando": Time.get_datetime_string_from_system(false, true), "mapa": WorldManager.current_map_id,
		"nivel": _stats.level, "inimigos": " ".join(f.foes.keys()), "segundos": snappedf(f.last - f.start, 0.1),
		"habilidades": " ".join(f.skills.keys().map(func(id: String) -> String: return "%s:%d" % [id, f.skills[id]])),
		"vida_final_pct": roundi(100.0 * _stats.hp / maxi(1, _stats.max_hp)), "resultado": result, "ataque": _player.spell_caster.get_primary()}
	for key in COLUMNS:
		if not row.has(key):
			row[key] = f[key]
	rows.append(row)
	_write(row)

func _write(row: Dictionary) -> void:
	var fresh := not FileAccess.file_exists(path)
	if not fresh:
		_update_header()
	var file := FileAccess.open(path, FileAccess.WRITE if fresh else FileAccess.READ_WRITE)
	if file == null:
		return
	if fresh:
		file.store_csv_line(COLUMNS, ";")
	file.seek_end()
	file.store_csv_line(COLUMNS.map(func(key: String) -> String: return str(row[key])), ";")

## Coluna nova entra no fim: só a primeira linha do arquivo antigo muda.
func _update_header() -> void:
	var lines := FileAccess.get_file_as_string(path).split("\n")
	var header := ";".join(COLUMNS)
	if lines[0].strip_edges() != header:
		lines[0] = header
		FileAccess.open(path, FileAccess.WRITE).store_string("\n".join(lines))
