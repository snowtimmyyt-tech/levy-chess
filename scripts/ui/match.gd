class_name MatchScreen
extends Control
## Runs one game or puzzle: turns, AI thread, grading, reactions, encounters.

signal leave(where: String, config: Dictionary)

const HUMAN_ENCOUNTER_COOLDOWN := 12 # your moves between encounters
const BLUNDER_CHANCE := 0.35          # not every blunder starts one
const BLUNDER_ENCOUNTERS := 2         # at most, per match
const BOSS_ENCOUNTER_COOLDOWN := 10
const ASCEND_AT_PLY := 14   # boss starts charging after about 7 full moves
const ASCEND_WARNING := 2   # your moves to break the charge with a check
const ASCEND_TURNS := 3     # boss moves the queens last
const UNDOS := {"classic": 3, "training": 9999, "survival": 0, "boss": 0, "puzzle": 9999, "story": 3, "duel": 9999}
const LESSONS := [
	"Fight for the centre. Pawns on e4/d4 (or e5/d5) give your pieces room.",
	"Develop knights and bishops before moving the same piece twice.",
	"Castle early. A king in the middle is what the lasers dream about.",
	"Before every move ask: what can my opponent capture afterwards?",
	"A knight is worth about 3 pawns, a bishop 3, a rook 5, a queen 9.",
	"Forks, pins and skewers win material. Look for two targets on one line.",
	"In the endgame your king is a fighting piece. Bring it forward.",
]

var cfg: Dictionary
var board: BoardView
var fx: HorrorFX
var pos: ChessPosition
var human := 1
var opp := "grandmaster"
var keys: Array = []
var history: Array = [] # {san, move, grade}
var grades := {}
var busy := true
var over := false
var undos := 0
var selected := -1
var encounter: LaserEncounter
var encounters_run := 0
var since_encounter := HUMAN_ENCOUNTER_COOLDOWN
var queen_triggered := false
var result := 0
var delete_chance := 0.005  # Mr. Gambit, per turn after move 5
var blunder_chance := BLUNDER_CHANCE
var blunder_encounters := 0
var deleted := false
var cheated := false       # this game does not count
var cheat_tool := ""       # "illegal" or "zap" while choosing squares
var double_armed := false
var pending_san := ""
var _cheat_bar: Control
var _cheat_button: Button
var _scare_in := 9.0
var illegal_chance := 0.08  # Mr. Gambit cheats, per turn
var double_chance := 0.07
var cheat_after := 6        # plies before he dares
var cheats_left := 3
var undo_floor := 0         # cannot take back past a double move
var charge := -1            # moves left to break the charge, -1 = not charging
var ascend_used := false
var ascended := 0           # boss moves of queen power left
var originals := {}
var _banner: Label
var _thread: Thread
var _ai: ChessAI
var _generation := 0
var _started := 0
var _portrait: SubViewportContainer
var _character: Character
var _speech: Label
var _status: Label
var _grade: Label
var _moves: RichTextLabel
var _undo: Button
var _hint: Button
var _dialog: Control
var _side: Control
var took_back := false
var swap_from := -1
var _taken: Array = [] # two rows of captured pieces
var _power_buttons := {}

## Cheat powers: id (icon name), button text, what it does.
const POWERS := [
	["illegal", "Illegal move", "Move any of your pieces anywhere"],
	["twice", "Move twice", "Take two turns in a row"],
	["queens", "All queens", "Your pieces become queens for a while"],
	["zap", "Laser a piece", "Burn one enemy piece"],
	["laser_all", "Laser ALL", "Burn every enemy piece but the king"],
	["bomb", "Bomb", "Blow up a 3 by 3 area"],
	["steal", "Steal a piece", "An enemy piece joins you"],
	["raise", "Raise the dead", "Lost pieces return"],
	["curse", "Pawn curse", "Enemy pieces shrink into pawns"],
	["crown", "Crown a piece", "Turn your piece into a queen"],
	["clone", "Clone a piece", "Copy one of your pieces"],
	["meteor", "Meteor storm", "Destroy four random enemies"],
	["quake", "Earthquake", "Throw enemy pieces around"],
	["shove", "Shove back", "Push the enemy one row home"],
	["knights", "Knight rise", "Your pawns become knights"],
	["swap", "Swap places", "Trade places with an enemy piece"],
	["wall", "Great wall", "Fill your third row with pawns"],
	["delete", "Delete board", "Wipe the whole board"],
]


func _init(config: Dictionary, board_view: BoardView, horror: HorrorFX) -> void:
	cfg = config
	board = board_view
	fx = horror


func _ready() -> void:
	board.aside = 1.55
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	opp = cfg.opponent
	var puzzle: bool = cfg.mode == "puzzle"
	pos = ChessPosition.new(Puzzles.LIST[cfg.puzzle].fen if puzzle else cfg.get("fen", ChessPosition.START_FEN))
	human = pos.turn if puzzle else cfg.get("color", 1)
	keys = [pos.key()]
	undos = 0 if Story.is_boss(cfg) else UNDOS[cfg.mode]
	if _duel():
		opp = "watcher" # only used for effects; nobody is played by the computer
	_started = Time.get_ticks_msec()
	_build_hud()
	board.menu_mode = false
	board.visible = true
	board.flipped = human < 0
	board.yaw = 0.0
	board.clear_blood()
	board.hunter = -human if cfg.mode not in ["puzzle", "duel"] else 0
	board.hunter_color = Opponents.DATA[opp].color
	board.blood_id = "" if _duel() else opp
	board.sync(pos)
	board.square_clicked.connect(_on_square)
	Settings.changed.connect(_cheats_changed)
	_cheats_changed()
	Audio.music("music_game")
	fx.glitch(0.7)
	if puzzle:
		var pz: Dictionary = Puzzles.LIST[cfg.puzzle]
		_say("%s\n%s to move: mate in %d." % [pz.name, "White" if human > 0 else "Black", pz.mate])
	elif not _duel():
		_react("idle", "intro")
		_grunt()
	_next_turn()


