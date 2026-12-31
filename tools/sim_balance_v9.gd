extends SceneTree
## Simulação de balanceamento da v9 (personagem sem classe + roda de talentos).
## Não é checagem de regressão "exata": modela builds do sistema novo e
## imprime, por pool de mobs (data/world_layout.json → biome_mobs) e pelos
## chefes das dungeons, quanto tempo cada build leva para matar e para
## morrer (1 contra 1). Sai 1 se alguma build ficar inútil ou trivial (ver
## LIMITES no fim).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/sim_balance_v9.gd -- --save-path=<tmp>/
##   (--verbose imprime cada luta; --metas também falha pelas metas do plano;
##   --luta=cavaleiro,3,skeleton,6 mostra só essa luta e sai;
##   --bioma=forest mostra criatura por criatura daquele bioma e sai)
##
## Cada luta sai em dois jeitos de jogar:
##  - PARADO: bate sem parar e leva todos os golpes. É a conta de sempre;
##  - ATENTO: esquiva, anda e por isso bate menos. As taxas (ATENTO) vêm do
##    registro de luta (lutas.csv, scripts/combat/fight_log.gd).
## As METAS do plano (docs/analise-mecanicas/plano.html) usam o ATENTO e só
## avisam, para uma quebra de verdade não se perder no meio delas.
##
## BUILDS: perfil do arquétipo na criação (10 pontos, data/archetypes.json) +
## 1 ponto de skill por nível nas skills `levels` da build (proporção) +
## pontos de talento (PerkSystem.earned_points = 2 por nível) gastos na roda, da
## origem `arch` atrás de `goals` (com as regras do jogo; ver `_buy_wheel`). Habilidades usadas = os ativos comprados que estão em
## `rotation` (até 5, como a barra), com o rank deles aplicado (`_spell`).
##
## Modelo por segundo (números saem das MESMAS fórmulas do jogo: Stats real
## com skills e passivos; dano = compute_damage × skill_mult como em
## ability_util/arcane_util/spell_caster; invocações = summon.gd build_def):
##  - cada habilidade tem dano/cura/invocação por uso e custo; uso a cada
##    `cooldown` (+ CAST_TIME), limitado pelo recurso (regen + máximo / FIGHT_SPAN);
##  - o ataque básico preenche o tempo livre, também limitado pelo recurso;
##  - crítico entra como média (1 + chance × 0,5);
##  - encantamento/buff/forma = bônus × fração do tempo ativo (duração/recarga);
##  - invocações: DPS próprio e vida que absorve golpes (metade da vida
##    viva conta como vida extra do player);
##  - curas/drenos/regeneração reduzem o DPS recebido; provocação/maldição
##    de fraqueza reduzem o dano do mob × tempo ativo; esquiva/escudo de
##    mana/redução viram fator no golpe.
##  - margem = t_morrer / t_matar (>1 vence sem poção; muito alta = trivial).

const CAST_TIME := 0.35
const FIGHT_SPAN := 60.0
const MELEE_CD := 0.6
## Parte das Faíscas que acerta e devolve mana.
const SPARK_HITS := 0.8
## Parte dos golpes que acha o alvo no estado que um talento pede. O dano das
## reações em si fica de fora da conta: a folga real é um pouco maior.
const STATE_UPTIME := 0.4
## Equipamento típico por level mínimo: [level, ataque (arma), poder mágico, defesa].
const GEAR := {
	"heavy": [[1, 3, 0, 6], [10, 7, 0, 14], [25, 12, 0, 18], [45, 16, 0, 22], [70, 22, 0, 28]],
	"light": [[1, 3, 0, 3], [10, 7, 0, 8], [25, 12, 0, 11], [45, 16, 0, 14], [70, 22, 0, 18]],
	"caster": [[1, 0, 4, 1], [10, 0, 14, 3], [25, 0, 17, 3], [45, 0, 25, 6], [70, 0, 34, 10]],
	"hybrid": [[1, 3, 4, 3], [10, 7, 10, 8], [25, 12, 14, 11], [45, 16, 20, 14], [70, 22, 28, 18]],
}
## basic: id da magia do ataque básico ("melee" = golpe da arma; v14:
## "punch" = Soco, punhos sem a arma — ver _punch).
const BUILDS := {
	"barbaro": {"arch": "barbarian", "levels": {"heavy": 3, "defense": 1}, "gear": "heavy", "basic": "melee", "weapon_skill": "heavy",
		"goals": ["barbarian_war_cry", "barbarian_leap", "barbarian_n1", "barbarian_whirl", "f15_top", "warrior_execution", "p0_n1", "barbarian_blood_rage", "d3_n1", "heart"],
		"rotation": ["barbarian_whirl", "barbarian_leap", "warrior_execution", "barbarian_war_cry", "barbarian_blood_rage"]},
	"cavaleiro": {"arch": "knight", "levels": {"defense": 1, "blades": 1}, "gear": "heavy", "basic": "melee", "weapon_skill": "blades",
		"goals": ["knight_shield_bash", "shield_quake", "knight_taunt", "knight_n1", "warrior_riposte", "f0_top", "warrior_execution", "p0_n2", "d0_n1", "heart"],
		"rotation": ["knight_shield_bash", "shield_quake", "warrior_execution", "warrior_riposte", "knight_taunt"]},
	"assassino": {"arch": "assassin", "levels": {"blades": 1, "stealth": 1}, "gear": "light", "basic": "melee", "weapon_skill": "blades",
		"goals": ["assassin_backstab", "assassin_n1", "assassin_shadow_blade", "assassin_hemorrhage", "f11_top", "thief_vanish", "thief_poison_blade", "p6_n1", "blood_moon", "heart"],
		"rotation": ["assassin_backstab", "assassin_hemorrhage", "assassin_shadow_blade", "thief_poison_blade", "thief_vanish"]},
	"monge": {"arch": "monk", "levels": {"unarmed": 3, "defense": 1}, "gear": "light", "basic": "punch", "weapon_skill": "unarmed",
		"goals": ["monk_flurry", "monk_n1", "monk_thunder_fists", "f13_top", "warrior_riposte", "lotus_kick", "p7_n1", "d3_n1", "heart"],
		"rotation": ["monk_flurry", "monk_thunder_fists", "warrior_riposte", "lotus_kick"]},
	"arqueiro": {"arch": "archer", "levels": {"archery": 1}, "gear": "light", "basic": "arrow_basic", "weapon_skill": "archery",
		"goals": ["archer_multishot", "archer_arrow_rain", "archer_n1", "archer_n2", "archer_frost_arrows", "archer_snare_trap", "f12_top", "p6_n1", "d3_n2", "heart"],
		"rotation": ["archer_multishot", "archer_arrow_rain", "archer_frost_arrows", "archer_snare_trap"]},
	"mago": {"arch": "mage", "levels": {"elemental": 1}, "gear": "caster", "basic": "wind_spark",
		"goals": ["fire_bolt", "mage_n1", "arcane_shield", "chain_lightning", "f8_top", "f9_top", "p5_n1", "meteor", "cataclysm", "d2_n1", "heart"],
		"rotation": ["fire_bolt", "meteor", "chain_lightning", "cataclysm", "arcane_shield"]},
	"necromante": {"arch": "necromancer", "levels": {"shadow": 1}, "gear": "caster", "basic": "wind_spark",
		"goals": ["raise_skeleton", "necromancer_n1", "weakness_curse", "summon_spectre", "life_drain", "f5_top", "f6_top", "p3_n1", "grave_archon", "d1_n1", "heart"],
		"rotation": ["raise_skeleton", "summon_spectre", "life_drain", "weakness_curse", "grave_archon"]},
	"druida": {"arch": "druid", "levels": {"nature": 1}, "gear": "caster", "basic": "wind_spark",
		"goals": ["summon_wolf", "druid_n1", "lightning_call", "storm_totem", "f4_top", "spirit_crows", "summon_bear", "p2_n1", "d1_n1", "heart"],
		"rotation": ["summon_wolf", "summon_bear", "lightning_call", "storm_totem", "spirit_crows"]},
	"curandeiro": {"arch": "healer", "levels": {"holy": 1}, "gear": "caster", "basic": "wind_spark",
		"goals": ["healing_circle", "star_light", "healer_n1", "radiant_wave", "f2_top", "paladin_hammer", "solar_pillar", "p1_n1", "d0_n2", "heart"],
		"rotation": ["star_light", "healing_circle", "radiant_wave", "paladin_hammer", "solar_pillar"]},
}
const MAX_LEVEL := 100
const LEVELS := [5, 15, 30, 50, 70, 90]
## Limites (sanidade): margem média das lutas de mesmo nível (fora do
## cataclismo): 1×1 abaixo de MIN = build inútil; contra bando de 3 acima de
## MAX3 = a build não morre nem para 3 mobs de uma vez (trivializa).
const MIN_AVG_MARGIN := 1.0
const MAX_AVG_MARGIN3 := 20.0
## Quem presta atenção. Do lutas.csv de 30/12/2026 (Cripta, níveis 2 e 3, um
## personagem de perto): 62% a 77% dos golpes evitados, quase nenhum pesado,
## 0,87 esquiva por golpe evitado, 35% delas perfeitas e 1 ataque por segundo
## onde caberiam 1,67. `shot` e `uptime_far` são estimativa: não há luta de
## arqueiro, de mago nem contra atirador no registro.
const ATENTO := {"light": 0.55, "heavy": 0.85, "shot": 0.4, "rolls": 0.87, "perfect": 0.35, "uptime": 0.62, "uptime_far": 0.75}
## Metas do plano: folga contra chefes, parte do dano que vem do ataque básico
## no nível 50 e segundos para derrubar uma criatura comum.
const GOAL_BOSS := [0.8, 2.5]
const GOAL_BASIC := 0.45
## Segundos de luta contra um chefe, para quem esquiva.
const GOAL_BOSS_TIME := [45.0, 90.0]
## Poções de vida que se bebe por luta de chefe e quanto cada uma cura.
const POTIONS := 2
const GOAL_KILL := [3.0, 6.0]

