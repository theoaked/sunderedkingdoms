extends Node
## Save/load em JSON. Orquestra: pede serialize() ao player e ao QuestLog,
## junta com flags do GameState e o estado do mundo (WorldManager: map_id,
## baús abertos, chefes derrotados) e escreve em `save_path` (padrão
## `user://save_slot_1.json`). No load faz o caminho inverso.
##
## No Windows, `user://` é `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`.
##
## SAVE ALTERNATIVO (testes, QA, partidas descartáveis): o arquivo pode ser
## trocado sem mexer no save do jogador, nesta ordem de prioridade:
##   1. argumento de usuário na linha de comando (depois do `--`):
##        Godot --path . -- --save-path=C:/temp/qa/save.json
##        Godot --path . --headless --script res://x.gd -- --save-path=C:/temp/qa/
##   2. variável de ambiente `TIBIA_SAVE_PATH` (mesmo formato).
##   3. padrão `user://save_slot_1.json`.
## O valor pode ser um arquivo (`.json`) ou um diretório (termina em `/` ou
## `\`, ou já existe como pasta) — nesse caso usa `save_slot_1.json` dentro
## dele. Aceita caminho absoluto, `user://...` ou relativo (vira relativo a
## `user://`, nunca grava dentro do projeto). A pasta é criada no primeiro
## save. `is_default_path()` diz se é o padrão (as suítes de teste se recusam
## a rodar nesse caso). Sem argumento nem variável, nada muda.

const SAVE_PATH := SaveLocation.DEFAULT
const SAVE_FILE_NAME := SaveLocation.FILE_NAME
## Cada espaço é um personagem: um save manual (`save_slot_N.json`) e até três
## automáticos (`save_slot_N_auto_1.json` é sempre o mais novo).
const SLOT_COUNT := 10
const AUTO_COUNT := 3
# Zero até o primeiro salvamento de uma partida nova.
var active_slot := 0
## Versões: 1 = até a v5; 2 = v6, com `appearance` (criador de personagem);
## 3 = v7 parte 2, mapa `overworld` no lugar de `town`; 4 = v9, personagem
## sem classe (skills em `player.stats.skills`/`skill_points`).
## 5 = v14, árvores de talentos refeitas (2 pontos por nível, ativas até
## rank 5): save ≤ 4 tem os talentos devolvidos (ver `_refund_talents`).
## Save mais antigo carrega normalmente (sem `appearance` = aparência padrão;
## `town` vira `overworld`; classe vira skills — ver migrate()).
## 6 = mundo de 900 × 600: posição e névoa do overworld convertidas para a
## geografia nova (ver `_migrate_v6` e scripts/world/geography.gd).
## 7 = relógio do jogo e casas próprias (`clock` e `housing`); os bairros
## novos podem ter coberto a célula salva (ver `_unstick`).
## 8 = cidades ampliadas: posição, névoa e móveis da casa própria mudam de
## lugar.
## 9 = a roda única de talentos no lugar das 16 árvores: os pontos voltam e a
## origem sai das skills (Player.deserialize).
const SAVE_VERSION := 9
const WORKSHOP_MOVED_NOTICE := "O Coureiro Baltar mudou a oficina para Duna Partida, a leste de Solmorto."
const WORLD_MOVED_NOTICE := "Os reinos cresceram: as cidades estão maiores e têm prédios novos."
## Aviso ao carregar um save com as árvores antigas.
const TALENTS_RESET_NOTICE := "Os talentos agora são uma roda só: seus pontos foram devolvidos."
## Avisos do último load (migração), mostrados como toast; checagens leem.
var last_load_notices: Array[String] = []
## v9: classe antiga (save ≤ 3) → distribuição equivalente de skills (10
## pontos, = o perfil do arquétipo de mesmo nome em data/archetypes.json).
## Classe vazia/desconhecida usa a do knight.
const LEGACY_CLASS_SKILLS := {
	"knight": {"blades": 3, "defense": 5, "heavy": 2},
	"mage": {"elemental": 5, "holy": 4, "defense": 1},
	"paladin": {"archery": 4, "holy": 3, "defense": 3},
}
const CMDLINE_ARG := SaveLocation.ARG
const ENV_VAR := SaveLocation.ENV_VAR