func _build_hud() -> void:
	_side = UIKit.panel(self)
	_side.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_side.offset_left = -420
	_side.offset_right = -16
	_side.offset_top = 16
	_side.offset_bottom = -16
	var v := UIKit.vbox(_side, 8)
	var d: Dictionary = Opponents.DATA[opp]
	UIKit.title(v, "Two Players" if _duel() else d.name, 30)
	var mode_name: String = {"classic": "Classic Horror Chess", "training": "Training", "survival": "Survival - stage %d" % (cfg.get("stage", 0) + 1), "boss": "Boss Battle", "puzzle": "Puzzle", "duel": "One computer, take turns",
		"story": "Story - chapter %d" % (cfg.get("chapter", 0) + 1)}[cfg.mode]
	UIKit.label(v, mode_name if _duel() else "%s  •  %s" % [mode_name, Opponents.DIFFICULTY[cfg.difficulty]], 15, Color(0.7, 0.55, 0.55))
	_portrait = Character.portrait(opp, Vector2i(380, 232))
	v.add_child(_portrait)
	_character = _portrait.get_meta("character")
	_speech = UIKit.label(v, "", 19, Color(1, 0.8, 0.75))
	_speech.custom_minimum_size.y = 56
	var bubble := StyleBoxFlat.new()
	bubble.bg_color = Color(0.96, 0.94, 0.9)
	bubble.set_corner_radius_all(16)
	bubble.set_content_margin_all(10)
	_speech.add_theme_stylebox_override("normal", bubble)
	_speech.add_theme_color_override("font_color", Color(0.12, 0.05, 0.07))
	_portrait.visible = not _duel()
	_speech.visible = not _duel()
	_taken.clear()
	for i in 2:
		var line := UIKit.hbox(v, 1)
		line.alignment = BoxContainer.ALIGNMENT_BEGIN
		line.custom_minimum_size.y = 28
		_taken.append(line)
	_grade = UIKit.label(v, "", 26)
	_status = UIKit.label(v, "", 17, Color(0.75, 0.75, 0.8))
	_banner = Label.new()
	_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_banner.offset_top = 24
	_banner.offset_right = -460
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 30)
	_banner.add_theme_color_override("font_color", Color(1, 0.85, 0.8))
	_banner.add_theme_color_override("font_outline_color", Color(0.55, 0, 0))
	_banner.add_theme_constant_override("outline_size", 14)
	add_child(_banner)
	_moves = RichTextLabel.new()
	_moves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_moves.scroll_following = true
	_moves.bbcode_enabled = true
	_moves.add_theme_font_size_override("normal_font_size", 17)
	v.add_child(_moves)
	var row := UIKit.hbox(v, 8)
	_undo = UIKit.button(row, "Undo", undo, 120)
	_hint = UIKit.button(row, "Hint", hint, 120)
	_hint.visible = cfg.mode in ["training", "puzzle"]
	UIKit.button(row, "Restart", func(): leave.emit("match", cfg), 120)
	if cfg.mode not in ["puzzle", "duel"]:
		_cheat_button = UIKit.button(v, "Cheats", toggle_cheats, 380)
		_cheat_button.name = "cheats_toggle"
	UIKit.button(v, "Menu", _pause, 380)
	if cfg.mode == "training":
		var box := UIKit.panel(self)
		box.position = Vector2(16, 16)
		var t := UIKit.label(box, "LESSON (click for another)\n" + LESSONS[randi() % LESSONS.size()], 16)
		t.custom_minimum_size.x = 230
		box.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed:
				t.text = "LESSON\n" + LESSONS[randi() % LESSONS.size()])


func _duel() -> bool:
	return cfg.mode == "duel"


func _say(text: String, key: String = "") -> void:
	if _duel():
		return
	_speech.text = text
	if key == "":
		Audio.speak(text, opp)
	else:
		Audio.line(opp, key, text)


## Big on-screen warning, also read out.
func _announce(text: String) -> void:
	_banner.text = text
	Audio.speak(text, "", false)


func _react(mood: String, line: String) -> void:
	_character.set_mood(mood)
	_say("“%s”" % Opponents.DATA[opp].lines[line], line)


## What each side has lost, compared with a normal starting set.
func _show_taken() -> void:
	var start := {1: 8, 2: 2, 3: 2, 4: 2, 5: 1}
	var worth := {1: 1, 2: 3, 3: 3, 4: 5, 5: 9}
	var material := {1: 0, -1: 0}
	for s in 64:
		var t := absi(pos.board[s])
		if t >= 1 and t <= 5:
			material[signi(pos.board[s])] += worth[t]
	# Row 0: pieces White has captured. Row 1: pieces Black has captured.
	for i in 2:
		var row: HBoxContainer = _taken[i]
		for c in row.get_children():
			row.remove_child(c)
			c.queue_free()
		var by := 1 if i == 0 else -1
		var who := UIKit.label(row, ("White" if by > 0 else "Black") if _duel() else ("You" if by == human else "Them"), 14, Color(0.7, 0.58, 0.58), false)
		who.autowrap_mode = TextServer.AUTOWRAP_OFF
		who.custom_minimum_size.x = 52
		for t in [5, 4, 3, 2, 1]:
			var left := 0
			for s in 64:
				if pos.board[s] == -by * t:
					left += 1
			for n in maxi(0, start[t] - left):
				var icon := TextureRect.new()
				icon.texture = load("res://assets/ui/%s%d.svg" % ["b" if by > 0 else "w", t])
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.custom_minimum_size = Vector2(19, 24)
				row.add_child(icon)
		var lead: int = material[by] - material[-by]
		if lead > 0:
			var plus := UIKit.label(row, " +%d" % lead, 16, Color(0.55, 0.95, 0.55), false)
			plus.autowrap_mode = TextServer.AUTOWRAP_OFF


func _refresh() -> void:
	_show_taken()
	var text := ""
	for i in history.size():
		var h: Dictionary = history[i]
		if i % 2 == 0:
			text += "\n%d.  " % (i / 2 + 1)
		text += h.san + ("" if h.grade == "" or not Settings.value("show_grades") else " [color=#%s]%s[/color]" % [_grade_color(h.grade).to_html(false), _symbol(h.grade)]) + "     "
	_moves.text = text.strip_edges()
	_undo.disabled = over or busy or undos <= 0 or history.size() - _takeback() < maxi(0, undo_floor)
	_undo.text = "Undo" if undos > 100 or undos <= 0 else "Undo (%d)" % undos
	_hint.disabled = over or busy


func _grade_color(g: String) -> Color:
	return {"Brilliant": Color(0.2, 0.95, 0.95), "Best": Color(0.4, 0.95, 0.4), "Excellent": Color(0.6, 0.9, 0.4),
		"Good": Color(0.75, 0.85, 0.65), "Inaccuracy": Color(1, 0.85, 0.25), "Mistake": Color(1, 0.55, 0.15), "Blunder": Color(1, 0.18, 0.18)}[g]


func _symbol(g: String) -> String:
	return {"Brilliant": "!!", "Best": "★", "Excellent": "!", "Good": "✓", "Inaccuracy": "?!", "Mistake": "?", "Blunder": "??"}[g]


# ---- turn flow --------------------------------------------------------------

## Returns "" while the game continues.
func outcome() -> String:
	if pos.legal_moves().is_empty():
		return "checkmate" if pos.in_check() else "stalemate"
	if pos.halfmove >= 100:
		return "fifty-move rule"
	if keys.count(pos.key()) >= 3:
		return "threefold repetition"
	if pos.insufficient_material():
		return "insufficient material"
	return ""


func _next_turn() -> void:
	if _duel():
		human = pos.turn
		board.flipped = Settings.value("duel_flip") and human < 0
	# Cheat mode switched on during an all-queen phase: it ends at your turn.
	if _cheats_on() and ascended > 0 and pos.turn == human:
		ascended = 0
		pos.descend(-human, originals)
		originals.clear()
		board.sync(pos)
	var o := outcome()
	if o != "":
		_end_game(0 if o != "checkmate" else (-1 if pos.turn == human else 1), o)
		return
	if pos.turn == human:
		busy = false
		board.interactive = true
		var whose := ("White to move" if human > 0 else "Black to move") if _duel() else "Your move"
		_status.text = whose + ("  —  CHECK!" if pos.in_check() else "")
		_refresh()
	else:
		busy = true
		board.interactive = false
		_status.text = "%s is thinking…" % Opponents.DATA[opp].name
		_refresh()
		_think()


func _think() -> void:
	var p := Opponents.ai_params(opp, cfg.difficulty)
	var copy := pos.copy()
	var seen := {}
	for k in keys:
		seen[k] = true
	_run(func():
		return _ai.choose(copy, p.depth, p.time, p.noise, p.aggression, seen, p.advance, p.pawns), _on_ai_move)


## Runs a search on a worker thread and hands the result back on the main thread.
func _run(work: Callable, done: Callable) -> void:
	_stop_thread()
	_ai = ChessAI.new()
	_generation += 1
	var gen := _generation
	_thread = Thread.new()
	_thread.start(func():
		var r = work.call()
		_deliver.call_deferred(gen, done, r))


