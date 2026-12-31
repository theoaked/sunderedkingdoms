extends "res://tools/check_swing.gd"
## Corte Transpassante e Corte da Penumbra: atravessam o inimigo depois da
## esquiva perfeita (scripts/abilities/pierce.gd).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_pierce.gd -- --save-path=<tmp>/
##
## Com janela e `--shots=<pasta>/`, fotografa o corte e o slot aceso.

var C: Node

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_pierce: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	Marks = load("res://scripts/combat/ground_warnings.gd")
	await _new_game("knight")
	_unpause()
	P = _player()
	G = _g("Grid")
	D = P.dodge
	C = P.get_node("SpellCaster")
	_g("WorldManager").load_map_now("crypt")
	await _wait(20)
	for s in get_nodes_in_group("enemy_spawner"):
		s.queue_free()
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await _wait(5)
	P.stats.max_hp = 5000
	P.stats.hp = 5000
	_talents()
	C.set_slot(0, "warrior_pierce")
	C.set_slot(1, "assassin_pierce")
	await _wait(3)
	await _plain()
	await _through()
	await _shadow()
	await _blocked()
	await _real()
	await _auto()
	await _auto_mouse()
	await _slot()
	print("check_pierce: %d ok, %d falha(s)" % [_oks, _fails.size()])
	Engine.time_scale = 1.0
	quit(0 if _fails.is_empty() else 1)

func _ready_up() -> void:
	P.stats.max_stamina = 100.0
	P.stats.stamina = 100.0
	C._cooldowns.fill(0.0)
	D._bonus = 0.0

func _target(cell: Vector2i) -> Node2D:
	var e := await _foe("skeleton", cell)
	e.set_physics_process(false)
	# Pode ter dado um passo antes de parar.
	G.release_all(e)
	e._mover.teleport(G.cell_to_world(cell))
	return e

func _dots(e: Node2D) -> Array:
	return e.get_children().filter(func(n: Node) -> bool: return n.get("element") != null).map(func(n: Node) -> String: return String(n.element))

func _talents() -> void:
	var ps := _g("PerkSystem")
	var db := _g("SpellDB")
	for id: String in ["warrior_pierce", "assassin_pierce"]:
		_check(ps.has_perk(id) and db.has_spell(id) and String(ps.get_perk(id).spell) == id, "%s na árvore" % id)
		_check(ResourceLoader.exists("res://assets/sprites/spells/%s.png" % id), "%s tem ícone" % id)
	for id: String in ["warrior_roll", "assassin_roll"]:
		_check(not ps.has_perk(id) and not db.has_spell(id), "%s saiu" % id)

## Sem esquiva perfeita: golpe à frente, com custo, sem sair do lugar.
func _plain() -> void:
	var at := _arena()
	await _place(at)
	var e := await _target(at + Vector2i(1, 0))
	P._set_lock_target(e)
	_ready_up()
	var hp: int = e.stats.hp
	_check(C.cast(0), "lança sem esquiva")
	_check(e.stats.hp < hp and P.get_cell() == at, "golpe comum, sem atravessar")
	_check(P.stats.stamina < 100.0 and C.get_cooldown(0) > 3.0, "gasta vigor e recarrega (vigor %.1f, recarga %.1f)" % [P.stats.stamina, C.get_cooldown(0)])
	_check(not "blood" in _dots(e), "sem sangramento (%s)" % [_dots(e)])
	P.release_target_lock()
	e.queue_free()
	await _wait(3)

func _through() -> void:
	var at := _arena()
	await _place(at + Vector2i(-2, 0))
	var e := await _target(at)
	var near := await _target(at + Vector2i(-1, 0))
	var aside := await _target(at + Vector2i(0, -2))
	P._set_lock_target(e)
	_ready_up()
	P.stats.stamina = 0.0
	D._bonus = 2.0
	await _wait(2)
	var hp: Array = [e.stats.hp, near.stats.hp, aside.stats.hp]
	await _shot("slot.png")
	D._bonus = 2.0
	_check(C.cast(0), "lança sem vigor na janela")
	_check(P.get_cell() == at + Vector2i(1, 0), "sai do outro lado (%s)" % [P.get_cell() - at])
	_check(e.stats.hp < hp[0] and near.stats.hp < hp[1], "corta o alvo e quem está no caminho")
	_check(aside.stats.hp == hp[2], "não acerta quem está fora do caminho")
	_check("blood" in _dots(e), "sangramento (%s)" % [_dots(e)])
	_check(D.bonus_left() == 0.0, "gasta o bônus da esquiva")
	await process_frame
	await process_frame
	await _shot("corte.png")
	P.release_target_lock()
	for n in [e, near, aside]:
		n.queue_free()
	await _wait(5)