## Arquivo efetivamente usado (ver cabeçalho). Resolvido no _init.
var save_path: String = SAVE_PATH

func _init() -> void:
	save_path = resolve_save_path(OS.get_cmdline_user_args(), OS.get_environment(ENV_VAR))
	if not is_default_path():
		print("SaveSystem: usando save alternativo em ", save_path)

## Ver SaveLocation: o idioma precisa dela antes de este autoload existir.
static func resolve_save_path(user_args: PackedStringArray, env_value: String) -> String:
	return SaveLocation.resolve(user_args, env_value)

func is_default_path() -> bool:
	return save_path == SAVE_PATH

## `auto`: 0 = save manual; 1 a AUTO_COUNT = automático, do mais novo ao mais velho.
func slot_path(slot: int, auto := 0) -> String:
	if slot < 1 or slot > SLOT_COUNT or auto < 0 or auto > AUTO_COUNT:
		return ""
	if slot == 1 and auto == 0:
		return save_path
	# Um --save-path personalizado também isola os espaços adicionais.
	var base := save_path.get_basename().trim_suffix("_slot_1")
	return "%s_slot_%d%s.json" % [base, slot, "_auto_%d" % auto if auto > 0 else ""]

func has_save(slot := 1, auto := 0) -> bool:
	return FileAccess.file_exists(slot_path(slot, auto))

## Os saves que existem no espaço (0 = manual, 1 a 3 = automáticos).
func saves_of(slot: int) -> Array[int]:
	var out: Array[int] = []
	for auto in AUTO_COUNT + 1:
		if has_save(slot, auto):
			out.append(auto)
	return out

## Primeiro espaço sem personagem; 0 = lista cheia.
func free_slot() -> int:
	for slot in range(1, SLOT_COUNT + 1):
		if saves_of(slot).is_empty():
			return slot
	return 0

func read_slot(slot: int, auto := 0) -> Dictionary:
	var file := FileAccess.open(slot_path(slot, auto), FileAccess.READ)
	if not file:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return {}
	var data: Variant = json.data
	if not data is Dictionary or not data.get("player") is Dictionary:
		return {}
	var player: Dictionary = data.player
	if not player.get("stats") is Dictionary or not player.get("position", []) is Array:
		return {}
	for key in ["inventory", "equipment", "perks", "spells"]:
		if not player.get(key, {}) is Dictionary:
			return {}
	for key in ["world", "quests", "flags"]:
		if not data.get(key, {}) is Dictionary:
			return {}
	return data

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

## Apaga um save. O espaço sem nenhum fica livre para outro personagem.
func erase(slot: int, auto := 0) -> bool:
	var ok := not has_save(slot, auto) or DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(slot, auto))) == OK
	if slot == active_slot and saves_of(slot).is_empty():
		active_slot = 0
	return ok

func erase_character(slot: int) -> bool:
	var ok := true
	for auto in saves_of(slot):
		ok = erase(slot, auto) and ok
	return ok

## Salva no espaço do personagem, ou no primeiro livre se ele ainda não tem um.
func autosave() -> bool:
	var slot := active_slot if active_slot > 0 else free_slot()
	return slot > 0 and save_game(slot, true)

