extends Node3D
## Owns the world (board, lights, effects) and switches between screens.

var board: BoardView
var fx: HorrorFX
var ui: CanvasLayer
var root: Control
var screen: Control
var overlay: Control
var chosen := "grandmaster"
var difficulty := 1
var color := 1
var fusion_clicks := {"levy": 0, "mittens": 0}
var fusion_labels := {}


func _ready() -> void:
	randomize()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.022, 0.008, 0.014)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.42, 0.34, 0.4)
	e.ambient_light_energy = 0.8
	e.glow_intensity = 0.6
	e.glow_bloom = 0.05
	env.environment = e
	add_child(env)
	board = BoardView.new()
	add_child(board)
	fx = HorrorFX.new()
	add_child(fx)
	ui = CanvasLayer.new()
	ui.layer = 2
	add_child(ui)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIKit.theme()
	ui.add_child(root)
	Settings.changed.connect(_apply_quality.bind(e))
	_apply_quality(e)
	goto("menu")


func _apply_quality(e: Environment) -> void:
	e.glow_enabled = Settings.value("quality") >= 1
	board.set_quality(Settings.value("quality"))


func goto(where: String, cfg: Dictionary = {}) -> void:
	if where == "settings_overlay":
		_settings_overlay()
		return
	if screen:
		root.remove_child(screen)
		screen.queue_free()
		screen = null
	if where == "match":
		screen = MatchScreen.new(cfg.duplicate(), board, fx)
		screen.leave.connect(func(w, c): goto.call_deferred(w, c))
		root.add_child(screen)
		return
	screen = Control.new()
	screen.name = where
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(screen)
	screen.modulate.a = 0
	screen.create_tween().tween_property(screen, "modulate:a", 1.0, 0.35)
	board.visible = true
	if not board.menu_mode or board.pieces.is_empty():
		board.menu_mode = true
		board.flipped = false
		board.clear_marks()
		board.sync(ChessPosition.new())
	Audio.music("music_menu")
	call("_screen_" + where)


func _left_column(heading: String, width: int = 340) -> VBoxContainer:
	var v := UIKit.vbox(screen, 10)
	v.position = Vector2(90, 70)
	v.custom_minimum_size.x = width
	UIKit.title(v, heading, 46)
	return v


func _centre_column(heading: String) -> VBoxContainer:
	var v := UIKit.vbox(UIKit.panel(UIKit.full_center(screen)), 10)
	UIKit.title(v, heading, 40)
	return v


func _screen_menu() -> void:
	var v := _left_column("EVIL CHESS")
	v.get_child(0).add_theme_font_size_override("font_size", 68)
	UIKit.label(v, "Every move is being watched.", 18, Color(0.75, 0.45, 0.45))
	v.add_child(Control.new())
	UIKit.button(v, "PLAY", goto.bind("play"), 340)
	UIKit.button(v, "OPPONENTS", goto.bind("opponents"), 340)
	UIKit.button(v, "GAME MODES", goto.bind("modes"), 340)
	UIKit.button(v, "SETTINGS", goto.bind("settings"), 340)
	UIKit.button(v, "CREDITS", goto.bind("credits"), 340)
	UIKit.button(v, "QUIT", func(): get_tree().quit(), 340)


func _option(parent: Node, caption: String, items: Array, selected: int, action: Callable) -> OptionButton:
	var row := UIKit.hbox(parent, 16)
	var l := UIKit.label(row, caption, 19, UIKit.INK, false)
	l.custom_minimum_size.x = 210
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(240, 40)
	for i in items:
		o.add_item(i)
	o.select(selected)
	o.item_selected.connect(action)
	row.add_child(o)
	return o


func _start(mode: String) -> void:
	var cfg := {"mode": mode, "opponent": chosen, "difficulty": difficulty, "color": color}
	if color == 0:
		cfg.color = 1 if randf() < 0.5 else -1
	if mode == "survival":
		cfg.merge({"opponent": "cat", "stage": 0, "base_difficulty": difficulty}, true)
	goto("match", cfg)


