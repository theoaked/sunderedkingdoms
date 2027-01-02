extends CharacterBody2D
class_name Enemy
## AI básica de inimigo: parado fora do aggro range; persegue o player até
## o attack range; ataca em cooldown enquanto encostado. Ao morrer: rola o
## loot, emite `EventBus.enemy_killed` (XP / quests kill), toca a animação de
## morte do `Visual` (CharacterVisual, se existir) e deixa um `Corpse`
## lootável no lugar com o loot rolado. Não dropa mais pickups no chão.
##
## Mobs com bloco `ranged` em mobs.json (goblin_archer, necromancer) param
## no `attack_range` (maior) e disparam um Projectile hostil em vez de bater.
##
## Grade (v4, estilo Tibia — ver `Grid`/`GridMover`): anda tile a tile, 1
## criatura por tile (reserva o destino no início do passo). Persegue com
## A* (`Grid.find_path`, desviando de paredes e de outras criaturas),
## recalculando só quando o alvo muda de tile, a cada `PATH_REFRESH_STEPS`
## passos ou quando o próximo passo é bloqueado. Melee = alvo num dos 8
## tiles vizinhos. Ranged = atira se o alvo está a ≤ `attack_range` px com
## linha de visão (`Grid.has_line_of_sight`); se o alvo chega a menos de
## `RANGED_MIN_TILES`, recua um tile. Velocidade em tiles/s =
## `move_speed × slow / 32` (o BossBehavior muda `move_speed` na fúria).
## O leash do EnemySpawner chama `return_tick` com a física desligada.
##
## Hooks visuais (opcionais, via nó filho "Visual"): set_motion(velocity),
## play_attack(dir), play_shoot(dir), play_hurt(), play_death() →
## signal death_finished.
##
## GOLPE EM TRÊS TEMPOS: com o bloco `swing` no mobs.json, o golpe corpo a corpo
## prepara, bate e recupera (EnemySwing). Sem o bloco, bate na hora.
##
## NEUTRALIDADE: espécie com `"neutral": true` no mobs.json fica tranquila
## (`is_calm()`) e só passeia perto da origem. Dano de qualquer fonte provoca
## apenas ESTE animal, que reage ao autor. Volta a ficar tranquilo ao
## terminar o retorno à origem ou ao renascer. Dentro de masmorras todas as
## espécies continuam agressivas.
##
## LEVEL DO MOB (v7). Cada mob tem um `level` próprio. O EnemySpawner sorteia
## o level na faixa da região (`WorldRegions`, data/regions.json) ou usa o
## `fixed_level` dele; mob sem level pré-setado (lacaio de chefe, mob posto à
## mão) usa o level base do mobs.json "puxado" para dentro da faixa da região
## (clamp); fora de qualquer região = level base. Os números do mobs.json são
## os stats NO level base (`level` do mobs.json). A escala é uma fórmula única:
##
##   f(L)   = 1 + 0.04·(L−1) + 0.002·(L−1)²          (f(1) = 1)
##   razão  = f(level) / f(level_base)
##   HP     = max_hp × razão          dano = attack_damage × razão
##   XP     = xp_reward × razão       defesa = defense × √razão
##   velocidade = move_speed × clamp(1 + 0.003·(level − base), 0.9, 1.15)
##   cooldown de ataque, alcance e aggro não mudam.
##
## f(L): 1→1,00 | 5→1,19 | 10→1,52 | 20→2,48 | 30→3,84 | 60→10,32 | 100→24,56
## Nos níveis baixos cresce ~5%/level (parecido com o HP do player, que sobe
## linear por level), então luta "do mesmo level" fica parecida; o termo
## quadrático faz um mob nv 60 matar um player nv 10 em poucos golpes.
## Tabela de exemplo no relatório da v7 e em tools/check_regions_v7.gd.

const CORPSE_SCENE := preload("res://scenes/combat/corpse.tscn")
const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")
## Espera máxima pelo `death_finished` do Visual antes de trocar pelo corpo.
const DEATH_ANIM_TIMEOUT := 2.0
## Recalcula o caminho pelo menos a cada N passos.
const PATH_REFRESH_STEPS := 4
## Sem caminho/passo possível: espera isto (s) antes de rodar o A* de novo.
const REPATH_FAIL_WAIT := 0.35
## Mob à distância recua se o alvo chegar mais perto que isto (tiles).
const RANGED_MIN_TILES := 4
## v10: depois de engajar (alvo entrou no aggro_range), persegue até
## aggro_range × CHASE_MULT antes de desistir.
const CHASE_MULT := 2.2
## Ferido pelo player ou aliado, persegue por este tempo a qualquer distância.
const HURT_ALERT := 6.0
## Colisão (CharacterBody2D) no máximo deste tamanho — cabe no tile. Só
## serve pra projéteis/áreas; o movimento é pela grade.
const MAX_COLLISION := 26.0

## Emitido ao terminar cada passo (célula nova). Contrato v4.
signal stepped(cell: Vector2i)
## Neutro provocado que desistiu da perseguição (o spawner o leva de volta).
signal gave_up

