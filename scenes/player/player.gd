extends CharacterBody2D
## Player top-down. Stats filho mantém HP/Mana/Stamina/XP. O golpe melee
## acerta os 3 tiles da frente (`melee_cells`, grade v4). Segurar `attack`
## (botão esquerdo / RT) mantém golpeando em cooldown enquanto houver
## stamina. `cast_1..5` lançam as magias do SpellCaster. Equipment filho
## soma ataque no melee e defesa no Stats. Modificadores de perks/buffs vêm do Stats (get_mod).
##
## Mira (`get_aim_direction`): mouse se foi usado por último; senão o
## analógico direito (ações aim_*); senão a última direção de movimento.
## SpellCaster, golpe melee e a Crosshair usam essa direção.
##
## Interação (`interact` / clique): o alvo mais próximo do grupo
## "interactable" (NPCs, corpos, baús, saídas...) — ver `_try_interact`.
## Alcance padrão = 1,5 tile (pega os 8 tiles vizinhos, não 2 tiles longe).
##
## Movimento em grade (v4, estilo Tibia — ver `Grid` e `GridMover`): anda
## tile a tile com interpolação; segurar a direção encadeia os passos sem
## parar. O jogador pode atravessar invocações aliadas.
## Input: teclado, d-pad e analógico (deadzone `MOVE_DEADZONE`; o
## analógico usa o eixo dominante). Virar
## sem andar é instantâneo (bloqueado = só vira). Teleporte (load, troca
## de mapa, respawn) centraliza no tile livre mais próximo e reserva.
##
## Golpe melee (v4): acerta os inimigos no tile mirado + os 2 vizinhos dele
## (arco frontal de 3 tiles, como o arco do MeleeFX) — ver `melee_cells`.
##
## Também instancia, em runtime, os painéis do Agente de Sistemas
## (LootPanel, PerkTree, LevelUp) ao lado do player, pra não depender de
## main.tscn.
##
## v8 — ATAQUE PADRÃO: segurar `attack` dispara o ataque padrão do
## SpellCaster (`spell_caster.get_primary()`, trocável na barra/AttackPicker):
## Golpe (melee, `_try_attack`), Soco (v14, `_try_punch`), Flecha Simples,
## Faísca do Vento ou qualquer
## magia conhecida. Ver `_primary_attack`.
##
## v8 — TRAVAR MIRA (`target_lock`: Tab / L3): trava no inimigo vivo mais
## perto da mira (mouse ou ponto à frente do analógico), até LOCK_RANGE e
## visível na tela. Apertar de novo troca pro próximo ainda não visitado
## nesta trava; sem mais nenhum, solta. Solta sozinha se o alvo morre, passa
## de LOCK_BREAK_RANGE, sai da tela, ou o player morre/troca de classe. Com
## alvo travado, `get_aim_direction`/`get_aim_point` apontam pro alvo (ataque
## padrão, magias e golpe vão nele). Indicadores: TargetMarker (no inimigo),
## grupo "target_locked" (placa de nome) e a Crosshair (fica no alvo).

## 1,5 tile: alcança os 8 tiles vizinhos (diagonal ≈ 45 px).
const Rhythm := preload("res://scripts/combat/rhythm.gd")
const INTERACT_RANGE := 48.0
## Inclinação mínima do analógico pra andar.
const MOVE_DEADZONE := 0.3
## Raio (px, mundo) em volta do ponto clicado pra achar um interactable.
const CLICK_PICK_RADIUS := 22.0
## Clique interage até esta distância do player (um pouco mais que a tecla).
const CLICK_INTERACT_RANGE := 80.0
## Por quanto tempo a última direção do analógico direito continua valendo
## depois de soltar (s).
const STICK_AIM_HOLD := 0.6
const STICK_AIM_DEADZONE := 0.25
## Distância padrão do ponto mirado quando a mira não é o mouse.
const PAD_AIM_DISTANCE := 150.0

## Trava a mira em inimigos até esta distância (px; 10 tiles).
const LOCK_RANGE := 320.0
## Alvo travado mais longe que isto solta (px; ~13 tiles).
const LOCK_BREAK_RANGE := 416.0
## Grupo do inimigo travado (a placa de nome lê).
const LOCK_GROUP := "target_locked"
const TargetMarkerScript := preload("res://scripts/combat/target_marker.gd")
const AttackPickerScript := preload("res://scenes/ui/attack_picker.gd")
const Footsteps := preload("res://scripts/audio/player_footsteps.gd")
## v11: atordoar do martelo de batalha (mesmo efeito das habilidades).
const AbilityUtil := preload("res://scripts/abilities/ability_util.gd")
## v14: Soco (ataque padrão básico, dano dos punhos — ver punch.gd).
const Punch := preload("res://scripts/combat/punch.gd")
const ClickMove := preload("res://scripts/player/click_move.gd")
const Dodge := preload("res://scripts/player/dodge.gd")
const Form := preload("res://scripts/abilities/transmutation.gd")

const UI_SCENES := {
	"LootPanel": "res://scenes/ui/loot_panel.tscn",
	"PerkTreePanel": "res://scenes/ui/perk_tree.tscn",
}

enum AimSource { MOUSE, PAD }

## Emitido ao terminar cada passo (célula nova). Contrato v4.
signal stepped(cell: Vector2i)

@export var speed: float = 140.0
@export var attack_stamina_cost: float = 15.0
@export var melee_damage: int = 12
@export var attack_cooldown: float = 0.6
## v9: golpe sem arma soma isto ao dano base (escala com Punhos).
const UNARMED_BONUS := 3

@onready var stats: Stats = $Stats
@onready var inventory: Inventory = $Inventory
@onready var spell_caster: SpellCaster = $SpellCaster
@onready var equipment: Equipment = $Equipment
@onready var melee_fx: Node2D = $MeleeFX
var _attack_cd: float = 0.0
var _held_chain_slot := -1
## Ataque pedido durante a esquiva perfeita: sai quando ela acaba.
var _follow_queued := false
var _combo_step := 0
var _combo_left := 0.0
var _combo_key := ""
## v11 — dual wield: o próximo golpe é da mão oposta? / mão do último golpe
## ("main" | "off"; testes e visual).
var _off_hand_next := false
var last_attack_hand := "main"
var _spawn_position: Vector2

