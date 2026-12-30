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
var screen_cfg := {}
var toasts: VBoxContainer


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
	board.splashed.connect(fx.splatter)
	ui = CanvasLayer.new()
	ui.layer = 2
	add_child(ui)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIKit.theme()
	ui.add_child(root)
	_vignette()
	var top := Control.new()
	top.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.theme = root.theme
	ui.add_child(top)
	toasts = VBoxContainer.new()
	toasts.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toasts.offset_left = -372
	toasts.offset_right = -12
	toasts.offset_top = 10
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(toasts)
	Save.unlocked.connect(_toast)
	Settings.changed.connect(_apply_quality.bind(e))
	_apply_quality(e)
	goto("menu")
	# Only when the game itself is started, not when a test loads this scene.
	if get_tree().current_scene == self:
		add_child(Intro.new())


func _apply_quality(e: Environment) -> void:
	e.glow_enabled = Settings.value("quality") >= 1
	var dark: bool = Settings.value("horror_mode")
	e.fog_enabled = dark
	e.fog_light_color = Color(0.16, 0.0, 0.01)
	e.fog_density = 0.035
	e.ambient_light_energy = 0.35 if dark else 0.8
	board.set_quality(Settings.value("quality"))


## Darkens the edges of the picture so the menus stand out.
func _vignette() -> void:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.45, 1.0])
	fade.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0.03, 0, 0.01, 0.75)])
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.05, 1.05)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(r)


## A short notice when an achievement is earned.
func _toast(id: String) -> void:
	var a := Achievements.find(id)
	var p := UIKit.panel(toasts)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text: String = "ACHIEVEMENT: %s" % a.name
	p.custom_minimum_size.x = 360
	if a.reward != "":
		text += "\nUnlocked: %s (Settings, Style)" % a.reward
	UIKit.label(p, text, 20, Color(1, 0.85, 0.4))
	Audio.play("brilliant")
	var t := p.create_tween()
	t.tween_interval(3.5)
	t.tween_property(p, "modulate:a", 0.0, 0.8)
	t.tween_callback(p.queue_free)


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
	screen_cfg = cfg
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
	var v := UIKit.vbox(screen, 8)
	v.position = Vector2(90, 46)
	v.custom_minimum_size.x = width
	UIKit.title(v, heading, 46)
	return v


func _centre_column(heading: String) -> VBoxContainer:
	var v := UIKit.vbox(UIKit.panel(UIKit.full_center(screen)), 10)
	UIKit.title(v, heading, 40)
	return v


func _screen_menu() -> void:
	var card := UIKit.panel(screen)
	card.position = Vector2(56, 44)
	var v := UIKit.vbox(card, 10)
	v.custom_minimum_size.x = 440
	var heading := UIKit.title(v, "EVIL CHESS", 56)
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	UIKit.label(v, "Every move is being watched.", 17, Color(0.82, 0.5, 0.5))
	v.add_child(HSeparator.new())
	for entry in [["PLAY", "play"], ["STORY", "story"]]:
		var big := UIKit.button(v, entry[0], goto.bind(entry[1]), 440)
		big.custom_minimum_size.y = 72
		big.add_theme_font_size_override("font_size", 32)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for entry in [["TWO PLAYERS", "duel"], ["OPPONENTS", "opponents"], ["GAME MODES", "modes"],
			["ACHIEVEMENTS", "achievements"], ["VOICE STUDIO", "voices"], ["SETTINGS", "settings"], ["CREDITS", "credits"]]:
		var b := UIKit.button(grid, entry[0], goto.bind(entry[1]), 215)
		b.custom_minimum_size.y = 58
		b.add_theme_font_size_override("font_size", 17)
	var quit := UIKit.button(grid, "QUIT", func(): get_tree().quit(), 215)
	quit.custom_minimum_size.y = 58
	quit.add_theme_font_size_override("font_size", 17)


func _option(parent: Node, caption: String, items: Array, selected: int, action: Callable) -> OptionButton:
	var row := UIKit.hbox(parent, 16)
	var l := UIKit.label(row, caption, 19, UIKit.INK, false)
	l.custom_minimum_size.x = 210
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(240, 34)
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