@export var enemy_id: String = "rat"
@export var move_speed: float = 60.0
@export var aggro_range: float = 220.0
## Só vale para mobs ranged (distância de tiro em px). Corpo a corpo, na
## grade v4, ataca quando está num tile vizinho (cell_distance <= 1).
@export var attack_range: float = 28.0
@export var attack_damage: int = 4
@export var attack_cooldown: float = 1.4
@export var xp_reward: int = 25
## Level real do mob (v7). 0 = automático (região/base; ver topo do script).
## O EnemySpawner pré-seta antes do _ready.
@export var level: int = 0

## Coeficientes da fórmula de escala (ver topo do script).
const LEVEL_LINEAR := 0.04
const LEVEL_QUAD := 0.002
const LEVEL_SPEED_PER := 0.003
const LEVEL_SPEED_MIN := 0.9
const LEVEL_SPEED_MAX := 1.15

## Level base do mobs.json (onde os stats do JSON valem).
var base_level: int = 1
## Rank do mobs.json ("normal" | "elite" | "boss").
var rank: String = "normal"
## Região (WorldRegions) onde o mob nasceu ({} = nenhuma).
var region: Dictionary = {}

@onready var stats: Stats = $Stats
@onready var hp_bar: ProgressBar = $HPBar
@onready var melee_fx: Node2D = $MeleeFX
@onready var body: ColorRect = get_node_or_null("Body") as ColorRect
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

const HURT_FLASH_COLOR := Color(1, 1, 1, 1)
const HURT_FLASH_DURATION := 0.12

## Lentidão mais forte que isto é atordoamento (AbilityUtil.stun).
## Parte dos golpes leves e tiros que deixa o elemento da criatura no jogador.
const ELEMENT_CHANCE := 0.35
const States := preload("res://scripts/combat/states.gd")
const STUN_FACTOR := 0.1
## Depois de um atordoamento, chefe com golpe preparado só fica lento por este
## tempo (s): sem isto, atordoar em sequência o deixaria sem atacar.
const BOSS_STUN_GRACE := 4.0

const EnemyVoice := preload("res://scripts/enemies/enemy_voice.gd")
const EnemySwing := preload("res://scripts/enemies/enemy_swing.gd")
## null = golpe sem preparação.
var swing: EnemySwing
var _stun_guard := 0.0
var _voice: EnemyVoice
var _target: Node2D
var _attack_cd: float = 0.0
var _base_color: Color
var _hurt_tween: Tween
# Config de ataque à distância (`ranged` do mobs.json). Vazio = melee.
var _ranged: Dictionary = {}
# Chance de crítico e efeitos do golpe (`crit_chance`, `on_hit` do mobs.json).
var _crit_chance := 0.0
var _on_hit: Array = []
# Lentidão temporária (ice_lance). Multiplica move_speed enquanto ativa.
var _slow_factor: float = 1.0
var _slow_time: float = 0.0
# Morte em andamento (animação tocando); evita processar IA/morrer 2x.
var _dying: bool = false
var _corpse_spawned: bool = false

## Tile lógico atual (durante o passo = tile de destino). Contrato v4.
var current_cell: Vector2i:
	get:
		return _mover.cell if _mover else Grid.world_to_cell(global_position)
var _mover: GridMover
var _path: Array[Vector2i] = []
var _path_goal := Vector2i(-99999, -99999)
var _steps_since_path := 0
var _repath_wait := 0.0

## Passeio da criatura tranquila: raio (células) e pausa entre passos (s).
const WANDER_RADIUS := 3
const WANDER_SPEED := 0.45
var neutral := false
var _provoked := false
var _aggressor: Node2D
var _home := Vector2i.ZERO
var _wander_wait := 0.0

func _ready() -> void:
	add_to_group("enemy")
	_mover = GridMover.new(self)
	tree_exiting.connect(func(): Grid.release_all(self))
	stats.died.connect(_on_died)
	stats.hp_changed.connect(_on_hp_changed)
	stats.damaged.connect(_on_damaged)
	stats.impact_received.connect(_on_impact)
	# Aplicar config DEPOIS de conectar signals: _apply_mob_config chama
	# stats.refresh() pra a HPBar receber os valores corretos.
	_apply_mob_config()
	neutral = bool(MobDB.get_mob(enemy_id).get("neutral", false)) and not _in_dungeon()
	_home = Grid.world_to_cell(global_position)
	_wander_wait = randf_range(1.0, 5.0)
	_voice = EnemyVoice.new(enemy_id, rank == "boss")
	_base_color = body.color if body else Color.WHITE
	hp_bar.max_value = stats.max_hp
	hp_bar.value = stats.hp
	hp_bar.visible = false

