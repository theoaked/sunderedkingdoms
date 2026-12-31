extends "res://scripts/vfx/vfx_effect.gd"
## Silhueta, luz e movimento no instante de soltar uma habilidade.
## A área de dano continua sendo desenhada pelo efeito do próprio golpe.
## Acompanha quem lançou; só o chão rachado ("rift") fica onde nasceu.
const STYLES := {
	"cut": "melee_strike warrior_execution warrior_riposte split_edge pilfer_blade steel_gale dagger_fan assassin_backstab assassin_hemorrhage gloom_fangs axe_storm iron_verdict dawn_edge arcane_strike",
	"spin": "barbarian_whirl whirlwind blood_moon steel_orbit blade_circle lotus_kick",
	"palm": "punch monk_flurry monk_counter_palm still_palm ki_wave fist_mandala",
	"dash": "warrior_charge barbarian_leap warrior_pierce archer_roll assassin_pierce knight_dash barbarian_dash thief_dash monk_wind_step assassin_shadow_step",
	"bow": "arrow_basic arrow_shot triple_shot arrow_rain archer_multishot archer_arrow_rain winter_fan burning_field holy_arrow splinter_arrow tool_hook",
	"guard": "iron_skin knight_shield_wall knight_shield_bash shield_quake iron_march bulwark_field arcane_shield mana_shield guardian_aura paladin_divine_shield paladin_devotion_aura",
	"cry": "battle_cry barbarian_war_cry knight_taunt",
	"ember": "fire_bolt flame_wave sea_of_flames cinder_split meteor brimstone_rain ember_seal cataclysm",
	"ice": "ice_lance frost_nova prism_shards",
	"storm": "chain_lightning lightning_call static_storm thunder_stomp",
	"sun": "heal_self great_heal healing_circle renew blessing radiant_wave garden_of_light solar_pillar paladin_hammer sanctum oasis dawn_hammers star_light tool_lantern",
	"rift": "earth_rift ground_slam rupture_ground raging_ground shrapnel_bomb archer_snare_trap thief_caltrops",
	"vine": "bramble_grove thorn_eruption root_circle venom_fan toxic_cloud",
	"veil": "weakness_curse slowing_hex life_drain mana_theft thief_vanish midnight_veil bone_wave grasping_graves corruption_pool ossuary red_tithe",
	"edge": "spellblade",
	"gate": "town_portal astral_well rune_orbit runic_forge magic_bolt arcane_burst star_shards wind_spark ancestral_tornado",
	"gold": "thief_pickpocket",
}
const PALETTE := {
	"cut": "c7eaff", "spin": "f1bd7a", "palm": "ffcb73", "dash": "b0e9df",
	"bow": "ffd88d", "guard": "88c8ff", "cry": "ff9251", "ember": "ff6924",
	"ice": "80eaff", "storm": "a599ff", "sun": "ffe283", "rift": "d99c61",
	"vine": "91da51", "veil": "bc6def", "gate": "9295ff", "gold": "ffcf45",
	"form": "9dfa9e", "summon": "81ffd5", "edge": "ffe198"
}
const ACCENTS := {
	"assassin_hemorrhage": "ff4355", "blood_moon": "ef3153", "assassin_backstab": "b189ff",
	"gloom_fangs": "b678ff", "pilfer_blade": "ffce68", "dawn_edge": "fff291",
	"assassin_pierce": "b888ff", "warrior_pierce": "ff5560", "barbarian_dash": "ff8b53", "axe_storm": "ff984c",
	"barbarian_blood_rage": "e62d40", "archer_frost_arrows": "63eaff",
	"warrior_flame_blade": "ff6325", "thief_poison_blade": "86ed52",
	"assassin_shadow_blade": "b267ff", "monk_thunder_fists": "9590ff",
}
static var styles := {}
var style := ""
var ink := Color.WHITE
var aim := Vector2.RIGHT
var phase := 0.0
var size := 1.0
var handed := 1.0
var _lamp: Node2D
var _path := PackedVector2Array()

