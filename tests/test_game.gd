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
		if pair[1] == "settings":
			check("settings fit on screen", main.screen.find_children("*", "PanelContainer", true, false)[0].size.y <= 900)
		await press("Back")

	# Every Challenge button selects its opponent and loads it into the match.
	for id in Opponents.ORDER.duplicate():
		main.goto("opponents")
		await wait(0.4)
		button(main.screen, "challenge_" + id).pressed.emit()
		await wait(0.3)
		button(main.screen, "Begin").pressed.emit()
		await wait(0.3)
		check("challenge loads " + id, main.screen.get("opp") == id and main.screen._character.id == id)

	# A custom character imported from PNG and WebP files.
	var dir := "user://characters/test_custom"
	DirAccess.make_dir_recursive_absolute(dir)
	var img := Image.create(300, 400, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(50, 50, 200, 300), Color(0.2, 0.6, 0.9))
	img.save_png(dir + "/idle.png")
	img.save_webp(dir + "/happy.webp")
	var f := FileAccess.open(dir + "/character.json", FileAccess.WRITE)
	f.store_string('{"name": "Test Rival", "level": 9, "depth": 1, "attack": "nope", "lines": {"intro": "Hi."}}')
	f.close()
	main.goto("opponents")
	await wait(0.5)
	check("custom card appears", button(main.screen, "challenge_test_custom") != null)
	var d: Dictionary = Opponents.DATA.get("test_custom", {})
	check("png and webp imported", d.get("images", {}).size() == 2)
	check("bad values are corrected", d.get("level") == 5 and d.get("attack") == "grid")
	await shot("11_custom")
	button(main.screen, "challenge_test_custom").pressed.emit()
	await wait(0.3)
	button(main.screen, "Begin").pressed.emit()
	await wait(0.6)
	var shown: Texture2D = main.screen._character._sprite.texture
	check("custom opponent in match", main.screen.opp == "test_custom" and shown.get_size() == Vector2(300, 400))
	await move(main.screen, "e4")
	check("custom opponent plays", await until(func(): return main.screen.history.size() == 2))
	await shot("12_custom_match")
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + file)
	DirAccess.remove_absolute(dir)
	Opponents.reload()
	main.chosen = "grandmaster"
	check("removed character disappears", Opponents.ORDER.size() == 9)

	# All-queen transformation: warning, real piece change, counterplay, revert.
	for boss in ["nightmare", "executioner"]:
		main.goto("match", {"mode": "boss", "opponent": boss, "difficulty": 0, "color": 1})
		var b = main.screen
		await until(func(): return not b.busy)
		b.history.resize(14)
		b.history.fill({"san": "-", "move": 0, "grade": ""})
		await b._boss_turn_end()
		check(boss + " warns before transforming", b.charge == 2 and b._banner.text.contains("CHARGING"))
		var army: int = Array(b.pos.board).filter(func(v): return v < 0 and v != -6).size()
		b.charge = 0
		await b._boss_turn_end()
		var queens: int = Array(b.pos.board).filter(func(v): return v == -5).size()
		check(boss + " army is all queens in the engine", queens == army and b.pos.board[60] == -6)
		check(boss + " board view matches", b.board.pieces[57].get_meta("piece") == -5)
		if boss == "nightmare":
			await shot("13_queens")
		for i in 3:
			await b._boss_turn_end()
		check(boss + " army reverts", b.pos.fen().begins_with("rnbqkbnr/pppppppp"))
	# A transformed queen that moves turns back into what it was.
	main.goto("match", {"mode": "boss", "opponent": "nightmare", "difficulty": 0, "color": 1, "fen": "4k1n1/8/8/8/8/8/8/4K3 b - - 0 1", "color_override": 0})
	var tracked = main.screen
	tracked._stop_thread()
	tracked.originals = tracked.pos.ascend(-1)
	tracked.human = 1
	var hop: int = 62 | (46 << 6)
	await tracked._apply(hop)
	tracked.pos.descend(-1, tracked.originals)
	check("moved piece reverts to knight", tracked.pos.board[46] == -2)
	# Giving check breaks the charge.
	main.goto("match", {"mode": "boss", "opponent": "executioner", "difficulty": 0, "color": 1, "fen": "4k3/8/8/8/8/8/8/R3K2n w - - 0 1"})
	var c = main.screen
	await until(func(): return not c.busy)
	c.charge = 2
	c.ascend_used = true
	await move(c, "Ra8+")
	await until(func(): return c.history.size() >= 1 and c.charge == -1)
	check("check breaks the charge", c.charge == -1 and c.ascended == 0)
	# The new characters each pick legal moves with their own style.
	for id in ["gambit", "pudding", "frostbite", "champion"]:
		var p := ChessPosition.new()
		var st := Opponents.ai_params(id, 1)
		var r := ChessAI.new().choose(p, 2, 800, st.noise, st.aggression, {}, st.advance, st.pawns)
		check(id + " picks a legal move", r.move in p.legal_moves())

	# Captures leave blood; the opponent's capture uses the hand. Puzzle-free match.
	main.goto("match", {"mode": "classic", "opponent": "gambit", "difficulty": 0, "color": 1, "fen": "4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1"})
	var gm = main.screen
	gm.blunder_chance = 0.0
	gm.delete_chance = 0.0
	await move(gm, "exd5")
	await until(func(): return gm.history.size() >= 1)
	check("capture leaves blood", gm.board._gore.get_child_count() > 10)
	await shot("14_blood")
	main.goto("match", {"mode": "classic", "opponent": "gambit", "difficulty": 0, "color": -1, "fen": "4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1"})
	gm = main.screen
	check("hand capture completes", await until(func(): return gm.history.size() == 1 and not gm.busy))
	settings.set_blood("", 0, 0)
	gm.board.clear_blood()
	gm.board.blood(Vector3.ZERO)
	check("blood can be turned off", gm.board._gore.get_child_count() == 0)
	settings.set_blood("", 1, 0)
	gm.board.blood(Vector3.ZERO)
	var some: int = gm.board._gore.get_child_count()
	gm.board.clear_blood()
	settings.set_blood("", 3, 0)
	settings.set_blood("cat", 1, 3)
	gm.board.blood(Vector3.ZERO)
	check("'Everywhere' is much bloodier than 'Some'", gm.board._gore.get_child_count() >= some * 4)
	check("one character can differ", settings.blood_choice("cat") == [1, 3] and settings.blood_choice("gambit") == [3, 0])
	check("chosen colour is used", settings.blood_colour("cat").g > settings.blood_colour("cat").r)
	var again: Node = load("res://scripts/core/settings_manager.gd").new()
	again.load_settings()
	check("blood choices are saved", again.blood_choice("cat") == [1, 3] and again.data.blood_amount == 3)
	again.free()
	settings.set_blood("", 2, 0)
	check("'All characters' resets everyone", settings.blood_choice("cat") == [2, 0])
	# Deleting the board ends the game without touching the record.
	var before_delete: int = save.stats.played
	main.goto("match", {"mode": "classic", "opponent": "gambit", "difficulty": 0, "color": 1})
	gm = main.screen
	await until(func(): return not gm.busy)
	gm._delete_board()
	check("board deleted screen", await until(func(): return gm.find_child("Results", true, false) != null))
	check("deleted game is not recorded", save.stats.played == before_delete and gm.deleted)

	# Mr. Gambit's cheating.
	for kind in ["illegal", "double"]:
		main.goto("match", {"mode": "classic", "opponent": "gambit", "difficulty": 0, "color": 1})
		var ch = main.screen
		ch.cheat_after = 0
		ch.delete_chance = 0.0
		ch.blunder_chance = 0.0
		ch.illegal_chance = 1.0 if kind == "illegal" else 0.0
		ch.double_chance = 1.0 if kind == "double" else 0.0
		var start := ChessPosition.new()
		await move(ch, "e4")
		await until(func(): return ch.history.size() == 2 and not ch.busy and ch.cheats_left == 2)
		var black_home: int = range(48, 64).filter(func(s): return ch.pos.board[s] == start.board[s]).size()
		if kind == "illegal":
			start.set_fen(start.fen())
			start.make(ChessPosition.parse_square("e2") | (ChessPosition.parse_square("e4") << 6))
			var said: bool = ch.history[1].san.contains("illegal")
			check("gambit plays an illegal move", said and ch.pos.turn == 1 and not ch.pos.legal_moves().is_empty())
		else:
			check("gambit moves twice", ch.history[1].san.contains(" + ") and black_home <= 14 and ch.pos.turn == 1)
			ch.undo()
			check("cannot undo past a double move", ch.history.size() == 2)
		check("his king is safe after cheating (%s)" % kind, not ch.pos.attacked(ch.pos.kings[1], 1))

	# Cheat mode: opponents lose their abilities, the player gets them.
	var tabs: Node = null
	main.goto("settings")
	await wait(0.4)
	tabs = main.screen.find_child("tabs", true, false)
	var titles: Array = tabs.get_children().map(func(c): return str(c.name))
	check("settings tabs", titles == ["Video", "Sound", "Game", "Style", "Horror", "Cheats"])
	for i in titles.size():
		tabs.current_tab = i
		await shot("17_tab_" + titles[i])
		check(titles[i] + " tab fits", main.screen.find_children("*", "PanelContainer", true, false)[0].size.y <= 900)
	tabs.current_tab = 5
	await shot("15_cheats_tab")
	settings.set_value("cheats", true)
	var audio := root.get_node("Audio")
	var record: int = save.stats.played
	main.goto("match", {"mode": "classic", "opponent": "gambit", "difficulty": 0, "color": 1})
	var ct = main.screen
	ct.cheat_after = 0
	ct.illegal_chance = 1.0
	ct.delete_chance = 1.0
	ct.blunder_chance = 1.0
	await until(func(): return not ct.busy)
	check("cheat buttons shown", button(ct, "All queens") != null)
	await shot("16_cheat_buttons")
	ct.illegal_move(1, 35)
	check("player's illegal move", await until(func(): return ct.history.size() == 2 and not ct.busy))
	check("opponent says it is cheating", "that's cheating!" in audio.spoken)
	check("opponent cannot cheat back", ct.cheats_left == 3 and not ct.deleted and ct.history[0].san.contains("cheat"))
	ct.arm_double()
	await move(ct, "e4")
	await until(func(): return not ct.busy)
	check("player moves twice", ct.pos.turn == 1 and ct.history.size() == 2)
	await move(ct, "d4")
	await until(func(): return ct.history.size() == 4 and not ct.busy)
	var victim := -1
	for sq in range(48, 56):
		if ct.pos.board[sq] == -1:
			victim = sq
			break
	ct.zap(victim)
	check("laser removes a piece", ct.pos.board[victim] == 0)
	await until(func(): return not ct.busy)
	ct.all_queens()
	var mine: Array = Array(ct.pos.board).filter(func(x): return x > 0 and x != 6)
	check("player's army is all queens", mine.all(func(x): return x == 5))
	await until(func(): return not ct.busy or ct.over)
	if not ct.over:
		ct.delete_by_player()
	await until(func(): return ct.find_child("Results", true, false) != null)
	check("cheat games are not recorded", save.stats.played == record)
	# A boss cannot start its abilities either.
	main.goto("match", {"mode": "boss", "opponent": "executioner", "difficulty": 0, "color": 1})
	var cb = main.screen
	await until(func(): return not cb.busy)
	cb.history.resize(14)
	cb.history.fill({"san": "-", "move": 0, "grade": ""})
	await move(cb, "e4")
	await until(func(): return cb.history.size() == 16 and not cb.busy, 60)
	check("boss gets no abilities", cb.charge == -1 and cb.ascended == 0 and cb.encounters_run == 0)
	settings.set_value("cheats", false)
	check("cheat buttons go away", cb._cheat_bar == null)

	# Cheats button inside a game, Laser ALL, and the new settings.
	main.goto("match", {"mode": "classic", "opponent": "cat", "difficulty": 0, "color": 1})
	var la = main.screen
	await until(func(): return not la.busy)
	button(la, "cheats_toggle").pressed.emit()
	await wait(0.2)
	check("in-game button turns cheats on", la._cheat_bar != null and settings.value("cheats"))
	for label in ["Illegal move", "Move twice", "All queens", "Laser a piece", "Laser ALL", "Delete board"]:
		check("in-game cheat '%s'" % label, button(la, label) != null)
	button(la, "Laser ALL").pressed.emit()
	var left: Array = Array(la.pos.board).filter(func(x): return x < 0)
	check("Laser ALL leaves only their king", left == [-6])
	await wait(0.4)
	await shot("18_laser_all")
	check("game goes on", await until(func(): return not la.busy and not la.over))
	button(la, "cheats_toggle").pressed.emit()
	await wait(0.2)
	check("in-game button turns cheats off", la._cheat_bar == null)
	# Removing a pawn that could be taken en passant must not leave a ghost.
	settings.set_value("cheats", true)
	main.goto("match", {"mode": "classic", "opponent": "cat", "difficulty": 0, "color": 1, "fen": "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1"})
	la = main.screen
	await until(func(): return not la.busy)
	la.zap(ChessPosition.parse_square("d5"))
	await until(func(): return not la.busy)
	la.pos.legal_moves()
	check("no ghost pawn after laser", la.pos.board[ChessPosition.parse_square("d5")] == 0)
	settings.set_value("cheats", false)
	# Horror mode and the look settings.
	settings.set_value("horror_mode", true)
	settings.set_value("board_theme", 2)
	settings.set_value("camera_view", 1)
	settings.set_value("coords", false)
	settings.set_value("show_moves", false)
	main.goto("match", {"mode": "classic", "opponent": "frostbite", "difficulty": 0, "color": 1})
	la = main.screen
	await until(func(): return not la.busy)
	la.board.square_clicked.emit(12)
	await wait(0.2)
	check("legal move dots can be hidden", la.board._marks.get_child_count() == 1)
	check("board letters can be hidden", not la.board._coords[0].visible)
	for roll in [0.1, 0.5, 0.7, 0.9]:
		la.horror_event(roll)
		await wait(0.2)
	await wait(1.2)
	await shot("19_horror_mode")
	check("horror mode survives its events", not la.over)
	for k in ["horror_mode", "board_theme", "camera_view", "coords", "show_moves"]:
		settings.set_value(k, settings.DEFAULTS[k])

	# Custom boards and pieces: colours, a picture, and imported files.
	main.goto("match", {"mode": "classic", "opponent": "cat", "difficulty": 0, "color": 1})
	var st = main.screen
	await until(func(): return not st.busy)
	settings.set_value("piece_style", 4)
	settings.set_value("white_color", "#00ff00")
	var mesh: MeshInstance3D = st.board.pieces[8].get_node("body").get_child(0)
	check("own piece colour shows at once", mesh.material_override.albedo_color.g > 0.99 and mesh.material_override.albedo_color.r < 0.01)
	for style in [1, 2, 3]:
		settings.set_value("piece_style", style)
	await shot("20_gold_pieces")
	settings.set_value("board_theme", 6)
	settings.set_value("board_dark", "#ff0000")
	check("own board colour", st.board._dark_tile.albedo_color.is_equal_approx(Color.RED))
	var art := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	art.fill(Color(0.1, 0.4, 0.9))
	art.save_png("user://art.png")
	var source := ProjectSettings.globalize_path("user://art.png")
	check("board picture imports", CustomAssets.import_file(source, "user://boards", "test_board") != "")
	settings.set_value("board_picture", "test_board")
	check("board picture shows", st.board._picture.visible)
	check("piece picture imports", CustomAssets.import_file(source, "user://pieces/test_set", "white_pawn") != "")
	# A real .glb model, exported by the engine itself.
	var model := MeshInstance3D.new()
	model.mesh = BoxMesh.new()
	model.mesh.size = Vector3(3, 9, 3)
	var doc := GLTFDocument.new()
	var gs := GLTFState.new()
	doc.append_from_scene(model, gs)
	doc.write_to_filesystem(gs, "user://model.glb")
	model.free()
	check("3D model imports", CustomAssets.import_file(ProjectSettings.globalize_path("user://model.glb"), "user://pieces/test_set", "white_king") != "")
	settings.set_value("piece_set", "test_set")
	check("picture piece is used", st.board.pieces[8].get_node("body").get_child(0) is Sprite3D)
	var king: Node3D = st.board.pieces[4].get_node("body").get_child(0)
	check("model piece is used and fits", not (king is MeshInstance3D) and king.scale.y * 9.0 <= 1.47)
	check("missing pieces stay built-in", st.board.pieces[1].get_node("body").get_child(0) is MeshInstance3D)
	await move(st, "e4")
	check("game plays with custom set", await until(func(): return st.history.size() == 2 and not st.busy))
	await shot("21_custom_set")
	check("bad file is refused", CustomAssets.import_file("/nope.txt", "user://boards", "x") == "")
	for k in ["piece_style", "white_color", "board_theme", "board_dark", "board_picture", "piece_set"]:
		settings.set_value(k, settings.DEFAULTS[k])
	for f2 in ["user://art.png", "user://model.glb", "user://boards/test_board.png", "user://pieces/test_set/white_pawn.png", "user://pieces/test_set/white_king.glb", "user://pieces/test_set"]:
		DirAccess.remove_absolute(f2)
	CustomAssets.forget()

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
		var finished := true
		var was_hit := false
		for trial in 5:
			var e = load("res://scripts/fx/laser_encounter.gd").new(id, main.fx)
			main.add_child(e)
			var steps := 0
			while not e.done and steps < 2000:
				e._process(0.05)
				e._invulnerable = 0.0 if steps % 20 == 0 else e._invulnerable
				steps += 1
			finished = finished and e.done
			was_hit = was_hit or e.lives < 3
			e.queue_free()
			await wait(0.1)
			if was_hit:
				break
		check("pattern '%s' finishes and can hit" % id, finished and was_hit)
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
	await extras(settings, save)
	await powers(settings)
	main.goto("menu")
	await wait(1.0)
	print("failures: ", fails)
	quit(1 if fails else 0)