func _deliver(gen: int, done: Callable, r) -> void:
	if gen != _generation or not is_inside_tree():
		return
	_thread.wait_to_finish()
	_thread = null
	done.call(r)


func _stop_thread() -> void:
	_generation += 1
	if _thread:
		_ai.cancel = true
		_thread.wait_to_finish()
		_thread = null


func _exit_tree() -> void:
	_stop_thread()
	board.interactive = false
	board.clear_marks()
	if board.square_clicked.is_connected(_on_square):
		board.square_clicked.disconnect(_on_square)
	if is_instance_valid(encounter):
		encounter.queue_free()
		board.visible = true


func _on_square(sq: int) -> void:
	if busy or over or pos.turn != human or _dialog:
		return
	if cheat_tool == "zap":
		zap(sq)
		return
	if cheat_tool == "bomb":
		bomb(sq)
		return
	if cheat_tool == "steal":
		steal(sq)
		return
	if cheat_tool == "crown":
		crown(sq)
		return
	if cheat_tool == "clone":
		clone(sq)
		return
	if cheat_tool == "swap":
		if pos.board[sq] * human > 0 and absi(pos.board[sq]) != ChessPosition.KING:
			swap_from = sq
			board.clear_marks()
			board.mark(sq, Color(1, 0.9, 0.2, 0.45))
		elif swap_from >= 0:
			swap(swap_from, sq)
		return
	if cheat_tool == "illegal" and selected >= 0 and pos.board[sq] * human <= 0:
		illegal_move(selected, sq)
		return
	if selected >= 0:
		var options := pos.legal_moves().filter(func(m): return ChessPosition.m_from(m) == selected and ChessPosition.m_to(m) == sq)
		if options.size() > 1:
			_promotion_dialog(options)
			return
		if options.size() == 1:
			play(options[0])
			return
	board.clear_marks()
	selected = -1
	if pos.board[sq] * human > 0:
		selected = sq
		Audio.play("click", 1.3, -8)
		board.mark(sq, Color(1, 0.9, 0.2, 0.45))
		for m in (pos.legal_moves() if Settings.value("show_moves") else []):
			if ChessPosition.m_from(m) == sq:
				var to := ChessPosition.m_to(m)
				if pos.board[to] != 0:
					board.mark(to, Color(1, 0.1, 0.1, 0.55))
				else:
					board.mark(to, Color(0.05, 0.05, 0.05, 0.5), true)


func _promotion_dialog(options: Array) -> void:
	_dialog = UIKit.full_center(self)
	var v := UIKit.vbox(UIKit.panel(_dialog))
	UIKit.title(v, "Promote to", 30)
	var names := {5: "Queen", 4: "Rook", 3: "Bishop", 2: "Knight"}
	for m in options:
		UIKit.button(v, names[ChessPosition.m_promo(m)], func():
			_close_dialog()
			play(m))


func _close_dialog() -> void:
	if _dialog:
		_dialog.queue_free()
		_dialog = null


## Applies a legal move: notation, animation, then the real state.
func _apply(m: int) -> Dictionary:
	var info := {"victim": absi(pos.board[ChessPosition.m_to(m)]), "san": pos.san(m)}
	busy = true
	board.interactive = false
	selected = -1
	_refresh()
	await board.animate(pos, m)
	if not is_inside_tree():
		return info
	if not originals.is_empty():
		var from := ChessPosition.m_from(m)
		var to := ChessPosition.m_to(m)
		if pos.turn == -human and originals.has(from):
			originals[to] = originals[from]
			originals.erase(from)
		else:
			originals.erase(to)
	pos.make(m)
	keys.append(pos.key())
	history.append({"san": pending_san + info.san, "move": m, "grade": ""})
	if pending_san != "":
		pending_san = ""
		undo_floor = history.size()
	board.sync(pos)
	if pos.in_check():
		Audio.play("check")
		fx.glitch(0.4)
	_refresh()
	return info


func play(m: int) -> void:
	if busy or over or m not in pos.legal_moves():
		return
	_grade.text = ""
	if cfg.mode == "puzzle":
		_play_puzzle(m)
		return
	if double_armed and await _first_of_two(m):
		return
	var before := pos.copy()
	var info: Dictionary = await _apply(m)
	if not is_inside_tree():
		return
	since_encounter += 1
	var broke := false
	if charge > 0:
		if pos.in_check():
			broke = true
			charge = -1
			_announce("CHARGE BROKEN!")
			Audio.play("brilliant")
			fx.glitch(0.6)
		else:
			charge -= 1
			_announce("" if charge == 0 else "ASCENSION CHARGING — give check NOW to break it")
	_status.text = "Analysing your move…"
	var depth := 3
	if ascended > 0:
		depth = 2
	_run(func(): return MoveEvaluator.analyse(before, m, _ai, depth), _on_analysis.bind(info, before, broke))


func _on_analysis(a: Dictionary, info: Dictionary, before: ChessPosition, broke: bool = false) -> void:
	var g: String = a.grade
	history.back().grade = g
	grades[g] = grades.get(g, 0) + 1
	_grade.text = "%s  %s" % [g, _symbol(g)]
	if _duel():
		_grade.text = ("White: " if before.turn > 0 else "Black: ") + _grade.text
	_grade.add_theme_color_override("font_color", _grade_color(g))
	if cfg.mode == "training" and a.loss > 25:
		_grade.text += "\nBetter was " + before.san(a.best_move)
	if g == "Brilliant":
		if not cheated and cfg.mode not in ["training", "duel"]:
			Save.unlock("brilliant")
		Audio.play("brilliant")
	elif g == "Blunder":
		Audio.play("blunder")
	var mate := outcome() == "checkmate"
	if not mate and not _duel():
		if info.victim == ChessPosition.QUEEN:
			_react("drama", "queen")
			fx.glitch(1.0)
		elif a.hanging >= 200:
			_react("threat", "hang")
			fx.flash(0.25)
		elif pos.in_check():
			_react("check", "check")
		elif g in ["Brilliant", "Best", "Excellent", "Good"]:
			_react("impressed", "good")
		else:
			_react("laugh" if opp != "executioner" else "angry", "bad")
		if _character.mood != "impressed":
			_grunt(-6)
	if broke:
		_react("drama", "ascend_break")
	_refresh()
	if outcome() == "" and cfg.mode not in ["training", "duel"] and not broke and not _cheats_on():
		var reason := ""
		if Story.is_boss(cfg):
			if history.size() >= 11 and encounters_run == 0:
				reason = "boss"
			elif since_encounter >= BOSS_ENCOUNTER_COOLDOWN and (pos.in_check() or info.victim == ChessPosition.QUEEN):
				reason = "boss"
		elif g == "Blunder" and since_encounter >= HUMAN_ENCOUNTER_COOLDOWN and blunder_encounters < BLUNDER_ENCOUNTERS and randf() < blunder_chance:
			reason = "blunder"
			blunder_encounters += 1
		if reason != "" and charge < 0:
			await _encounter()
			if over or not is_inside_tree():
				return
	_next_turn()