var _aim_source: AimSource = AimSource.MOUSE
var _last_move_dir: Vector2 = Vector2.RIGHT
var _stick_dir: Vector2 = Vector2.ZERO
var _stick_time: float = -1000.0
# Clique que abriu um corpo/NPC não deve virar golpe até soltar o botão.
var _suppress_attack: bool = false
# Posição do mouse (px da viewport) do último evento de mouse.
var _mouse_screen := Vector2.ZERO
var _has_mouse_screen := false
# Travar mira (v8).
var _lock_target: Node2D = null
var _lock_visited: Array[int] = []
var _lock_marker: Node2D = null

## Tile lógico atual (durante o passo = tile de destino). Contrato v4.
var current_cell: Vector2i:
	get:
		return _mover.cell if _mover else Grid.world_to_cell(global_position)
var _mover: GridMover
var _last_axis_vertical := false
var _facing := Vector2i(0, 1)
## v10 — dash/rolamento (`start_dash`): passos rápidos na direção do
## movimento, sem controle até acabar. Rolamento = invencível e gira o visual.
var _dash_dir := Vector2i.ZERO
var _dash_left := 0
var _dash_speed := 0.0
var _dash_roll := false
var _dash_time := 0.0
var _dash_dur := 0.0
## Montaria (chamar, desmontar e as travas de combate).
var riding: Riding
var ailments: Ailments
var triggers: ItemTriggers
## Retorno à residência (ação `recall`).
var recall: Recall
## Andar com o mouse (opção, desligada por padrão).
var click_move: ClickMove
const RECALL_HOLD := 0.45
var _recall_hold := 0.0
## Esquiva de todo personagem (ação `dodge`).
var dodge: Dodge

func _ready() -> void:
	add_to_group("player")
	GameOptions.changed.connect(_fit_camera)
	_fit_camera()
	_mover = GridMover.new(self)
	var visual := get_node_or_null("Visual")
	if visual and visual.has_signal("gait_frame"):
		visual.gait_frame.connect(Footsteps.on_frame.bind(self))
	add_child(NameTag.new(self))
	_spawn_position = Grid.snap(global_position)
	EventBus.map_changed.connect(func(_id): grid_sync())
	stats.damaged.connect(_on_damaged)
	stats.died.connect(_on_died)
	stats.leveled_up.connect(_on_leveled_up)
	stats.skills_changed.connect(_on_skills_changed)
	# Relay pro EventBus: QuestLog (quests collect) ouve sem conhecer o player.
	inventory.changed.connect(EventBus.inventory_changed.emit)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	riding = Riding.new()
	riding.name = "Riding"
	add_child(riding)
	riding.toggled.connect(func(_mounted): _combo_left = 0.0)
	recall = Recall.new()
	recall.name = "Recall"
	add_child(recall)
	click_move = ClickMove.new(self)
	add_child(click_move)
	dodge = Dodge.new()
	dodge.name = "Dodge"
	add_child(dodge)
	var kit := preload("res://scripts/player/tool_kit.gd").new()
	kit.name = "ToolKit"
	add_child(kit)
	if DebugMode.enabled():
		add_child(preload("res://scripts/combat/fight_log.gd").new())
	call_deferred("_spawn_ui")
	# O que os inimigos põem no jogador e os efeitos condicionais dos itens.
	ailments = Ailments.new()
	ailments.name = "Ailments"
	add_child(ailments)
	triggers = ItemTriggers.new()
	triggers.name = "ItemTriggers"
	add_child(triggers)
	# v9 (T2): passivos mágicos (escudo de mana, esquiva, ressurreição...).
	load("res://scripts/abilities/arcane_hooks.gd").attach(self)
	# Stats base, loadout de magias e inventário inicial vêm da classe via
	# apply_class() / grant_starting_inventory(), chamados pelo Main após
	# escolha do jogador ou load do save.

## Instancia os painéis de loot/perks/level-up no mesmo pai do player (a
## cena Main) se ainda não existirem.
func _spawn_ui() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for node_name: String in UI_SCENES.keys():
		if parent.has_node(node_name):
			continue
		var scene := load(UI_SCENES[node_name]) as PackedScene
		if scene == null:
			continue
		var panel := scene.instantiate()
		panel.name = node_name
		parent.add_child(panel)
	# v8: seletor do ataque padrão (aberto pela barra de magias / talentos).
	if not parent.has_node("AttackPicker"):
		var picker: Node = AttackPickerScript.new()
		picker.name = "AttackPicker"
		parent.add_child(picker)
	if not parent.has_node("StablePanel"):
		var stable: Node = load("res://scenes/ui/stable_panel.gd").new()
		stable.name = "StablePanel"
		parent.add_child(stable)
	if not parent.has_node("DeathScreen"):
		var death: Node = load("res://scenes/ui/death_screen.gd").new()
		death.name = "DeathScreen"
		parent.add_child(death)

func _physics_process(delta: float) -> void:
	if _recall_hold > 0.0:
		_recall_hold -= delta
		if _recall_hold <= 0.0:
			recall.toggle()
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_combo_left = maxf(0.0, _combo_left - delta)
	_update_target_lock()
	_grid_move(delta)
	if _held_chain_slot >= 0:
		var slot := _held_chain_slot
		if not Input.is_action_pressed("cast_%d" % (slot + 1)) or _pad_navigating_ui() \
				or spell_caster.get_spell_id(slot) != "chain_lightning" \
				or stats.is_dead:
			_held_chain_slot = -1
		elif spell_caster.cast(slot) and spell_caster.get_cooldown(slot) > 0.0:
			_held_chain_slot = -1
	_visual_call("set_motion", [velocity])
	var hunting := _mouse_walks() and click_move.tick(delta)
	if _follow_queued and not is_dashing():
		_follow_queued = false
		_primary_attack()
		return
	if _suppress_attack:
		if not Input.is_action_pressed("attack"):
			_suppress_attack = false
		return
	# `attack` é lido por polling, então um clique na UI (slot do inventário,
	# botão de equipamento...) também chegaria aqui — ignora se o mouse está
	# sobre algum Control que captura clique.
	if hunting or (_wants_attack() and get_viewport().gui_get_hovered_control() == null and not _pad_navigating_ui()):
		_primary_attack()