## Story mode, two players, voices and achievements.
func extras(settings: Node, save: Node) -> void:
	var audio: Node = root.get_node("Audio")
	var kept: Dictionary = save.stats.duplicate(true)
	save.stats.story = 0
	save.stats.achievements = []
	settings.set_value("cheats", false)

	# Story: only the first chapter is open, and winning opens the next.
	main.goto("menu")
	await wait(0.8)
	await shot("20_menu")
	await press("STORY")
	check("chapter 1 open", not button(main.root, "chapter_0").disabled)
	check("chapter 2 locked", button(main.root, "chapter_1").disabled)
	await shot("21_story")
	await press("chapter_0")
	await wait(3.0)
	await shot("22_chapter")
	await press("begin_chapter")
	var m = main.screen
	check("chapter starts a story match", m.cfg.mode == "story" and m.opp == "pudding" and m.undos == 3)
	await until(func(): return not m.busy)
	m.pos = ChessPosition.new("6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1")
	m.human = 1
	m.keys = [m.pos.key()]
	m.board.sync(m.pos)
	await move(m, "Ra8#")
	check("story win", await until(func(): return m.find_child("Results", true, false) != null))
	check("chapter 2 unlocked", save.stats.story == 1)
	check("first win achievement", "first_win" in save.stats.achievements and "flawless" in save.stats.achievements)
	await shot("23_story_win")
	await press("Next Chapter")
	check("next chapter intro", main.screen.name == "chapter" and main.screen_cfg.chapter == 1)
	main.goto("match", {"mode": "story", "chapter": 5, "opponent": "nightmare", "difficulty": 0, "color": 1})
	m = main.screen
	await until(func(): return not m.busy)
	check("boss chapter has no undo", m.undos == 0 and m.cfg.mode == "story")
	m._award()
	check("boss reward earned", "nightmare" in save.stats.achievements and save.stats.story == 6)
	main.goto("ending")
	await wait(0.8)
	await shot("24_ending")

	# Two players.
	await wait(0.2)
	main.goto("menu")
	await press("TWO PLAYERS")
	await press("Start Game")
	m = main.screen
	check("two players, white first", m.cfg.mode == "duel" and m.human == 1 and not m.busy)
	await move(m, "f3")
	check("black's turn, board turned", await until(func(): return not m.busy and m.human == -1) and m.board.flipped)
	await wait(1.0)
	check("computer does not move", m.history.size() == 1)
	await move(m, "e5")
	await until(func(): return not m.busy and m.human == 1)
	m.undo()
	await until(func(): return not m.busy)
	check("undo takes one move", m.history.size() == 1 and m.human == -1)
	await move(m, "e5")
	await until(func(): return not m.busy and m.human == 1)
	await move(m, "g4")
	await until(func(): return not m.busy and m.human == -1)
	await shot("25_duel")
	var played: int = save.stats.played
	await move(m, "Qh4#")
	check("duel ends", await until(func(): return m.find_child("Results", true, false) != null))
	check("black wins", m.result == -1)
	check("duel not recorded, achievement given", save.stats.played == played and "friends" in save.stats.achievements)
	await shot("26_duel_end")

	# Rewards are locked until earned.
	save.stats.achievements = ["nightmare"]
	main.goto("settings")
	await wait(0.8)
	var boards: OptionButton = null
	var pieces: OptionButton = null
	for o in main.screen.find_children("*", "OptionButton", true, false):
		if o.item_count == 9 and o.get_item_text(7).begins_with("Gold"):
			boards = o
		if o.item_count == 7 and o.get_item_text(5).begins_with("Obsidian"):
			pieces = o
	check("locked rewards", boards != null and boards.is_item_disabled(7) and not boards.is_item_disabled(8) and pieces.is_item_disabled(5) and pieces.is_item_disabled(6))
	main.screen.find_child("tabs", true, false).current_tab = 3
	await shot("27_locked")
	var look: Array = [settings.value("board_theme"), settings.value("piece_style")]
	for style in [[7, 5], [8, 6]]:
		settings.set_value("board_theme", style[0])
		settings.set_value("piece_style", style[1])
		main.goto("match", {"mode": "duel", "opponent": "watcher", "difficulty": 1, "color": 1})
		await wait(1.0)
		await shot("28_reward_%d" % style[0])
	settings.set_value("board_theme", look[0])
	settings.set_value("piece_style", look[1])
	save.stats.achievements = []
	save.unlock("story")
	main.goto("achievements")
	await wait(1.0)
	await shot("29_achievements")

	# Voice files: import, play, delete, and save a take.
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(22050)
	for i in 11025:
		data.encode_s16(i * 2, int(sin(i * 0.1) * 12000))
	wav.data = data
	var had: String = audio.voice_file("watcher", "intro")
	check("a take is saved", audio.save_take(wav, "cat", "ascend_break") if audio.voice_file("cat", "ascend_break") == "" else true)
	var made: String = audio.voice_file("cat", "ascend_break")
	var clip = audio.load_clip(made)
	check("saved take loads", clip != null and absf(clip.get_length() - 0.5) < 0.05)
	audio.line("cat", "ascend_break", "test")
	check("recording replaces the computer voice", audio.spoken.back() == "file:" + made)
	var quiet := wav.duplicate()
	var none := PackedByteArray()
	none.resize(22050)
	quiet.data = none
	check("silent take refused", not audio.save_take(quiet, "cat", "bad"))
	if had == "":
		check("import a sound file", audio.import_voice("watcher", "intro", ProjectSettings.globalize_path("res://assets/audio/check.wav")))
		check("imported clip loads", audio.load_clip(audio.voice_file("watcher", "intro")) != null)
		audio.remove_voice("watcher", "intro")
		check("voice file deleted", audio.voice_file("watcher", "intro") == "")
	check("bad file refused", not audio.import_voice("watcher", "intro", ProjectSettings.globalize_path("res://project.godot")))
	main.goto("voices")
	await wait(1.0)
	var studio = main.screen.get_child(0)
	check("studio lists every line", studio.find_child("record_intro", true, false) != null and studio.find_child("record_cheating", true, false) != null)
	await shot("30_studio")
	studio.toggle("intro")
	await wait(0.6)
	studio.stop_recording()
	check("recording without a microphone signal saves nothing", audio.voice_file("watcher", "intro") == had)
	audio.remove_voice("cat", "ascend_break")

	save.stats.clear()
	save.stats.merge(kept)
	save.write()