static func style_for(id: String, spell: Dictionary) -> String:
	if styles.is_empty():
		for key in STYLES:
			for name_id in STYLES[key].split(" "):
				styles[name_id] = key
	match String(spell.get("script", "")).get_file():
		"transmutation.gd": return "form"
		"summon.gd": return "summon"
		"weapon_enchant.gd": return "edge"
	return styles.get(id, "")

func configure(id: String, spell: Dictionary, caster: Node2D, dir: Vector2, vfx: Node, hand: float) -> void:
	style = style_for(id, spell)
	if style.is_empty():
		style = "gate"
	aim = dir.normalized() if not dir.is_zero_approx() else Vector2.RIGHT
	handed = hand
	phase = (id.hash() % 360) * PI / 180.0
	ink = Color(PALETTE[style])
	if spell.has("color"):
		ink = vfx.color_of(spell.color).lightened(.12)
	if ACCENTS.has(id):
		ink = Color(ACCENTS[id])
	var basic := bool(spell.get("basic", false))
	size = .66 if basic else clampf(.86 + float(spell.get("cooldown", 1)) * .026, .88, 1.24)
	setup("release_" + id, {"follow": style != "rift"}, {"target": caster}, vfx)
	_life = .24 if basic else (.36 if style in ["cut", "palm", "bow", "dash"] else .58)
	if style == "dash":
		_path.append(caster.global_position)
	_lamp = DayLight.add_light(self, Vector2.ZERO, 90 * size, ink * .38)
	material = vfx.additive_material()

func _process(delta: float) -> void:
	super(delta)
	var k := clampf(_t / _life, 0, 1)
	_lamp.color = ink * (.44 * (1.0 - k) * size)
	if style == "dash" and _path[-1].distance_squared_to(global_position) > 4:
		_path.append(global_position)
		if _path.size() > 10:
			_path.remove_at(0)

func _gleam(p: Vector2, r: float, a: float) -> void:
	draw_texture_rect(_vfx.texture("glow"), Rect2(p - Vector2.ONE*r, Vector2.ONE*r*2), false, Color(ink, a))

func _shard(p: Vector2, d: Vector2, w: float, a: float) -> void:
	var side := d.normalized().orthogonal() * w
	if d.length_squared() < .1 or w < .05:
		return
	draw_colored_polygon(PackedVector2Array([p-d*.45, p+side, p+d, p-side]), Color(ink, a))
	draw_line(p-d*.25, p+d*.82, Color(ink.lightened(.68), a), 1.0)

# Faixas afiladas: a ponta da lâmina avança antes do resto do arco.
func _sweep(k: float, a: float, spin: bool) -> void:
	var count := 3 if spin else 1
	for n in count:
		var tip := aim.angle() + n*TAU/count + handed * (k * (5.2 if spin else 2.6) - 1.15)
		var prev := Vector2.ZERO
		for i in 19:
			var f := i / 18.0
			var p := Vector2.from_angle(tip - handed * (1-f) * minf(2.2, k*9))
			p *= (20 + n*3 + 13*f + 5*k) * size
			if i:
				draw_line(prev,p,Color(ink, a*f*.55), 1 + 5*f)
				draw_line(prev,p,Color(Color.WHITE, a*f), 1.2)
			prev = p
		_gleam(prev, 14, a)
		_shard(prev, Vector2.from_angle(tip)*6, 1.4, a)

