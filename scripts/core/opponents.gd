class_name Opponents
extends RefCounted
## Opponent roster, read from config files.
## Built in: res://characters/<id>.json. Your own: a "characters" folder next to
## the .exe, or user://characters, holding <id>/character.json plus images.

const DIFFICULTY := ["Easy", "Normal", "Hard"]
const BUILT_IN := ["gambit", "pudding", "frostbite", "champion", "grandmaster", "nightmare", "watcher", "cat", "executioner"]
const ATTACKS := ["grid", "spiral", "gaze", "pounce", "guillotine"]
const EXPRESSIONS := ["idle", "blink", "happy", "laugh", "angry", "shock", "lose"]
const LINES := ["intro", "good", "bad", "hang", "queen", "check", "win", "lose",
	"laser", "laser_hit", "laser_miss", "ascend", "ascend_break", "cheating"]

static var DATA := {}
static var ORDER: Array = []
static var problems: Array = [] # shown on the opponent screen


static func _static_init() -> void:
	reload()


static func custom_folders() -> Array:
	return [OS.get_executable_path().get_base_dir().path_join("characters"), "user://characters"]


static func reload() -> void:
	DATA.clear()
	ORDER.clear()
	problems.clear()
	for id in BUILT_IN:
		_add(id, "res://characters/%s.json" % id, "")
	for folder in custom_folders():
		if not DirAccess.dir_exists_absolute(folder):
			continue
		var names := Array(DirAccess.get_directories_at(folder))
		names.sort()
		for id in names:
			var dir: String = folder.path_join(id)
			if DATA.has(id):
				problems.append("%s: that id is already used" % id)
			else:
				_add(id, dir.path_join("character.json"), dir)


static func _number(d: Dictionary, key: String, fallback: float, low: float, high: float) -> float:
	var v = d.get(key, fallback)
	return clampf(v, low, high) if v is float or v is int else fallback


static func _add(id: String, path: String, dir: String) -> void:
	var raw = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not raw is Dictionary:
		problems.append("%s: character.json is missing or not valid JSON" % id)
		return
	var images := {}
	if dir != "":
		for e in EXPRESSIONS:
			for ext in ["png", "webp"]:
				var file := dir.path_join("%s.%s" % [e, ext])
				if not images.has(e) and FileAccess.file_exists(file):
					var img := Image.load_from_file(file)
					if img and not img.is_empty():
						images[e] = ImageTexture.create_from_image(img)
					else:
						problems.append("%s: could not read %s.%s" % [id, e, ext])
		if not images.has("idle"):
			problems.append("%s: needs idle.png or idle.webp" % id)
			return
	var anim: Dictionary = raw.get("animation") if raw.get("animation") is Dictionary else {}
	var lines: Dictionary = raw.get("lines") if raw.get("lines") is Dictionary else {}
	var d := {
		"name": str(raw.get("name", id.capitalize())), "title": str(raw.get("title", "")), "bio": str(raw.get("bio", "")),
		"color": Color.from_string(str(raw.get("color", "")), Color(0.6, 0.1, 0.15)),
		"blood_color": Color.from_string(str(raw.get("blood_color", "")), Color("#8c0003")),
		"speech_pitch": _number(raw, "speech_pitch", 1.0, 0.1, 2.0), "speech_rate": _number(raw, "speech_rate", 1.0, 0.5, 2.0),
		"level": int(_number(raw, "level", 3, 1, 5)), "depth": int(_number(raw, "depth", 3, 1, 4)),
		"noise": int(_number(raw, "noise", 20, 0, 300)), "aggression": int(_number(raw, "aggression", 0, 0, 100)),
		"attack": str(raw.get("attack", "grid")),
		"advance": int(_number(raw, "advance", 0, -20, 20)), "pawns": int(_number(raw, "pawns", 0, 0, 40)),
		"bob_speed": _number(anim, "bob_speed", 1.6, 0, 10), "bob_height": _number(anim, "bob_height", 0.025, 0, 0.2),
		"shake": _number(anim, "shake", 1.0, 0, 3),
		"lines": {}, "images": images, "voice": null,
	}
	if d.attack not in ATTACKS:
		problems.append("%s: unknown attack '%s', using grid" % [id, d.attack])
		d.attack = "grid"
	for k in LINES:
		var fallback: String = {"laser": "hang", "laser_hit": "win", "laser_miss": "bad"}.get(k, k)
		d.lines[k] = str(lines.get(k, lines.get(fallback, "THAT'S CHEATING!" if k == "cheating" else "...")))
	if dir != "" and FileAccess.file_exists(dir.path_join("voice.ogg")):
		d.voice = AudioStreamOggVorbis.load_from_file(dir.path_join("voice.ogg"))
	DATA[id] = d
	ORDER.append(id)


## Search settings for an opponent at difficulty 0..2.
static func ai_params(id: String, difficulty: int) -> Dictionary:
	var d: Dictionary = DATA[id]
	var depth: int = maxi(1, d.depth + [-1, 0, 2][difficulty])
	var noise: int = [d.noise + 80, d.noise, d.noise / 3][difficulty]
	return {"depth": depth, "noise": noise, "aggression": d.aggression, "advance": d.advance, "pawns": d.pawns, "time": [800, 2200, 4500][difficulty]}


static func score(id: String, difficulty: int) -> int:
	return (DATA[id].level - 1) * 3 + difficulty + 1