## Aplica a definição do mob (MobDB) — stats de combate, cor/tamanho do
## Body e shape de colisão. Permite que um único enemy.tscn vire qualquer
## mob baseado no `enemy_id` (que o spawner pré-seta antes do _ready).
func _apply_mob_config() -> void:
	var mob := MobDB.get_mob(enemy_id)
	if mob.is_empty():
		if level <= 0:
			level = 1
		base_level = level
		stats.level = level
		return
	base_level = maxi(1, int(mob.get("level", 1)))
	rank = String(mob.get("rank", "normal"))
	_resolve_level()
	var ratio := level_ratio(level, base_level)
	move_speed = float(mob.get("move_speed", move_speed)) * speed_mult(level, base_level)
	aggro_range = float(mob.get("aggro_range", aggro_range))
	attack_range = float(mob.get("attack_range", attack_range))
	attack_damage = maxi(1, int(round(float(mob.get("attack_damage", attack_damage)) * ratio)))
	attack_cooldown = float(mob.get("attack_cooldown", attack_cooldown))
	xp_reward = maxi(1, int(round(float(mob.get("xp_reward", xp_reward)) * ratio)))
	_ranged = mob.get("ranged", {})
	_crit_chance = float(mob.get("crit_chance", 0.0))
	_on_hit = mob.get("on_hit", [])
	if mob.has("swing"):
		swing = EnemySwing.new(self, mob["swing"], mob.get("reach", {}))
	stats.defense = int(round(float(mob.get("defense", 0)) * sqrt(ratio)))
	stats.level = level
	var max_hp_base := int(mob.get("max_hp", 0))
	if max_hp_base <= 0:
		max_hp_base = stats.max_hp
	var scaled_hp := maxi(1, int(round(max_hp_base * ratio)))
	stats.max_hp = scaled_hp
	stats.hp = scaled_hp
	stats.refresh()
	var visual: Dictionary = mob.get("visual", {})
	if visual.has("body_color") and body:
		var c: Array = visual["body_color"]
		var alpha := float(c[3]) if c.size() > 3 else 1.0
		body.color = Color(float(c[0]), float(c[1]), float(c[2]), alpha)
	if visual.has("body_size"):
		var sz: Array = visual["body_size"]
		var w := float(sz[0])
		var h := float(sz[1])
		# v4: cabe num tile (o visual pode ser maior, ex.: troll/chefes).
		var k := minf(1.0, MAX_COLLISION / maxf(w, h))
		w *= k
		h *= k
		if body:
			body.offset_left = -w / 2.0
			body.offset_top = -h / 2.0
			body.offset_right = w / 2.0
			body.offset_bottom = h / 2.0
		# Duplicar a shape porque ela vem como sub_resource compartilhada
		# entre todas as instâncias de enemy.tscn — modificar in-place
		# bagunçaria os outros mobs.
		var rect := collision_shape.shape.duplicate() as RectangleShape2D
		rect.size = Vector2(w, h)
		collision_shape.shape = rect
		# HPBar acima do body. Largura proporcional ao mob.
		var bar_w := maxf(28.0, w + 8.0)
		var bar_y := -h / 2.0 - 6.0
		hp_bar.offset_left = -bar_w / 2.0
		hp_bar.offset_right = bar_w / 2.0
		hp_bar.offset_top = bar_y - 4.0
		hp_bar.offset_bottom = bar_y

## Decide o level real: pré-setado (spawner) > base puxado para a faixa da
## região > base.
func _resolve_level() -> void:
	region = _region_here()
	if level > 0:
		return
	level = base_level
	if not region.is_empty() and not WorldRegions.is_safe(region):
		var r := WorldRegions.level_range(region)
		level = clampi(base_level, r.x, r.y)

func _region_here() -> Dictionary:
	return WorldRegions.region_of_node(self)

## f(L) da fórmula de escala (ver topo do script).
static func level_factor(lv: int) -> float:
	var n := float(maxi(1, lv) - 1)
	return 1.0 + LEVEL_LINEAR * n + LEVEL_QUAD * n * n

## Multiplicador de HP/dano/XP de um mob de level base `base` no level `lv`.
static func level_ratio(lv: int, base: int) -> float:
	return level_factor(lv) / level_factor(base)

static func speed_mult(lv: int, base: int) -> float:
	return clampf(1.0 + LEVEL_SPEED_PER * (lv - base), LEVEL_SPEED_MIN, LEVEL_SPEED_MAX)

## Stats previstos de `mob_id` no level `lv` (UI/testes): {hp, damage, xp, defense, speed}.
static func stats_at_level(mob_id: String, lv: int) -> Dictionary:
	var mob := MobDB.get_mob(mob_id)
	var base := maxi(1, int(mob.get("level", 1)))
	var ratio := level_ratio(lv, base)
	return {
		"hp": maxi(1, int(round(float(mob.get("max_hp", 100)) * ratio))),
		"damage": maxi(1, int(round(float(mob.get("attack_damage", 4)) * ratio))),
		"xp": maxi(1, int(round(float(mob.get("xp_reward", 25)) * ratio))),
		"defense": int(round(float(mob.get("defense", 0)) * sqrt(ratio))),
		"speed": float(mob.get("move_speed", 60.0)) * speed_mult(lv, base),
	}