func _on_ai_move(r: Dictionary) -> void:
	var move: int = r.move
	var cheat := ""
	if opp == "gambit" and not _cheats_on() and cfg.mode not in ["training", "puzzle"] and cheats_left > 0 and history.size() >= cheat_after:
		var roll := randf()
		if roll < illegal_chance:
			var illegal := _illegal_move()
			if illegal >= 0:
				move = illegal
				cheat = "illegal"
		elif roll < illegal_chance + double_chance:
			cheat = "double"
	var info: Dictionary = await _apply(move)
	if not is_inside_tree():
		return
	_banner.text = ""
	if cheat == "illegal":
		history.back().san += " (illegal!)"
		_caught("ILLEGAL MOVE!  He does not care.", "“Rules? It's MY stream.”")
	elif cheat == "double" and not pos.in_check():
		await _second_move()
		if not is_inside_tree():
			return
	if info.victim == ChessPosition.QUEEN:
		_react("win", "hang")
	elif pos.in_check():
		_react("angry", "check")
	# Losing the queen triggers one encounter per match.
	if info.victim == ChessPosition.QUEEN and not _cheats_on() and not queen_triggered and outcome() == "" and cfg.mode not in ["training", "puzzle"]:
		queen_triggered = true
		await _encounter()
		if over or not is_inside_tree():
			return
	if opp == "gambit" and not _cheats_on() and cfg.mode not in ["training", "puzzle"] and history.size() >= 10 and outcome() == "" and randf() < delete_chance:
		_delete_board()
		return
	if Story.is_boss(cfg) and not _cheats_on():
		await _boss_turn_end()
		if not is_inside_tree():
			return
	_next_turn()


# ---- Mr. Gambit cheats ------------------------------------------------------

func _caught(banner: String, line: String) -> void:
	cheats_left -= 1
	_say(line)
	_announce(banner)
	_character.set_mood("laugh")
	fx.glitch(1.0)
	_grunt()
	_refresh()


## A move the rules forbid. It never touches a king or queen, never leaves his
## own king in check and never ends the game on the spot. -1 if none exists.
func _illegal_move() -> int:
	var legal := pos.legal_moves()
	var us := pos.turn
	var captures: Array = []
	var quiet: Array = []
	for from in 64:
		var t := pos.board[from] * us
		if t < ChessPosition.KNIGHT or t > ChessPosition.QUEEN:
			continue
		for to in 64:
			var target := -pos.board[to] * us
			var m: int = from | (to << 6)
			if target < 0 or target > ChessPosition.BISHOP or m in legal:
				continue
			pos.make(m)
			var fine := not pos.attacked(pos.kings[0 if us == 1 else 1], -us) and not pos.legal_moves().is_empty()
			pos.unmake()
			if fine:
				(captures if target > 0 else quiet).append(m)
	var pool := captures if not captures.is_empty() and randf() < 0.6 else quiet
	return -1 if pool.is_empty() else pool[randi() % pool.size()]


## He simply goes again: a quiet move that cannot mate or stalemate you.
func _second_move() -> void:
	pos.turn = -pos.turn
	pos.ep = -1
	var ai := ChessAI.new()
	ai.pos = pos
	var best := -1
	var best_score := -ChessAI.INF
	for m in pos.legal_moves():
		# A different piece, so two moves really are two pieces' worth.
		if pos.board[ChessPosition.m_to(m)] != 0 or ChessPosition.m_from(m) == ChessPosition.m_to(history.back().move):
			continue
		pos.make(m)
		var playable := not pos.legal_moves().is_empty()
		pos.unmake()
		if not playable:
			continue
		var score := ai.score_move(m, 1) + randi_range(0, 40)
		if score > best_score:
			best_score = score
			best = m
	if best < 0:
		pos.turn = -pos.turn
		return
	var san := pos.san(best)
	_caught("HE MOVES AGAIN!", "“And ANOTHER one!”")
	await get_tree().create_timer(0.6).timeout
	if not is_inside_tree():
		return
	await board.animate(pos, best)
	if not is_inside_tree():
		return
	pos.make(best)
	keys.append(pos.key())
	history.back().san += " + " + san
	undo_floor = history.size()
	board.sync(pos)
	if pos.in_check():
		Audio.play("check")
	_refresh()


# ---- signature ability: all-queen transformation ---------------------------

## Runs after each boss move, when it is about to be the player's turn.
func _boss_turn_end() -> void:
	if outcome() != "":
		return
	if ascended > 0:
		ascended -= 1
		if ascended == 0:
			pos.descend(-human, originals)
			originals.clear()
			keys = [pos.key()]
			board.sync(pos)
			Audio.play("glitch")
			_announce("The crowns crumble. His army returns to normal.")
		else:
			_banner.text = "ALL QUEENS — survive %d more of his moves" % ascended
	elif charge == 0:
		await transform_boss()
	elif charge < 0 and not ascend_used and history.size() >= ASCEND_AT_PLY:
		charge = ASCEND_WARNING
		ascend_used = true
		_react("threat", "ascend")
		_announce("ASCENSION CHARGING — check the boss within %d moves to break it" % charge)
		Audio.play("charge", 0.6)
		fx.glitch(1.0)
		fx.flash(0.3)
		board.shake = 0.3


func transform_boss() -> void:
	# Never hand out an instant checkmate or stalemate: wait a move instead.
	var trial := pos.copy()
	trial.ascend(-human)
	if trial.legal_moves().is_empty():
		return
	busy = true
	charge = -1
	_refresh()
	_announce("ASCENSION!")
	Audio.silence()
	fx.blackout(1.0)
	Audio.play("charge", 0.5)
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree():
		return
	originals = pos.ascend(-human)
	ascended = ASCEND_TURNS
	keys = [pos.key()]
	board.sync(pos)
	for sq in originals:
		board.burst(BoardView.square_pos(sq), Color(1, 0.05, 0.02), 24)
	board.shake = 0.6
	fx.flash(0.7)
	fx.glitch(1.0)
	Audio.play("jumpscare", 0.7, -6)
	Audio.music("music_laser")
	_react("win", "ascend")
	_announce("ALL QUEENS — survive %d of his moves" % ascended)
	await get_tree().create_timer(0.6).timeout


func _encounter() -> void:
	busy = true
	board.interactive = false
	encounters_run += 1
	since_encounter = 0
	_status.text = "Something is coming…"
	_refresh()
	_react("threat", "laser")
	_grunt()
	for i in 3: # warning pulses
		_banner.text = "⚠  LASER ATTACK INCOMING  ⚠" if i % 2 == 0 else "⚠  GET READY  ⚠"
		if i == 0:
			Audio.speak("Laser attack incoming", "", false)
		Audio.play("charge", 1.0 + i * 0.25, -4)
		fx.flash(0.35)
		board.shake = 0.15
		await get_tree().create_timer(0.55).timeout
		if not is_inside_tree():
			return
	_banner.text = ""
	fx.blackout(1.0)
	fx.glitch(1.0)
	Audio.silence()
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree():
		return
	visible = false
	board.visible = false
	encounter = LaserEncounter.new(opp, fx)
	encounter.position = Vector3(60, 0, 0)
	get_parent().add_child(encounter)
	var survived: bool = await encounter.finished
	if not is_inside_tree():
		return
	encounter.queue_free()
	encounter = null
	visible = true
	board.visible = true
	board.camera.current = true
	fx.blackout(0.8)
	Audio.music("music_game")
	if survived:
		_react("angry", "laser_miss")
		_status.text = "You escaped the lasers."
	elif Story.is_boss(cfg) or cfg.mode == "survival":
		_react("win", "laser_hit")
		_end_game(-1, "struck down by the lasers")
	else:
		undos = 0
		_react("win", "win")
		_say("Struck! Your undo is gone for this match.")


## Rare tantrum: the board is wiped and the game counts for nobody.
func _delete_board() -> void:
	over = true
	busy = true
	deleted = true
	result = 0
	board.interactive = false
	_close_dialog()
	_refresh()
	_character.set_mood("drama", 99)
	_say("“That's it. I'm DELETING the board!”")
	_status.text = "Board deleted"
	Audio.silence()
	_grunt()
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree():
		return
	board.delete_board()
	fx.glitch(1.0)
	fx.flash(0.6)
	Audio.play("jumpscare", 0.6, -6)
	await get_tree().create_timer(1.6).timeout
	if is_inside_tree():
		_show_results("the board was deleted, so nobody wins")