func _screen_play() -> void:
	var v := _centre_column("Classic Horror Chess")
	_option(v, "Opponent", Opponents.ORDER.map(func(i): return Opponents.DATA[i].name), Opponents.ORDER.find(chosen), func(i): chosen = Opponents.ORDER[i])
	_match_options(v)
	UIKit.button(v, "Begin", _start.bind("classic"), 466)
	UIKit.button(v, "Back", goto.bind("menu"), 466)


func _screen_opponents() -> void:
	var v := _centre_column("Choose your opponent")
	Opponents.reload()
	if not Opponents.DATA.has(chosen):
		chosen = Opponents.BUILT_IN[0]
	# Five cards fit; any more scroll sideways.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1360, 560)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var row := UIKit.hbox(scroll, 12)
	for id in Opponents.ORDER:
		var d: Dictionary = Opponents.DATA[id]
		var card := UIKit.vbox(UIKit.panel(row), 6)
		card.custom_minimum_size.x = 232
		var pic := Character.portrait(id, Vector2i(232, 250))
		card.add_child(pic)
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
			Audio.voice(id, -8))
	for p in Opponents.problems:
		UIKit.label(v, p, 14, UIKit.RED)
	UIKit.button(v, "Back", goto.bind("menu"))


func _screen_modes() -> void:
	var v := _centre_column("Game Modes")
	_match_options(v)
	for m in [
		["Classic Horror Chess", "A full match against the opponent of your choice.", goto.bind("play")],
		["Survival", "Five opponents in a row, then harder. One loss ends the run. Best: %d" % Save.stats.best_survival, _start.bind("survival")],
		["Boss Battles", "No undo. The lasers come for you, and losing to them loses the game.", goto.bind("bosses")],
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


func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = title
	v.add_theme_constant_override("separation", 6)
	tabs.add_child(v)
	return v


func _toggle(v: VBoxContainer, caption: String, key: String) -> OptionButton:
	return _option(v, caption, ["Off", "On"], int(Settings.value(key)), func(i): Settings.set_value(key, i == 1))


func _choice(v: VBoxContainer, caption: String, key: String, items: Array) -> void:
	_option(v, caption, items, Settings.value(key), func(i): Settings.set_value(key, i))


func _slider(v: VBoxContainer, caption: String, key: String, low: float, high: float) -> void:
	var row := UIKit.hbox(v, 16)
	var l := UIKit.label(row, caption, 19, UIKit.INK, false)
	l.custom_minimum_size.x = 210
	var h := HSlider.new()
	h.min_value = low
	h.max_value = high
	h.step = 0.05
	h.value = Settings.value(key)
	h.custom_minimum_size = Vector2(240, 30)
	h.value_changed.connect(func(x): Settings.set_value(key, x))
	row.add_child(h)


func _settings_widgets(box: VBoxContainer) -> void:
	var tabs := TabContainer.new()
	tabs.name = "tabs"
	tabs.custom_minimum_size.x = 620
	box.add_child(tabs)
	var video := _tab(tabs, "Video")
	_option(video, "Resolution", Settings.RESOLUTIONS.map(func(r): return "%d x %d" % [r.x, r.y]), Settings.value("resolution"), func(i): Settings.set_value("resolution", i))
	_option(video, "Display", ["Windowed", "Fullscreen"], int(Settings.value("fullscreen")), func(i): Settings.set_value("fullscreen", i == 1))
	_choice(video, "Graphics quality", "quality", ["Low", "Medium", "High"])
	_toggle(video, "VSync", "vsync")
	var sound := _tab(tabs, "Sound")
	_slider(sound, "Master volume", "master", 0.0, 1.0)
	_slider(sound, "Music volume", "music", 0.0, 1.0)
	_slider(sound, "Sound effects", "sfx", 0.0, 1.0)
	_toggle(sound, "Voices", "voices")
	_slider(sound, "Voice volume", "voice_volume", 0.0, 1.0)
	var game := _tab(tabs, "Game")
	_choice(game, "Camera view", "camera_view", ["Angled", "Top down"])
	_choice(game, "Piece speed", "speed", ["Slow", "Normal", "Fast"])
	_toggle(game, "Board letters", "coords")
	_toggle(game, "Show legal moves", "show_moves")
	_toggle(game, "Move grades", "show_grades")
	_slider(game, "Mouse sensitivity", "mouse_sensitivity", 0.3, 2.0)
	_toggle(game, "Two players: turn board", "duel_flip")
	_style_widgets(_tab(tabs, "Style"))
	var horror := _tab(tabs, "Horror")
	_toggle(horror, "Horror MODE", "horror_mode").name = "horror_mode"
	_toggle(horror, "Horror effects", "horror")
	_toggle(horror, "Jumpscares", "jumpscares")
	_toggle(horror, "Camera shake", "shake")
	_blood_widgets(horror)
	var cheats := _tab(tabs, "Cheats")
	_toggle(cheats, "Cheat mode", "cheats").name = "cheat_mode"
	var about := UIKit.label(cheats, "On: opponents lose their abilities and YOU get them. There is also a Cheats button inside every game. Games with cheats are not saved to your record.", 16)
	about.custom_minimum_size.x = 466


## Custom boards and pieces.
func _style_widgets(v: VBoxContainer) -> void:
	v.add_theme_constant_override("separation", 3)
	var note := Label.new()
	var themes := ["Green", "Wood", "Blue", "Blood and bone", "Purple night", "Ice", "My colours", "Gold", "Void"]
	var board_pick := _option(v, "Board colours", themes, Settings.value("board_theme"), func(i): Settings.set_value("board_theme", i))
	_lock(board_pick, Achievements.BOARDS)
	_colour(v, "My light squares", "board_light", board_pick, "board_theme", 6)
	_colour(v, "My dark squares", "board_dark", board_pick, "board_theme", 6)
	var pictures: Array = [""] + CustomAssets.boards().keys()
	var picture := _option(v, "Board picture", pictures.map(func(n): return "None" if n == "" else n),
		maxi(0, pictures.find(Settings.value("board_picture"))), func(_i): pass)
	picture.item_selected.connect(func(i): Settings.set_value("board_picture", "" if i == 0 else picture.get_item_text(i)))
	UIKit.button(v, "Choose a board picture…", func():
		_pick_file(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"], func(path):
			var saved := CustomAssets.import_file(path, "user://boards", path.get_file().get_basename())
			if saved == "":
				note.text = "That picture could not be read."
				return
			var name := saved.get_file().get_basename()
			Settings.set_value("board_picture", name)
			for i in picture.item_count:
				if picture.get_item_text(i) == name:
					picture.select(i)
					return
			picture.add_item(name)
			picture.select(picture.item_count - 1)), 466)
	var styles := ["Classic", "Glass", "Neon", "Gold and silver", "My colours", "Obsidian", "Ghost"]
	var piece_pick := _option(v, "Piece colours", styles, Settings.value("piece_style"), func(i): Settings.set_value("piece_style", i))
	_lock(piece_pick, Achievements.PIECES)
	_colour(v, "My white pieces", "white_color", piece_pick, "piece_style", 4)
	_colour(v, "My black pieces", "black_color", piece_pick, "piece_style", 4)
	var sets: Array = [""] + CustomAssets.piece_sets().keys()
	var set_pick := _option(v, "Piece shapes", sets.map(func(n): return "Built-in" if n == "" else n),
		maxi(0, sets.find(Settings.value("piece_set"))), func(_i): pass)
	set_pick.item_selected.connect(func(i): Settings.set_value("piece_set", "" if i == 0 else set_pick.get_item_text(i)))
	var slots: Array = []
	for side in CustomAssets.SIDES:
		for piece in CustomAssets.PIECES:
			slots.append("%s %s" % [side.capitalize(), piece])
	var slot := _option(v, "Replace one piece", slots, 0, func(_i): pass)
	UIKit.button(v, "Choose its picture or 3D model…", func():
		_pick_file(["*.png, *.jpg, *.jpeg, *.webp, *.glb ; Pictures and models"], func(path):
			var set_name: String = Settings.value("piece_set") if Settings.value("piece_set") != "" else CustomAssets.MY_SET
			var file: String = slots[slot.selected].to_lower().replace(" ", "_")
			var folder: String = CustomAssets.piece_sets().get(set_name, "user://pieces/" + set_name)
			if CustomAssets.import_file(path, folder, file) == "":
				note.text = "That file could not be read."
				return
			note.text = slots[slot.selected] + " replaced."
			Settings.set_value("piece_set", "")
			Settings.set_value("piece_set", set_name)
			for i in set_pick.item_count:
				if set_pick.get_item_text(i) == set_name:
					set_pick.select(i)
					return
			set_pick.add_item(set_name)
			set_pick.select(set_pick.item_count - 1)), 466)
	UIKit.button(v, "Open my files folder", func():
		for folder in ["user://boards", "user://pieces"]:
			DirAccess.make_dir_recursive_absolute(folder)
		OS.shell_open(ProjectSettings.globalize_path("user://")), 466)
	note.add_theme_font_size_override("font_size", 14)
	v.add_child(note)


## Greys out rewards that have not been earned yet.
func _lock(list: OptionButton, rewards: Dictionary) -> void:
	for index in rewards:
		if not Achievements.has(rewards[index]):
			list.set_item_disabled(index, true)
			list.set_item_text(index, "%s (locked: %s)" % [list.get_item_text(index), Achievements.find(rewards[index]).name])


## A colour picker that also switches its list to "My colours".
func _colour(v: VBoxContainer, caption: String, key: String, list: OptionButton, list_key: String, own: int) -> void:
	var row := UIKit.hbox(v, 16)
	var l := UIKit.label(row, caption, 19, UIKit.INK, false)
	l.custom_minimum_size.x = 210
	var c := ColorPickerButton.new()
	c.color = Color.from_string(Settings.value(key), Color.WHITE)
	c.edit_alpha = false
	c.custom_minimum_size = Vector2(240, 32)
	c.color_changed.connect(func(colour):
		list.select(own)
		Settings.data[list_key] = own
		Settings.set_value(key, "#" + colour.to_html(false)))
	row.add_child(c)


func _pick_file(filters: Array, chosen_file: Callable) -> void:
	var d := FileDialog.new()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray(filters)
	d.use_native_dialog = true
	d.file_selected.connect(chosen_file)
	d.visibility_changed.connect(func():
		if not d.visible:
			d.queue_free.call_deferred())
	root.add_child(d)
	d.popup_centered(Vector2i(900, 600))


## Blood amount and colour, for everyone or for one character.
func _blood_widgets(v: VBoxContainer) -> void:
	var ids: Array = [""] + Opponents.ORDER
	var names: Array = ["All characters"] + Opponents.ORDER.map(func(i): return Opponents.DATA[i].name)
	var pick := {"id": ""}
	var boxes := {}
	var show_choice := func():
		var choice: Array = Settings.blood_choice(pick.id)
		boxes.amount.select(choice[0])
		boxes.colour.select(choice[1])
	_option(v, "Blood settings for", names, 0, func(i):
		pick.id = ids[i]
		show_choice.call()).name = "blood_for"
	var start: Array = Settings.blood_choice("")
	boxes.amount = _option(v, "Blood amount", Settings.BLOOD_AMOUNTS, start[0], func(i):
		Settings.set_blood(pick.id, i, boxes.colour.selected))
	boxes.colour = _option(v, "Blood colour", Settings.BLOOD_COLORS, start[1], func(i):
		Settings.set_blood(pick.id, boxes.amount.selected, i))
	boxes.amount.name = "blood_amount"
	boxes.colour.name = "blood_colour"


func _screen_settings() -> void:
	var v := _centre_column("Settings")
	v.add_theme_constant_override("separation", 3)
	_settings_widgets(v)
	UIKit.button(v, "Back", goto.bind("menu"), 466)


## Settings on top of a match, so the game is not lost.
func _settings_overlay() -> void:
	if overlay:
		return
	overlay = UIKit.full_center(root)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := UIKit.vbox(UIKit.panel(overlay), 3)
	UIKit.title(v, "Settings", 34)
	_settings_widgets(v)
	UIKit.button(v, "Done", func():
		overlay.queue_free()
		overlay = null, 466)


func _screen_credits() -> void:
	var v := _centre_column("Credits")
	UIKit.label(v, "EVIL CHESS\n\nAn original horror chess game.\nAll characters, models, sounds and music were made for this project.\n\nBuilt with Godot Engine (MIT licence).\nHeading font: Cinzel, © The Cinzel Project Authors (SIL Open Font License 1.1).\n\nNot affiliated with or endorsed by Roblox or Levy Rozman.", 19).custom_minimum_size.x = 600
	UIKit.label(v, "Godot Engine © 2014-present Godot Engine contributors, © 2007-2014 Juan Linietsky, Ariel Manzur.", 13, Color(0.6, 0.5, 0.5))
	UIKit.button(v, "Back", goto.bind("menu"), 600)


# ---- story, two players, achievements, voices -------------------------------

func _screen_story() -> void:
	var v := _centre_column("Story")
	_match_options(v)
	for i in Story.CHAPTERS.size():
		var c: Dictionary = Story.CHAPTERS[i]
		var open := Story.unlocked(i)
		var mark := "✓ " if i < Save.stats.story else ""
		var text := "%s%d.  %s  —  %s" % [mark, i + 1, c.title, Opponents.DATA[c.opponent].name] if open else "%d.  Locked" % (i + 1)
		var b := UIKit.button(v, text + ("   ☠ BOSS" if c.boss and open else ""), goto.bind("chapter", {"chapter": i}), 520)
		b.name = "chapter_%d" % i
		b.disabled = not open
	if Save.stats.story >= Story.CHAPTERS.size():
		UIKit.button(v, "The Ending", goto.bind("ending"), 520)
	UIKit.button(v, "Back", goto.bind("menu"), 520)


func _screen_chapter() -> void:
	var i: int = screen_cfg.chapter
	var c: Dictionary = Story.CHAPTERS[i]
	var v := _centre_column("Chapter %d: %s" % [i + 1, c.title])
	v.add_child(Character.portrait(c.opponent, Vector2i(640, 300)))
	var story := UIKit.label(v, "\n\n".join(PackedStringArray(c.scene)), 20)
	story.custom_minimum_size.x = 640
	story.visible_ratio = 0.0
	story.create_tween().tween_property(story, "visible_ratio", 1.0, 3.0)
	if c.boss:
		UIKit.label(v, "Boss rules: no Undo, and losing to the lasers loses the game.", 15, UIKit.RED)
	var b := UIKit.button(v, "Sit Down", func():
		var side: int = color if color != 0 else (1 if randf() < 0.5 else -1)
		goto("match", {"mode": "story", "chapter": i, "opponent": c.opponent, "difficulty": difficulty, "color": side}), 640)
	b.name = "begin_chapter"
	UIKit.button(v, "Back", goto.bind("story"), 640)
	Audio.speak(" ".join(PackedStringArray(c.scene)))


func _screen_ending() -> void:
	var v := _centre_column("The Way Out")
	UIKit.label(v, Story.ENDING, 22).custom_minimum_size.x = 640
	UIKit.button(v, "Main Menu", goto.bind("menu"), 640)
	Audio.speak(Story.ENDING)


func _screen_duel() -> void:
	var v := _centre_column("Two Players")
	UIKit.label(v, "Two people, one computer. White moves first; hand over the mouse after each move.", 17).custom_minimum_size.x = 520
	_toggle(v, "Turn board each move", "duel_flip")
	UIKit.button(v, "Start Game", goto.bind("match", {"mode": "duel", "opponent": "watcher", "difficulty": 1, "color": 1}), 466)
	UIKit.button(v, "Back", goto.bind("menu"), 466)


func _screen_achievements() -> void:
	var done: int = Achievements.LIST.filter(func(a): return Achievements.has(a.id)).size()
	var v := _centre_column("Achievements  %d / %d" % [done, Achievements.LIST.size()])
	v.add_theme_constant_override("separation", 6)
	for a in Achievements.LIST:
		var got := Achievements.has(a.id)
		var reward: String = "" if a.reward == "" else "   •   Reward: " + a.reward
		var l := UIKit.label(v, "%s %s  —  %s%s" % ["★" if got else "☆", a.name, a.text, reward], 18, Color(1, 0.85, 0.4) if got else Color(0.62, 0.54, 0.54))
		l.custom_minimum_size.x = 760
	UIKit.label(v, "Games played with cheats do not earn game achievements.", 14, Color(0.6, 0.5, 0.5))
	UIKit.button(v, "Back", goto.bind("menu"), 760)


func _screen_voices() -> void:
	var studio := VoiceStudio.new()
	studio.opponent = chosen
	screen.add_child(studio)
	var back := UIKit.button(screen, "Back", goto.bind("menu"), 200)
	back.position = Vector2(30, 30)