func _physics_process(delta: float) -> void:
	if _dying:
		# Termina o passo em andamento (o corpo fica no centro do tile).
		_mover.tick(delta)
		velocity = Vector2.ZERO
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_stun_guard = maxf(0.0, _stun_guard - delta)
	_fear = maxf(0.0, _fear - delta)
	_repath_wait = maxf(0.0, _repath_wait - delta)
	_wander_wait = maxf(0.0, _wander_wait - delta)
	_rush_left = maxf(0.0, _rush_left - delta)
	_hurt_alert = maxf(0.0, _hurt_alert - delta)
	if _slow_time > 0.0:
		_slow_time = maxf(0.0, _slow_time - delta)
		if _slow_time == 0.0:
			_slow_factor = 1.0
	if swing:
		if swing.is_flying():
			swing.tick(delta)
			if swing.is_flying():
				return
		else:
			swing.rest(delta)
	if _mover.needs_sync():
		_mover.sync()
	var left := _mover.tick(delta)
	if left >= 0.0:
		_steps_since_path += 1
		stepped.emit(_mover.cell)
	if swing and swing.busy():
		swing.tick(delta)
	elif not _mover.moving:
		_think(maxf(left, 0.0))
	velocity = _mover.velocity()
	_visual_call("set_motion", [velocity])

## Velocidade atual (px/s) com lentidão.
func get_move_speed() -> float:
	var pace := move_speed
	if _rush_left > 0.0:
		pace = maxf(pace, minf(pace * RUSH.mult, RUSH.top))
	return pace * _slow_factor

## Corpo a corpo atingido de longe corre até quem atirou. Chefes têm golpes
## próprios para isso; `top` fica abaixo do passo do jogador (140).
const RUSH := {"mult": 2.2, "top": 132.0, "time": 2.5, "from": 96.0}
var _rush_left := 0.0

func is_rushing() -> bool:
	return _rush_left > 0.0

func _rush_at(source: Node) -> void:
	if not _ranged.is_empty() or rank == "boss" or not (source is Node2D) or not source.is_in_group("player") \
			or global_position.distance_to(source.global_position) < RUSH.from:
		return
	if _rush_left <= 0.0:
		_voice.play(global_position, EnemyVoice.Cue.ALERT)
		VFX.spawn("dash_dust", global_position, {"dir": (global_position - source.global_position).normalized()})
	_rush_left = RUSH.time

## Tile lógico (destino durante o passo).
func get_cell() -> Vector2i:
	if _mover == null or _mover.needs_sync():
		return Grid.world_to_cell(global_position)
	return _mover.cell

func is_moving() -> bool:
	return _mover != null and _mover.moving

func _in_dungeon() -> bool:
	var n := get_parent()
	while n != null:
		if n is GameMap:
			return (n as GameMap).is_dungeon
		n = n.get_parent()
	return false

## Neutro que ninguém atacou: não é alvo de ataques automáticos.
func is_calm() -> bool:
	return neutral and not _provoked

## Vale para qualquer nó (alvos de testes e aliados não têm `is_calm`).
static func node_is_calm(n: Node) -> bool:
	return n != null and n.has_method("is_calm") and bool(n.call("is_calm"))

func provoke(source: Node) -> void:
	if not neutral or _dying:
		return
	if source is Node2D and (source.is_in_group("player") or source.is_in_group("ally")):
		_aggressor = source
	if not _provoked:
		_provoked = true
		_voice.play(global_position, EnemyVoice.Cue.ALERT)
	_engaged = true

func is_slowed() -> bool:
	return _slow_factor < 1.0

## Passo do golpe leve (EnemySwing).
func lunge(d: Vector2i, px_speed: float) -> bool:
	return _mover.try_step(d, px_speed)

func is_stunned() -> bool:
	return _slow_time > 0.0 and _slow_factor <= STUN_FACTOR

func calm_down() -> void:
	_provoked = false
	_aggressor = null
	_engaged = false
	_hurt_alert = 0.0

func _wander(left: float) -> void:
	_path.clear()
	if _wander_wait > 0.0:
		return
	_wander_wait = randf_range(1.5, 5.0)
	var d: Vector2i = Grid.DIRS8[randi() % 4]
	var c := _mover.cell + d
	if Grid.cell_distance(c, _home) > WANDER_RADIUS or not Grid.has_map() \
			or WorldRegions.is_safe(WorldRegions.region_at(WorldManager.current_map_id, c)):
		return
	if _mover.try_step(d, get_move_speed() * WANDER_SPEED) and left > 0.0:
		_mover.tick(left)