## Andando com o mouse, o botão esquerdo anda e o direito ataca.
func _wants_attack() -> bool:
	if _mouse_walks():
		return Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	return Input.is_action_pressed("attack")

func _mouse_walks() -> bool:
	return ClickMove.enabled() and _aim_source == AimSource.MOUSE

# --- Movimento em grade --------------------------------------------------------

## Velocidade atual em px/s (buffs/perks de `move_speed_pct`). Em tiles/s =
## `/ Grid.TILE`.
func get_move_speed() -> float:
	return speed * maxf(0.1, 1.0 + stats.get_mod("move_speed_pct") + riding.bonus()) * ailments.move_factor()

## Direção de movimento pedida ou ZERO.
func get_input_dir() -> Vector2i:
	if _pad_navigating_ui() or not ailments.can_move():
		return Vector2i.ZERO
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if v.length() < MOVE_DEADZONE:
		return Vector2i.ZERO
	return Grid.move_dir(v, _last_axis_vertical)

func _grid_move(delta: float) -> void:
	if _mover.needs_sync():
		_mover.sync()
	_mover.pace = 1.0 if is_dashing() else spell_caster.walk_factor()
	var left := _mover.tick(delta)
	if left >= 0.0:
		stepped.emit(_mover.cell)
	if is_dashing():
		_dash_tick(delta, left)
		velocity = _mover.velocity()
		return
	if not _mover.moving:
		var d := get_input_dir()
		var clicked := false
		if click_move.active():
			if d != Vector2i.ZERO or not _mouse_walks():
				click_move.cancel()
			elif ailments.can_move():
				d = click_move.next_dir()
				clicked = true
		if d != Vector2i.ZERO:
			_facing = d
			_last_move_dir = Vector2(d).normalized()
			if not _try_step(d):
				# Bloqueado: só vira (instantâneo).
				_visual_call("face", [Vector2(d)])
				if clicked:
					click_move.blocked()
			elif left > 0.0:
				# Encadeia: o tempo que sobrou do passo anterior já conta.
				_mover.tick(left)
	velocity = _mover.velocity()

# --- Dash / rolamento (v10) ---------------------------------------------------

## Começa um dash (ou rolamento, `roll`) de até `tiles` tiles a
## `tiles_per_s`, na direção em que o jogador está andando (parado: para
## onde está virado) ou em `dir`. Para antes de parede/criatura. false = nem
## 1 tile livre.
func start_dash(tiles: int, tiles_per_s: float, roll: bool, dir := Vector2i.ZERO) -> bool:
	if is_dashing() or tiles <= 0 or riding.is_mounted() or not ailments.can_move():
		return false
	var d := dir if dir != Vector2i.ZERO else get_input_dir()
	if d == Vector2i.ZERO and _mouse_walks():
		d = Grid.move_dir(mouse_world_position() - global_position)
	if d == Vector2i.ZERO:
		d = _facing if _facing != Vector2i.ZERO else Vector2i(0, 1)
	var from_cell := _mover.cell
	if not Grid.can_step(from_cell, d, self):
		return false
	spell_caster.cancel_channel(true)
	_facing = d
	_last_move_dir = Vector2(d).normalized()
	_dash_dir = d
	_dash_left = tiles
	_dash_speed = tiles_per_s * Grid.TILE
	_dash_roll = roll
	_dash_time = 0.0
	_dash_dur = tiles / tiles_per_s * (Grid.DIAGONAL_COST if (d.x != 0 and d.y != 0) else 1.0)
	if roll:
		stats.invulnerable = true
		_combo_left = 0.0
		_visual_call("begin_evade", [Vector2(d).normalized()])
	_visual_call("face", [Vector2(d)])
	return true

func is_dashing() -> bool:
	return _dash_dir != Vector2i.ZERO

func is_rolling() -> bool:
	return is_dashing() and _dash_roll

func _dash_tick(delta: float, left: float) -> void:
	_dash_time += delta
	# Trava de segurança: nunca fica preso no dash (nem invencível).
	if _dash_time > _dash_dur * 2.0 + 0.5:
		_end_dash()
		return
	if _mover.moving:
		_update_roll_visual()
		return
	if _dash_left <= 0 or not _mover.try_step(_dash_dir, _dash_speed):
		_end_dash()
		return
	_dash_left -= 1
	VFX.spawn("dash_dust", global_position, {"dir": -Vector2(_dash_dir)})
	if left > 0.0:
		_mover.tick(left)
	_update_roll_visual()

## A pose acompanha o passo, inclusive em diagonais e em câmera lenta.
func _update_roll_visual() -> void:
	if _dash_roll:
		_visual_call("advance_evade", [clampf(_dash_time / _dash_dur, 0.0, 1.0)])

func _end_dash() -> void:
	if _dash_roll:
		stats.invulnerable = false
		_visual_call("end_evade")
	var roll := _dash_roll
	_dash_dir = Vector2i.ZERO
	_dash_left = 0
	_dash_roll = false
	triggers.on_dash(roll)

## Passo na direção `d`. Diagonal bloqueada tenta os ortogonais (o eixo
## mais inclinado primeiro) pra não "grudar" em quina com o analógico.
func _try_step(d: Vector2i) -> bool:
	var sp := get_move_speed()
	if _mover.try_step(d, sp):
		return true
	if d.x != 0 and d.y != 0:
		var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		var first := Vector2i(d.x, 0) if absf(v.x) >= absf(v.y) else Vector2i(0, d.y)
		var second := Vector2i(0, d.y) if first.x != 0 else Vector2i(d.x, 0)
		return _mover.try_step(first, sp) or _mover.try_step(second, sp)
	return false

