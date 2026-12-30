extends Node
## Som do jogo. Usa um gerador aleatório próprio para preservar a sequência de loot.
const BUSES := {"effects": &"Efeitos", "interface": &"Interface", "ambience": &"Ambiente"}
const DUNGEONS := {
	"crypt":"crypt", "cave":"cave", "dg_raizes":"roots", "dg_mina":"mine",
	"dg_catacumbas":"crypt", "dg_forte":"fort", "dg_farol":"lighthouse",
	"dg_tumba":"tomb", "dg_ninho":"nest", "dg_cripta_gelo":"glacier",
	"dg_wyrm":"glacier", "dg_abismo":"abyss", "dg_coracao":"abyss"
}
const SPELLS := {
	"swing": "melee_strike warrior_pierce assassin_pierce warrior_riposte warrior_execution assassin_backstab assassin_hemorrhage split_edge axe_storm pilfer_blade gloom_fangs blood_moon steel_gale blade_circle dagger_fan",
	"fist": "punch monk_flurry monk_counter_palm still_palm lotus_kick ki_wave fist_mandala",
	"bow": "arrow_basic arrow_shot",
	"volley": "triple_shot arrow_rain archer_multishot archer_arrow_rain winter_fan burning_field",
	"arcane": "magic_bolt arcane_strike spectral_blades spellblade mimic runic_forge astral_well arcane_burst rune_orbit star_shards",
	"fire": "fire_bolt fire_form warrior_flame_blade hellhound_form ember_seal cinder_split forge_guard flame_wave sea_of_flames",
	"wind": "wind_spark whirlwind warrior_charge barbarian_whirl monk_wind_step archer_roll knight_dash barbarian_dash thief_dash meteor ancestral_tornado",
	"heal": "heal_self great_heal healing_circle renew blessing paladin_consecrate oasis life_tree sanctum radiant_wave garden_of_light solar_pillar",
	"ward": "holy_arrow arcane_shield mana_shield guardian_aura paladin_divine_shield paladin_devotion_aura dawn_edge star_light",
	"earth": "ground_slam barbarian_leap paladin_hammer treant_form elder_root_form rupture_ground root_circle shield_quake iron_march earth_rift raging_ground thorn_eruption bramble_grove",
	"ice": "ice_lance frost_nova archer_frost_arrows frost_slime_form prism_shards",
	"lightning": "chain_lightning monk_thunder_fists lightning_call storm_totem static_storm thunder_stomp",
	"roar": "battle_cry barbarian_war_cry barbarian_blood_rage knight_taunt wyrm_form",
	"metal": "iron_skin knight_shield_wall knight_shield_bash archer_snare_trap thief_caltrops steel_orbit iron_verdict bulwark_field",
	"beast": "wolf_form bear_form summon_bear summon_wolf gargoyle_form boar_form jackal_form snow_hunter pact_hound",
	"shadow": "thief_vanish assassin_shadow_step assassin_shadow_blade shadow_form summon_spectre raven_form spirit_crows wraith_form grave_archon midnight_veil",
	"curse": "weakness_curse slowing_hex life_drain mana_theft raise_skeleton ossuary bone_guard red_tithe bone_wave grasping_graves corruption_pool",
	"poison": "thief_poison_blade spider_form scorpion_form venom_fan toxic_cloud", "portal": "town_portal", "coin": "thief_pickpocket",
	"meteor": "cataclysm splinter_arrow shrapnel_bomb brimstone_rain dawn_hammers"
}