func save_game(slot := 1, auto := false) -> bool:
	var path := slot_path(slot)
	if path.is_empty():
		return false
	var player := _get_player()
	if player == null:
		push_error("SaveSystem.save_game: player não encontrado.")
		return false
	var world := WorldManager.get_current_map()
	var data := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"map_name": world.source_name if world else WorldManager.current_map_id,
		"name": GameState.player_name,
		"class": GameState.player_class,
		# Cores de pele/cabelo/roupa (ids de data/character_options.json).
		"appearance": GameState.appearance.duplicate(),
		"player": player.serialize(),
		"quests": QuestLog.serialize(),
		"flags": GameState.quest_flags.duplicate(true),
		# Mapa atual + baús abertos + chefes derrotados (WorldManager).
		"world": WorldManager.serialize(),
		# v7: lendários já encontrados (únicos por save).
		"legendaries": LegendaryRegistry.serialize(),
		# v7 parte 2: névoa do mapa-múndi (áreas visitadas).
		"map_fog": MapFog.serialize(),
		"clock": GameClock.serialize(),
		"housing": Housing.serialize(),
		"road_events": RoadEvents.serialize(),
		"map_pin": MapPin.serialize(),
		"mounts": Mounts.serialize(),
		"story": Story.serialize(),
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	# Só substitui a partida anterior depois de escrever o arquivo inteiro.
	var temp := path + ".tmp"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		return false
	var written := f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	var ok := written and f.get_error() == OK
	f.close()
	if ok and auto:
		path = _shift_autos(slot)
	if not ok or DirAccess.rename_absolute(temp, path) != OK:
		DirAccess.remove_absolute(temp)
		return false
	# Outro personagem tomou o espaço: os automáticos do antigo não são dele.
	if not auto and slot != active_slot:
		for i in range(1, AUTO_COUNT + 1):
			erase(slot, i)
	active_slot = slot
	return true

## Abre lugar para o automático mais novo; com os três ocupados, o mais velho sai.
func _shift_autos(slot: int) -> String:
	var gap := 1
	while gap < AUTO_COUNT and has_save(slot, gap):
		gap += 1
	for i in range(gap, 1, -1):
		DirAccess.rename_absolute(slot_path(slot, i - 1), slot_path(slot, i))
	return slot_path(slot, 1)

## F9: o save manual do personagem ou, sem ele, o automático mais novo.
func reload() -> bool:
	var found := saves_of(active_slot)
	return not found.is_empty() and restore_game(read_slot(active_slot, found[0]), active_slot)

func load_game(slot := 1) -> bool:
	return restore_game(read_slot(slot), slot)

func restore_game(parsed: Dictionary, slot: int) -> bool:
	if parsed.is_empty():
		return false
	var data: Dictionary = migrate(parsed)
	last_load_notices.clear()
	if bool(data.get("_talents_reset", false)):
		last_load_notices.append(Lang.t(TALENTS_RESET_NOTICE))
	if int(data.get("version", 0)) > SAVE_VERSION:
		push_warning("SaveSystem.load_game: save de versão mais nova (%s vs %s) — tentando carregar mesmo assim." % [data.get("version"), SAVE_VERSION])
	var player := _get_player()
	if player == null:
		push_error("SaveSystem.load_game: player não encontrado.")
		return false
	# Relógio e casas antes do mapa: a luz e a mobília são montadas com ele.
	GameClock.deserialize(data.get("clock", {}))
	Housing.deserialize(data.get("housing", {}))
	RoadEvents.deserialize(data.get("road_events", {}))
	MapPin.deserialize(data.get("map_pin"))
	Mounts.deserialize(data.get("mounts", {}))
	# Mapa primeiro (troca o World sem fade): o player.deserialize abaixo
	# restaura a posição DENTRO desse mapa. Save antigo sem `world` = town.
	WorldManager.deserialize(data.get("world", {}))
	# Depois do mapa (sair do antigo mexe nas flags) e antes do jogador: as
	# ferramentas decidem quais habilidades ficam na barra.
	GameState.quest_flags = data.get("flags", {}).duplicate(true)
	# Aplicar classe ANTES de deserialize do player: apply_class enche HP/
	# mana/stamina cheios e ajusta max_*; em seguida deserialize sobrescreve
	# os valores correntes (hp, mana etc) com o que foi salvo. A ordem
	# importa porque max_hp precisa estar correto quando hp é restaurado.
	# Aparência antes da classe: o Visual do player já remonta recolorido.
	# Save antigo (v1) sem `appearance` = aparência padrão.
	GameState.set_player_name(String(data.get("name", "")))
	GameState.set_appearance(data.get("appearance", {}))
	if data.has("class"):
		GameState.player_class = String(data["class"])
		if not GameState.player_class.is_empty() and player.has_method("apply_class"):
			player.apply_class(GameState.player_class)
	if data.has("player"):
		player.deserialize(data["player"])
	if bool(data.get("_world_moved", false)):
		_place_moved_player(player)
	elif int(parsed.get("version", 1)) < SAVE_VERSION:
		_unstick(player)
	QuestLog.deserialize(data.get("quests", {}))
	Story.deserialize(data.get("story"))
	for id in Mounts.sync_rewards():
		last_load_notices.append(Lang.t("%s agora é sua montaria, pela missão que você já tinha concluído.") % Mounts.mount_name(id))
	if int(parsed.get("version", 1)) < 6 and QuestLog.get_status_string("crow_satchel") in ["active", "completable"]:
		last_load_notices.append(Lang.t(WORKSHOP_MOVED_NOTICE))
	# v7: save antigo sem `legendaries` = nenhum lendário encontrado.
	LegendaryRegistry.deserialize(data.get("legendaries", []))
	MapFog.deserialize(data.get("map_fog", {}))
	LegendaryRegistry.refresh_player_passives()
	# v14: avisos da migração (depois do load, com o HUD já de pé).
	for msg in last_load_notices:
		EventBus.toast_requested.emit.call_deferred(msg)
	active_slot = slot
	return true