## Tile lógico (destino durante o passo). Usado pelo Grid/IA dos mobs.
func get_cell() -> Vector2i:
	if _mover == null or _mover.needs_sync():
		return Grid.world_to_cell(global_position)
	return _mover.cell

func is_moving() -> bool:
	return _mover != null and _mover.moving

## Centraliza no tile livre mais próximo e reserva (teleportes).
func grid_sync() -> void:
	if is_dashing():
		_end_dash()
	if click_move:
		click_move.cancel()
	if _mover:
		_mover.sync()
		velocity = Vector2.ZERO

## Gamepad navegando numa UI com foco (ex: um botão que ficou focado fora
## de um painel modal): o d-pad/analógico move o foco, não o personagem.
## (Desde a v4 inventário, loja, saque etc. pausam o jogo.)
func _pad_navigating_ui() -> bool:
	return _aim_source == AimSource.PAD and get_viewport().gui_get_focus_owner() != null

func _input(event: InputEvent) -> void:
	# Ao segurar duas direções, a última tecla permite virar sem soltar a anterior.
	if event.is_action_pressed("move_up") or event.is_action_pressed("move_down"):
		_last_axis_vertical = true
	elif event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
		_last_axis_vertical = false
	# Última posição do mouse vista nos eventos (px da viewport) — ver
	# `mouse_world_position`.
	if event is InputEventMouse:
		_mouse_screen = (event as InputEventMouse).position
		_has_mouse_screen = true
	# Detecta o último dispositivo usado (decide a fonte da mira).
	if event is InputEventMouseMotion:
		if (event as InputEventMouseMotion).relative.length() > 1.0:
			_aim_source = AimSource.MOUSE
	elif event is InputEventMouseButton:
		_aim_source = AimSource.MOUSE
	elif event is InputEventJoypadButton:
		_aim_source = AimSource.PAD
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.4:
			_aim_source = AimSource.PAD

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_try_interact()
		return
	if event.is_action_pressed("target_lock"):
		cycle_target_lock()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("mount") and not event.is_echo():
		riding.toggle()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("dodge") and not event.is_echo():
		dodge.start()
		get_viewport().set_input_as_handled()
		return
	# No controle, o 6º espaço divide o botão com o retorno: um toque lança,
	# segurar por RECALL_HOLD s volta.
	if event is InputEventJoypadButton and event.is_action("recall") and not spell_caster.get_spell_id(5).is_empty():
		if event.is_pressed():
			_recall_hold = RECALL_HOLD
		elif _recall_hold > 0.0:
			_recall_hold = 0.0
			spell_caster.cast(5)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("recall") and not event.is_echo():
		recall.toggle()
		get_viewport().set_input_as_handled()
		return
	# v13: poções rápidas (Q/R, D-pad ←/→) — ver Inventory.use_quick.
	for i in Inventory.QUICK_COUNT:
		if event.is_action_pressed("potion_%d" % (i + 1)):
			inventory.use_quick(i)
			get_viewport().set_input_as_handled()
			return
	# Clique esquerdo em cima de um interactable próximo (corpo, NPC...).
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if ClickMove.enabled():
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				click_move.press(mouse_world_position())
				get_viewport().set_input_as_handled()
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				click_move.cancel()
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _try_click_interact():
			get_viewport().set_input_as_handled()
			return
	# Ações cast_1..cast_N no Input Map (N = SpellCaster.MAX_SLOTS).
	for i in SpellCaster.MAX_SLOTS:
		var action := "cast_%d" % (i + 1)
		if event.is_action_pressed(action):
			# Gatilho analógico (LT = cast_3) manda vários eventos de eixo
			# enquanto está apertado: só a borda de descida conta.
			if event is InputEventJoypadMotion and not Input.is_action_just_pressed(action):
				return
			# Também aceita soltar e voltar a segurar durante a descarga.
			if spell_caster.get_spell_id(i) == "chain_lightning" and PerkSystem.rank_mods("chain_lightning").cooldown == 0.0:
				_held_chain_slot = i
			spell_caster.cast(i)
			return

# --- Mira --------------------------------------------------------------------

## Direção da mira (normalizada). Ver cabeçalho. Com alvo travado, aponta
## pro alvo.
func get_aim_direction() -> Vector2:
	var locked := get_locked_target()
	if locked:
		var to_t := locked.global_position - global_position
		if to_t.length() > 1.0:
			return to_t.normalized()
	return _free_aim_direction()

## Direção da mira ignorando a trava (mouse / analógico / movimento).
func _free_aim_direction() -> Vector2:
	var now := Time.get_ticks_msec() / 1000.0
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", STICK_AIM_DEADZONE)
	if stick.length() > STICK_AIM_DEADZONE:
		_stick_dir = stick.normalized()
		_stick_time = now
		_aim_source = AimSource.PAD
		return _stick_dir
	if _aim_source == AimSource.MOUSE:
		var to_mouse := mouse_world_position() - global_position
		if to_mouse.length() > 1.0:
			return to_mouse.normalized()
		return _last_move_dir
	if _stick_dir != Vector2.ZERO and now - _stick_time <= STICK_AIM_HOLD:
		return _stick_dir
	return _last_move_dir

## true quando a mira segue o mouse (a Crosshair usa pra decidir onde ficar).
## Com alvo travado é false (a mira segue o alvo).
func is_aiming_with_mouse() -> bool:
	if get_locked_target():
		return false
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", STICK_AIM_DEADZONE)
	return _aim_source == AimSource.MOUSE and stick.length() <= STICK_AIM_DEADZONE

## Ponto mirado no mundo, até `max_range` do player (magias `at_aim`).
func get_aim_point(max_range: float) -> Vector2:
	var locked := get_locked_target()
	if locked:
		return global_position + (locked.global_position - global_position).limit_length(max_range)
	if is_aiming_with_mouse():
		var to_mouse := mouse_world_position() - global_position
		return global_position + to_mouse.limit_length(max_range)
	return global_position + get_aim_direction() * minf(max_range, PAD_AIM_DISTANCE)