var _rng := RandomNumberGenerator.new()
var _sounds := {}
var _casts := {}
var _last := {}
var _voices: Array[AudioStreamPlayer] = []
var _spatial: Array[AudioStreamPlayer2D] = []
var _next_spatial := 0
var _layers := {}
var _events := preload("res://scripts/audio/ambient_events.gd").new()
var _landscape := ""
var _outdoors := ""
var _fade := 1.0
# Testes sem janela não precisam do mixer, salvo a verificação de áudio.
var playback_enabled := DisplayServer.get_name() != "headless"
var _closing := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	if playback_enabled:
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(quit_game)
	for bus in BUSES.values():
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_apply_volume()
	_events.bus = BUSES.ambience
	add_child(_events)
	GameOptions.changed.connect(_apply_volume)
	for sound in SPELLS:
		for id in SPELLS[sound].split(" "):
			_casts[id] = sound
	for i in 14:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	for i in 10:
		var voice := AudioStreamPlayer2D.new()
		voice.bus = BUSES.effects
		voice.max_distance = 500
		voice.attenuation = 1.55
		add_child(voice)
		_spatial.append(voice)
	WorldRegions.region_entered.connect(_enter)
	EventBus.map_changed.connect(_map_changed)
	EventBus.game_loaded.connect(_refresh_region)
	EventBus.spell_cast.connect(_cast)
	EventBus.enemy_killed.connect(_enemy_killed)
	EventBus.player_damaged.connect(func(_n, _src): play_fx("hurt", -2))
	EventBus.player_died.connect(play_fx.bind("death"))
	EventBus.item_picked_up.connect(func(id, _n): play_fx("coin" if id == "gold_coin" else "bag", -7))
	EventBus.chest_opened.connect(func(_id, _loot): play_fx("chest"))
	EventBus.player_leveled_up.connect(func(_level): play_fx("level", -3))
	EventBus.quest_started.connect(func(_id): ui("page"))
	EventBus.quest_completed.connect(func(_id): play_fx("reward", -4))
	EventBus.perk_purchased.connect(func(_id, _rank): ui("reward"))
	EventBus.dialogue_requested.connect(func(_npc): ui("page"))
	EventBus.dialogue_closed.connect(ui.bind("back"))
	EventBus.shop_requested.connect(func(_id): ui("bag"))
	EventBus.loot_requested.connect(func(_corpse): ui("bag"))
	EventBus.game_saved.connect(ui.bind("equip"))
	get_tree().node_added.connect(_bind_button)
	get_viewport().gui_focus_changed.connect(_focus)

func stop_all() -> void:
	playback_enabled = false
	_events.stop()
	_events.configure("", "")
	for player in _voices + _spatial + _layers.values():
		player.stop()
	_landscape = ""
	_outdoors = ""

func quit_game() -> void:
	if _closing:
		return
	_closing = true
	stop_all()
	# O mixer libera os streams nos blocos seguintes, inclusive com o jogo pausado.
	await get_tree().create_timer(.15, true, false, true).timeout
	get_tree().quit()

func _apply_volume() -> void:
	for key in BUSES:
		var index := AudioServer.get_bus_index(BUSES[key])
		var gain := float(GameOptions.volumes.master) * float(GameOptions.volumes[key]) / 10000.0
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(.0001, gain)))
		AudioServer.set_bus_mute(index, gain <= 0)

func _bind_button(node: Node) -> void:
	if node is BaseButton and not node.button_down.is_connected(_press):
		node.button_down.connect(_press)

func _press() -> void:
	ui("accept")

func _focus(node: Control) -> void:
	if node is BaseButton and get_tree().paused:
		ui("focus")

func _clip(id: String) -> AudioStream:
	if not _sounds.has(id):
		_sounds[id] = load("res://assets/audio/fx/%s.wav" % id)
	return _sounds[id]

# Um mesmo golpe em área pode atingir dezenas de monstros no mesmo quadro.
func _allow(key: String, gap: int) -> bool:
	if not playback_enabled:
		return false
	var now := Time.get_ticks_msec()
	if now - int(_last.get(key, -1000)) < gap:
		return false
	_last[key] = now
	return true

func ui(id: String) -> void:
	if not _allow("ui_" + id, 72):
		return
	_play(id, BUSES.interface, -11.0 if id == "focus" else -5.0, 1.0)