## Depois da migração v6: garante chão livre com saída para as estradas.
func _place_moved_player(player: Node2D) -> void:
	var spot := Geography.safe_cell(Grid.world_to_cell(player.global_position), player)
	player.global_position = Grid.cell_to_world(spot["cell"])
	player.grid_sync()
	last_load_notices.append(Lang.t(WORLD_MOVED_NOTICE))
	if not String(spot["settlement"]).is_empty():
		last_load_notices.append(Lang.t("O lugar onde você estava mudou. Você foi levado para %s.") % spot["settlement"])

## Save de antes de uma construção nova: sai de dentro da parede.
func _unstick(player: Node2D) -> void:
	var cell := Grid.world_to_cell(player.global_position)
	var free := Grid.nearest_free(cell, player, 20)
	if free != cell:
		player.global_position = Grid.cell_to_world(free)
		player.grid_sync()

## Atualiza um save antigo para o formato atual (sem efeitos colaterais).
## v4 (personagem sem classe): ver `_migrate_v4`.
## v3 (overworld): o mapa `town` foi colado no overworld nas MESMAS
## coordenadas, então basta trocar o map_id; a posição do player continua
## valendo. Os ids de itens de mapa coletados ("town:<nó>") viram
## "overworld:<nó>" (os nós da cidade mantêm o nome).
static func migrate(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	var version := int(out.get("version", 1))
	if version < 3:
		_migrate_v3(out)
	if version < 4:
		_migrate_v4(out)
	if version < 9:
		_refund_talents(out)
	if version < 6:
		_move_world(out, 5)
	if version < 8:
		_move_world(out, 7)
		_move_homes(out)
	if version < SAVE_VERSION:
		out["version"] = SAVE_VERSION
	return out

## O overworld cresceu na v6 e na v8. Converte a posição (só quem salvou no
## overworld; coordenadas de masmorra não mudam) e a névoa. `_world_moved`
## pede ao load para conferir a célula com o mapa já carregado.
static func _move_world(out: Dictionary, era: int) -> void:
	var world: Dictionary = out.get("world", {})
	if String(world.get("map_id", "overworld")) in ["overworld", "town"]:
		var player: Dictionary = out.get("player", {})
		var pos: Array = player.get("position", [])
		if pos.size() >= 2:
			var cell := Geography.to_new(Vector2i(floori(float(pos[0]) / 32.0), floori(float(pos[1]) / 32.0)), era)
			player["position"] = [cell.x * 32 + 16, cell.y * 32 + 16]
			out["_world_moved"] = true
	if out.get("map_fog") is Dictionary:
		out["map_fog"] = Geography.migrate_fog(out["map_fog"], era)

## v8: os móveis postos na casa própria andam junto com a casa.
static func _move_homes(out: Dictionary) -> void:
	var owned: Dictionary = out.get("housing", {}).get("owned", {})
	for city: String in owned:
		var shift := Geography.home_shift(city)
		for piece: Dictionary in owned[city].get("furniture", []):
			var cell: Array = piece.get("cell", [])
			if cell.size() >= 2:
				piece["cell"] = [int(cell[0]) + shift.x, int(cell[1]) + shift.y]

## Os talentos foram refeitos: todos os pontos voltam (ranks zerados, pontos =
## PerkSystem.earned_points(nível)). As magias que vinham de talentos saem da
## barra no load (PerkSystem.sanitize_loadout); as da base (e o Soco) ficam.
## Marca `_talents_reset` para o aviso ao jogador.
static func _refund_talents(out: Dictionary) -> void:
	var player: Dictionary = out.get("player", {})
	if player.is_empty():
		return
	var st: Dictionary = player.get("stats", {})
	var level := maxi(1, int(st.get("level", 1)))
	var old_perks: Dictionary = player.get("perks", {})
	var had_ranks := not (old_perks.get("ranks", {}) as Dictionary).is_empty()
	player["perks"] = {"ranks": {}, "points": PerkSystem.earned_points(level)}
	out["player"] = player
	if had_ranks or level > 1:
		out["_talents_reset"] = true

## v4 (v9): a classe antiga vira skills — a distribuição equivalente
## (LEGACY_CLASS_SKILLS) + 1 ponto de skill LIVRE por nível já ganho (o
## jogador distribui na aba Skills); os pontos de árvore gastos voltam
## todos (ranks zerados, pontos = nível − 1 — as magias de talento saem da
## barra no load pelo sanitize_loadout). Inventário, equipamento, barra
## (magias da base), ataque padrão, posição e mundo ficam como estavam. O
## skill-up por uso antigo (melee_skill/uses...) é descartado. `class` fica
## com o id antigo, que também é um arquétipo (o load recalcula pelas skills).
static func _migrate_v4(out: Dictionary) -> void:
	var player: Dictionary = out.get("player", {})
	if player.is_empty():
		return
	var cls := String(out.get("class", ""))
	var dist: Dictionary = LEGACY_CLASS_SKILLS.get(cls, LEGACY_CLASS_SKILLS["knight"])
	var st: Dictionary = player.get("stats", {})
	var level := maxi(1, int(st.get("level", 1)))
	if not st.has("skills"):
		st["skills"] = dist.duplicate()
		st["skill_points"] = level - 1
	for k in ["melee_skill", "magic_skill", "ranged_skill", "melee_uses", "magic_uses", "ranged_uses"]:
		st.erase(k)
	player["stats"] = st
	player["perks"] = {"ranks": {}, "points": level - 1}
	out["player"] = player
	if cls.is_empty() or not LEGACY_CLASS_SKILLS.has(cls):
		out["class"] = "knight"

static func _migrate_v3(out: Dictionary) -> void:
	var world: Dictionary = out.get("world", {})
	if String(world.get("map_id", "town")) == "town":
		world["map_id"] = "overworld"
	var cp: Dictionary = world.get("collected_pickups", {})
	var cp2 := {}
	for k in cp.keys():
		var key := String(k)
		if key.begins_with("town:"):
			key = "overworld:" + key.substr(5)
		cp2[key] = cp[k]
	if world.has("collected_pickups"):
		world["collected_pickups"] = cp2
	if out.has("world"):
		out["world"] = world

func _get_player() -> Node:
	return get_tree().get_first_node_in_group("player")