# ---- cheat mode: the player gets the abilities ------------------------------

func _cheats_on() -> bool:
	return Settings.value("cheats") and cfg.mode not in ["puzzle", "duel"]


func _grunt(db: float = 0.0) -> void:
	if not Settings.value("voices") and not _duel():
		Audio.voice(opp, db)


func toggle_cheats() -> void:
	Settings.set_value("cheats", not Settings.value("cheats"))


func _cheats_changed() -> void:
	_grade.visible = Settings.value("show_grades")
	_refresh()
	if _cheat_button:
		_cheat_button.text = "Turn cheats OFF" if _cheats_on() else "Cheats"
	if not _cheats_on():
		cheat_tool = ""
		double_armed = false
		if _cheat_bar:
			_cheat_bar.queue_free()
			_cheat_bar = null
			board.aside = 1.55
		return
	cheated = true
	charge = -1
	_banner.text = ""
	if _cheat_bar:
		return
	board.aside = 1.2
	_cheat_bar = UIKit.panel(self)
	_cheat_bar.position = Vector2(6, 176)
	var tight: StyleBoxFlat = UIKit.theme().get_stylebox("panel", "PanelContainer")
	tight.set_content_margin_all(6)
	_cheat_bar.add_theme_stylebox_override("panel", tight)
	var v := UIKit.vbox(_cheat_bar, 4)
	var head := UIKit.title(v, "CHEATS", 20)
	head.add_theme_constant_override("outline_size", 8)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	v.add_child(grid)
	var actions := {
		"illegal": func(): _pick_tool("illegal"), "twice": arm_double, "queens": all_queens,
		"zap": func(): _pick_tool("zap"), "laser_all": laser_all, "bomb": func(): _pick_tool("bomb"),
		"steal": func(): _pick_tool("steal"), "raise": raise_dead, "curse": pawn_curse,
		"crown": func(): _pick_tool("crown"), "clone": func(): _pick_tool("clone"),
		"meteor": meteor_storm, "quake": earthquake, "shove": shove_back, "knights": knight_rise,
		"swap": func(): _pick_tool("swap"), "wall": great_wall, "delete": delete_by_player,
	}
	_power_buttons.clear()
	for power in POWERS:
		var b := UIKit.button(grid, power[1], actions[power[0]], 93)
		b.custom_minimum_size = Vector2(93, 60)
		b.tooltip_text = power[2]
		b.icon = load("res://assets/ui/%s.svg" % power[0])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = true
		b.clip_text = true
		b.add_theme_font_override("font", ThemeDB.fallback_font)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_constant_override("h_separation", 0)
		for state in ["normal", "hover", "pressed", "disabled"]:
			var box := UIKit.raised(state)
			box.content_margin_left = 3
			box.content_margin_right = 3
			box.content_margin_top = 2 + (5 if state == "pressed" else 0)
			box.content_margin_bottom = 12 - (5 if state == "pressed" else 0)
			b.add_theme_stylebox_override(state, box)
		_power_buttons[power[0]] = b


func _ready_to_cheat() -> bool:
	return _cheats_on() and not busy and not over and pos.turn == human and not _dialog


func _pick_tool(tool: String) -> void:
	if not _ready_to_cheat():
		return
	cheat_tool = "" if cheat_tool == tool else tool
	board.clear_marks()
	selected = -1
	_status.text = {"": "Your move", "illegal": "Click your piece, then ANY square", "zap": "Click an enemy piece to laser it",
		"bomb": "Click any square: enemies there and around it explode", "steal": "Click an enemy piece to take it over",
		"crown": "Click your piece to make it a queen", "clone": "Click your piece to copy it",
		"swap": "Click your piece, then an enemy piece"}[cheat_tool]
	swap_from = -1
	_light_tool()


## The power waiting for a click stays lit.
func _light_tool() -> void:
	for id in _power_buttons:
		if is_instance_valid(_power_buttons[id]):
			_power_buttons[id].self_modulate = Color(2.2, 1.7, 0.7) if id == cheat_tool else Color.WHITE


## The opponent objects, out loud.
func _protest() -> void:
	cheated = true
	cheat_tool = ""
	swap_from = -1
	_light_tool()
	_character.set_mood("drama")
	_say("“%s”" % Opponents.DATA[opp].lines.cheating, "cheating")
	fx.glitch(0.5)


func arm_double() -> void:
	if not _ready_to_cheat() or double_armed:
		return
	double_armed = true
	cheat_tool = ""
	_status.text = "Make your first move. You get another."


## Plays the first of two moves. False if it gives check, because a second
## move would then capture the king: it counts as an ordinary move instead.
func _first_of_two(m: int) -> bool:
	pos.make(m)
	var keep_turn := not pos.in_check()
	if keep_turn:
		pos.turn = -pos.turn
		pos.ep = -1
		keep_turn = not pos.legal_moves().is_empty()
		pos.turn = -pos.turn
	pos.unmake()
	if not keep_turn:
		return false
	double_armed = false
	var san := pos.san(m)
	busy = true
	board.interactive = false
	selected = -1
	await board.animate(pos, m)
	if not is_inside_tree():
		return true
	pos.make(m)
	pos.turn = -pos.turn
	pos.ep = -1
	pos._stack.clear()
	undo_floor = history.size() + 1
	pending_san = san + " + "
	board.sync(pos)
	_protest()
	_next_turn()
	return true


## Any of your pieces to any square without your own piece or their king.
func illegal_move(from: int, to: int) -> void:
	if not _ready_to_cheat() or pos.board[from] * human <= 0 or pos.board[to] * human > 0 or absi(pos.board[to]) == ChessPosition.KING:
		return
	var m: int = from | (to << 6)
	if absi(pos.board[from]) == ChessPosition.PAWN:
		var rank := to / 8 if human > 0 else 7 - to / 8
		if rank == 0:
			_status.text = "A pawn cannot stand there."
			return
		if rank == 7:
			m |= ChessPosition.QUEEN << 12
	pos.make(m)
	var safe := not pos.attacked(pos.kings[0 if human == 1 else 1], -human)
	pos.unmake()
	if not safe:
		_status.text = "That would leave your own king in check."
		return
	board.clear_marks()
	await _apply(m)
	if not is_inside_tree():
		return
	history.back().san += " (cheat)"
	pos._stack.clear()
	undo_floor = history.size()
	_protest()
	_next_turn()


## After changing the pieces by magic: if their king is now attacked it has to
## be their turn, and that is only allowed when your own king is safe.
func _magic(change: Callable) -> bool:
	var trial := pos.copy()
	change.call(trial)
	var checks := trial.attacked(trial.kings[0 if human < 0 else 1], human)
	if checks and trial.attacked(trial.kings[0 if human > 0 else 1], -human):
		_status.text = "Not while you are both exposed. Get out of check first."
		return false
	change.call(pos)
	pos._stack.clear()
	pos.ep = -1 # a removed pawn must not be capturable en passant
	if checks:
		pos.turn = -human
		pos.ep = -1
	undo_floor = history.size()
	keys = [pos.key()]
	board.sync(pos)
	return true


func all_queens() -> void:
	if not _ready_to_cheat():
		return
	if _magic(func(p: ChessPosition): p.ascend(human)):
		board.shake = 0.5
		fx.flash(0.4)
		Audio.play("charge", 0.6)
		_protest()
		_next_turn()


