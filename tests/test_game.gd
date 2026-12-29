extends SceneTree
## End-to-end: drives the real game scene. Run with a display (xvfb) to also
## save screenshots:  godot -s tests/test_game.gd -- shots=/some/dir

var fails := 0
var shots := ""
var main: Node
var backup := {}


func check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		fails += 1


func wait(s: float) -> void:
	await create_timer(s).timeout


func shot(name: String) -> void:
	if shots == "":
		return
	await wait(0.6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))


func until(cond: Callable, limit: float = 40.0) -> bool:
	var end := Time.get_ticks_msec() + int(limit * 1000)
	while not cond.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true


func button(node: Node, text: String) -> Button:
	for c in node.find_children("*", "Button", true, false):
		if c.text == text or c.name == text:
			return c
	return null


func press(text: String) -> void:
	var b := button(main.root, text)
	check("button '%s' exists" % text, b != null)
	if b:
		b.pressed.emit()
	await wait(0.5)


func move(m, san: String) -> void:
	await until(func(): return not m.busy)
	for mv in m.pos.legal_moves():
		if m.pos.san(mv) == san:
			# Click the two squares through the board, as a player would.
			m.board.square_clicked.emit(ChessPosition.m_from(mv))
			m.board.square_clicked.emit(ChessPosition.m_to(mv))
			return
	check("legal move " + san, false)


## Moves the player to the closest spot that no announced hazard covers.
func dodge(e, delta: float) -> void:
	var best: Vector2 = e._player_pos
	var best_cost := INF
	for ix in 25:
		for iz in 19:
			var q := Vector2(-5.0 + ix * 10.0 / 24, -3.6 + iz * 0.4)
			var cost: float = q.distance_to(e._player_pos) * 0.1 + q.length() * 0.02
			for h in e.hazards:
				if h.get("over", false) or not h.has("node"):
					continue
				for look in [0.0, 0.25, 0.5]:
					var clear: float
					if h.kind == "spot":
						clear = q.distance_to(h.a) - h.width / 2
					else:
						var turn: float = h.spin * look
						clear = Geometry2D.get_closest_point_to_segment(q, h.a.rotated(turn), h.b.rotated(turn)).distance_to(q) - h.width / 2
					if clear < 0.35:
						cost += 10.0 * (0.35 - clear) / (1.0 + maxf(0.0, h.at + h.warn - e.time))
			if cost < best_cost:
				best_cost = cost
				best = q
	# Do not walk through a beam that is live or about to fire: wait instead.
	var ahead: Vector2 = e._player_pos.move_toward(best, 0.5)
	for h in e.hazards:
		if h.kind != "beam" or h.get("over", false) or not h.has("node") or h.at + h.warn - e.time > 0.15:
			continue
		var now: float = Geometry2D.get_closest_point_to_segment(e._player_pos, h.a, h.b).distance_to(e._player_pos)
		var then: float = Geometry2D.get_closest_point_to_segment(ahead, h.a, h.b).distance_to(ahead)
		if then < h.width / 2 + 0.3 and then < now:
			best = e._player_pos
	e._mouse_target = best


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
	_run.call_deferred()