## Penumbra: sombra e costas. O alvo vem do mais perto quando a mira não ajuda.
func _shadow() -> void:
	var at := _arena()
	await _place(at + Vector2i(0, 2))
	var e := await _target(at)
	_ready_up()
	D._bonus = 2.0
	_check(C.cast(1), "Penumbra lança")
	_check(P.get_cell() == at + Vector2i(0, -1), "atravessa sem mira travada (%s)" % [P.get_cell() - at])
	_check("shadow" in _dots(e), "corrói com sombra (%s)" % [_dots(e)])
	_check(P.has_meta("v9_backstab"), "vale como pelas costas")
	await process_frame
	await _shot("penumbra.png")
	e.queue_free()
	await _wait(5)

## Sem lugar do outro lado, ou longe demais: golpe comum.
func _blocked() -> void:
	var at := _arena()
	await _place(at + Vector2i(-1, 0))
	var foes: Array = []
	for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, -1), Vector2i(0, 1), Vector2i(0, -1)]:
		foes.append(await _target(at + d))
	P._set_lock_target(foes[0])
	_ready_up()
	D._bonus = 2.0
	C.cast(0)
	_check(G.is_walkable(P.get_cell()) and foes.all(func(f: Node2D) -> bool: return G.cell_of(f) != P.get_cell()), "nunca cai em cima de alguém (%s)" % [P.get_cell() - at])
	P.release_target_lock()
	for f in foes:
		f.queue_free()
	await _wait(5)

## Do começo ao fim: aviso, esquiva no instante certo e corte pelo botão.
func _real() -> void:
	var at := _arena()
	await _place(at)
	var e := await _foe("skeleton", at + Vector2i(1, 0))
	P._set_lock_target(e)
	_ready_up()
	C._cooldowns[0] = 4.0
	await _next_heavy(e)
	await _until(func() -> bool: return Marks.time_left(self, at) <= D.PERFECT)
	_check(D.start() and D.bonus_left() > 0.0, "esquiva perfeita")
	_check(C.get_cooldown(0) == 0.0, "zera a recarga do corte")
	await _until(func() -> bool: return not P.is_dashing() and not P.is_moving())
	var hp: int = e.stats.hp
	var before: Vector2i = P.get_cell()
	var foe: Vector2i = e.get_cell()
	await _act("cast_1", true)
	await _act("cast_1", false)
	_check(e.stats.hp < hp and "blood" in _dots(e), "o botão corta")
	_check((P.get_cell() - foe).x * (before - foe).x < 0, "passou para o outro lado (%s -> %s)" % [before - foe, P.get_cell() - foe])
	P.release_target_lock()
	e.queue_free()
	await _wait(3)

## Esquiva perfeita e golpe padrão, sem apertar a habilidade.
func _auto() -> void:
	var ps := _g("PerkSystem")
	C.set_slot(0, "")
	C.set_slot(1, "")
	var at := _arena()
	await _place(at)
	var e := await _foe("skeleton", at + Vector2i(1, 0))
	P._set_lock_target(e)
	_ready_up()
	D._bonus = 2.0
	_check(C.follow_up() == "", "sem o talento, golpe normal")
	D._bonus = 0.0
	ps.ranks["warrior_pierce"] = 1
	_check(C.follow_up() == "", "sem a esquiva perfeita, golpe normal")
	await _next_heavy(e)
	await _until(func() -> bool: return Marks.time_left(self, at) <= D.PERFECT)
	_check(D.start() and D.bonus_left() > 0.0, "esquiva perfeita (golpe padrão)")
	await physics_frame
	var hp: int = e.stats.hp
	var life: int = P.stats.hp
	var before: Vector2i = P.get_cell()
	var foe: Vector2i = e.get_cell()
	await _shot("golpe_aceso.png")
	# Um toque no meio da esquiva.
	P._primary_attack()
	_check(P.is_dashing() and e.stats.hp == hp, "espera a esquiva acabar")
	await _until(func() -> bool: return e.stats.hp < hp, 1.0)
	_check(e.stats.hp < hp and "blood" in _dots(e), "o golpe padrão atravessa e sangra, fora da barra")
	_check((P.get_cell() - foe).x * (before - foe).x < 0, "passou para o outro lado (%s -> %s)" % [before - foe, P.get_cell() - foe])
	_check(P.stats.hp == life, "a esquiva protegeu até o fim")
	_check(P._attack_cd > 0.0 and D.bonus_left() == 0.0 and C.follow_up() == "", "o seguinte já é o golpe normal")
	# Ninguém ao alcance: o golpe comum sai e o bônus fica.
	P.release_target_lock()
	e.queue_free()
	await _wait(3)
	P._attack_cd = 0.0
	D._bonus = 2.0
	var here: Vector2i = P.get_cell()
	P._primary_attack()
	_check(P._attack_cd > 0.0 and P.get_cell() == here and D.bonus_left() > 0.0, "sem alvo, golpe comum")
	# Arco e magia seguem como eram.
	var primary: String = C.primary
	C.primary = "wind_spark"
	_check(C.follow_up() == "", "ataque à distância não atravessa")
	C.primary = primary