func zap(sq: int) -> void:
	if not _ready_to_cheat() or pos.board[sq] * human >= 0 or absi(pos.board[sq]) == ChessPosition.KING:
		return
	var at := BoardView.square_pos(sq)
	if _magic(func(p: ChessPosition): p.board[sq] = 0):
		board.hunter = human
		board.eye_beams(at)
		board.hunter = -human
		board.burst(at, Color(1, 0.3, 0.05))
		board.blood(at)
		board.shake = 0.3
		_protest()
		_next_turn()


## Every enemy piece except the king, all at once.
func laser_all() -> void:
	if not _ready_to_cheat():
		return
	var targets: Array = range(64).filter(func(s): return pos.board[s] * human < 0 and absi(pos.board[s]) != ChessPosition.KING)
	if targets.is_empty():
		_status.text = "Nothing left to laser."
		return
	if _magic(func(p: ChessPosition):
			for s in targets:
				p.board[s] = 0):
		board.hunter = human
		for s in targets:
			var at := BoardView.square_pos(s)
			board.eye_beams(at)
			board.burst(at, Color(1, 0.3, 0.05), 24)
			board.blood(at)
		board.hunter = -human
		board.shake = 0.7
		fx.flash(0.6)
		Audio.play("hit")
		_protest()
		_next_turn()


## Every enemy (not the king) on a square and the eight around it.
func bomb(sq: int) -> void:
	if not _ready_to_cheat():
		return
	var targets: Array = range(64).filter(func(s): return pos.board[s] * human < 0 and absi(pos.board[s]) != ChessPosition.KING and absi(s % 8 - sq % 8) <= 1 and absi(s / 8 - sq / 8) <= 1)
	if targets.is_empty():
		_status.text = "No enemies there to blow up."
		return
	if _magic(func(p: ChessPosition):
			for s in targets:
				p.board[s] = 0):
		board.burst(BoardView.square_pos(sq), Color(1, 0.6, 0.05), 200)
		for s in targets:
			board.burst(BoardView.square_pos(s), Color(1, 0.3, 0.05))
			board.blood(BoardView.square_pos(s))
		board.shake = 0.8
		fx.flash(0.7)
		Audio.play("hit", 0.6)
		_protest()
		_next_turn()


## An enemy piece changes sides.
func steal(sq: int) -> void:
	if not _ready_to_cheat() or pos.board[sq] * human >= 0 or absi(pos.board[sq]) == ChessPosition.KING:
		return
	if _magic(func(p: ChessPosition):
			var t := absi(p.board[sq])
			# A pawn cannot stand on the row where it would promote.
			if t == ChessPosition.PAWN and sq / 8 == (7 if human > 0 else 0):
				t = ChessPosition.QUEEN
			p.board[sq] = t * human):
		board.burst(BoardView.square_pos(sq), Color(0.6, 0.1, 1.0), 80)
		fx.glitch(0.8)
		Audio.play("glitch")
		_protest()
		_next_turn()


## Your captured pieces return to their starting squares, where those are empty.
func raise_dead() -> void:
	if not _ready_to_cheat():
		return
	var start := ChessPosition.new().board
	var missing := {}
	for s in 64:
		if start[s] * human > 0:
			missing[start[s]] = missing.get(start[s], 0) + 1
		if pos.board[s] * human > 0:
			missing[pos.board[s]] = missing.get(pos.board[s], 0) - 1
	var back := {} # square -> piece
	for s in 64:
		var piece: int = start[s]
		if piece * human > 0 and absi(piece) != ChessPosition.KING and pos.board[s] == 0 and missing.get(piece, 0) > 0:
			back[s] = piece
			missing[piece] -= 1
	if back.is_empty():
		_status.text = "Nobody can rise: none lost, or their squares are taken."
		return
	if _magic(func(p: ChessPosition):
			for s in back:
				p.board[s] = back[s]):
		for s in back:
			board.burst(BoardView.square_pos(s), Color(0.3, 1.0, 0.4), 40)
		fx.flash(0.3)
		Audio.play("charge", 0.5)
		_protest()
		_next_turn()


## Every enemy piece except the king shrinks into a pawn.
func pawn_curse() -> void:
	if not _ready_to_cheat():
		return
	# A pawn cannot stand on its own promotion row, so pieces there are spared.
	var spared := 7 if human < 0 else 0
	var targets: Array = range(64).filter(func(s): return pos.board[s] * human < 0 and s / 8 != spared and absi(pos.board[s]) not in [ChessPosition.PAWN, ChessPosition.KING])
	if targets.is_empty():
		_status.text = "Nothing left to curse."
		return
	if _magic(func(p: ChessPosition):
			for s in targets:
				p.board[s] = -ChessPosition.PAWN * human):
		for s in targets:
			board.burst(BoardView.square_pos(s), Color(0.6, 0.1, 1.0), 40)
		board.shake = 0.4
		fx.glitch(1.0)
		Audio.play("glitch", 0.7)
		_protest()
		_next_turn()


## One of your pieces becomes a queen.
func crown(sq: int) -> void:
	if not _ready_to_cheat() or pos.board[sq] * human <= 0 or absi(pos.board[sq]) >= ChessPosition.QUEEN:
		return
	if _magic(func(p: ChessPosition): p.board[sq] = ChessPosition.QUEEN * human):
		board.burst(BoardView.square_pos(sq), Color(1, 0.85, 0.2), 90)
		fx.flash(0.3)
		Audio.play("brilliant")
		_protest()
		_next_turn()


## A copy of your piece appears on an empty square next to it, ahead if possible.
func clone(sq: int) -> void:
	if not _ready_to_cheat() or pos.board[sq] * human <= 0 or absi(pos.board[sq]) == ChessPosition.KING:
		return
	var piece := pos.board[sq]
	for step in [Vector2i(0, 1), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1)]:
		var file: int = sq % 8 + step.x
		var rank: int = sq / 8 + step.y * human
		if file < 0 or file > 7 or rank < 0 or rank > 7 or pos.board[rank * 8 + file] != 0:
			continue
		if absi(piece) == ChessPosition.PAWN and rank == (7 if human > 0 else 0):
			continue
		var to := rank * 8 + file
		if _magic(func(p: ChessPosition): p.board[to] = piece):
			board.burst(BoardView.square_pos(to), Color(0.2, 0.8, 1.0), 70)
			fx.glitch(0.6)
			Audio.play("glitch")
			_protest()
			_next_turn()
		return
	_status.text = "No room next to it."


func _enemy_squares() -> Array:
	return range(64).filter(func(s): return pos.board[s] * human < 0 and absi(pos.board[s]) != ChessPosition.KING)


## Rocks fall on four enemy pieces picked at random.
func meteor_storm() -> void:
	if not _ready_to_cheat():
		return
	var targets := _enemy_squares()
	targets.shuffle()
	targets = targets.slice(0, 4)
	if targets.is_empty():
		_status.text = "Nothing left to hit."
		return
	if _magic(func(p: ChessPosition):
			for s in targets:
				p.board[s] = 0):
		for s in targets:
			var at := BoardView.square_pos(s)
			board.meteor(at)
		board.shake = 0.8
		fx.flash(0.5)
		Audio.play("hit", 0.5)
		_protest()
		_next_turn()