## Decide o próximo passo/ataque (só parado no centro de um tile).
func _think(left: float) -> void:
	if _fear > 0.0 and is_instance_valid(_fear_of):
		_path.clear()
		_step_away(Grid.cell_of(_fear_of), left)
		return
	if is_calm():
		_wander(left)
		return
	_target = _pick_target()
	if _target == null:
		_path.clear()
		return
	# v9 (T1, scripts/abilities): alvo invisível = perde o aggro e não vê;
	# provocado (meta v9_taunted) persegue mesmo fora do aggro_range.
	var taunted := has_meta(&"v9_taunted")
	if _target.has_meta(&"v9_invisible") and not taunted:
		_path.clear()
		return
	var to_target := _target.global_position - global_position
	var distance := to_target.length()
	if distance <= aggro_range:
		if not _engaged:
			_voice.play(global_position, EnemyVoice.Cue.ALERT)
		_engaged = true
	elif not taunted and _hurt_alert <= 0.0 and (not _engaged or distance > aggro_range * CHASE_MULT):
		_engaged = false
		_path.clear()
		if neutral:
			if gave_up.get_connections().is_empty():
				calm_down()
			else:
				gave_up.emit()
		return
	var my := _mover.cell
	var tc := Grid.cell_of(_target)
	var cd := Grid.cell_distance(my, tc)
	if _ranged.is_empty():
		if cd <= 1:
			_rush_left = 0.0
			_try_attack(to_target)
		elif swing and _attack_cd <= 0.0 and swing.try_reach(_target):
			_attack_cd = attack_cooldown
			_voice.play(global_position, EnemyVoice.Cue.ATTACK)
		else:
			_advance_toward(tc, left, get_move_speed())
		return
	# À distância: atira com linha de visão; recua se o alvo colar.
	if distance <= attack_range and Grid.has_line_of_sight(my, tc):
		if cd < RANGED_MIN_TILES and _attack_cd > 0.0 and _step_away(tc, left):
			return
		_try_attack(to_target)
	else:
		_advance_toward(tc, left, get_move_speed())

## v9 (T2): alvo = o mais perto entre o player e os aliados invocados
## (grupo "ally", só dentro do aggro). Player com o modificador
## `untargetable` (forma de sombra) é ignorado.
func _pick_target() -> Node2D:
	if neutral and is_instance_valid(_aggressor) and _aggressor.is_inside_tree():
		# Reage a quem atacou, enquanto essa fonte existir e puder ser alvo.
		var ast := _aggressor.get_node_or_null("Stats") as Stats
		if ast != null and not ast.is_dead and ast.get_mod("untargetable") <= 0.0:
			return _aggressor
	var best: Node2D = null
	var best_d := INF
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p != null:
		var pst := p.get_node_or_null("Stats")
		if pst == null or not pst.has_method("get_mod") or float(pst.call("get_mod", "untargetable")) <= 0.0:
			best = p
			best_d = global_position.distance_to(p.global_position)
	for a in get_tree().get_nodes_in_group("ally"):
		if not (a is Node2D) or not a.has_method("is_alive") or not a.call("is_alive"):
			continue
		var d := global_position.distance_to((a as Node2D).global_position)
		if d <= aggro_range and d < best_d:
			best = a
			best_d = d
	return best

## v10: perseguindo (alvo já entrou no aggro). O leash do spawner zera.
var _engaged := false
var _hurt_alert := 0.0

func disengage() -> void:
	_engaged = false
	_hurt_alert = 0.0
	if swing:
		swing.cancel()

func _try_attack(to_target: Vector2) -> void:
	if _attack_cd > 0.0:
		_visual_call("face", [to_target])
		return
	if swing and is_stunned():
		return
	_attack_cd = attack_cooldown
	_voice.play(global_position, EnemyVoice.Cue.ATTACK)
	if not _ranged.is_empty():
		var shot := "bow"
		match _ranged.get("fx", "enemy_arrow"):
			"dark_bolt": shot = "shadow"
			"fire_bolt": shot = "fire"
			"ice_lance": shot = "ice"
		GameAudio.at(shot, global_position, -6, .95)
		_visual_call("play_shoot", [to_target])
		_shoot(to_target)
	elif swing:
		swing.start(_target)
	else:
		GameAudio.at(_voice.melee_sound(), global_position, -6, .92)
		_visual_call("play_attack", [to_target])
		melee_fx.play(to_target)
		if _target.has_node("Stats"):
			strike(_target, attack_damage)

## O golpe preparado saiu (EnemySwing) e pegou `victims` (vazio = errou).
func swing_hit(aim: Vector2, victims: Array[Node2D], power: float, heavy: bool) -> void:
	GameAudio.at("heavy" if heavy else _voice.melee_sound(), global_position, -2 if heavy else -6, .92)
	_visual_call("play_swing", [aim, heavy])
	melee_fx.play(aim)
	if heavy:
		VFX.screen_shake(2.0, 0.15)
	var hit := false
	for victim in victims:
		if victim.has_node("Stats"):
			hit = hit or (victim.is_in_group("player") and not victim.get_node("Stats").invulnerable)
			strike(victim, roundi(attack_damage * power), heavy)
	EventBus.enemy_swung.emit(self, heavy, hit)