func _match_options(v: VBoxContainer) -> void:
	_option(v, "Difficulty", Opponents.DIFFICULTY, difficulty, func(i): difficulty = i)
	_option(v, "Your colour", ["White", "Black", "Random"], [1, -1, 0].find(color), func(i): color = [1, -1, 0][i])


func _opponent_order() -> Array:
	var ids := Opponents.ORDER.duplicate()
	if not Save.stats.get("secret_unlocked", false):
		ids.erase("levy_mittensman")
	return ids


func _portrait_gui_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_portrait_tapped(id)


func _portrait_tapped(id: String) -> void:
	if Save.stats.get("secret_unlocked", false) or not fusion_clicks.has(id):
		return
	fusion_clicks[id] += 1
	Audio.play("click")
	if fusion_labels.has(id) and is_instance_valid(fusion_labels[id]):
		fusion_labels[id].text = "Portrait clicks: %d/3" % fusion_clicks[id]
	if fusion_clicks["levy"] >= 3 and fusion_clicks["mittens"] >= 3:
		Save.stats.secret_unlocked = true
		Save.write()
		goto("opponents")


func _screen_play() -> void:
	var v := _centre_column("Classic Horror Chess")
	var ids := _opponent_order()
	_option(v, "Opponent", ids.map(func(i): return Opponents.DATA[i].name), maxi(0, ids.find(chosen)), func(i): chosen = ids[i])
	_match_options(v)
	UIKit.button(v, "Begin", _start.bind("classic"), 466)
	UIKit.button(v, "Back", goto.bind("menu"), 466)


func _screen_opponents() -> void:
	fusion_labels.clear()
	var v := _centre_column("Choose your opponent")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1180, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	scroll.add_child(row)
	for id in _opponent_order():
		var d: Dictionary = Opponents.DATA[id]
		var card := UIKit.vbox(UIKit.panel(row), 6)
		card.custom_minimum_size.x = 232
		var pic := Character.portrait(id, Vector2i(232, 250))
		if id in ["levy", "mittens"]:
			pic.mouse_filter = Control.MOUSE_FILTER_STOP
			pic.gui_input.connect(_portrait_gui_input.bind(id))
		card.add_child(pic)
		if id in fusion_clicks and not Save.stats.get("secret_unlocked", false):
			var progress := UIKit.label(card, "Portrait clicks: %d/3" % fusion_clicks[id], 13, Color(1, 0.75, 0.35))
			fusion_labels[id] = progress
		var n := UIKit.label(card, d.name, 21)
		n.custom_minimum_size.y = 30
		UIKit.label(card, d.title, 15, d.color)
		UIKit.label(card, "☠".repeat(d.level) + ("   BEATEN" if id in Save.stats.beaten else ""), 18, UIKit.RED)
		var bio := UIKit.label(card, d.bio, 14)
		bio.custom_minimum_size.y = 80
		var b := UIKit.button(card, "Challenge", func():
			chosen = id
			goto("play"), 232)
		b.name = "challenge_" + id
		b.mouse_entered.connect(func():
			(pic.get_meta("character") as Character).set_mood("threat")
			Audio.play("voice_" + id, 1.0, -8))
	UIKit.button(v, "Back", goto.bind("menu"))


func _screen_modes() -> void:
	var v := _centre_column("Game Modes")
	_match_options(v)
	for m in [
		["Classic Horror Chess", "A full match against the opponent of your choice.", goto.bind("play")],
		["Survival", "Five opponents in a row, then harder. One loss ends the run. Best: %d" % Save.stats.best_survival, _start.bind("survival")],
		["Boss Battles", "No undo. The lasers come for you, and losing to them loses the game.", goto.bind("bosses")],
		["CHAOS HORROR: ALL QUEENS", "Every non-king piece becomes a queen. Lasers attack after every move. Maximum horror effects.", _start.bind("chaos")],
		["Training", "Hints, unlimited undo, lessons and better-move advice.", _start.bind("training")],
		["Puzzles", "Forced mates. Solved: %d of %d" % [Save.stats.solved.size(), Puzzles.LIST.size()], goto.bind("puzzles")],
	]:
		var b := UIKit.button(v, m[0], m[2], 520)
		b.tooltip_text = m[1]
		UIKit.label(v, m[1], 14, Color(0.7, 0.6, 0.6))
	UIKit.button(v, "Back", goto.bind("menu"), 520)