## Every enemy piece except the king is thrown to a random square.
func earthquake() -> void:
	if not _ready_to_cheat():
		return
	var from := _enemy_squares()
	if from.is_empty():
		_status.text = "Nothing left to shake."
		return
	var their_end := 7 if human < 0 else 0 # where their pawns would promote
	for attempt in 40:
		var after := pos.copy()
		var pieces: Array = from.map(func(s): return pos.board[s])
		for s in from:
			after.board[s] = 0
		var free: Array = range(64).filter(func(s): return after.board[s] == 0)
		free.shuffle()
		for piece in pieces:
			for s in free:
				if absi(piece) != ChessPosition.PAWN or (s / 8 != their_end):
					after.board[s] = piece
					free.erase(s)
					break
		# Never shake your own king into check or leave you without a move.
		if after.attacked(after.kings[0 if human > 0 else 1], -human) or after.legal_moves().is_empty():
			continue
		var layout := after.board.duplicate()
		if _magic(func(p: ChessPosition):
				for s in 64:
					p.board[s] = layout[s]):
			board.shake = 1.0
			fx.glitch(1.0)
			Audio.play("hit", 0.4)
			_protest()
			_next_turn()
		return
	_status.text = "The ground will not move that way."


## Every enemy piece except the king slides one row back towards home.
func shove_back() -> void:
	if not _ready_to_cheat():
		return
	var after := pos.copy()
	var order := _enemy_squares()
	if human > 0:
		order.reverse() # the rearmost moves first and makes room
	var landed: Array = []
	for s in order:
		var to: int = s + 8 * human
		if to >= 0 and to < 64 and after.board[to] == 0:
			after.board[to] = after.board[s]
			after.board[s] = 0
			landed.append(to)
	if landed.is_empty():
		_status.text = "They have nowhere to go."
		return
	var layout := after.board.duplicate()
	if _magic(func(p: ChessPosition):
			for s in 64:
				p.board[s] = layout[s]):
		for s in landed:
			board.burst(BoardView.square_pos(s), Color(0.8, 0.8, 0.85), 20)
		board.shake = 0.4
		Audio.play("castle", 0.6)
		_protest()
		_next_turn()


## Every pawn you have turns into a knight.
func knight_rise() -> void:
	if not _ready_to_cheat():
		return
	var mine: Array = range(64).filter(func(s): return pos.board[s] == ChessPosition.PAWN * human)
	if mine.is_empty():
		_status.text = "You have no pawns left."
		return
	if _magic(func(p: ChessPosition):
			for s in mine:
				p.board[s] = ChessPosition.KNIGHT * human):
		for s in mine:
			board.burst(BoardView.square_pos(s), Color(0.3, 1.0, 0.4), 40)
		fx.flash(0.3)
		Audio.play("charge", 0.8)
		_protest()
		_next_turn()


## Your piece and an enemy piece trade squares.
func swap(mine: int, theirs: int) -> void:
	if not _ready_to_cheat() or pos.board[mine] * human <= 0 or pos.board[theirs] * human >= 0:
		return
	if absi(pos.board[mine]) == ChessPosition.KING or absi(pos.board[theirs]) == ChessPosition.KING:
		return
	var a := pos.board[mine]
	var b := pos.board[theirs]
	var my_end := 7 if human > 0 else 0
	if absi(b) == ChessPosition.PAWN and mine / 8 == 7 - my_end:
		_status.text = "Their pawn cannot be sent to your back row."
		return
	if absi(a) == ChessPosition.PAWN and theirs / 8 == my_end:
		a = ChessPosition.QUEEN * human
	if _magic(func(p: ChessPosition):
			p.board[theirs] = a
			p.board[mine] = b):
		board.burst(BoardView.square_pos(mine), Color(1, 0.8, 0.2), 50)
		board.burst(BoardView.square_pos(theirs), Color(1, 0.8, 0.2), 50)
		fx.glitch(0.7)
		Audio.play("glitch", 1.3)
		_protest()
		_next_turn()


## Pawns fill every empty square on your third row.
func great_wall() -> void:
	if not _ready_to_cheat():
		return
	var rank := 2 if human > 0 else 5
	var gaps: Array = range(rank * 8, rank * 8 + 8).filter(func(s): return pos.board[s] == 0)
	if gaps.is_empty():
		_status.text = "Your third row is already full."
		return
	if _magic(func(p: ChessPosition):
			for s in gaps:
				p.board[s] = ChessPosition.PAWN * human):
		for s in gaps:
			board.burst(BoardView.square_pos(s), Color(0.8, 0.4, 0.3), 30)
		board.shake = 0.35
		Audio.play("castle", 0.5)
		_protest()
		_next_turn()


func delete_by_player() -> void:
	if not _ready_to_cheat():
		return
	_protest()
	over = true
	busy = true
	deleted = true
	result = 0
	board.interactive = false
	_refresh()
	_status.text = "Board deleted"
	board.delete_board()
	fx.glitch(1.0)
	await get_tree().create_timer(1.6).timeout
	if is_inside_tree():
		_show_results("you deleted the board")


# ---- horror mode: things happen while you think ------------------------------

func _process(delta: float) -> void:
	if not Settings.value("horror_mode") or over or is_instance_valid(encounter) or _dialog:
		return
	_scare_in -= delta
	if _scare_in <= 0:
		_scare_in = randf_range(8.0, 20.0)
		horror_event(randf())


func horror_event(roll: float) -> void:
	if roll < 0.35:
		Audio.play("heartbeat")
		fx.blackout(0.7)
	elif roll < 0.65:
		Audio.play("heartbeat", 1.3)
		fx.glitch(0.8)
		_character.set_mood("threat")
	elif roll < 0.85:
		fx.flash(0.3)
		Audio.speak(["behind you", "your move", "do not look away", "he sees you"][randi() % 4], "executioner", false)
	else:
		fx.jumpscare("watcher" if _duel() else opp)


# ---- puzzles ----------------------------------------------------------------

func _puzzle_left() -> int:
	return Puzzles.LIST[cfg.puzzle].mate - (history.size() + 1) / 2


func _play_puzzle(m: int) -> void:
	var correct := Puzzles.move_mates(pos, m, _puzzle_left())
	await _apply(m)
	if not is_inside_tree():
		return
	if not correct:
		_grade.text = "Not the way. Try again."
		_grade.add_theme_color_override("font_color", UIKit.RED)
		_character.set_mood("laugh")
		Audio.play("blunder")
		await get_tree().create_timer(1.1).timeout
		if is_inside_tree() and history.size() % 2 == 1:
			_pop()
			_next_turn()
		return
	_grade.text = "Correct"
	_grade.add_theme_color_override("font_color", _grade_color("Best"))
	if outcome() == "checkmate":
		_end_game(1, "checkmate")
		return
	var replies := pos.legal_moves()
	await get_tree().create_timer(0.4).timeout
	if not is_inside_tree():
		return
	await _apply(replies[randi() % replies.size()])
	if is_inside_tree():
		_next_turn()


func hint() -> void:
	if busy or over:
		return
	var copy := pos.copy()
	busy = true
	board.interactive = false
	_refresh()
	var work: Callable
	if cfg.mode == "puzzle":
		var n := _puzzle_left()
		work = func():
			for m in copy.legal_moves():
				if Puzzles.move_mates(copy, m, n):
					return {"move": m}
			return {"move": -1}
		_say(Puzzles.LIST[cfg.puzzle].hint)
	else:
		work = func(): return _ai.choose(copy, 3, 2000)
	_run(work, func(r):
		busy = false
		board.interactive = true
		board.clear_marks()
		selected = -1
		if r.move >= 0:
			board.mark(ChessPosition.m_from(r.move), Color(0.2, 0.7, 1, 0.6))
			board.mark(ChessPosition.m_to(r.move), Color(0.2, 0.7, 1, 0.6))
			_status.text = "Hint: " + pos.san(r.move)
		_refresh())


func _pop() -> void:
	pos.unmake()
	keys.pop_back()
	history.pop_back()
	board.sync(pos)