## Golpe ou projétil deste mob: sorteia o crítico e, se tirou vida, aplica os
## efeitos do `on_hit` (veneno, lentidão... — ver Ailments).
func strike(target: Node, damage: int, heavy := false) -> void:
	if _rally_until > Time.get_ticks_msec():
		damage = roundi(damage * _rally)
	var life := target.get_node("Stats") as Stats
	var crit := _crit_chance > 0.0 and randf() < _crit_chance
	var before := life.hp
	life.take_damage(roundi(damage * Stats.CRIT_MULTIPLIER) if crit else damage, self, crit)
	if crit and life.hp < before and target is Node2D:
		VFX.spawn("hit_crit", (target as Node2D).global_position, {"dir": (target as Node2D).global_position - global_position})
	if life.hp < before and not life.is_dead:
		Ailments.from_mob(_on_hit, damage, target)
		if target.is_in_group("player"):
			var mob := MobDB.get_mob(enemy_id)
			var bites: bool = randf() < float(mob.get("bleeds", 0.0))
			var el := String(mob.get("element", ""))
			if heavy or bites or randf() < ELEMENT_CHANCE:
				States.mob_hit(self, target, damage, heavy, el, bites)

## Um passo do caminho A* até `goal` (o tile do alvo pode estar ocupado por
## ele — o caminho termina ao lado). Sem mapa: passo guloso.
func _advance_toward(goal: Vector2i, left: float, px_speed: float) -> bool:
	var my := _mover.cell
	if goal == my:
		return false
	if not Grid.has_map():
		return _greedy_step(goal, left, px_speed)
	if _repath_wait > 0.0:
		return false  # última busca não achou passo: espera um pouco
	if _path.size() < 2 or _path_goal != goal or _path[0] != my or _steps_since_path >= PATH_REFRESH_STEPS:
		_repath(goal)
	for attempt in 2:
		if _path.size() >= 2:
			var nxt: Vector2i = _path[1]
			if nxt == goal and Grid.is_occupied(goal, self):
				return false  # já está ao lado do alvo
			if _mover.try_step(nxt - my, px_speed):
				_path.remove_at(0)
				if left > 0.0:
					_mover.tick(left)
				return true
		if attempt == 0:
			_repath(goal)  # bloqueado (outra criatura entrou no caminho)
	# Sem passo possível (cercado / alvo inalcançável): não refaz o A* todo
	# frame.
	_repath_wait = REPATH_FAIL_WAIT
	return false

func _repath(goal: Vector2i) -> void:
	_path = Grid.find_path(_mover.cell, goal, self)
	_path_goal = goal
	_steps_since_path = 0

## Sem A* (sem mapa): tenta a direção do alvo e as 2 vizinhas.
func _greedy_step(goal: Vector2i, left: float, px_speed: float) -> bool:
	var d := Grid.move_dir(Vector2(goal - _mover.cell))
	var i := Grid.DIRS8_RING.find(d)
	var tries: Array[Vector2i] = [d]
	if i >= 0:
		var offset := 1 if Grid.ALLOW_DIAGONAL else 2
		tries.append(Grid.DIRS8_RING[(i + offset) % 8])
		tries.append(Grid.DIRS8_RING[(i + 8 - offset) % 8])
	for t in tries:
		if _mover.cell + t == goal:
			continue
		if _mover.try_step(t, px_speed):
			if left > 0.0:
				_mover.tick(left)
			return true
	return false

## Recua um tile para longe de `from_cell` (mob à distância), preferindo
## tiles que mantêm a linha de visão.
func _step_away(from_cell: Vector2i, left: float) -> bool:
	var my := _mover.cell
	var cur := Vector2(my - from_cell).length()
	var best := Vector2i.ZERO
	var best_score := -INF
	for d: Vector2i in Grid.DIRS8:
		var c := my + d
		if not Grid.can_step(my, d, self):
			continue
		var dist := Vector2(c - from_cell).length()
		if dist <= cur:
			continue
		var score := dist + (2.0 if Grid.has_line_of_sight(c, from_cell) else 0.0)
		if score > best_score:
			best_score = score
			best = d
	if best == Vector2i.ZERO:
		return false
	if _mover.try_step(best, get_move_speed()):
		if left > 0.0:
			_mover.tick(left)
		return true
	return false

## Leash (EnemySpawner, com a física do mob desligada): anda pela grade até
## `home` a `move_speed × speed_mult`. true = chegou (ou o tile de casa está
## ocupado e já está ao lado).
func return_tick(delta: float, home: Vector2i, speed_mult: float) -> bool:
	_repath_wait = maxf(0.0, _repath_wait - delta)
	if _mover.needs_sync():
		_mover.sync()
	var left := _mover.tick(delta)
	if left >= 0.0:
		_steps_since_path += 1
		stepped.emit(_mover.cell)
	var arrived := false
	if not _mover.moving:
		var my := _mover.cell
		if my == home or (Grid.cell_distance(my, home) <= 1 and not Grid.can_enter(home, self)):
			arrived = true
		else:
			_advance_toward(home, maxf(left, 0.0), move_speed * speed_mult)
	velocity = _mover.velocity()
	_visual_call("set_motion", [velocity])
	return arrived

