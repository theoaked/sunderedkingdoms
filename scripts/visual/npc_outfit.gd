extends RefCounted
## Roupas de NPC sobre o corpo do jogador. O índice numérico é a ficha
## do de-para. Os identificadores de missões e elenco independem do idioma.

const ATLAS := "res://assets/sprites/npcs/outfits.png"
const ROW_FRONT := 2
const DYE := preload("res://assets/shaders/npc_dye.gdshader")
const SIZE := 24
const COLUMNS := 16
static var _catalog: Dictionary
static var _poses: Dictionary
static var _materials := {}
static var _atlas: Texture2D

var design: Dictionary
var index: int
var head: Sprite2D
var torso: Sprite2D
var _last_anim := ""
var _last_row := -1
var _last_frame := -1

static func lookup(look: String, actor: String) -> String:
	if _catalog.is_empty():
		_atlas = load(ATLAS)
		_catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/npc_outfits.json"))
		_poses = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/npcs/poses.json"))
	return _catalog.variants.get(look + "/" + actor, _catalog.looks.get(look, ""))

func _init(key: String) -> void:
	index = int(key) - 1
	design = _catalog.outfits[key]

func entry(scale: float) -> Dictionary:
	var layers := ["plb_base", "plb_pants", "plb_boots", "plb_" + String(design.armor), "plb_rope_belt"]
	if "skull" not in design.details:
		layers.append("plb_hair")
	if "helmet" in design.details:
		layers.append("plb_iron_helmet")
	return {"native": true, "scale": scale, "layers": layers}

func equipment() -> Dictionary:
	var items := {}
	for slot in ["weapon", "shield"]:
		if design.has(slot):
			items[slot] = design[slot]
	return items

func material(part: String) -> Material:
	var color: String
	var value: float
	match part:
		"plb_base":
			color = design.skin
			value = 194
		"plb_hair":
			color = design.hair
			value = 90
		"plb_pants":
			color = design.pants
			value = 86
		"plb_plate_armor":
			color = "#72798a"
			value = 110
		"plb_tunic", "plb_leather_armor", "plb_mage_robe":
			color = "#915734" if design.role == "blacksmith" else design.cloth
			value = 177 if part == "plb_tunic" else 87
		"plb_iron_shield":
			color = design.cloth
			value = 153
		"plb_oak_staff":
			color = "#98613b"
			value = 100
		_:
			return null
	var key := part + color
	if part in ["plb_iron_shield", "plb_oak_staff"]:
		key += str(design.style) + String(design.jewel)
	if not _materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = DYE
		mat.set_shader_parameter("dye", _rgb(color))
		mat.set_shader_parameter("reference", value / 255.0)
		mat.set_shader_parameter("skin", part == "plb_base")
		mat.set_shader_parameter("staff", part == "plb_oak_staff")
		mat.set_shader_parameter("accent", _rgb(design.jewel))
		mat.set_shader_parameter("crest", int(design.style) if part == "plb_iron_shield" else -1)
		_materials[key] = mat
	return _materials[key]

static func _rgb(code: String) -> Vector3:
	var c := Color.html(code)
	return Vector3(c.r, c.g, c.b)

func attach(rig: Node2D, layers: Array) -> Array:
	torso = Sprite2D.new()
	head = Sprite2D.new()
	var at := rig.get_child_count()
	for layer: Dictionary in layers:
		if layer.has("held") and not layer.back:
			at = mini(at, layer.sprite.get_index())
	# O punho reordena o conjunto ao virar para oeste. Inclua também
	# os acessórios, para preservar o escudo à frente do avental.
	var order := layers.duplicate()
	for s in [torso, head]:
		s.texture = _atlas
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.region_enabled = true
		rig.add_child(s)
		rig.move_child(s, at)
		order.insert(at, {"sprite": s, "part": "npc_detail"})
		at += 1
	_last_anim = ""
	return order

## Também evita atualizar todas as camadas de NPCs parados a cada frame.
func changed(anim: String, row: int, frame: int) -> bool:
	if anim == _last_anim and row == _last_row and frame == _last_frame:
		return false
	_last_anim = anim
	_last_row = row
	_last_frame = frame
	var pose: String = anim if _poses.has(anim) else "walk"
	var direction := ROW_FRONT if pose == "hurt" else row
	var frames: Array = _poses[pose][0 if pose == "hurt" else row]
	var offset: Array = frames[clampi(frame, 0, frames.size()-1)]
	var origin := Vector2((index % COLUMNS * 4 + direction) * SIZE, floori(float(index)/COLUMNS) * 2 * SIZE)
	head.region_rect = Rect2(origin, Vector2(SIZE, SIZE))
	torso.region_rect = Rect2(origin + Vector2(0, SIZE), Vector2(SIZE, SIZE))
	head.position = Vector2(offset[0], offset[1]-14)
	torso.position = Vector2(offset[2], offset[3])
	# A partir do terceiro quadro de queda o cinto já saiu de cena.
	torso.visible = pose != "hurt" or frame < 2
	head.rotation = -PI/2 if pose == "hurt" and frame >= 4 else 0.0
	return true