## Half-moves removed by one Undo: yours and the reply, or just one with two players.
func _takeback() -> int:
	return 1 if _duel() else 2


## Takes back to your previous turn.
func undo() -> void:
	if busy or over or undos <= 0 or pos.turn != human or history.size() - _takeback() < maxi(0, undo_floor):
		return
	undos -= 1
	took_back = true
	for i in _takeback():
		_pop()
	board.clear_marks()
	selected = -1
	_grade.text = ""
	_character.set_mood("laugh")
	if _duel():
		busy = false
	_next_turn()


# ---- pause and results ------------------------------------------------------

func _pause() -> void:
	if _dialog or over:
		return
	_dialog = UIKit.full_center(self)
	var v := UIKit.vbox(UIKit.panel(_dialog))
	UIKit.title(v, "Paused", 34)
	UIKit.button(v, "Resume", _close_dialog)
	UIKit.button(v, "Settings", func(): leave.emit("settings_overlay", cfg))
	UIKit.button(v, "Main Menu", func(): leave.emit("menu", cfg))


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and not over and not is_instance_valid(encounter):
		if _dialog:
			_close_dialog()
		else:
			_pause()


func _end_game(res: int, why: String) -> void:
	if over:
		return
	over = true
	busy = true
	result = res
	board.interactive = false
	_close_dialog()
	_refresh()
	_status.text = why.capitalize()
	_banner.text = ""
	Audio.silence()
	if _duel():
		if history.size() >= 2:
			Save.unlock("friends")
		if res != 0:
			result = -pos.turn # 1 White won, -1 Black won
			Audio.play("win")
		await get_tree().create_timer(1.8).timeout
		if is_inside_tree():
			_show_results(why)
		return
	if cfg.mode == "puzzle":
		if res > 0 and cfg.puzzle not in Save.stats.solved:
			Save.stats.solved.append(cfg.puzzle)
			Save.write()
		if range(Puzzles.LIST.size()).all(func(i): return i in Save.stats.solved):
			Save.unlock("puzzles")
	elif cfg.mode != "training" and not cheated and not _cheats_on():
		Save.record(res, opp, Opponents.score(opp, cfg.difficulty))
		if cfg.mode == "survival" and res > 0:
			Save.stats.best_survival = maxi(Save.stats.best_survival, cfg.stage + 1)
			Save.write()
		if res > 0:
			_award()
	if res > 0:
		_react("lose", "lose")
		Audio.play("win")
		for i in 6:
			board.burst(Vector3(randf_range(-3, 3), 0.5, randf_range(-3, 3)), Color(1, 0.8, 0.2), 50)
	elif res < 0:
		_react("win", "win")
		fx.blackout(1.0)
		await get_tree().create_timer(0.8).timeout # dramatic silence
		if not is_inside_tree():
			return
		fx.jumpscare(opp)
		Audio.play("lose")
		board.shake = 0.5
	await get_tree().create_timer(1.8).timeout
	if is_inside_tree():
		_show_results(why)


## Story progress and achievements for a won game that counts.
func _award() -> void:
	Save.unlock("first_win")
	if not took_back:
		Save.unlock("flawless")
	if Story.is_boss(cfg) and opp in ["nightmare", "executioner"]:
		Save.unlock(opp)
	if cfg.mode == "survival" and cfg.stage >= 2:
		Save.unlock("survival")
	if cfg.mode == "story":
		Save.stats.story = maxi(Save.stats.story, cfg.chapter + 1)
		Save.write()
		if cfg.chapter == Story.CHAPTERS.size() - 1:
			Save.unlock("story")


func _show_results(why: String) -> void:
	var holder := UIKit.full_center(self)
	holder.name = "Results"
	var v := UIKit.vbox(UIKit.panel(holder), 8)
	v.custom_minimum_size.x = 520
	var puzzle: bool = cfg.mode == "puzzle"
	if _duel():
		UIKit.title(v, "WHITE WINS" if result > 0 else ("BLACK WINS" if result < 0 else "DRAW"), 64)
		UIKit.label(v, why.capitalize(), 20)
		UIKit.label(v, "Moves %d" % ((history.size() + 1) / 2), 17)
		UIKit.button(v, "Play Again", func(): leave.emit("match", cfg), 520)
		UIKit.button(v, "Main Menu", func(): leave.emit("menu", cfg), 520)
		return
	UIKit.title(v, "BOARD DELETED" if deleted else ("VICTORY" if result > 0 else ("DEFEAT" if result < 0 else "DRAW")), 64)
	UIKit.label(v, why.capitalize(), 20)
	var pic := Character.portrait(opp, Vector2i(520, 250))
	v.add_child(pic)
	var c: Character = pic.get_meta("character")
	c.set_mood("lose" if result > 0 else ("win" if result < 0 else "idle"), 999)
	if not puzzle:
		UIKit.label(v, "“%s”" % Opponents.DATA[opp].lines["lose" if result > 0 else ("win" if result < 0 else "intro")], 19)
		var secs := (Time.get_ticks_msec() - _started) / 1000
		UIKit.label(v, "Moves %d   •   Time %d:%02d   •   Laser encounters %d" % [(history.size() + 1) / 2, secs / 60, secs % 60, encounters_run], 17)
		var parts: Array = []
		for g in MoveEvaluator.GRADES:
			if grades.has(g):
				parts.append("%s %d" % [g, grades[g]])
		UIKit.label(v, ",  ".join(parts), 16, Color(0.8, 0.7, 0.7))
		var s: Dictionary = Save.stats
		if cheated or _cheats_on():
			UIKit.label(v, "Cheat mode: this game was not saved.", 15, UIKit.RED)
		UIKit.label(v, "Career: %d W  /  %d L  /  %d D   •   %d played   •   %d of %d beaten" % [s.wins, s.losses, s.draws, s.played, s.beaten.filter(func(x): return x in Opponents.ORDER).size(), Opponents.ORDER.size()], 15, Color(0.7, 0.6, 0.6))
	var next := cfg.duplicate()
	if cfg.mode == "story" and result > 0:
		var last: bool = cfg.chapter == Story.CHAPTERS.size() - 1
		UIKit.button(v, "The Ending" if last else "Next Chapter",
			func(): leave.emit("ending" if last else "chapter", {"chapter": cfg.chapter + (0 if last else 1)}), 520)
	elif cfg.mode == "survival" and result >= 0:
		if result > 0:
			next.stage = cfg.stage + 1
			next.opponent = ["cat", "watcher", "grandmaster", "nightmare", "executioner"][next.stage % 5]
			next.difficulty = mini(2, cfg.difficulty + (1 if next.stage % 5 == 0 else 0))
		UIKit.button(v, "Next Opponent" if result > 0 else "Replay Stage", func(): leave.emit("match", next), 520)
	elif puzzle and cfg.puzzle + 1 < Puzzles.LIST.size() and result > 0:
		next.puzzle += 1
		UIKit.button(v, "Next Puzzle", func(): leave.emit("match", next), 520)
	else:
		if cfg.mode == "survival":
			next.stage = 0
			next.opponent = "cat"
			next.difficulty = cfg.get("base_difficulty", 1)
		UIKit.button(v, "Retry" if result < 0 else "Play Again", func(): leave.emit("match", next), 520)
	var row := UIKit.hbox(v)
	if cfg.mode == "story":
		UIKit.button(row, "Chapter List", func(): leave.emit("story", cfg), 255)
	else:
		UIKit.button(row, "Puzzle List" if puzzle else "Change Opponent", func(): leave.emit("puzzles" if puzzle else "opponents", cfg), 255)
	UIKit.button(row, "Main Menu", func(): leave.emit("menu", cfg), 255)