## Teleporta para o tile livre mais próximo de `pos` (leash travado etc.).
func grid_teleport(pos: Vector2) -> void:
	_path.clear()
	if swing:
		swing.cancel()
	_mover.teleport(pos)
	velocity = Vector2.ZERO
	_visual_call("set_motion", [velocity])

## Chama um método do CharacterVisual (nó filho "Visual") se existir.
func _visual_call(method: String, args: Array = []) -> void:
	var visual := get_node_or_null("Visual")
	if visual and visual.has_method(method):
		visual.callv(method, args)

## Dispara um projétil hostil na direção do alvo. Adicionado ao parent
## (mapa), não ao mob — o projétil não deve seguir o movimento do dono.
func _shoot(to_target: Vector2) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var color_arr: Array = _ranged.get("color", [1.0, 0.3, 0.3])
	var proj := PROJECTILE_SCENE.instantiate() as Projectile
	proj.hostile = true
	# Sprite do projétil (assets/sprites/fx/<fx>.png); sem PNG, fica a cor.
	proj.fx_id = String(_ranged.get("fx", "enemy_arrow"))
	proj.global_position = global_position
	proj.setup(
		to_target,
		attack_damage,
		float(_ranged.get("projectile_speed", 240.0)),
		float(_ranged.get("projectile_range", attack_range + 80.0)),
		self,
		Color(float(color_arr[0]), float(color_arr[1]), float(color_arr[2]))
	)
	parent.add_child(proj)

## O desafio do meio da masmorra: mais vida e força, prêmio maior e estrela de
## elite na placa.
func make_champion() -> void:
	rank = "elite"
	set_meta("champion", true)
	set_meta("title", Lang.t("%s (campeão)") % MobDB.get_mob(enemy_id).get("name", enemy_id))
	stats.max_hp = roundi(stats.max_hp * 2.2)
	stats.hp = stats.max_hp
	attack_damage = roundi(attack_damage * 1.2)
	xp_reward *= 3
	scale = Vector2.ONE * 1.18

## Papel de atirador (Squad): troca o golpe por tiros.
func take_bow(shot: Dictionary, reach: float) -> void:
	if not _ranged.is_empty():
		return
	_ranged = shot
	attack_range = reach
	attack_damage = maxi(1, roundi(attack_damage * 0.8))
	attack_cooldown = maxf(attack_cooldown, 1.7)
	if swing:
		swing.cancel()
	swing = null

var _rally := 1.0
var _rally_until := 0

## O suporte do grupo (Squad) fortaleceu: golpes × `power` por `seconds`.
func rally(power: float, seconds: float) -> void:
	_rally = power
	_rally_until = Time.get_ticks_msec() + roundi(seconds * 1000.0)
	VFX.spawn("battle_cry_aura", global_position, {"target": self, "duration": seconds})

func is_rallied() -> bool:
	return _rally_until > Time.get_ticks_msec()

## Lentidão temporária (chamada pelo Projectile de ice_lance). Se já está
## lento, mantém o efeito mais forte e renova a duração.
var _fear := 0.0
var _fear_of: Node2D

## Foge de `who` por `seconds`, largando o golpe que preparava (lanterna).
func scare(who: Node2D, seconds: float) -> void:
	_fear = maxf(_fear, seconds)
	_fear_of = who
	if swing:
		swing.cancel()

func is_scared() -> bool:
	return _fear > 0.0

func apply_slow(factor: float, duration: float) -> void:
	if swing and rank == "boss" and factor <= STUN_FACTOR:
		if _stun_guard > 0.0:
			factor = 0.3
		else:
			_stun_guard = duration + BOSS_STUN_GRACE
	_slow_factor = minf(_slow_factor, clampf(factor, 0.05, 1.0))
	_slow_time = maxf(_slow_time, duration)
	if swing and is_stunned() and swing.is_winding_up():
		swing.cancel()

func _on_impact(kind: String) -> void:
	GameAudio.impact(_voice.impact_material(), kind, global_position)

## Tiro de fora do aggro_range também acorda.
func _alert_to(source: Node) -> void:
	if not (source is Node2D) or not (source.is_in_group("player") or source.is_in_group("ally")):
		return
	if not _engaged:
		_voice.play(global_position, EnemyVoice.Cue.ALERT)
	_engaged = true
	_hurt_alert = HURT_ALERT

## O Visual já escuta Stats.damaged e chama play_hurt sozinho; aqui só o
## flash do placeholder (Body) quando não há Visual/arte.
func _on_damaged(_amount: int, source: Node) -> void:
	provoke(source)
	_alert_to(source)
	_rush_at(source)
	if body == null or not body.visible:
		return
	if _hurt_tween:
		_hurt_tween.kill()
	body.color = HURT_FLASH_COLOR
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(body, "color", _base_color, HURT_FLASH_DURATION)