## Mouse em coordenadas de MUNDO. Usa a posição do último evento de mouse
## (mesmo valor que get_global_mouse_position no jogo; também funciona com
## eventos simulados em teste, onde o cursor do SO não existe).
func mouse_world_position() -> Vector2:
	if not _has_mouse_screen:
		return get_global_mouse_position()
	return get_canvas_transform().affine_inverse() * _mouse_screen

## Ponto mirado SEM a trava: mouse, ou à frente do player na direção do
## analógico/movimento. Usado pra escolher o alvo ao travar.
func _free_aim_point() -> Vector2:
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", STICK_AIM_DEADZONE)
	if _aim_source == AimSource.MOUSE and stick.length() <= STICK_AIM_DEADZONE:
		return mouse_world_position()
	return global_position + _free_aim_direction() * PAD_AIM_DISTANCE

# --- Travar mira (v8) --------------------------------------------------------

## Inimigo travado (null se nenhum / se não vale mais).
func get_locked_target() -> Node2D:
	# QA v9: um Object liberado compara IGUAL a null (`!= null` é false), então
	# o teste antigo devolvia a instância liberada (crosshair: "previously
	# freed" quando o alvo some sem morrer). is_instance_valid cobre os dois.
	if not is_instance_valid(_lock_target):
		_lock_target = null
	return _lock_target

## Ação `target_lock`: sem alvo trava no mais perto da mira; com alvo troca
## pro próximo ainda não visitado; sem próximo, solta. Retorna o alvo novo.
func cycle_target_lock() -> Node2D:
	var current := get_locked_target()
	if current == null:
		_lock_visited.clear()
	else:
		_lock_visited.append(current.get_instance_id())
	var aim := _free_aim_point()
	var best: Node2D = null
	var best_d := INF
	for e in lock_candidates():
		if e == current or _lock_visited.has(e.get_instance_id()):
			continue
		var d := aim.distance_to(e.global_position)
		if d < best_d:
			best = e
			best_d = d
	if best == null:
		release_target_lock()
		return null
	_set_lock_target(best)
	return best

## Inimigos que podem ser travados: vivos, até LOCK_RANGE e na tela.
func lock_candidates() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node2D) or not is_instance_valid(e) or not e.is_inside_tree():
			continue
		var n := e as Node2D
		if _is_dead(n) or global_position.distance_to(n.global_position) > LOCK_RANGE or not _on_screen(n):
			continue
		out.append(n)
	return out

## Solta a mira travada (sem alvo, sem marcador).
func release_target_lock() -> void:
	if _lock_target != null and is_instance_valid(_lock_target):
		_lock_target.remove_from_group(LOCK_GROUP)
	if _lock_marker != null and is_instance_valid(_lock_marker):
		_lock_marker.queue_free()
	_lock_target = null
	_lock_marker = null

func _set_lock_target(target: Node2D) -> void:
	release_target_lock()
	_lock_target = target
	target.add_to_group(LOCK_GROUP)
	_lock_marker = TargetMarkerScript.new()
	_lock_marker.name = "TargetLockMarker"
	target.add_child(_lock_marker)
	EventBus.world_event.emit("lock")

## Solta sozinha quando o alvo morre, some, fica longe ou sai da tela.
func _update_target_lock() -> void:
	if _lock_target == null and _lock_marker == null:
		return
	var t := get_locked_target()
	if t == null or not t.is_inside_tree() or _is_dead(t) \
			or global_position.distance_to(t.global_position) > LOCK_BREAK_RANGE or not _on_screen(t):
		release_target_lock()

func _is_dead(n: Node) -> bool:
	var st := n.get_node_or_null("Stats")
	return st == null or bool(st.get("is_dead"))

## O nó está dentro da área visível da tela (câmera atual)?
func _on_screen(n: Node2D) -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var p := n.get_global_transform_with_canvas().origin
	return vp.get_visible_rect().grow(-4.0).has_point(p)

# --- Combate -----------------------------------------------------------------

## Dispara o ataque padrão (clique esquerdo / RT): Golpe corpo a corpo ou a
## magia/ataque escolhido no SpellCaster.
func _primary_attack() -> void:
	if Riding.blocks(self) or Ailments.blocks(self):
		return
	if _follow_perfect():
		return
	if spell_caster.primary_is_melee():
		if _attack_cd <= 0.0:
			# O salto muda de lugar e, com isso, cancela a caçada com o mouse: retoma.
			var prey := click_move.prey()
			var leap := Form.pounce(self, get_aim_direction()) if not is_dashing() else Vector2.ZERO
			if Punch.is_punch(spell_caster.get_primary()):
				_try_punch(leap)
			else:
				_try_attack(leap)
			if leap != Vector2.ZERO and prey and not _is_dead(prey):
				click_move.chase(prey)
	else:
		spell_caster.cast_primary()

## Depois da esquiva perfeita, o golpe padrão vira o que atravessa, para quem
## o liberou (pierce.gd). true = nada mais a fazer agora.
func _follow_perfect() -> bool:
	if spell_caster.follow_up().is_empty():
		return false
	if is_dashing():
		# Espera o fim da esquiva: cortar antes acabaria com a invencibilidade.
		_follow_queued = true
		return true
	var prey := click_move.prey()
	if not spell_caster.cast_follow_up():
		return false
	_attack_cd = float(equipment.melee_profile()["cooldown"])
	# Mudar de lugar cancela a caçada com o mouse: retoma.
	if prey and not _is_dead(prey):
		click_move.chase(prey)
	return true

## Só avança depois do custo pago. A janela extra começa no fim da recarga.
## `wait` = segundos de conjuração antes de o golpe sair (`finish_basic`).
func link_basic(id: String, cd: float, dir: Vector2, wait := 0.0) -> int:
	var key := id + "/" + equipment.get_item("weapon") + "/" + equipment.get_item("shield")
	_combo_step = _combo_step % 4 + 1 if _combo_left > 0.0 and key == _combo_key else 1
	_combo_left = cd + 0.30
	_combo_key = key
	_visual_call("link_basic", [_combo_step, cd, dir, id == "punch", wait])
	if wait <= 0.0:
		finish_basic()
	return _combo_step