func _screen_bosses() -> void:
	var v := _centre_column("Boss Battles")
	var row := UIKit.hbox(v, 16)
	for id in ["nightmare", "executioner"]:
		var card := UIKit.vbox(UIKit.panel(row))
		card.add_child(Character.portrait(id, Vector2i(320, 320)))
		var b := UIKit.button(card, "Fight " + Opponents.DATA[id].name, func():
			chosen = id
			_start("boss"), 320)
		b.name = "boss_" + id
	UIKit.label(v, "A laser assault begins after your 6th move, then whenever you check the boss or take its queen.", 16)
	UIKit.button(v, "Back", goto.bind("modes"))


func _screen_puzzles() -> void:
	var v := _centre_column("Puzzles")
	for i in Puzzles.LIST.size():
		var p: Dictionary = Puzzles.LIST[i]
		var b := UIKit.button(v, "%s%s  —  mate in %d" % ["✓ " if i in Save.stats.solved else "", p.name, p.mate],
			func(): goto("match", {"mode": "puzzle", "puzzle": i, "opponent": "watcher", "difficulty": 1}), 460)
		b.name = "puzzle_%d" % i
	UIKit.button(v, "Back", goto.bind("modes"), 460)


func _settings_widgets(v: VBoxContainer) -> void:
	_option(v, "Resolution", Settings.RESOLUTIONS.map(func(r): return "%d x %d" % [r.x, r.y]), Settings.value("resolution"), func(i): Settings.set_value("resolution", i))
	_option(v, "Display", ["Windowed", "Fullscreen"], int(Settings.value("fullscreen")), func(i): Settings.set_value("fullscreen", i == 1))
	_option(v, "Graphics quality", ["Low", "Medium", "High"], Settings.value("quality"), func(i): Settings.set_value("quality", i))
	for s in [["VSync", "vsync"], ["Camera shake", "shake"], ["Horror effects", "horror"]]:
		var key: String = s[1]
		_option(v, s[0], ["Off", "On"], int(Settings.value(key)), func(i): Settings.set_value(key, i == 1))
	for s in [["Master volume", "master", 0.0, 1.0], ["Music volume", "music", 0.0, 1.0], ["Sound effects", "sfx", 0.0, 1.0], ["Mouse sensitivity", "mouse_sensitivity", 0.3, 2.0]]:
		var row := UIKit.hbox(v, 16)
		var l := UIKit.label(row, s[0], 19, UIKit.INK, false)
		l.custom_minimum_size.x = 210
		var h := HSlider.new()
		h.min_value = s[2]
		h.max_value = s[3]
		h.step = 0.05
		h.value = Settings.value(s[1])
		h.custom_minimum_size = Vector2(240, 30)
		var key: String = s[1]
		h.value_changed.connect(func(x): Settings.set_value(key, x))
		row.add_child(h)


func _screen_settings() -> void:
	var v := _centre_column("Settings")
	_settings_widgets(v)
	UIKit.button(v, "Back", goto.bind("menu"), 466)


## Settings on top of a match, so the game is not lost.
func _settings_overlay() -> void:
	if overlay:
		return
	overlay = UIKit.full_center(root)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := UIKit.vbox(UIKit.panel(overlay), 10)
	UIKit.title(v, "Settings", 34)
	_settings_widgets(v)
	UIKit.button(v, "Done", func():
		overlay.queue_free()
		overlay = null, 466)


func _screen_credits() -> void:
	var v := _centre_column("Credits")
	UIKit.label(v, "EVIL CHESS\n\nAn original horror chess game.\nAll characters, models, sounds and music were made for this project.\n\nBuilt with Godot Engine (MIT licence).\n\nNot affiliated with or endorsed by Roblox or Levy Rozman.", 19).custom_minimum_size.x = 600
	UIKit.label(v, "Godot Engine © 2014-present Godot Engine contributors, © 2007-2014 Juan Linietsky, Ariel Manzur.", 13, Color(0.6, 0.5, 0.5))
	UIKit.button(v, "Back", goto.bind("menu"), 600)
