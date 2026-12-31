extends RefCounted
## Lanterna do Coveiro em luta: um clarão. Mortos-vivos fogem por FEAR s (os
## chefes só ficam lentos); as outras criaturas perdem o golpe que preparavam.

const U := preload("res://scripts/abilities/arcane_util.gd")
const AU := preload("res://scripts/abilities/ability_util.gd")
const RADIUS := 176.0
const FEAR := 3.5

static func cast(caster: Node, _spell: Dictionary, _stats: Node, _dir: Vector2, _target: Vector2) -> void:
	var me := caster as Node2D
	load("res://scripts/vfx/lantern_flash.gd").burst(me, RADIUS)
	for e: Node2D in U.enemies_near(me.get_tree(), me.global_position, RADIUS):
		if Enemy.node_is_calm(e):
			continue
		var undead := String(MobDB.get_mob(String(e.get("enemy_id"))).get("family", "")) == "undead"
		if undead and String(e.rank) == "boss":
			AU.slow(e, 0.55, 2.0)
		elif undead:
			e.scare(me, FEAR)
		elif String(e.rank) != "boss" and e.get("swing"):
			e.swing.cancel()