func play_fx(id: String, db := 0.0, pitch := 1.0) -> void:
	if _allow(id, 65):
		_play(id, BUSES.effects, db, pitch * _rng.randf_range(.94, 1.06))

func _play(id: String, bus: StringName, db: float, pitch: float) -> void:
	for voice in _voices:
		if not voice.playing:
			voice.stream = _clip(id)
			voice.bus = bus
			voice.volume_db = db
			voice.pitch_scale = pitch
			voice.play()
			return

func _impact_attack(kind: String) -> String:
	match kind:
		"dagger", "spear", "assassin_backstab", "dagger_fan", "thief_caltrops": return "pierce"
		"sword", "longsword", "katana", "spectral_blades": return "blade"
		"axe", "greataxe", "axe_storm": return "chop"
		"mace", "warhammer", "shield", "heavy_shield", "paladin_hammer", "dawn_hammers": return "blunt"
		"winter_fan": return "ice"
		"burning_field", "brimstone_rain", "meteor": return "fire"
		"splinter_arrow": return "arrow"
		"holy", "light": return "holy"
		"dark": return "shadow"
		"": return ""
	var family := String(_casts.get(kind, kind))
	match family:
		"swing": return "blade"
		"bow", "volley": return "arrow"
		"curse", "shadow": return "shadow"
		"heal", "ward": return "holy"
		"metal", "meteor": return "blunt"
		"fist", "fire", "ice", "lightning", "wind", "earth", "poison": return family
	return "arcane"

func impact(material: String, kind: String, pos: Vector2) -> void:
	# Uma combinação por rajada, mesmo quando uma área atinge vários alvos.
	if not _audible(pos) or not _allow("impact", 55):
		return
	# O chocalho compete com o balanço, o aço e a voz do esqueleto.
	_play_at("impact_" + material, pos, 2.0 if material == "bone" else -5.0, 1.0, true)
	var attack := _impact_attack(kind)
	if not attack.is_empty():
		_play_at("impact_" + attack, pos, -6.0, 1.0, true)

func _audible(pos: Vector2) -> bool:
	if not playback_enabled:
		return false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	return player != null and pos.distance_squared_to(player.global_position) <= 500*500

func at(id: String, pos: Vector2, db := 0.0, pitch := 1.0) -> void:
	if _audible(pos) and _allow("at_" + id, 82):
		_play_at(id, pos, db, pitch)

func _play_at(id: String, pos: Vector2, db: float, pitch: float, priority := false) -> void:
	# Alterna as fontes para não reaproveitar a posição do último bloco
	# de áudio quando dois sons vêm de lados opostos do jogador.
	var index := _next_spatial
	for i in _spatial.size():
		if not _spatial[index].playing:
			break
		index = (index + 1) % _spatial.size()
	# Em combate lotado, substitui a fonte mais antiga para preservar o acerto.
	var voice := _spatial[index]
	if voice.playing and not priority:
		return
	_next_spatial = (index + 1) % _spatial.size()
	voice.global_position = pos
	voice.reset_physics_interpolation()
	voice.stream = _clip(id)
	voice.volume_db = db
	voice.pitch_scale = pitch * _rng.randf_range(.86, 1.12)
	voice.play()

# Segunda camada curta de foley, com a identidade original por baixo.
const DETAILS := {
	"swing": "steel", "metal": "steel", "bow": "string", "volley": "string",
	"fist": "stone", "earth": "stone", "beast": "stone", "roar": "stone",
	"wind": "flame", "fire": "flame", "meteor": "flame", "ice": "crystal",
	"lightning": "bolt", "heal": "grace", "ward": "grace", "portal": "grace",
	"curse": "void", "shadow": "void", "poison": "void", "arcane": "crystal", "coin": "crystal",
}