## Caçando com o mouse: corta de longe e continua atrás do mesmo inimigo.
func _auto_mouse() -> void:
	var at := _arena()
	await _place(at + Vector2i(-2, 0))
	var e := await _target(at + Vector2i(1, 0))
	_ready_up()
	P.click_move.chase(e)
	D._bonus = 2.0
	_check(P.click_move._in_range(), "3 tiles: ao alcance do corte")
	P.click_move.tick(0.016)
	P._primary_attack()
	_check(P.get_cell() == at + Vector2i(2, 0), "o clique atravessa (%s)" % [P.get_cell() - at])
	_check(P.click_move.prey() == e, "continua caçando")
	P.click_move.cancel()
	e.queue_free()
	await _wait(3)

## Espaço do contragolpe: compra equipa, menu troca, esquecer devolve o golpe.
func _slot() -> void:
	var ps := _g("PerkSystem")
	ps.reset_tree()
	C.counter = ""
	for i in 5:
		C.set_slot(i, "")
	var tree: Node = _main.get_node("PerkTreePanel")
	tree.open()
	await _wait(6)
	var tile: Button = tree._counter_button
	var shown := func() -> String: return (tile.get_node("Face/Name") as Label).text
	_check(C.get_counter() == "" and shown.call() == (tree._primary_button.get_node("Face/Name") as Label).text, "sem talento: o ataque padrão (%s)" % shown.call())
	await _shot("contragolpe_vazio.png")
	ps.ranks["warrior_pierce"] = 1
	ps._grant_spell("warrior_pierce")
	_check(C.get_counter() == "warrior_pierce" and not C.knows_spell("warrior_pierce"), "a compra equipa sem ocupar a barra")
	ps.ranks["assassin_pierce"] = 1
	ps._grant_spell("assassin_pierce")
	await _wait(2)
	_check(C.get_counter() == "assassin_pierce" and shown.call() == "Corte da Penumbra", "o mais novo entra no lugar")
	await _shot("contragolpe_cheio.png")
	tile.pressed.emit()
	await _wait(4)
	var picker := get_first_node_in_group("attack_picker")
	var rows := {}
	for b in picker._list.get_children():
		rows[String(b.get_meta("spell_id"))] = b
	_check(rows.size() == 3 and picker._title.text == "Contragolpe", "o seletor mostra os três")
	await _shot("contragolpe_escolha.png")
	rows["warrior_pierce"].pressed.emit()
	await _wait(4)
	_check(C.get_counter() == "warrior_pierce" and not picker.visible, "o menu troca")
	var saved: Dictionary = C.serialize()
	_check(C.set_counter("basic") and C.get_counter() == "", "dá para ficar com o golpe padrão")
	D._bonus = 2.0
	_check(C.follow_up() == "", "aí a esquiva não atravessa")
	C.deserialize(saved)
	_check(C.get_counter() == "warrior_pierce", "vai no save")
	saved.erase("counter")
	C.deserialize(saved)
	_check(C.get_counter() != "", "save sem o campo usa o liberado")
	ps.reset_tree()
	_check(C.get_counter() == "" and not C.set_counter("warrior_pierce"), "esquecer os talentos devolve o golpe")
	tile.pressed.emit()
	await _wait(4)
	await _shot("contragolpe_travados.png")
	picker.close()
	tree.close()
	await _wait(3)