var _started := false
## Compras de `_buy_wheel`, na ordem.
var _order: Array[String] = []
var _E: Script
var _S: Script
## v14: scripts/combat/punch.gd (Soco e "base do monge").
var _P: GDScript
var _summon: Script
var _states: Script
var _fake_eq: GDScript
var _layout: Dictionary
var _spells: Node
var _perks: Node
var _R: GDScript
var _db: Node
var _mobdb: Node
var _verbose := false
var _fails: Array[String] = []
var _goals: Array[String] = []
## Contas repetidas: talentos comprados por build e nível, e lutas já feitas.
var _bought := {}
var _duels := {}
var _dodge: GDScript

func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run.call_deferred()
	return false

func _g(n: String) -> Node:
	return root.get_node("/root/" + n)

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("sim_balance_v9: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_verbose = OS.get_cmdline_user_args().has("--verbose")
	_E = load("res://scripts/enemies/enemy.gd")
	_S = load("res://scripts/combat/stats.gd")
	_P = load("res://scripts/combat/punch.gd")
	_R = load("res://scripts/combat/rhythm.gd")
	_dodge = load("res://scripts/player/dodge.gd")
	_summon = load("res://scripts/abilities/summon.gd")
	_states = load("res://scripts/combat/states.gd")
	# Equipment falso só com o poder mágico (summon.gd lê get_magic_power).
	_fake_eq = GDScript.new()
	_fake_eq.source_code = "extends Node\nvar mp := 0\nfunc get_magic_power() -> int:\n\treturn mp\n"
	_fake_eq.reload()
	_spells = _g("SpellDB")
	_perks = _g("PerkSystem")
	_db = _g("PlayerClassDB")
	_mobdb = _g("MobDB")
	_layout = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--luta="):
			var f := arg.substr(7).split(",")
			var one := _duel(f[0], int(f[1]), f[2], int(f[3]))
			print("%s nv%s contra %s nv%s | parado: %.1f s, perde %.0f%% | atento: %.1f s, perde %.0f%% | %s" % [f[0], f[1], f[2], f[3],
				one["t_kill"], one["lost"] * 100.0, one["awake"]["t_kill"], one["awake"]["lost"] * 100.0, one["info"]])
			quit()
			return
		if arg.begins_with("--bioma="):
			_creatures(arg.substr(8))
			quit()
			return
	# 1) Retrato de cada build por nível (sem mob).
	print("| build | nv | skills principais | HP | mana | vigor | DPS (hab+básico+invoc) | cura/s | habilidades |")
	for b: String in BUILDS:
		for lv in LEVELS:
			var p := _make(b, lv)
			var o := _offense(b, p, lv, {"hp": 1000000, "defense": 0})
			print("| %s | %d | %s | %d | %d | %d | %.0f (%.0f+%.0f+%.0f) | %.1f | %s |" % [b, lv, _skill_str(p["st"]), p["st"].max_hp, int(p["st"].max_mana), int(p["st"].max_stamina),
				o["dps"], o["ab_dps"], o["basic_dps"], o["summon_dps"], o["hps"], ",".join(p["active"])])
			p["st"].free()
	# 2) Mobs por pool (mesmo nível, meio da faixa).
	var by_build := {}
	var by_build3 := {}
	print("\n(margem 1x1 / margem contra bando de 3; teto 50)")
	print("| pool | nv | %s |" % " | ".join(BUILDS.keys()))
	for pool: String in _layout["biome_mobs"]:
		var lv := _pool_level(pool)
		var row: Array[String] = []
		for b: String in BUILDS:
			var avg := 0.0
			var avg3 := 0.0
			var n := 0
			for e: Dictionary in _layout["biome_mobs"][pool]:
				var mob_id := String(e["mob_id"])
				var r := _duel(b, lv, mob_id, lv)
				avg += minf(50.0, float(r["margin"]))
				avg3 += minf(50.0, float(r["margin3"]))
				n += 1
				if _verbose:
					print("   %s %s nv%d: t_matar %.1f t_morrer %.1f margem %.2f | %s" % [b, mob_id, lv, r["t_kill"], r["t_die"], r["margin"], r["info"]])
			avg /= maxf(1.0, n)
			avg3 /= maxf(1.0, n)
			row.append("%.1f / %.1f" % [avg, avg3])
			if not pool.begins_with("cataclysm"):
				by_build.get_or_add(b, []).append(avg)
				by_build3.get_or_add(b, []).append(avg3)
		print("| %s | %d | %s |" % [pool, lv, " | ".join(row)])
	# 3) Chefes das dungeons (player no nível do chefe).
	print("\n| chefe | nv | %s |" % " | ".join(BUILDS.keys()))
	for d: Dictionary in _layout["dungeons"]:
		var boss := String(d["boss"])
		var blv := int(d["boss_level"])
		var row: Array[String] = []
		for b: String in BUILDS:
			var r := _duel(b, blv, boss, blv)
			row.append("%.2f (%.0fs)" % [r["margin"], r["t_kill"]])
		print("| %s | %d | %s |" % [boss, blv, " | ".join(row)])
	_bosses_awake()
	_pace_report()
	_basic_share()
	_area_report()
	# 4) Resumo + limites.
	print("\n| build | margem média 1x1 (fora do cataclismo) | pior | melhor | média vs bando de 3 | pior vs 3 |")
	for b: String in by_build:
		var arr: Array = by_build[b]
		var arr3: Array = by_build3[b]
		var s := 0.0
		var s3 := 0.0
		for v in arr:
			s += float(v)
		for v in arr3:
			s3 += float(v)
		var avg := s / arr.size()
		var avg3 := s3 / arr3.size()
		print("| %s | %.2f | %.2f | %.2f | %.2f | %.2f |" % [b, avg, arr.min(), arr.max(), avg3, arr3.min()])
		if avg < MIN_AVG_MARGIN:
			_fails.append("%s: margem média %.2f < %.2f (build fraca demais)" % [b, avg, MIN_AVG_MARGIN])
		if avg3 > MAX_AVG_MARGIN3:
			_fails.append("%s: margem média contra bando de 3 %.2f > %.2f (trivializa)" % [b, avg3, MAX_AVG_MARGIN3])
	for f in _fails:
		printerr("FALHOU: ", f)
	if not _goals.is_empty():
		print("\nMetas do plano por cumprir:")
	for g in _goals:
		print("META: ", g)
	print("sim_balance_v9: %d alerta(s), %d meta(s) por cumprir" % [_fails.size(), _goals.size()])
	quit(1 if not _fails.is_empty() or (OS.get_cmdline_user_args().has("--metas") and not _goals.is_empty()) else 0)

# --- Metas do plano ----------------------------------------------------------------

## Folga contra os chefes para quem esquiva.
func _bosses_awake() -> void:
	print("\n(quem esquiva: folga e segundos de luta)")
	print("| chefe | nv | %s |" % " | ".join(BUILDS.keys()))
	var low := {}
	var high := {}
	var off := {}
	for d: Dictionary in _layout["dungeons"]:
		var lv := int(d["boss_level"])
		var row: Array[String] = []
		for b: String in BUILDS:
			var a: Dictionary = _duel(b, lv, String(d["boss"]), lv)["awake"]
			row.append("%.2f (%.0fs)" % [a["margin"], a["t_kill"]])
			if a["t_kill"] < GOAL_BOSS_TIME[0] or a["t_kill"] > GOAL_BOSS_TIME[1]:
				off.get_or_add(b, []).append(a["t_kill"])
			if a["margin"] < GOAL_BOSS[0]:
				low.get_or_add(b, []).append(a["margin"])
			elif a["margin"] > GOAL_BOSS[1]:
				high.get_or_add(b, []).append(a["margin"])
		print("| %s | %d | %s |" % [d["boss"], lv, " | ".join(row)])
	var total: int = _layout["dungeons"].size()
	for b: String in BUILDS:
		if low.has(b):
			_goals.append("%s perde de %d dos %d chefes mesmo esquivando (pior folga %.2f; meta %.1f)" % [b, low[b].size(), total, low[b].min(), GOAL_BOSS[0]])
		if off.has(b):
			_goals.append("%s: %d dos %d chefes duram fora de %d a %d s (de %.0f a %.0f s)" % [b, off[b].size(), total, GOAL_BOSS_TIME[0], GOAL_BOSS_TIME[1], off[b].min(), off[b].max()])
		if high.has(b):
			_goals.append("%s passa fácil por %d dos %d chefes (maior folga %.1f; meta %.1f)" % [b, high[b].size(), total, high[b].max(), GOAL_BOSS[1]])

## Ritmo contra uma criatura comum do mesmo nível: segundos até derrubar e
## vida que se perde. É a tabela para recalibrar vida e dano por bioma (1.5).
func _pace_report() -> void:
	print("\n(uma criatura do mesmo nível: mediana e extremos entre builds e criaturas)")
	print("| pool | nv | segundos para derrubar, atento | vida perdida, atento | vida perdida, parado | perdida contra 3, atento |")
	for pool: String in _layout["biome_mobs"]:
		var lv := _pool_level(pool)
		var t: Array[float] = []
		var awake: Array[float] = []
		var still: Array[float] = []
		var pack: Array[float] = []
		for e: Dictionary in _layout["biome_mobs"][pool]:
			for b: String in BUILDS:
				var r := _duel(b, lv, String(e["mob_id"]), lv)
				t.append(r["awake"]["t_kill"])
				awake.append(r["awake"]["lost"])
				still.append(r["lost"])
				pack.append(r["awake"]["lost3"])
		for list in [t, awake, still, pack]:
			list.sort()
		var mid := snappedf(_median(t), 0.1)
		print("| %s | %d | %.1f (%.1f a %.1f) | %.0f%% | %.0f%% (até %.0f%%) | %.0f%% |" % [pool, lv, mid, t[0], t[-1],
			_median(awake) * 100.0, _median(still) * 100.0, still[-1] * 100.0, _median(pack) * 100.0])
		if not pool.begins_with("cataclysm") and (mid < GOAL_KILL[0] or mid > GOAL_KILL[1]):
			_goals.append("%s (nv %d): criatura comum cai em %.1f s (meta %d a %d)" % [pool, lv, mid, GOAL_KILL[0], GOAL_KILL[1]])

## Cada criatura do bioma no começo, no meio e no fim da faixa dela. Mediana
## entre as builds e, entre parênteses, a que mais sofre.
func _creatures(biome: String) -> void:
	print("| pool | nv | criatura | vida | dano | segundos, atento | perde parado | perde atento | contra 3, atento |")
	for pool: String in _layout["biome_mobs"]:
		if not pool.begins_with(biome + "_"):
			continue
		var band := _pool_range(pool)
		for e: Dictionary in _layout["biome_mobs"][pool]:
			for lv: int in [band.x, _pool_level(pool), band.y]:
				var cols: Array[Array] = [[], [], [], []]
				for b: String in BUILDS:
					var r := _duel(b, lv, String(e["mob_id"]), lv)
					cols[0].append(r["awake"]["t_kill"])
					cols[1].append(r["lost"] * 100.0)
					cols[2].append(r["awake"]["lost"] * 100.0)
					cols[3].append(r["awake"]["lost3"] * 100.0)
				var s: Dictionary = _E.stats_at_level(String(e["mob_id"]), lv)
				var text: Array[String] = []
				for i in 4:
					cols[i].sort()
					text.append(("%.1f (%.1f)" if i == 0 else "%.0f%% (%.0f%%)") % [cols[i][cols[i].size() / 2], cols[i][-1]])
				print("| %s | %d | %s | %d | %d | %s |" % [pool, lv, e["mob_id"], s["hp"], s["damage"], " | ".join(text)])

func _median(sorted: Array[float]) -> float:
	return sorted[sorted.size() / 2] if not sorted.is_empty() else 0.0

func _basic_share() -> void:
	print("\n| build | parte do dano que vem do ataque básico, nv 50 |")
	var basic := 0.0
	var total := 0.0
	for b: String in BUILDS:
		var p := _make(b, 50)
		var o := _offense(b, p, 50, {"hp": 1000000, "defense": 0})
		p["st"].free()
		var share: float = o["basic_dps"] / maxf(0.01, o["dps"])
		basic += float(o["basic_dps"])
		total += float(o["dps"])
		print("| %s | %.0f%% |" % [b, share * 100.0])
		if share > GOAL_BASIC:
			_goals.append("%s: %.0f%% do dano vem do ataque básico no nv 50 (meta até %.0f%%)" % [b, share * 100.0, GOAL_BASIC * 100.0])
	print("| todas somadas | %.0f%% |" % (basic / total * 100.0))

# --- Áreas -----------------------------------------------------------------------

## Dano por inimigo em um uso de uma magia em área, sem crítico.
func _area_damage(st: Node, sp: Dictionary, atk: int, mp: int) -> float:
	var pw: float = st.skill_mult(String(sp.get("skill", "")))
	var gear := mp if String(sp.get("skill_track", "melee")) == "magic" else atk
	var base := int(sp.get("damage", 0)) + int(round(st.get_total_defense() * float(sp.get("defense_scale", 0.0))))
	var one: float = _phys(st, sp, gear, float(sp.get("mult", 1.0)), -1 if sp.get("punch_base", false) else base)
	var extra := 0.0
	for key in ["bleed", "dot", "poison"]:
		if sp.has(key):
			extra += float(sp[key].dps) * float(sp[key].duration) * pw
	if sp.get("zone", false):
		var n := int(ceil(float(sp.duration) / float(sp.every) - 0.001))
		var hits := float(n) + float(sp.get("ramp", 0.0)) * n * (n - 1) / 2.0
		if sp.has("finale"):
			hits += float(sp.finale.mult)
		# Queimadura renovada a cada pulso: vale o tempo da zona + a sobra.
		if sp.has("dot"):
			extra = float(sp.dot.dps) * (float(sp.duration) + float(sp.dot.duration)) * pw
		return one * hits * minf(1.0, float(sp.get("targets", 3)) / 3.0) + extra
	if sp.has("pulses"):
		return one * int(sp.pulses)
	if String(sp.get("shape", "")) == "scatter":
		# Metade dos impactos procura alguém; os outros caem ao acaso.
		var luck := pow(float(sp.hit_radius) / (float(sp.radius) + float(sp.hit_radius)), 2.0)
		return (one + extra) * (ceil(int(sp.count) / 2.0) * maxf(1.0 / 3.0, luck * 2.0) + floor(int(sp.count) / 2.0) * luck)
	return one * int(sp.get("ticks", sp.get("waves", 1))) + extra

const AREA_LEVELS := [15, 50]
## Uma área nova rende por alvo entre esta fração e este múltiplo da melhor antiga da skill.
const AREA_RANGE := [0.45, 1.5]

func _area_report() -> void:
	print("\n| área nova | nv | dano por alvo | por segundo | por custo | melhor antiga da skill (por segundo) |")
	var fresh: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/spells/area_skills.json"))
	for lv: int in AREA_LEVELS:
		var rate := {}
		var best := {}
		for sid: String in _spells.all_ids():
			var sp: Dictionary = _spells.get_spell(sid)
			if not sp.has("skill") or not sp.has("cooldown") or sp.get("basic", false):
				continue
			var script := String(sp.get("script", "")).get_file()
			var wide := script in ["area_burst.gd", "ground_zone.gd", "sigil.gd", "volley.gd"] or String(sp.get("type", "")) == "area" \
				or String(sp.get("mode", "")) in ["spin", "aim_area", "leap"]
			if not wide or (int(sp.get("damage", 0)) <= 0 and not sp.get("punch_base", false)):
				continue
			var st: Node = _S.new()
			st.level = lv
			st.set_skills({String(sp.skill): mini(int(_S.SKILL_CAP), 10 + lv)}, 0)
			var g := _gear("caster" if String(sp.get("skill_track", "")) == "magic" else "heavy" if String(sp.skill) in ["blades", "defense", "heavy"] else "light", lv)
			st.defense = int(g[3])
			var dmg := _area_damage(st, sp, int(g[1]), int(g[2]))
			st.free()
			rate[sid] = [dmg, dmg / (float(sp.cooldown) + CAST_TIME), dmg / float(sp.cost)]
			if not fresh.has(sid) and rate[sid][1] > float(best.get(sp.skill, [0.0])[0]):
				best[sp.skill] = [rate[sid][1], sid]
		for sid in fresh:
			# As que se uniram a outra não estão mais na roda.
			if _perks.spell_perk(sid).is_empty():
				continue
			var r: Array = rate[sid]
			var top: Array = best.get(fresh[sid].skill, [0.0, "-"])
			print("| %s | %d | %.0f | %.1f | %.1f | %s %.1f (%.2f×) |" % [sid, lv, r[0], r[1], r[2], top[1], top[0], r[1] / maxf(.1, top[0])])
			if top[0] > 0.0 and (r[1] < top[0] * AREA_RANGE[0] or r[1] > top[0] * AREA_RANGE[1]):
				_fails.append("%s nv%d rende %.2f× a melhor área antiga (%s)" % [sid, lv, r[1] / top[0], top[1]])

# --- Build -----------------------------------------------------------------------

func _gear(kind: String, lv: int) -> Array:
	var out: Array = GEAR[kind][0]
	for g: Array in GEAR[kind]:
		if lv >= int(g[0]):
			out = g
	return out

## Monta o Stats da build no nível `lv`: {st, active, ranks, gear}.
func _make(b: String, lv: int) -> Dictionary:
	var def: Dictionary = BUILDS[b]
	var skills: Dictionary = _db.archetype_profile(String(def["arch"])).duplicate()
	var weights: Dictionary = def["levels"]
	var wsum := 0
	for k in weights:
		wsum += int(weights[k])
	# Distribui (lv − 1) pontos na proporção (arredonda pelo maior resto).
	var pts := lv - 1
	var given := 0
	var keys := weights.keys()
	for i in keys.size():
		var k: String = keys[i]
		var share := int(floor(pts * float(weights[k]) / wsum)) if i < keys.size() - 1 else pts - given
		skills[k] = mini(int(_S.SKILL_CAP), int(skills.get(k, 0)) + share)
		given += share
	var st: Node = _S.new()
	var base: Dictionary = _db.base_def()
	st.level = lv
	st.set_skills(skills, 0)
	if not _bought.has(b):
		_bought[b] = _buy_wheel(def, _perks.earned_points(MAX_LEVEL))
	var ranks := {_perks.start_of(def.arch): 1}
	var left: int = _perks.earned_points(lv)
	for pid: String in _bought[b]:
		left -= _perks.perk_cost(pid)
		if left < 0:
			break
		ranks[pid] = int(ranks.get(pid, 0)) + 1
	_perks.ranks = ranks
	st.set_modifiers(_perks.compute_modifiers())
	st.apply_class_stats(base["stats"], base.get("stats_per_level", {}))
	var g := _gear(String(def["gear"]), lv)
	st.defense = int(g[3])
	var active: Array[String] = []
	for pid: String in ranks:
		var sp := String(_perks.get_perk(pid).get("spell", ""))
		if not sp.is_empty() and (def["rotation"] as Array).has(sp) and active.size() < 5:
			active.append(sp)
	return {"st": st, "active": active, "ranks": ranks, "atk": int(g[1]), "mp": int(g[2])}

## A ordem de compra de um jogador com um plano: vai de meta em meta pelo caminho
## mais barato, sobe os ranks da rotação no meio e, com o anel fechado ou sem
## metas, compra ranks e depois os vizinhos que servem às skills dele.
func _buy_wheel(def: Dictionary, points: int) -> Array[String]:
	_order = []
	_perks.ranks = {_perks.start_of(def.arch): 1}
	_perks.points = points
	var done := 0
	for goal: String in def.goals:
		while _perks.get_rank(goal) == 0:
			_perks._routes.clear()
			var next: String = _perks.path_to(goal)[0]
			if not _take(next) and not _fill(def):
				return _order
		done += 1
		for sid: String in def.rotation:
			while _perks.spell_rank(sid) > 0 and _perks.spell_rank(sid) < mini(5, 1 + done / 2) and _take(_perks.spell_perk(sid)):
				pass
	while _fill(def):
		pass
	return _order

func _take(pid: String) -> bool:
	if not _perks.can_buy(pid):
		return false
	_perks.points -= _perks.perk_cost(pid)
	_perks.ranks[pid] = _perks.get_rank(pid) + 1
	_order.append(pid)
	return true

func _fill(def: Dictionary) -> bool:
	for sid: String in def.rotation:
		if _perks.spell_rank(sid) > 0 and _take(_perks.spell_perk(sid)):
			return true
	for pid: String in _perks.ranks.keys():
		for to: String in _perks.neighbors(pid):
			var n: Dictionary = _perks.get_perk(to)
			if n.kind in ["small", "notable"] and (not n.has("skill") or def.levels.has(n.skill)) and _take(to):
				return true
	return false

## A magia como a build a lança: rank, herança e `skill_power_pct`.
func _spell(p: Dictionary, sid: String) -> Dictionary:
	_perks.ranks = p["ranks"]
	var pid: String = _perks.spell_perk(sid)
	var sp: Dictionary = _perks.spell_at(pid, _perks.get_rank(pid), _spells.get_spell(sid))
	return _perks.strengthen(sp, p.st.technique_mult(sp))

func _skill_str(st: Node) -> String:
	var parts: Array[String] = []
	var sk: Dictionary = st.get_skills()
	var ids := sk.keys()
	ids.sort_custom(func(a, c): return int(sk[a]) > int(sk[c]))
	for i in mini(3, ids.size()):
		if int(sk[ids[i]]) > 0:
			parts.append("%s %d" % [String(ids[i]).substr(0, 4), int(sk[ids[i]])])
	return " ".join(parts)

# --- Ofensiva / defesa ------------------------------------------------------------

## Escala de cura (Stats.heal_mult; versões sem a API usam skill_mult).
func _heal_mult(st: Node, id: String) -> float:
	return float(st.heal_mult(id)) if st.has_method("heal_mult") else float(st.skill_mult(id))

func _crit_factor(st: Node) -> float:
	var on_state := 0.0
	for kind: String in _states.KINDS:
		on_state += st.get_mod("vs_%s_pct" % kind)
	on_state += st.get_mod("vs_slowed_pct")
	if st.get_mod("far_mark_time") > 0.0:
		on_state += _states.MARK_BONUS
	return (1.0 + clampf(st.get_mod("crit_chance"), 0.0, 1.0) * (_S.CRIT_MULTIPLIER - 1.0)) * (1.0 + STATE_UPTIME * on_state)

## v14: dano de um Soco sem crítico (Punch.damage com o golpe base da
## classe e o nível do Stats; sem luvas — o GEAR da simulação é arma).
func _punch(st: Node) -> float:
	var raw := int(_db.base_def().get("melee_damage", 16)) + int(_P.UNARMED_BONUS) + int(floor(float(st.level) * float(_P.LEVEL_FIST)))
	var base := int(round(raw * float(_P.hit_mult())))
	return float(st.compute_damage(base, "melee", false, "unarmed", 0.0, 0.0, st.get_mod("punch_damage_pct")))

## Dano de habilidade física (ability_util.damage) sem crítico.
## v14: `punch_base` (ativas de monge) = dano do Soco × mult.
func _phys(st: Node, sp: Dictionary, atk: int, mult := 1.0, base_override := -1) -> float:
	if bool(sp.get("punch_base", false)) and base_override < 0:
		return _punch(st) * mult * float(sp.get("rank_power", 1.0))
	var track := String(sp.get("skill_track", "melee"))
	var base := (int(sp.get("damage", 0)) if base_override < 0 else base_override) + int(round(atk * float(sp.get("gear_scale", 1.0))))
	return float(st.compute_damage(base, track, false)) * st.skill_mult(String(sp.get("skill", ""))) * mult

## Dano mágico (arcane_util.magic_damage) sem crítico.
func _arc(st: Node, sp: Dictionary, base: float, mp: int) -> float:
	return float(st.compute_damage(int(round(base)) + mp, "magic", false)) * st.skill_mult(String(sp.get("skill", "")))

## Magia "clássica" (spell_caster._spell_damage) sem crítico.
func _classic(st: Node, sp: Dictionary, atk: int, mp: int) -> float:
	var track := String(sp.get("skill_track", "magic"))
	var gear := mp if track == "magic" else atk
	var base := int(sp.get("damage", 0)) + int(round(gear * float(sp.get("gear_scale", 1.0))))
	var sk: Variant = sp.get("skill", "")
	return float(st.compute_damage(base, track, false, sk))

## Valor de um uso: {dmg, heal, summon_dps, summon_hp, uptime_mods, weaken, dr, enchant}
func _ability_value(b: String, p: Dictionary, sid: String, mob: Dictionary) -> Dictionary:
	var st: Node = p["st"]
	var sp: Dictionary = _spell(p, sid)
	var atk: int = p["atk"]
	var mp: int = p["mp"]
	var v := {"dmg": 0.0, "heal": 0.0, "summon_dps": 0.0, "summon_hp": 0.0, "mods": {}, "dur": 0.0, "weaken": 0.0, "enchant": 0.0}
	var pw: float = st.skill_mult(String(sp.get("skill", "")))
	var script := String(sp.get("script", "")).get_file().get_basename()
	# Acerta vários (conta no bando de 3): áreas, chuva/leque, giro, correntes...
	v["aoe"] = String(sp.get("type", "")) == "area" or script in ["chain", "volley", "curse", "traps"] 		or String(sp.get("mode", "")) in ["spin", "aim_area", "leap"]
	match String(sp.get("type", "")):
		"projectile", "area":
			v["dmg"] = _classic(st, sp, atk, mp)
		"self_heal":
			v["heal"] = (int(sp.get("amount", 0)) + mp) * _heal_mult(st, st.resolve_skill(sp.get("skill", ""), "holy"))
		"buff":
			v["mods"] = sp.get("buff", {})
			v["barrier"] = st.max_hp * float(sp.get("barrier_hp", 0.0)) * float(sp.get("rank_power", 1.0)) / st.technique_mult(sp)
			v["dur"] = float(sp.get("buff", {}).get("duration", 0.0))
	if String(sp.get("type", "")) != "ability":
		return v
	match script:
		"strike":
			var mode := String(sp.get("mode", "front"))
			var d: float = _phys(st, sp, atk)
			if mode == "spin":
				d *= int(sp.get("ticks", 1)) + int(st.get_mod("whirl_ticks"))
			elif mode == "flurry":
				d = _phys(st, sp, atk, float(sp.get("hit_mult", 0.4))) * int(sp.get("hits", 1))
			if sp.has("backstab_mult"):
				d *= 1.0 + (float(sp["backstab_mult"]) + st.get_mod("backstab_pct") - 1.0) * 0.5
			if sp.has("execute"):
				var ex: Dictionary = sp["execute"]
				d *= 1.0 + (float(ex.get("mult", 1.0)) - 1.0) * float(ex.get("threshold", 0.0))
			if sp.has("defense_scale"):
				d += st.get_total_defense() * float(sp["defense_scale"]) * pw
			if sp.has("bleed"):
				d += float(sp["bleed"].get("dps", 0)) * float(sp["bleed"].get("duration", 0)) * pw * (1.0 + st.get_mod("bleed_pct"))
			if sp.has("heal_pct"):
				v["heal"] = d * float(sp["heal_pct"])
			v["dmg"] = d
		"movement":
			if int(sp.get("damage", 0)) > 0:
				v["dmg"] = _phys(st, sp, atk)
			if sp.has("self_buff"):
				v["mods"] = sp["self_buff"]
				v["dur"] = float(sp.get("buff_duration", sp.get("duration", 2.0)))
		"volley":
			if String(sp.get("mode", "")) == "rain":
				v["dmg"] = _phys(st, sp, atk) * (int(sp.get("waves", 1)) + int(st.get_mod("rain_waves")))
			else:
				# Leque: num alvo só, ~2 flechas acertam.
				v["dmg"] = _phys(st, sp, atk) * 2.0
		"area_burst", "ground_zone", "sigil":
			v["dmg"] = _area_damage(st, sp, atk, mp)
			v["aoe"] = true
		"traps":
			v["mods"] = sp.get("self_buff", {})
			v["dur"] = float(sp.get("buff_duration", 0.0))
			var tp: float = 1.0 + st.get_mod("trap_power_pct")
			var d2: float = _phys(st, sp, atk) * tp
			if sp.has("poison"):
				d2 += float(sp["poison"].get("dps", 0)) * float(sp["poison"].get("duration", 0)) * pw * tp
			v["dmg"] = d2
		"weapon_enchant":
			v["enchant"] = float(sp.get("pct", 0.0)) * pw * (1.0 + st.get_mod("enchant_power_pct"))
			if sp.has("punch_pct"):
				# v14: raio fixo = punch_pct × Soco ≈ +punch_pct num soco.
				v["enchant"] = float(sp["punch_pct"]) * (1.0 + st.get_mod("enchant_power_pct"))
			v["dur"] = float(sp.get("duration", 0.0)) + st.get_mod("enchant_duration")
			v["mods"] = sp.get("self_buff", {})
			var oh: Variant = sp.get("on_hit", {})
			for h in (oh if oh is Array else [oh]):
				if String(h.get("kind", "")) == "lifesteal":
					v["lifesteal"] = float(h.get("pct", 0.0))
		"counter":
			var hits: float = float(sp.get("duration", 1.0)) / float(mob.get("cd", 1.4))
			v["dmg"] = _phys(st, sp, atk, float(sp.get("counter_mult", 1.0)) * (1.0 + st.get_mod("counter_pct"))) * hits
			v["mods"] = {"damage_reduction_pct": float(sp.get("reduce", 0.0))}
			v["dur"] = float(sp.get("duration", 1.0))
		"shout":
			var ap: float = 1.0 + st.get_mod("aura_power_pct")
			var m := {}
			for src in ["self_buff", "party_buff"]:
				for k in sp.get(src, {}):
					m[k] = float(m.get(k, 0.0)) + float(sp[src][k]) * (ap if src == "party_buff" else 1.0)
			v["mods"] = m
			v["dur"] = float(sp.get("duration", 0.0))
			if sp.has("taunt"):
				v["weaken"] = float(sp["taunt"].get("weaken", 0.0)) + st.get_mod("taunt_weaken_pct")
				v["dur"] = float(sp["taunt"].get("duration", 0.0)) + st.get_mod("taunt_duration")
			if sp.has("heal"):
				v["heal"] = float(sp["heal"].get("flat", 0)) + float(sp["heal"].get("pct", 0.0)) * st.max_hp
		"invisibility":
			v["enchant_once"] = float(sp.get("bonus_pct", 0.0)) + st.get_mod("stealth_bonus_pct")
		"arcane_strike":
			var s: Dictionary = sp.get("strike", {})
			v["dmg"] = _arc(st, sp, float(s.get("damage", 0)) + atk * float(s.get("melee_scale", 0.0)), mp)
		"chain":
			var c: Dictionary = sp.get("chain", {})
			v["dmg"] = _arc(st, sp, float(c.get("damage", 0)), mp)
		"drain":
			var dr: Dictionary = sp.get("drain", {})
			var dd: float = _arc(st, sp, float(dr.get("damage", 0)), mp)
			v["dmg"] = dd
			# drain.gd: drain_power soma na fração curada (só se a magia cura).
			if float(dr.get("heal_pct", 0.0)) > 0.0:
				v["heal"] = dd * (float(dr.get("heal_pct", 0.0)) + st.get_mod("drain_power"))
		"curse":
			var cu: Dictionary = sp.get("curse", {})
			var cp: float = 1.0 + st.get_mod("curse_power")
			# curse.gd: curse_power alonga a duração (o enfraquecimento é fixo).
			v["weaken"] = float(cu.get("weaken_pct", 0.0))
			v["dur"] = float(cu.get("duration", 0.0)) * cp
			v["dmg"] = float(cu.get("dps", 0.0)) * float(cu.get("duration", 0.0)) * pw * cp
		"heal_area":
			var h: Dictionary = sp.get("heal", {})
			var hp: float = 1.0 + st.get_mod("heal_power")
			var hm := _heal_mult(st, String(sp.get("skill", "")))
			v["heal"] = (float(h.get("amount", 0)) + mp) * hm * hp + float(h.get("hot", 0.0)) * float(h.get("hot_duration", 0.0)) * hm * hp
		"summon":
			var fake := Node2D.new()
			var eq := Node.new()
			eq.set_script(_fake_eq)
			eq.name = "Equipment"
			eq.set("mp", mp)
			fake.add_child(eq)
			var bd: Dictionary = _summon.build_def(fake, sp, st)
			fake.free()
			var sd: Dictionary = sp.get("summon", {})
			var count := int(sd.get("count", 1))
			var limit := int(sd.get("limit", count)) + int(st.get_mod("summon_limit"))
			var alive := mini(limit, maxi(count, int(ceil(float(bd["duration"]) / float(sp.get("cooldown", 10.0))))))
			# Teto geral de aliados (summon.gd MAX_ALLIES), somado entre as magias.
			alive = mini(alive, maxi(0, int(_summon.MAX_ALLIES) - int(p.get("allies", 0))))
			p["allies"] = int(p.get("allies", 0)) + alive
			var every := float(sd.get("attack_cooldown", sd.get("pulse", {}).get("every", 1.2)))
			var mob_def := int(mob.get("defense", 0))
			var per_hit := maxf(1.0, float(bd["damage"]) - floor(mob_def * 0.5))
			v["summon_dps"] = per_hit / every * alive
			v["summon_hp"] = float(bd["hp"]) * alive
			v["persistent"] = true
		"transmutation":
			var f: Dictionary = sp.get("form", {})
			v["mods"] = f.get("mods", {})
			v["dur"] = float(f.get("duration", 0.0)) * (1.0 + st.get_mod("form_duration_pct"))
			if f.has("attack"):
				var a: Dictionary = f["attack"]
				v["form_dps"] = _arc(st, sp, float(a.get("damage", 0)), mp) / float(a.get("every", 1.0))
	# Fraqueza e resistência da família.
	var family: Dictionary = _states.FAMILIES.get(mob.get("family", ""), {})
	var element := String(_states.spell_hit(sp).element)
	if not element.is_empty() and not family.is_empty():
		v["dmg"] *= 1.0 + _states.WEAK if family.weak == element else (1.0 - _states.WEAK if family.strong == element else 1.0)
	return v

## Ofensiva/sustento da build contra `mob` {hp, defense, cd}.
func _offense(b: String, p: Dictionary, lv: int, mob: Dictionary) -> Dictionary:
	var st: Node = p["st"]
	var def: Dictionary = BUILDS[b]
	var cm: float = st.cost_multiplier()
	# Em luta a regeneração cai; o resto volta acertando (Rhythm).
	var pace: float = _R.regen(lv)
	var budget := {"mana": st.mana_regen_per_sec * pace + st.max_mana / FIGHT_SPAN, "stamina": st.stamina_regen_per_sec * pace + st.max_stamina / FIGHT_SPAN}
	if String(def["basic"]) == "wind_spark":
		# Metade do tempo na magia básica, que devolve mana.
		budget["mana"] += 0.5 / 0.45 * float(_R.mana_back(st.max_mana)) * SPARK_HITS
	# Vigor gasto esquivando sai do que sobra para bater.
	budget["stamina"] = maxf(0.0, budget["stamina"] - float(mob.get("dodge_cost", 0.0)) * cm)
	var mdef := int(mob.get("defense", 0))
	var ab_dps := 0.0
	var aoe_dps := 0.0
	var hps := float(st.get_mod("hp_regen"))
	var summon_dps := 0.0
	var summon_hp := 0.0
	var enchant := 0.0
	var weaken := 0.0
	var lifesteal := 0.0
	var ward := 0.0
	var time_frac := 0.0
	var dr_extra := 0.0
	var uptime_mods := {}
	var crit: float = _crit_factor(st)
	for sid in p["active"]:
		var sp: Dictionary = _spell(p, sid)
		var v := _ability_value(b, p, sid, mob)
		var cd := float(sp.get("cooldown", 1.0)) + CAST_TIME
		var rate := 1.0 / cd
		var res := String(sp.get("resource", "mana"))
		var cost := float(sp.get("cost", sp.get("mana_cost", 0))) * cm
		if v.get("persistent", false):
			# Invocação: recast só para manter/limite — conta 1 uso por duração.
			var sd: Dictionary = sp.get("summon", {})
			rate = 1.0 / maxf(cd, float(sd.get("duration", 60.0)) / maxf(1.0, int(sd.get("limit", sd.get("count", 1)))))
		var need := cost * rate
		if need > budget[res]:
			rate *= budget[res] / need
			need = budget[res]
		budget[res] -= need
		if res == "stamina" and float(v["dmg"]) > 0.0:
			budget[res] += rate * float(_R.stamina_back(st.max_stamina))
		time_frac += rate * CAST_TIME
		var dmg := float(v["dmg"])
		if dmg > 0.0:
			dmg = maxf(1.0, dmg * crit - floor(mdef * 0.5))
		ab_dps += dmg * rate
		if v.get("aoe", false):
			aoe_dps += dmg * rate
		hps += float(v["heal"]) * rate
		ward += float(v.get("barrier", 0.0)) * rate
		var up := clampf(float(v.get("dur", 0.0)) * rate, 0.0, 1.0)
		if v.get("persistent", false):
			up = 1.0
			summon_dps += float(v["summon_dps"])
			summon_hp += float(v["summon_hp"])
		enchant += float(v["enchant"]) * up
		enchant += float(v.get("enchant_once", 0.0)) * rate * MELEE_CD
		lifesteal += float(v.get("lifesteal", 0.0)) * up
		weaken = 1.0 - (1.0 - weaken) * (1.0 - float(v["weaken"]) * up)
		ab_dps += float(v.get("form_dps", 0.0)) * up
		var mods: Dictionary = v["mods"]
		for k in mods:
			uptime_mods[k] = float(uptime_mods.get(k, 0.0)) + float(mods[k]) * up
	# Modificadores médios dos buffs/formas: aplica de verdade no Stats.
	var saved: Dictionary = st.get_modifiers().duplicate()
	var with_buffs := saved.duplicate()
	for k in uptime_mods:
		if k == "duration":
			continue
		with_buffs[k] = float(with_buffs.get(k, 0.0)) + float(uptime_mods[k])
	st.set_modifiers(with_buffs)
	# Ataque básico.
	var basic := String(def["basic"])
	var bdmg := 0.0
	var bcd := MELEE_CD
	var bcost := 0.0
	var bres := "stamina"
	if basic == "punch":
		bdmg = _punch(st)
		bcd = float(_P.cooldown(st))
		bcost = _R.attack_cost(float(_db.base_def().get("attack_stamina_cost", 14.0)), lv) * bcd / MELEE_CD * st.cost_multiplier()
	elif basic == "melee":
		var base_def: Dictionary = _db.base_def()
		var unarmed := 0 if String(def.get("weapon_skill", "")) != "unarmed" else 4
		bdmg = float(st.compute_damage(int(base_def.get("melee_damage", 16)) + int(p["atk"]) + unarmed, "melee", false, String(def.get("weapon_skill", "blades"))))
		bcost = _R.attack_cost(float(base_def.get("attack_stamina_cost", 14.0)), lv) * st.cost_multiplier()
	else:
		var bsp: Dictionary = _spells.get_spell(basic)
		bdmg = _classic(st, bsp, int(p["atk"]), int(p["mp"]))
		bcd = float(bsp.get("cooldown", 0.6))
		bcost = _R.attack_cost(float(bsp.get("cost", 0)), lv) * st.cost_multiplier()
		bres = String(bsp.get("resource", "mana"))
	bdmg *= _crit_factor(st) * (1.0 + enchant) * st.basic_mult()
	bdmg = maxf(1.0, bdmg - floor(mdef * 0.5))
	var brate := (1.0 - clampf(time_frac, 0.0, 0.9)) / bcd
	if bcost > 0.0:
		# O que o vigor não cobre sai com metade da força.
		var full := minf(brate, maxf(0.0, budget[bres]) / bcost)
		brate = full + (brate - full) * float(_R.TIRED)
	var basic_dps := bdmg * brate
	hps += basic_dps * lifesteal
	var out := {"dps": ab_dps + basic_dps + summon_dps, "ab_dps": ab_dps, "basic_dps": basic_dps, "summon_dps": summon_dps,
		"summon_hp": summon_hp, "hps": hps, "ward": ward, "basic_hit": bdmg, "aoe_dps": aoe_dps, "weaken": weaken, "with_buffs": with_buffs}
	st.set_modifiers(saved)
	return out

func _duel(b: String, plv: int, mob_id: String, mlv: int) -> Dictionary:
	var key := "%s %d %s %d" % [b, plv, mob_id, mlv]
	if not _duels.has(key):
		_duels[key] = _fight(b, plv, mob_id, mlv)
	return _duels[key]

func _fight(b: String, plv: int, mob_id: String, mlv: int) -> Dictionary:
	var s: Dictionary = _E.stats_at_level(mob_id, mlv)
	var mob: Dictionary = _mobdb.get_mob(mob_id)
	var cd := float(mob.get("attack_cooldown", 1.4))
	var p := _make(b, plv)
	var st: Node = p["st"]
	var o := _offense(b, p, plv, {"hp": s["hp"], "family": mob.get("family", ""), "defense": s["defense"], "cd": cd})
	# Golpe recebido com os buffs médios ativos.
	var saved: Dictionary = st.get_modifiers().duplicate()
	st.set_modifiers(o["with_buffs"])
	var hit := float(st.mitigate(int(round(float(s["damage"]) * (1.0 - float(o["weaken"]))))))
	hit *= 1.0 - clampf(st.get_mod("dodge_chance"), 0.0, 0.75)
	hit *= 1.0 - clampf(st.get_mod("mana_shield_pct"), 0.0, 0.9) * 0.5
	var php := float(st.max_hp)
	st.set_modifiers(saved)
	# A barreira absorve antes da vida; o chefe abafa a cura (Stats.set_dread).
	var boss: bool = mob.get("rank") == "boss"
	var in_dps := hit / cd
	# Golpe com aviso, sem esquiva: um pesado a cada `every`, e o ciclo nunca é
	# menor que preparar + recuperar.
	var swing: Dictionary = mob.get("swing", {})
	if not swing.is_empty() and not mob.has("ranged"):
		var heavy: Dictionary = swing.heavy
		var n := int(heavy.every)
		in_dps = hit * (n - 1 + float(heavy.power)) / ((n - 1) * maxf(cd, float(swing.windup) + float(swing.recover))
			+ maxf(cd, float(heavy.windup) + float(heavy.recover)))
	var ehp := _life(o, st, boss)
	var net := in_dps - _mend(o, st, boss)
	var t_die := 999.0 if net <= 0.01 else minf(999.0, ehp / net)
	var t_kill := float(s["hp"]) / maxf(0.01, float(o["dps"]))
	# Bando de 3 (mata um por vez: em média 2 batendo; invocações dividem os golpes).
	var net3 := in_dps * 2.0 - _mend(o, st, boss)
	var t_die3 := 999.0 if net3 <= 0.01 else minf(999.0, ehp / net3)
	# Área acerta em média 2 do bando: o DPS de área conta 2×.
	var t_kill3 := float(s["hp"]) * 3.0 / maxf(0.01, float(o["dps"]) + float(o["aoe_dps"]))
	var awake := _awake(b, p, plv, mob, s, cd, hit, ehp)
	st.free()
	return {"awake": awake, "lost": maxf(0.0, net) * t_kill / php, "t_kill": t_kill, "t_die": t_die, "margin": t_die / maxf(0.01, t_kill), "margin3": t_die3 / maxf(0.01, t_kill3),
		"info": "mob hp %d dano %d def %d | golpe %.0f/%.1fs vs HP %.0f(+%.0f invoc) cura %.1f/s | dps %.0f" % [s["hp"], s["damage"], s["defense"], hit, cd, php, float(o["summon_hp"]), float(o["hps"]), float(o["dps"])]}

## A mesma luta para quem esquiva e anda. Sem o alcance dos padrões próprios de
## chefe (boss_behavior.gd), que não entram em nenhuma das duas contas.
func _awake(b: String, p: Dictionary, lv: int, mob: Dictionary, s: Dictionary, cd: float, hit: float, ehp: float) -> Dictionary:
	var swing: Dictionary = mob.get("swing", {})
	var taken := 1.0 - float(ATENTO.shot)
	var dodged := float(ATENTO.shot)
	var cycle := cd
	if not mob.has("ranged") and not swing.is_empty():
		var heavy: Dictionary = swing.heavy
		var light := int(heavy.every) - 1
		cycle = light * maxf(cd, float(swing.windup) + float(swing.recover)) + maxf(cd, float(heavy.windup) + float(heavy.recover))
		taken = light * (1.0 - float(ATENTO.light)) + float(heavy.power) * (1.0 - float(ATENTO.heavy))
		dodged = light * float(ATENTO.light) + float(ATENTO.heavy)
	# Ninguém rola mais que a recarga permite.
	var rolls := minf(dodged * float(ATENTO.rolls) / cycle, 1.0 / float(_dodge.COOLDOWN))
	var perfect := rolls * float(ATENTO.perfect)
	p.erase("allies")
	var o := _offense(b, p, lv, {"hp": s["hp"], "family": mob.get("family", ""), "defense": s["defense"], "cd": cd, "dodge_cost": (rolls - perfect) * float(_dodge.COST)})
	var basic: Dictionary = _spells.get_spell(String(BUILDS[b]["basic"])) if not String(BUILDS[b]["basic"]) in ["melee", "punch"] else {}
	var uptime := float(ATENTO.uptime if basic.is_empty() else ATENTO.uptime_far)
	var hands: float = (float(o["dps"]) - float(o["summon_dps"])) * uptime
	var dps: float = hands + float(o["summon_dps"]) + perfect * float(_dodge.BONUS) * float(o["basic_hit"])
	var in_dps := hit * taken / cycle
	var boss: bool = mob.get("rank") == "boss"
	var hps := _mend(o, p["st"], boss)
	# De longe, bate-se de graça até a criatura chegar.
	var free := 0.0
	if not basic.is_empty() and not mob.has("ranged"):
		free = maxf(0.0, float(basic.get("range", 200.0)) - 48.0) / maxf(20.0, float(mob.get("move_speed", 60.0)))
	var php := float(p["st"].max_hp)
	var t_kill := float(s["hp"]) / maxf(0.01, dps)
	var net := in_dps - hps
	var t_die := 999.0 if net <= 0.01 else minf(999.0, free + ehp / net)
	var t_kill3 := float(s["hp"]) * 3.0 / maxf(0.01, dps + float(o["aoe_dps"]) * uptime)
	return {"t_kill": t_kill, "margin": t_die / maxf(0.01, t_kill), "lost": maxf(0.0, net) * maxf(0.0, t_kill - free) / php,
		"lost3": maxf(0.0, in_dps * 2.0 - hps) * maxf(0.0, t_kill3 - free) / php}

## Cura e barreira por segundo; diante de um chefe, a cura tem teto.
func _mend(o: Dictionary, st: Node, boss: bool) -> float:
	var heal := float(o["hps"])
	if boss:
		var room: float = st.max_hp * float(_S.DREAD_RATE)
		heal = minf(heal, room) + maxf(0.0, heal - room) * float(_S.DREAD_LEAK)
	return heal + float(o["ward"])

## Vida que se tem para gastar: a sua, metade da dos aliados e, contra chefe,
## a primeira leva de cura e POTIONS poções.
func _life(o: Dictionary, st: Node, boss: bool) -> float:
	var life := float(st.max_hp) + float(o["summon_hp"]) * 0.5
	if boss:
		if float(o["hps"]) > st.max_hp * float(_S.DREAD_RATE):
			life += st.max_hp * float(_S.DREAD_BURST)
		var drink: Dictionary = _g("ItemDB").get_item("health_potion").use_effect
		life += POTIONS * (float(drink.heal) + st.max_hp * float(drink.heal_pct))
	return life

func _pool_level(pool: String) -> int:
	var r := _pool_range(pool)
	return int(round((r.x + r.y) / 2.0))

func _pool_range(pool: String) -> Vector2i:
	if pool.ends_with("_tribe"):
		for cp: Dictionary in _layout["camps"]:
			if String(cp.get("mob_pool", "")) == pool:
				return Vector2i(int(cp["level"][0]), int(cp["level"][1]))
	if pool == "snow_ruin":
		return Vector2i(58, 68)
	var bb := pool.get_slice("_", 0)
	var band := pool.get_slice("_", 1)
	var lv: Array = _layout["biomes"][bb]["bands"][band]["level"]
	return Vector2i(int(lv[0]), int(lv[1]))
