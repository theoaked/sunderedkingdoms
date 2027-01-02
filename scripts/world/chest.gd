extends StaticBody2D
class_name Chest
## Baú de recompensa ou exploração. Abre UMA vez por save: o estado fica
## no WorldManager (`opened_chests`) e vai junto no save. Conteúdo fixo em
## `data/chests.json` (`chest_id` → gold / items / by_class).
##
## Abrir: chegar perto e apertar `interact` (E). Os itens vão direto pro
## inventário (o que não couber cai no chão) + toast. Emite
## `EventBus.chest_opened(chest_id, items)`.
##
## Baú de chefe (`*_reward`): ouro e poções saem todos, mas das peças se leva
## uma entre três (boss_reward.gd). Ele se enche de novo a cada vez que o chefe
## cai, enquanto houver peça que o jogador não levou.

const INTERACT_RANGE := 52.0
const BossReward := preload("res://scripts/world/boss_reward.gd")
const Art := preload("res://scripts/world/prop_art.gd")
const Depth := preload("res://scripts/world/depth_order.gd")

@export var chest_id: String = ""

@onready var sprite: Sprite2D = $Sprite2D
@onready var label: Label = $Label

var _player_near: bool = false

func _ready() -> void:
	add_to_group("chest")
	add_to_group("interactable")
	collision_layer = 1
	collision_mask = 0
	# O corpo fica no centro da célula; só o desenho ordena pelo pé.
	y_sort_enabled = true
	label.z_index = 3
	InputHints.bind(self, _refresh_look)

func is_opened() -> bool:
	return WorldManager.is_chest_opened(chest_id)

func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var near := player != null and player.global_position.distance_to(global_position) <= INTERACT_RANGE
	if near != _player_near:
		_player_near = near
		_refresh_look()

func _refresh_look() -> void:
	var opened := is_opened()
	Art.sprite(sprite, "chest_open" if opened else "chest")
	sprite.position.y = Depth.sort_y(Grid.world_to_cell(global_position)) - global_position.y
	sprite.offset.y -= sprite.position.y
	label.text = Lang.t("Vazio") if opened else InputHints.adapt(Lang.t("Abrir (E / A)"))
	label.visible = _player_near

## Interface `interactable`: o Player escolhe o alvo mais próximo e chama
## interact() (E / botão A / clique).
var interact_range: float = INTERACT_RANGE

func interact(player: Node = null) -> void:
	if BossReward.is_boss_chest(chest_id) and not is_opened() and not BossReward.left(chest_id).is_empty():
		BossReward.open_choice(get_tree(), self, player if player else get_tree().get_first_node_in_group("player"))
		return
	open()

## Abre levando `item_id` entre as peças oferecidas.
func take_piece(item_id: String) -> Array:
	return open(item_id)

## Abre o baú (também usado pelos testes). Retorna os itens entregues
## (vazio se já estava aberto).
func open(piece := "") -> Array:
	if is_opened():
		EventBus.toast_requested.emit(Lang.t("O baú está vazio."))
		return []
	var player := get_tree().get_first_node_in_group("player")
	var inv: Inventory = player.get_node_or_null("Inventory") as Inventory if player else null
	if inv == null:
		return []
	var items := WorldManager.get_chest_items(chest_id, PlayerClassDB.chest_class(GameState.player_class))
	if BossReward.is_boss_chest(chest_id):
		if piece.is_empty():
			var three := BossReward.offer(chest_id, player.get_node("Stats"))
			piece = three[0] if not three.is_empty() else ""
		# Ouro e poções só na primeira vez.
		var again := not BossReward.taken(chest_id).is_empty()
		items = items.filter(func(e: Dictionary) -> bool: return not again and not BossReward.is_piece(e.item_id))
		if not piece.is_empty():
			items.append({"item_id": piece, "count": 1})
			BossReward.take(chest_id, piece)
	if WorldManager.get_chest(chest_id).has("cell") and not inv.can_fit_all(items):
		EventBus.toast_requested.emit(Lang.t("Mochila cheia. Libere espaço e volte para abrir o baú."))
		return []
	var names: Array[String] = []
	for entry: Dictionary in items:
		var item_id := String(entry.get("item_id", ""))
		var count := int(entry.get("count", 1))
		var leftover := inv.add_item(item_id, count)
		if ItemDB.is_legendary(item_id) and leftover == 0:
			LegendaryRegistry.mark_found(item_id)
		if leftover > 0:
			_drop(item_id, leftover)
		var item_name := String(ItemDB.get_item(item_id).get("name", item_id))
		names.append(("%d %s" % [count, item_name]) if count > 1 else item_name)
	WorldManager.mark_chest_opened(chest_id)
	for e: Dictionary in items:
		if ItemDB.is_legendary(e.item_id):
			load("res://scenes/ui/legendary_reveal.gd").show_item(get_tree(), e.item_id, global_position)
	EventBus.chest_opened.emit(chest_id, items)
	EventBus.toast_requested.emit(Lang.t("Baú aberto: %s") % ", ".join(names))
	_refresh_look()
	return items

func _drop(item_id: String, count: int) -> void:
	# Carregada só aqui: como preload, a cena fecha um ciclo com o mapa e vem vazia.
	var pickup := (load("res://scenes/world/item_pickup.tscn") as PackedScene).instantiate()
	pickup.item_id = item_id
	pickup.count = count
	pickup.position = position + Vector2(randf_range(-10, 10), 26)
	get_parent().add_child.call_deferred(pickup)
	EventBus.toast_requested.emit(Lang.t("Inventário cheio — item deixado no chão."))