func finish_basic() -> void:
	if _combo_step == 4:
		GameAudio.play_fx("combo_finish", -5.0)
		GameAudio.weigh_next_hit()

## Cobra o vigor do golpe básico. Devolve a força que sobra (Rhythm.TIRED sem vigor).
func _pay_attack(cd: float) -> float:
	if stats.spend_stamina(Rhythm.attack_cost(attack_stamina_cost, stats.level) * cd / attack_cooldown * stats.cost_multiplier()):
		return 1.0
	Rhythm.teach()
	return Rhythm.TIRED

## `aim` = direção do golpe depois do salto de uma forma (ZERO = a da mira).
func _try_attack(aim := Vector2.ZERO) -> void:
	# v11: recarga, dano por golpe, crítico, alcance e atordoar vêm do tipo
	# da arma (Equipment.melee_profile / data/weapon_types.json). O vigor do
	# golpe escala com a recarga (mesmo vigor por segundo em toda arma).
	var prof := equipment.melee_profile()
	var cd := float(prof["cooldown"])
	var force := stats.basic_mult() * _pay_attack(cd)
	_attack_cd = cd
	match equipment.melee_skill():
		"unarmed": GameAudio.play_fx("fist", -5)
		"heavy": GameAudio.play_fx("heavy", -5)
		_: GameAudio.play_fx("swing_light" if cd < 0.5 else "swing", -5)
	# Dual wield: os golpes alternam as mãos; o da oposta usa o ataque dela.
	var hand := "main"
	if bool(prof["dual"]):
		hand = "off" if _off_hand_next else "main"
		_off_hand_next = not _off_hand_next
	else:
		_off_hand_next = false
	last_attack_hand = hand
	# FX visual: arco na direção da mira — feedback do swing mesmo se não
	# acertar nada.
	var dir := aim if aim != Vector2.ZERO else get_aim_direction()
	# v14 (W): no dual wield o golpe tem animação própria por mão (a da
	# oposta espelha/troca as facas — CharacterVisual "Dual wield"), cabe na
	# recarga e o arco do MeleeFX sai do lado da mão que golpeia.
	var dual := bool(prof["dual"])
	_visual_call("play_attack", [dir, hand if dual else "", cd])
	var bare := equipment.melee_skill() == "unarmed"
	var strike_id := "punch" if bare else "melee_strike"
	var step := link_basic(strike_id, cd, dir)
	var from_right := hand == "main" if dual else step % 2 == 1
	melee_fx.play(dir, -1 if from_right else 1, step, cd, bare)
	VFX.release(strike_id, SpellDB.get_spell(strike_id), self, dir, -1.0 if hand == "off" else 1.0)
	# O aço canta na lâmina leve. Machado e martelo só deslocam o ar.
	if equipment.melee_skill() != "heavy":
		GameAudio.cast_detail(strike_id, self)
	var hit_any := false
	var cells := melee_cells(dir)
	for body in get_tree().get_nodes_in_group("enemy"):
		if not (body is Node2D) or not body.has_node("Stats"):
			continue
		if Grid.cell_of(body) in cells:
			# Crítico sorteado por alvo (chance/multiplicador da arma somados).
			var dmg := roundi(force * stats.compute_damage(melee_base_damage(hand), "melee", true, equipment.melee_skill(),
				float(prof["crit_chance"]), float(prof["crit_mult"])))
			# v7: efeitos dos itens equipados (lendários) — ver ItemEffects.
			var weapon := WeaponTypes.of_item(equipment.offhand_weapon()) if hand == "off" else String(prof["type"])
			ItemEffects.deal_hit(self, body, dmg, {"basic": true, "heavy": equipment.melee_skill() == "heavy", "impact": weapon if not weapon.is_empty() else "fist",
				"crit_chance": float(prof["crit_chance"]), "crit_mult": float(prof["crit_mult"])})
			hit_any = true
			# v11: martelo de batalha — chance de atordoar.
			var stun_chance := float(prof["stun_chance"])
			if stun_chance > 0.0 and is_instance_valid(body) and not (body.get_node("Stats") as Stats).is_dead 					and (ItemEffects.force_procs or randf() < stun_chance):
				AbilityUtil.stun(body, float(prof["stun_time"]))

## v14 — Soco: arco de 3 tiles à frente (nunca o alcance da lança), dano
## dos punhos (Punch.damage: base + luvas, sem a arma, skill Punhos, +
## punch_damage_pct) e recarga própria (Punch.cooldown, com punch_speed_pct).
## Sem atordoar nem dual wield. Animação: o mesmo golpe (`play_attack`).
func _try_punch(aim := Vector2.ZERO) -> void:
	var cd := Punch.cooldown(stats)
	var force := stats.basic_mult() * _pay_attack(cd)
	_attack_cd = cd
	_off_hand_next = false
	last_attack_hand = "main"
	GameAudio.play_fx("fist", -5)
	var dir := aim if aim != Vector2.ZERO else get_aim_direction()
	_visual_call("play_attack", [dir])
	var step := link_basic("punch", cd, dir)
	melee_fx.play(dir, -1 if step % 2 == 1 else 1, step, cd, true)
	VFX.release("punch", SpellDB.get_spell("punch"), self, dir)
	GameAudio.cast_detail("punch", self)
	var cells := melee_cells(dir, 1)
	for body in get_tree().get_nodes_in_group("enemy"):
		if not (body is Node2D) or not body.has_node("Stats"):
			continue
		if Grid.cell_of(body) in cells:
			ItemEffects.deal_hit(self, body, Punch.damage(self, stats, true, force), {"basic": true, "impact": "fist"})

## Dano base do golpe corpo a corpo (antes da skill): (base + ataque da arma)
## × fator do tipo (sem arma: + UNARMED_BONUS, fator 1). A skill é a da arma
## (Equipment.melee_skill). v11: fator = recarga / recarga de referência ×
## dps_mult (WeaponTypes.hit_mult) — faca bate menos e mais rápido que a
## espada longa, com dano por segundo parecido. `hand = "off"` usa o ataque
## da faca da mão oposta.
func melee_base_damage(hand: String = "main") -> int:
	var w := equipment.get_item("weapon")
	var bonus := UNARMED_BONUS if w.is_empty() else 0
	var raw := melee_damage + equipment.get_attack("melee", hand) + bonus
	return int(round(raw * float(equipment.melee_profile()["hit_mult"])))

