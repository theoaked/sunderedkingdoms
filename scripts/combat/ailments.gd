extends Node
class_name Ailments
## O que os inimigos põem no jogador. Nó filho "Ailments" do player.
##
##  - lentidão (`slow`): anda mais devagar;
##  - imobilização (`root`): não anda nem rola, mas ainda ataca e conjura;
##  - atordoamento (`stun`): não anda, não ataca e não usa habilidades;
##  - veneno (`poison`): dano por segundo, o mesmo nó dos itens (`ItemBurn`).
##
## Quem põe: `on_hit` do mob em data/mobs.json (ver `from_mob`) ou qualquer
## script pelos métodos daqui. `<tipo>_resist_pct` do Stats encurta a duração, e
## os itens com gatilho `rooted`/`slowed`/`stunned` + `shorten_pct` também.
## Depois de atordoar ou prender há uma folga (`GRACE`): vários inimigos não
## conseguem emendar um efeito no outro.

signal ended(kind: String)

const GRACE := 4.0
const EVENTS := {"slow": "slowed", "root": "rooted", "stun": "stunned"}
static var NAMES := Lang.dict({"slow": "Lento", "root": "Preso", "stun": "Atordoado"})
const FX := {"slow": "frost_slow", "root": "root_bind", "stun": "daze"}

## Testes: todo `chance` de mob acontece.
static var force_procs := false

var slow_factor := 1.0
var _left := {"slow": 0.0, "root": 0.0, "stun": 0.0}
var _grace := {"root": 0.0, "stun": 0.0}
var _stats: Stats

static func of(who: Node) -> Ailments:
	return who.get_node_or_null("Ailments") as Ailments if is_instance_valid(who) else null

## Atordoado: não ataca nem conjura.
static func blocks(who: Node) -> bool:
	var a := of(who)
	return a != null and a.has("stun")

func _ready() -> void:
	_stats = get_parent().get_node("Stats")
	_stats.died.connect(clear)

func has(kind: String) -> bool:
	return is_poisoned() if kind == "poison" else float(_left[kind]) > 0.0

func left(kind: String) -> float:
	if kind == "poison":
		return _burn().left if is_poisoned() else 0.0
	return float(_left[kind])

func can_move() -> bool:
	return not has("root") and not has("stun")

func move_factor() -> float:
	return slow_factor

func slow(factor: float, seconds: float) -> void:
	if _put("slow", seconds):
		slow_factor = minf(slow_factor, clampf(factor, 0.2, 1.0))

func root(seconds: float) -> void:
	_put("root", seconds)

func stun(seconds: float) -> void:
	_put("stun", seconds)

func poison(dps: float, seconds: float) -> void:
	if not _stats.is_dead and not _stats.invulnerable:
		ItemEffects.apply_burn(get_parent(), "poison", dps, seconds)

func is_poisoned() -> bool:
	var burn := _burn()
	return burn != null and burn.element == "poison" and burn.left > 0.0

## Tira o veneno. false = não havia.
func cure_poison() -> bool:
	if not is_poisoned():
		return false
	var burn := _burn()
	burn.left = 0.0
	burn.queue_free()
	return true

func clear() -> void:
	for kind: String in _left:
		_left[kind] = 0.0
	for kind: String in _grace:
		_grace[kind] = 0.0
	slow_factor = 1.0
	cure_poison()

func _burn() -> ItemEffects.Burn:
	var burn := get_parent().get_node_or_null("ItemBurn") as ItemEffects.Burn
	return burn if burn != null and not burn.is_queued_for_deletion() else null

func _put(kind: String, seconds: float) -> bool:
	if seconds <= 0.0 or _stats.is_dead or _stats.invulnerable or float(_grace.get(kind, 0.0)) > 0.0:
		return false
	seconds *= 1.0 - clampf(_stats.get_mod(kind + "_resist_pct"), 0.0, 0.8)
	var gear := ItemTriggers.of(get_parent())
	if gear:
		seconds *= gear.shorten(EVENTS[kind])
	if seconds > float(_left[kind]):
		_left[kind] = seconds
		VFX.spawn(FX[kind], (get_parent() as Node2D).global_position, {"target": get_parent(), "duration": seconds})
	return true

func _process(delta: float) -> void:
	for kind: String in _grace:
		_grace[kind] = maxf(0.0, float(_grace[kind]) - delta)
	for kind: String in _left:
		if float(_left[kind]) <= 0.0:
			continue
		_left[kind] = float(_left[kind]) - delta
		if float(_left[kind]) <= 0.0:
			_left[kind] = 0.0
			if kind == "slow":
				slow_factor = 1.0
			else:
				_grace[kind] = GRACE
			ended.emit(kind)

## Efeitos do golpe de um mob que tirou vida do alvo. Blocos do `on_hit`:
##   {"kind": "poison", "chance": 0.2, "pct": 0.12, "duration": 4}
##       `pct` = fração do dano do mob por segundo
##   {"kind": "slow", "chance": 0.25, "factor": 0.65, "duration": 2}
##   {"kind": "root" | "stun", "chance": 0.12, "duration": 1}
static func from_mob(effects: Array, damage: int, target: Node) -> void:
	var a := of(target)
	if a == null:
		return
	for e: Dictionary in effects:
		if not force_procs and randf() >= float(e.get("chance", 1.0)):
			continue
		var seconds := float(e.duration)
		match String(e.kind):
			"poison": a.poison(maxf(1.0, damage * float(e.pct)), seconds)
			"slow": a.slow(float(e.factor), seconds)
			"root": a.root(seconds)
			"stun": a.stun(seconds)