func _draw() -> void:
	var k := clampf(_t / _life, 0, 1)
	var a := 1.0 - smoothstep(.22, 1.0, k)
	var f := _ease_out(k)
	var r := (9 + f * 21) * size
	var col := Color(ink, a*.72)
	var y := Vector2.DOWN
	var side := aim.orthogonal()
	_gleam(Vector2.ZERO, r * 1.65, a * .32)
	match style:
		"cut", "spin":
			_sweep(k,a,style == "spin")
		"palm", "bow":
			var tip := aim * r
			for i in range(-2,3):
				var p := tip + side*i*4 - aim * absf(i)*3
				_shard(p, aim*(10-absf(i)*2), 1.2, a)
			_gleam(tip, 17,a*.7)
			if style == "palm":
				draw_arc(tip, 2+f*11,0,TAU,20,col,1.5)
		"dash":
			if _path.size() < 2:
				return
			var normal := (_path[-1]-_path[0]).normalized().orthogonal()
			for i in range(1,_path.size()):
				var t := i / float(_path.size())
				for j in [-1,1]:
					var offset: Vector2 = normal*j*9
					var p := _path[i]-global_position+offset
					_gleam(p, 9, t*a*.5)
					draw_line(p, p+normal*j*3, Color(ink, a*t),1)
					draw_line(_path[i-1]-global_position+offset*t,_path[i]-global_position+offset,Color(ink,t*a*.52),2)
		"guard":
			for i in 6:
				var u := Vector2.from_angle(i*TAU/6 + .46*f)
				var p := u*(18+f*5)
				draw_line(p,p.rotated(PI/3),col,1.6)
				_shard(p,u*6,2.5,a)
				_gleam(p,10,a*.55)
		"cry":
			for i in 3:
				var radius := (k*55-i*9)*size
				if radius > 0:
					draw_arc(Vector2.ZERO,radius,-PI,PI,48,Color(ink,a*.6),2)
		"storm":
			for i in 4:
				var u := Vector2.from_angle(i*PI/2 + phase + k)
				var pts := PackedVector2Array([u*9])
				for j in range(1,7):
					pts.append(u*(9+j*4)+u.orthogonal()*sin(j*8+i+floor(k*10))*4)
				draw_polyline(pts,Color(ink,a*.36),4)
				draw_polyline(pts,Color(Color.WHITE,a),1)
		"form":
			for i in 2:
				var sign_side := -1 if i == 0 else 1
				for j in 3:
					var arc := PackedVector2Array()
					for n in 10:
						var h := n/9.0
						var x := 8+j*4 + sin(PI*h)*9
						arc.append(Vector2(sign_side*x,17-(h*29+f*16)+j*3))
					draw_polyline(arc, Color(ink,a*.68),1.6)
					_gleam(arc[-1],11,a*.72)
		"gate", "summon", "veil":
			for i in 3:
				var angle := phase + i*TAU/3 + f*3
				var rad := (34-r*.73) if style == "veil" else r
				var lift := -f*22 if style == "summon" else 0.0
				draw_set_transform(y*(lift+7),0,Vector2(1,.52))
				draw_arc(Vector2.ZERO,rad,angle,angle+1.65,14,col,1.6)
				draw_set_transform(Vector2.ZERO)
				var p := Vector2.from_angle(angle)*Vector2(rad,rad*.52)+y*(lift+7)
				_shard(p,-y*8,2.3,a)
				_gleam(p,12,a*.65)
		"edge":
			for i in range(-1,2):
				var p := aim*(8+f*14)+side*i*7
				_shard(p,aim*(22-absf(i)*6),2.8,a)
				_gleam(p,15,a*.72)
		"sun":
			for i in 7:
				var p := Vector2(cos(phase+i*2.4)*r*.74,8-f*(18+i*3))
				_shard(p,-y*10,1.4,a)
				_shard(p,Vector2.RIGHT*4,1,a)
				_gleam(p,13,a*.55)
		"vine":
			for i in 5:
				var u := Vector2.from_angle(phase+i*TAU/5)
				var prev := u*7
				for j in range(1,8):
					var p := u.rotated(sin(j*.7+k)*.28)*(7+r*j/8)
					draw_line(prev,p,col,1.5)
					if j%3 == 0:
						_shard(p,u.rotated(j)*6,2,a)
					prev = p
		"ember", "ice", "rift", "gold":
			for i in 11:
				var u := Vector2.from_angle(phase+i*2.4)
				var p := u*r*(.65+.035*i)
				match style:
					"ice": _shard(p,u*(7+i%4*2),2.3,a)
					"rift":
						p.y += 36*k*k - (19+i)*k
						var rock := Vector2(2+i%4,3)
						draw_line(u*r, u*r*.52, Color(ink,a*.46),1)
						draw_rect(Rect2(p,rock),col)
						draw_line(p, p+Vector2.RIGHT*rock.x,Color(Color.WHITE,a),1)
						_gleam(p, 9, a*.45)
					"gold": draw_arc(p-y*40*k*(1-k),3,0,TAU,8,col,1.5)
					"ember":
						p.y -= f*13
						_gleam(p,12,a*.8)
						_shard(p,-y*(5+i%5),2,a)