## Tiles que o golpe melee acerta: o tile vizinho na direção `aim` (8
## direções) e os 2 vizinhos dele em volta do player (arco de 3 tiles —
## ex.: mirando à direita acerta direita, direita-cima e direita-baixo).
## v11: lança (`reach` 2) acerta 2 tiles em LINHA na direção mirada (o
## segundo só se o primeiro não for parede).
## v14: `reach_override` >= 0 ignora o alcance da arma (Soco = arco de 3).
func melee_cells(aim: Vector2, reach_override: int = -1) -> Array[Vector2i]:
	var d := Grid.dir8(aim)
	if d == Vector2i.ZERO:
		d = _facing
	var c := get_cell()
	var reach := int(equipment.melee_profile()["reach"]) if equipment else 0
	if reach_override >= 0:
		reach = reach_override
	if reach >= 2:
		var line: Array[Vector2i] = []
		for k in range(1, reach + 1):
			var cell := c + d * k
			line.append(cell)
			if Grid.has_map() and not Grid.is_walkable(cell):
				break
		return line
	var i := Grid.DIRS8_RING.find(d)
	var out: Array[Vector2i] = [c + d]
	if i >= 0:
		out.append(c + Grid.DIRS8_RING[(i + 1) % 8])
		out.append(c + Grid.DIRS8_RING[(i + 7) % 8])
	return out

## Chama um método do CharacterVisual (nó filho "Visual") se existir.
func _visual_call(method: String, args: Array = []) -> bool:
	var visual := get_node_or_null("Visual")
	if visual and visual.has_method(method):
		visual.callv(method, args)
		return true
	return false

# --- Classe / personagem (v9: sem classe) -------------------------------------

## Aplica a BASE do personagem (`adventurer` em classes.json — o arquétipo
## `class_id` não muda stats, só o nome) e zera skills, barra e talentos
## (o load do save / start_new_character preenchem depois). Idempotente.
func apply_class(class_id: String) -> void:
	var def := PlayerClassDB.get_class_def(class_id)
	if def.is_empty():
		return
	ailments.clear()
	triggers.reset()
	stats.set_skills({}, 0)
	var stats_dict: Dictionary = def.get("stats", {})
	stats.apply_class_stats(stats_dict, def.get("stats_per_level", {}))
	melee_damage = int(def.get("melee_damage", melee_damage))
	# Ataque padrão volta pro padrão (o load do save restaura depois).
	spell_caster.primary = ""
	spell_caster.counter = ""
	release_target_lock()
	attack_stamina_cost = float(def.get("attack_stamina_cost", attack_stamina_cost))
	var loadout_raw: Array = def.get("loadout", [])
	var loadout: Array[String] = []
	for s in loadout_raw:
		loadout.append(String(s))
	spell_caster.set_loadout(loadout)
	PerkSystem.reset_state()
	EventBus.class_applied.emit(class_id)
	EventBus.loadout_changed.emit()

## v9 — partida nova: aplica a base, as skills da criação (`skills` =
## {skill_id: pontos}, ver Stats.is_valid_creation), o arquétipo e o kit
## inicial (2 skills mais altas). Retorna o id do arquétipo.
## `origin` = classe onde ele nasce na roda de talentos ("" = a mais parecida).
func start_new_character(skills: Dictionary, origin := "") -> String:
	var arch := PlayerClassDB.closest_archetype(skills)
	GameState.set_archetype(arch)
	apply_class(arch)
	PerkSystem.set_origin(origin if not origin.is_empty() else arch)
	stats.set_skills(skills, 0)
	# Máximos novos (skills dão vida/mana/vigor): começa cheio.
	stats.hp = stats.max_hp
	stats.mana = stats.max_mana
	stats.stamina = stats.max_stamina
	stats.refresh()
	grant_starting_inventory(arch)
	return arch

## Concede o kit inicial (equipamento, itens, barra e ataque padrão) pelas
## skills atuais (PlayerClassDB.starting_kit). Só em partida nova — no load
## o inventário vem do save. `_class_id` ficou por compatibilidade.
func grant_starting_inventory(_class_id: String = "") -> void:
	var kit := PlayerClassDB.starting_kit(stats.get_skills())
	equipment.clear()
	var start_eq: Dictionary = kit.get("equipment", {})
	for slot in start_eq.keys():
		equipment.equip_direct(String(start_eq[slot]))
	for entry in kit.get("items", []):
		var item_id := String(entry.get("item_id", ""))
		var count := int(entry.get("count", 1))
		if not item_id.is_empty() and count > 0:
			inventory.add_item(item_id, count)
	var lo: Array[String] = []
	for sid in kit.get("loadout", []):
		lo.append(String(sid))
	spell_caster.set_loadout(lo)
	spell_caster.primary = String(kit.get("primary", ""))
	EventBus.loadout_changed.emit()

## Skills mudaram (ponto gasto, level up, load): recalcula o arquétipo
## informativo.
func _on_skills_changed() -> void:
	if stats.total_skill_points() > 0:
		GameState.set_archetype(PlayerClassDB.closest_archetype(stats.get_skills()))

# --- Interação ---------------------------------------------------------------

## Interface `interactable` (NPCs, corpos, baús, saídas de mapa...):
##  - nó (Node2D) no grupo "interactable";
##  - `interact(player: Node)` — obrigatório;
##  - `can_interact(player: Node) -> bool` — opcional (false = ignorado);
##  - `interact_range: float` — opcional (padrão INTERACT_RANGE);
##  - `get_interact_label() -> String` — opcional (texto de prompt).
## Escolhe o mais próximo dentro do alcance. Sem física de propósito: só 1
## alvo por vez, mesmo com vários sobrepostos.
func _try_interact() -> bool:
	var target := find_interactable_near(global_position, -1.0)
	if target == null:
		return false
	target.interact(self)
	return true