func _on_hp_changed(cur: int, mx: int) -> void:
	hp_bar.max_value = mx
	hp_bar.value = cur
	hp_bar.visible = cur < mx

func _on_died() -> void:
	if _dying:
		return
	_dying = true
	if swing:
		swing.cancel()
	GameAudio.finishing_blow(global_position)
	_voice.play(global_position, EnemyVoice.Cue.DEATH)
	# Rola o loot ANTES do enemy_killed: `only_during_quest` precisa ver a
	# quest ainda ativa (o abate pode completá-la).
	var loot := roll_loot()
	EventBus.enemy_killed.emit(self, xp_reward)
	# Sai da IA/colisão/alvos durante a animação de morte.
	remove_from_group("enemy")
	add_to_group("dying")
	velocity = Vector2.ZERO
	# O tile fica livre na hora (corpo no chão não bloqueia).
	Grid.release_all(self)
	collision_shape.set_deferred("disabled", true)
	if hp_bar:
		hp_bar.visible = false
	var visual := get_node_or_null("Visual")
	if visual and visual.has_method("play_death") and visual.has_signal("death_finished"):
		visual.connect("death_finished", _finish_death.bind(loot), CONNECT_ONE_SHOT)
		visual.call("play_death")
		# Garantia: se o sinal nunca vier, troca pelo corpo mesmo assim.
		get_tree().create_timer(DEATH_ANIM_TIMEOUT, false).timeout.connect(_finish_death.bind(loot))
	else:
		_finish_death(loot)

## Troca o mob por um Corpse com o loot rolado e se remove.
func _finish_death(loot: Array) -> void:
	if _corpse_spawned:
		return
	_corpse_spawned = true
	var parent := get_parent()
	if parent != null:
		var corpse := CORPSE_SCENE.instantiate() as Corpse
		corpse.mob_id = enemy_id
		corpse.loot = loot
		# No centro do tile lógico do mob.
		var center := Grid.cell_to_world(get_cell())
		corpse.position = (parent as Node2D).to_local(center) if parent is Node2D else center
		parent.add_child.call_deferred(corpse)
	queue_free()

## Loot do mob rolado agora: [{item_id, count}], respeitando `chance` e
## `only_during_quest`, mais o loot do tier da região (v7). Entradas iguais
## são somadas.
func roll_loot() -> Array:
	if has_meta("no_loot"):
		return []
	var out: Array = []
	for entry: Dictionary in MobDB.get_loot(enemy_id):
		# `chance` opcional (0.0-1.0, default 1.0 = sempre dropa).
		if randf() > float(entry.get("chance", 1.0)):
			continue
		# `only_during_quest` opcional: item de quest que só cai enquanto a
		# quest está ativa (ex: amuleto do troll).
		var quest_gate := String(entry.get("only_during_quest", ""))
		if not quest_gate.is_empty() and QuestLog.get_status_string(quest_gate) != "active":
			continue
		var item_id := String(entry.get("item_id", ""))
		var count := int(entry.get("count", 1))
		if item_id.is_empty() or count <= 0 or not ItemDB.has_item(item_id):
			continue
		# Lendários passam exclusivamente pelo sorteio único de chefes.
		if QuestLog.is_retired_item(item_id) or ItemDB.is_legendary(item_id):
			continue
		var merged := false
		for existing: Dictionary in out:
			if existing["item_id"] == item_id:
				existing["count"] = int(existing["count"]) + count
				merged = true
				break
		if not merged:
			out.append({"item_id": item_id, "count": count})
	_add_region_loot(out)
	return out

## v7: loot extra do tier da região (data/loot_tiers.json) + chance de
## lendário do bioma (contrato com o Agente L). Bônus se o mob tem level
## acima do player. Fora de região (ou zona segura) não soma nada.
func _add_region_loot(out: Array) -> void:
	if region.is_empty() or WorldRegions.is_safe(region):
		return
	var plv := _player_level()
	var extra := WorldRegions.roll_tier_loot(WorldRegions.tier(region), rank, level, plv, null, WorldRegions.loot_biome(region))
	var leg := LegendaryRegistry.roll_boss(region, rank, level, plv)
	if not leg.is_empty():
		extra.append({"item_id": leg, "count": 1})
		WorldRegions.mark_legendary_found(leg)
		load("res://scenes/ui/legendary_reveal.gd").show_item(get_tree(), leg, global_position)
	elif rank == "boss" and level >= WorldRegions.LEGENDARY_MIN_LEVEL and not WorldRegions.late_legendary_pool(WorldRegions.loot_biome(region)).is_empty():
		EventBus.toast_requested.emit(LegendaryRegistry.promise())
	for e: Dictionary in extra:
		var merged := false
		for ex: Dictionary in out:
			if ex["item_id"] == e["item_id"]:
				ex["count"] = int(ex["count"]) + int(e["count"])
				merged = true
				break
		if not merged:
			out.append(e)

func _player_level() -> int:
	var p: Node = get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var st: Node = p.get_node_or_null("Stats") if p else null
	return int(st.get("level")) if st else 1
