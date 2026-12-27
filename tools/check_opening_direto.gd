extends "res://tools/check_opening.gd"
## Quem ignora o vilarejo: recém-criado, nível 1, sem fazer missão nenhuma, vai
## a pé de Lenhafria ao Bastião e pega a primeira missão da cidade.

func _who() -> String:
	return "mage"

func _run() -> void:
	if not _prepare():
		return
	grid = root.get_node("Grid")
	log_ = root.get_node("QuestLog")
	fog = root.get_node("MapFog")
	world = root.get_node("WorldManager")
	Engine.max_physics_steps_per_frame = 40
	await _start()
	_expect(await _walk(grid.cell_of(_npc("guard"))), "chega ao Guarda (%s)" % grid.cell_of(player))
	_expect(deaths == 0, "sobreviveu à estrada no nível 1 (%d mortes)" % deaths)
	_expect(fog.is_revealed("overworld", CITY), "Bastião descoberto")
	_expect(load("res://scripts/world/respawn.gd").nearest("overworld", Vector2i(-10, 30)).id == "bastiao", "agora renasce no Bastião")
	await _talk("villager")
	_expect(await _press("Posso ajudar com isso."), "a Aldeã oferece a missão dos ratos")
	await _press("Aceito.")
	_expect(log_.get_status("rat_problem") == 1, "missão da cidade aceita sem passar pelo vilarejo")
	_expect(log_.get_status("inicio_eixo") == 1, "a missão do vilarejo continua à espera")
	print("direto: chegou nível %d, menor vida %d%%, %d poções" % [player.stats.level, roundi(lowest * 100), potions])
	Engine.time_scale = 1.0
	print("%s: %d ok, %d falha(s)" % [String(get_script().resource_path).get_file().get_basename(), ok, failures])
	quit(1 if failures else 0)