func _run() -> void:
	var save := root.get_node("Save")
	var settings := root.get_node("Settings")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.5)
	await shot("01_menu")
	for pair in [["OPPONENTS", "opponents"], ["GAME MODES", "modes"], ["SETTINGS", "settings"], ["CREDITS", "credits"], ["PLAY", "play"]]:
		await press(pair[0])
		check("screen " + pair[1], main.screen.name == pair[1])
		await shot("02_" + pair[1])
		await press("Back")

	# Classic match: real clicks, grading, AI reply, undo.
	main.goto("match", {"mode": "classic", "opponent": "grandmaster", "difficulty": 0, "color": 1})
	var m = main.screen
	await wait(1.0)
	await move(m, "e4")
	check("AI replies", await until(func(): return m.history.size() == 2 and not m.busy))
	check("move was graded", m.history[0].grade != "")
	await move(m, "Nf3")
	await until(func(): return m.history.size() == 4 and not m.busy)
	m.board.square_clicked.emit(ChessPosition.parse_square("b1"))
	await shot("03_match")
	m.board.clear_marks()
	m.undo()
	check("undo removes two plies", m.history.size() == 2 and m.undos == 2)
	check("board matches state", m.board.pieces.size() == Array(m.pos.board).filter(func(v): return v != 0).size())

	# Laser encounter, surviving and failing.
	m.since_encounter = 99
	m._encounter()
	await wait(4.5)
	check("encounter running", is_instance_valid(m.encounter))
	await shot("04_laser")
	m.encounter.time = 100.0
	m.encounter.hazards.clear()
	check("survive returns to match", await until(func(): return not is_instance_valid(m.encounter) and m.visible))
	m._encounter()
	await until(func(): return is_instance_valid(m.encounter))
	await wait(1.0)
	var enc = m.encounter
	enc.lives = 1
	enc._hit()
	await until(func(): return m.encounter == null)
	check("classic failure removes undo", m.undos == 0)

	# Every attack pattern runs, and standing still gets you hit.
	for id in Opponents.ORDER:
		var e = load("res://scripts/fx/laser_encounter.gd").new(id, main.fx)
		main.add_child(e)
		var was := {"hit": false}
		e.finished.connect(func(s): was.hit = not s)
		var steps := 0
		while not e.done and steps < 2000:
			e._process(0.05)
			e._invulnerable = 0.0 if steps % 20 == 0 else e._invulnerable
			steps += 1
		if shots != "" and id == "cat":
			await shot("05_cat_attack")
		check("pattern '%s' finishes (lives left %d)" % [id, e.lives], e.done and e.lives < 3)
		e.queue_free()
		await wait(0.2)
	for id in Opponents.ORDER:
		var worst := 3
		for trial in 3:
			var e = load("res://scripts/fx/laser_encounter.gd").new(id, main.fx)
			main.add_child(e)
			e.set_process(false)
			var steps := 0
			while not e.done and steps < 3000:
				dodge(e, 1.0 / 60)
				e._process(1.0 / 60)
				steps += 1
			worst = mini(worst, e.lives)
			e.queue_free()
		check("attack of '%s' can be survived (worst lives %d)" % [id, worst], worst > 0)
		await wait(0.1)
	main.board.camera.current = true

	# Checkmate both ways, results screens and statistics.
	var played: int = save.stats.played
	main.goto("match", {"mode": "classic", "opponent": "cat", "difficulty": 0, "color": 1, "fen": "6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1"})
	m = main.screen
	await move(m, "Ra8#")
	check("victory screen", await until(func(): return m.find_child("Results", true, false) != null))
	check("win recorded", save.stats.played == played + 1 and "cat" in save.stats.beaten and m.result == 1)
	await shot("06_victory")
	await press("Play Again")
	check("rematch restarts", main.screen.get("history") != null and main.screen.history.is_empty())
	main.goto("match", {"mode": "classic", "opponent": "executioner", "difficulty": 2, "color": 1, "fen": "r5k1/5ppp/8/8/8/8/5PPP/6K1 w - - 0 1"})
	m = main.screen
	await move(m, "Kh1")
	await until(func(): return m.over, 60)
	await wait(1.3)
	await shot("07_jumpscare")
	check("defeat screen", await until(func(): return m.find_child("Results", true, false) != null))
	check("loss recorded", m.result == -1)
	await shot("08_defeat")
	for t in ["Retry", "Change Opponent", "Main Menu"]:
		check("defeat button " + t, button(m, t) != null)

	# Promotion dialog.
	main.goto("match", {"mode": "training", "opponent": "watcher", "difficulty": 0, "color": 1, "fen": "8/P6k/8/8/8/8/7K/8 w - - 0 1"})
	m = main.screen
	await until(func(): return not m.busy)
	m.board.square_clicked.emit(48)
	m.board.square_clicked.emit(56)
	check("promotion dialog", button(m, "Knight") != null)
	button(m, "Queen").pressed.emit()
	await until(func(): return m.history.size() >= 1)
	check("promoted to queen", m.pos.board[56] == 5)
	await until(func(): return not m.busy)
	m.hint()
	check("hint returns", await until(func(): return not m.busy))

	# Every puzzle is solvable through the UI, using the hint search.
	for i in Puzzles.LIST.size():
		main.goto("match", {"mode": "puzzle", "puzzle": i, "opponent": "watcher", "difficulty": 1})
		m = main.screen
		while not m.over:
			await until(func(): return not m.busy or m.over)
			if m.over:
				break
			var n: int = m._puzzle_left()
			for mv in m.pos.legal_moves():
				if Puzzles.move_mates(m.pos, mv, n):
					m.play(mv)
					break
		check("puzzle %d solved" % i, m.result == 1)
	await wait(2.5)
	await shot("09_puzzle")

	# Black side, survival and boss setup.
	main.goto("match", {"mode": "survival", "opponent": "cat", "difficulty": 0, "color": -1, "stage": 0})
	m = main.screen
	check("AI opens when you are black", await until(func(): return m.history.size() == 1 and not m.busy))
	await shot("10_black")
	main.goto("match", {"mode": "boss", "opponent": "executioner", "difficulty": 0, "color": 1})
	m = main.screen
	await until(func(): return not m.busy)
	check("boss has no undo", m.undos == 0)

	# Whole games through the game's own turn logic.
	for g in 2:
		var p := ChessPosition.new()
		var ai := ChessAI.new()
		var plies := 0
		while plies < 80 and not p.legal_moves().is_empty() and p.halfmove < 100:
			var r := ai.choose(p, 2, 500, 60)
			if r.move not in p.legal_moves():
				check("AI move legal", false)
				break
			p.make(r.move)
			plies += 1
		check("self-play game %d: %d plies, all legal" % [g, plies], plies > 10)

	# Settings persist.
	var old = settings.value("music")
	settings.set_value("music", 0.35)
	var fresh: Node = load("res://scripts/core/settings_manager.gd").new()
	fresh.load_settings()
	check("settings saved", is_equal_approx(fresh.data.music, 0.35))
	fresh.free()
	settings.set_value("music", old)
	var s2: Node = load("res://scripts/core/save_manager.gd").new()
	s2._ready()
	check("progress saved", s2.stats.played == save.stats.played)
	s2.free()
	main.goto("menu")
	await wait(1.0)
	print("failures: ", fails)
	quit(1 if fails else 0)