## Interactable mais próximo de `point`. `radius < 0` = usa o alcance de
## cada um em relação ao player.
func find_interactable_near(point: Vector2, radius: float) -> Node2D:
	var nearest: Node2D = null
	var nearest_dist := INF
	for node in get_tree().get_nodes_in_group("interactable"):
		if not (node is Node2D) or not node.has_method("interact") or not node.is_inside_tree():
			continue
		if node.has_method("can_interact") and not node.can_interact(self):
			continue
		var n2d := node as Node2D
		var max_d := radius
		if max_d < 0.0:
			max_d = float(n2d.get("interact_range")) if n2d.get("interact_range") != null else INTERACT_RANGE
		var d := point.distance_to(n2d.global_position)
		if d > max_d:
			continue
		# Ao usar a tecla de interação, dê prioridade ao balcão, baú ou saída.
		if radius < 0 and node.has_meta("resident"):
			d += INTERACT_RANGE * 2
		if d < nearest_dist:
			nearest = n2d
			nearest_dist = d
	return nearest

func _try_click_interact() -> bool:
	var target := find_interactable_near(get_global_mouse_position(), CLICK_PICK_RADIUS)
	if target == null or global_position.distance_to(target.global_position) > CLICK_INTERACT_RANGE:
		return false
	_suppress_attack = true
	target.interact(self)
	return true

# --- Eventos -----------------------------------------------------------------

## O flash vermelho de dano é do Visual (CharacterVisual escuta
## Stats.damaged sozinho e chama play_hurt) — aqui só o relay pro EventBus.
func _on_damaged(amount: int, source: Node) -> void:
	EventBus.player_damaged.emit(amount, source)

func _on_enemy_killed(_enemy: Node, xp_reward: int) -> void:
	stats.reward_xp(xp_reward)

## Cada level dá 2 pontos de talento (PerkSystem ouve player_leveled_up) e 1
## ponto de skill (Stats.add_xp — v9; skill não sobe mais pelo uso); o HUD
## mostra a faixa "Nível N" e o selo de pontos (v8, sem janela modal).
func _on_leveled_up(new_level: int) -> void:
	EventBus.player_leveled_up.emit(new_level)

## Cai e espera a tela de morte (scenes/ui/death_screen.gd), que pausa o jogo
## e chama `revive_at`. Sem a tela (cena de teste solta), revive na hora.
func _on_died() -> void:
	_combo_left = 0.0
	click_move.cancel()
	release_target_lock()
	if is_dashing():
		_end_dash()
	velocity = Vector2.ZERO
	EventBus.player_died.emit()
	var screen := get_tree().get_first_node_in_group("death_screen")
	if screen:
		_visual_call("play_death")
		screen.open()
	else:
		revive_at(_spawn_position)

func _fit_camera() -> void:
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.zoom = GameOptions.camera_zoom()

## Partida nova fora do PlayerSpawn da cena (main.gd): já nasce em `cell`.
func begin_at(cell: Vector2i) -> void:
	Grid.release_all(self)
	_mover.teleport(Grid.cell_to_world(Grid.nearest_free(cell, self)))
	_spawn_position = global_position
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.reset_smoothing()

## Volta à vida em `pos`: barras cheias, de pé, sem alvo nem efeitos ruins.
func revive_at(pos: Vector2) -> void:
	release_target_lock()
	ailments.clear()
	triggers.clear()
	dodge.reset()
	stats.clear_negative_effects()
	stats.restore_full()
	_stand_up()
	Grid.release_all(self)
	_mover.teleport(pos)
	velocity = Vector2.ZERO
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.reset_smoothing()

## Desfaz a queda do `play_death` do Visual.
func _stand_up() -> void:
	var visual := get_node_or_null("Visual")
	if visual == null or not visual.get("_dead"):
		return
	if visual._fx_tween:
		visual._fx_tween.kill()
	visual._dead = false
	visual._action = ""
	visual._anim = "walk"
	visual._frame = 0
	visual._frame_time = 0.0
	visual._rig.rotation = 0.0
	visual._rig.modulate = Color.WHITE
	if visual._fallback_body:
		visual._fallback_body.modulate = Color.WHITE
	visual._apply_frame()

# --- Save --------------------------------------------------------------------

func serialize() -> Dictionary:
	return {
		# Sempre o centro do tile lógico (mesmo no meio de um passo).
		"position": [Grid.cell_to_world(get_cell()).x, Grid.cell_to_world(get_cell()).y],
		"stats": stats.serialize(),
		"inventory": inventory.serialize(),
		"equipment": equipment.serialize(),
		"spells": spell_caster.serialize(),
		"perks": PerkSystem.serialize(),
	}

func deserialize(data: Dictionary) -> void:
	ailments.clear()
	triggers.reset()
	var pos: Array = data.get("position", [0, 0])
	if pos.size() >= 2:
		global_position = Vector2(float(pos[0]), float(pos[1]))
		grid_sync()
	# Perks ANTES dos stats: os modificadores (ex: +HP máximo) precisam
	# estar no Stats quando o HP salvo é restaurado (senão seria cortado).
	# Save antigo sem "perks" ganha level-1 pontos (PerkSystem.deserialize).
	var saved_level := int(data.get("stats", {}).get("level", stats.level))
	PerkSystem.deserialize(data.get("perks", {}), saved_level)
	if data.has("stats"):
		stats.deserialize(data["stats"])
	if PerkSystem.origin.is_empty():
		PerkSystem.set_origin(PlayerClassDB.closest_archetype(stats.get_skills()))
	_stand_up()
	if data.has("inventory"):
		inventory.deserialize(data["inventory"])
	# Saves antigos (sem estes campos) ficam com o equipamento vazio e o
	# loadout padrão da classe aplicado em apply_class.
	if data.has("equipment"):
		equipment.deserialize(data["equipment"])
	else:
		equipment.clear()
	if data.has("spells"):
		spell_caster.deserialize(data["spells"])
	# Tira da barra magias que não vêm da classe nem de perk comprado (ex:
	# aprendidas por pergaminho num save antigo).
	PerkSystem.sanitize_loadout()