func cast_detail(id: String, caster: Node) -> void:
	if not playback_enabled:
		return
	var family: String = _casts.get(id, "arcane")
	var clip := "cast_" + String(DETAILS.get(family, "crystal"))
	var pitch := 1.0
	match family:
		"wind", "fist", "coin", "poison": pitch = 1.55
		"arcane", "beast", "meteor", "roar", "portal": pitch = .74
		"volley", "ward": pitch = 1.18
	var basic := bool(SpellDB.get_spell(id).get("basic", false)) if SpellDB.has_spell(id) else false
	var db := -10.0 if basic else -5.0
	if caster is Node2D and not caster.is_in_group("player"):
		at(clip, caster.global_position, db - 4, pitch)
	else:
		play_fx(clip, db, pitch)

func _cast(id: String, caster: Node) -> void:
	var sound := String(_casts.get(id, "arcane"))
	var pitch := 1.0
	if id in ["frost_nova", "great_heal", "barbarian_whirl", "chain_lightning", "summon_bear"]:
		pitch = .78
	elif id in ["wind_spark", "arrow_basic", "lightning_call", "holy_arrow", "monk_flurry"]:
		pitch = 1.22
	if caster is Node2D and not caster.is_in_group("player"):
		at(sound, caster.global_position, -8, pitch)
	else:
		play_fx(sound, -6, pitch)
	cast_detail(id, caster)

func _enemy_killed(enemy: Node, _xp: int) -> void:
	if enemy is Node2D and enemy.is_inside_tree():
		at("fall", enemy.global_position, -3)

func _map_changed(_id: String) -> void:
	for voice in _spatial:
		voice.stop()
	_refresh_region.call_deferred()

func _refresh_region() -> void:
	_enter(WorldRegions.current_region())

func environment(region: Dictionary) -> String:
	var map_id := String(region.get("map", "overworld"))
	if map_id != "overworld":
		return DUNGEONS.get(map_id, FinaleMap.ambience(map_id))
	if region.get("id", "") == "ow_safe_porto_bruma":
		return "harbor"
	if region.get("safe", false):
		return "village"
	var biome := String(region.get("biome", "forest"))
	return "crater" if biome == "cataclysm" else biome

func _enter(region: Dictionary) -> void:
	var id := environment(region)
	# Mantém o clima do bioma por baixo das atividades dos moradores.
	set_ambience(id, String(region.get("biome", "forest")) if id == "village" else "")

func set_ambience(id: String, outdoors := "") -> void:
	if not playback_enabled or (id == _landscape and outdoors == _outdoors):
		return
	_landscape = id
	_outdoors = outdoors
	_events.configure(id, outdoors)
	_start_layer(id)
	_start_layer(outdoors)

func _start_layer(id: String) -> void:
	if id.is_empty() or _layers.has(id):
		return
	var stream := load("res://assets/audio/ambience/%s.ogg" % id) as AudioStreamOggVorbis
	if not stream:
		return
	stream.loop = true
	var layer := AudioStreamPlayer.new()
	layer.stream = stream
	layer.bus = BUSES.ambience
	layer.volume_db = -80
	add_child(layer)
	_layers[id] = layer
	layer.play(_rng.randf_range(0, stream.get_length()))

func _process(delta: float) -> void:
	# Mantém o ambiente mais baixo durante os menus e libera cada loop após o fade.
	_fade = move_toward(_fade, .48 if get_tree().paused else 1.0, delta * 1.6)
	if playback_enabled:
		_events.advance(delta, _fade, get_tree().paused)
	for key in _layers.keys():
		var layer: AudioStreamPlayer = _layers[key]
		var gain := db_to_linear(layer.volume_db)
		var target := 0.0
		if key == _landscape:
			target = (.25 if _landscape == "village" else .34) * _fade
		elif key == _outdoors:
			target = .22 * _fade
		gain = move_toward(gain, target, delta * .32)
		if gain <= 0:
			_layers.erase(key)
			layer.queue_free()
		else:
			layer.volume_db = linear_to_db(gain)
