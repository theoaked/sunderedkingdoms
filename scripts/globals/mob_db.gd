extends Node
## Carrega data/mobs.json — definição completa de cada mob: stats de combate
## (max_hp, move_speed, aggro/attack_range, attack_damage, cooldown,
## xp_reward, defense), bloco `ranged` opcional, `visual` (cor/tamanho do
## placeholder) e `loot`. O `Enemy._apply_mob_config` lê daqui no _ready e
## sobrescreve os @export da cena; o @export só vale para mob sem entrada.

const MOBS_PATH := "res://data/mobs.json"
## Estilos de golpe com aviso (EnemySwing), citados por nome em `swing`.
const SWINGS_PATH := "res://data/swings.json"

var _mobs: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open(MOBS_PATH, FileAccess.READ)
	if f == null:
		push_error("MobDB: não consegui abrir %s" % MOBS_PATH)
		return
	var parsed = Lang.json(MOBS_PATH)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("MobDB: %s não é um JSON object válido" % MOBS_PATH)
		return
	_mobs = parsed
	JsonDir.merge_into(_mobs, "res://data/mobs")
	_resolve_swings()

func _resolve_swings() -> void:
	var styles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SWINGS_PATH))
	for id: String in _mobs:
		var mob = _mobs[id]
		if mob is Dictionary and mob.get("swing") is String:
			if styles.has(mob.swing):
				mob.swing = styles[mob.swing]
			else:
				push_error("%s: estilo de golpe desconhecido: %s" % [id, mob.swing])
				mob.erase("swing")
		if mob is Dictionary and mob.get("reach") is String:
			if styles.reach.has(mob.reach):
				mob.reach = styles.reach[mob.reach]
			else:
				push_error("%s: golpe que alcança desconhecido: %s" % [id, mob.reach])
				mob.erase("reach")

func get_mob(mob_id: String) -> Dictionary:
	if not _mobs.has(mob_id):
		push_warning("MobDB: mob_id desconhecido: %s" % mob_id)
		return {}
	return _mobs[mob_id]

func get_loot(mob_id: String) -> Array:
	var mob := get_mob(mob_id)
	return mob.get("loot", [])

## Mesma regra para o impacto e o cadáver.
func bleeds(mob_id: String) -> bool:
	return mob_id not in [
		"", "skeleton", "skeleton_warrior", "frost_skeleton", "sand_skeleton",
		"ash_skeleton", "slime", "lava_slime", "ice_slime", "mummy",
		"frost_wraith", "magma_golem", "blighted_treant", "raiz_mae",
		"bispo_ossudo", "arquilich_gelido", "coracao_estrela", "vigilia_osso",
		"final_padeira_palha", "final_palha_solta", "bolsa_fichas",
	]