## The newer cheat powers, and the bloodiest setting.
func powers(settings: Node) -> void:
	var was: Array = [settings.value("cheats"), settings.value("blood_amount")]
	settings.set_value("cheats", true)
	settings.set_blood("", 4, 0)
	main.goto("match", {"mode": "classic", "opponent": "cat", "difficulty": 0, "color": 1})
	var m = main.screen
	await until(func(): return not m.busy)
	for name in ["Bomb", "Steal a piece", "Raise the dead", "Pawn curse", "Crown a piece", "Clone a piece", "Meteor storm", "Earthquake", "Shove back", "Knight rise", "Swap places", "Great wall"]:
		check("cheat button " + name, button(m, name) != null)
	var set_up := func(fen: String):
		m.pos = ChessPosition.new(fen)
		m.keys = [m.pos.key()]
		m.board.sync(m.pos)
		m._next_turn()

	set_up.call("4k3/3ppp2/8/8/8/8/8/4K2R w - - 0 1")
	m.bomb(52) # e7: d7, e7, f7 and the king at e8, which survives
	check("bomb clears enemies but not the king", m.pos.board[51] == 0 and m.pos.board[52] == 0 and m.pos.board[53] == 0 and m.pos.board[60] == -6)
	check("BLOODBATH stains the board", m.board._gore.get_child_count() > 500)
	await wait(0.7)
	await shot("31_bloodbath")

	set_up.call("4k3/8/8/3q4/8/8/8/4K3 w - - 0 1")
	m.steal(35)
	check("stolen queen is yours", m.pos.board[35] == 5)
	set_up.call("p3k3/8/8/8/8/8/8/4K3 w - - 0 1")
	m.steal(56)
	check("stolen pawn on the last row becomes a queen", m.pos.board[56] == 5)

	set_up.call("4k3/7p/8/8/8/8/8/4K3 w - - 0 1")
	m.raise_dead()
	check("the dead rise", m.pos.board[3] == 5 and m.pos.board[0] == 4 and range(8, 16).all(func(s): return m.pos.board[s] == 1))

	set_up.call("rnbqkbnr/8/8/8/8/8/8/R3K3 w - - 0 1")
	m.pos.board[35] = -5
	m.pos.board[0] = 0
	m.board.sync(m.pos)
	m.pawn_curse()
	check("pawn curse", m.pos.board[35] == -1 and m.pos.board[59] == -1 and m.pos.board[60] == -6)
	await until(func(): return not m.busy or m.over)
	check("game carries on after the curse", not m.pos.legal_moves().is_empty())
	await wait(0.5)
	await shot("32_powers")
	m.board.clear_blood()
	settings.set_blood("", 1, 0)

	set_up.call("4k3/7p/8/8/8/8/P7/4K3 w - - 0 1")
	m.crown(8)
	check("crowned a queen", m.pos.board[8] == 5)
	set_up.call("4k3/7p/8/8/8/8/P7/4K3 w - - 0 1")
	m.clone(8)
	check("clone appears ahead", m.pos.board[8] == 1 and m.pos.board[16] == 1)

	set_up.call("rnbqkbnr/pppppppp/8/8/8/8/8/R3K3 w - - 0 1")
	var count := func(): return range(64).filter(func(s): return m.pos.board[s] < 0).size()
	m.meteor_storm()
	check("meteors destroy four", count.call() == 12)
	await wait(0.3)
	await shot("33_meteor")

	set_up.call("rnbqkbnr/pppppppp/8/8/8/8/8/R3K3 w - - 0 1")
	var before: Array = Array(m.pos.board)
	m.earthquake()
	check("earthquake moves them but keeps them all", Array(m.pos.board) != before and count.call() == 16)
	check("earthquake leaves your king safe", not m.pos.attacked(m.pos.kings[0], -1))
	check("no shaken pawn on its promotion row", range(8).all(func(s): return m.pos.board[s] != -1))

	set_up.call("4k3/8/8/3p4/3n4/8/8/R3K3 w - - 0 1")
	m.shove_back()
	check("shoved back one row", m.pos.board[43] == -1 and m.pos.board[35] == -2 and m.pos.board[27] == 0)
	await wait(0.5)
	await shot("34_shove")

	set_up.call("4k3/7p/8/8/8/8/PPP5/4K3 w - - 0 1")
	m.knight_rise()
	check("pawns become knights", m.pos.board[8] == 2 and m.pos.board[9] == 2 and m.pos.board[10] == 2)
	set_up.call("4k3/7p/8/3q4/8/8/P7/4K3 w - - 0 1")
	m.swap(8, 35)
	check("pieces trade squares", m.pos.board[35] == 1 and m.pos.board[8] == -5)
	set_up.call("4k3/7p/8/8/8/8/8/4K3 w - - 0 1")
	m.great_wall()
	check("wall of pawns", range(16, 24).all(func(s): return m.pos.board[s] == 1))
	m._pick_tool("swap")
	check("picked power stays lit", m._power_buttons.swap.self_modulate != Color.WHITE)
	m._pick_tool("swap")
	await wait(0.3)
	await shot("35_panel")
	check("cheat panel is on screen", m._cheat_bar.get_global_rect().end.y <= 900 and m._cheat_bar.get_global_rect().end.x <= 225)
	m.board.clear_blood()
	settings.set_value("cheats", was[0])
	settings.set_blood("", was[1], 0)
