extends Node
## Player settings, saved to user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const BLOOD_AMOUNTS := ["Off", "Some", "Lots", "Everywhere", "BLOODBATH"]
const BLOOD_MULTIPLIER := [0.0, 1.5, 4.0, 8.0, 14.0]
const BLOOD_COLORS := ["Character's own", "Red", "Black", "Green", "Purple", "Blue", "Gold", "Pink"]
const BLOOD_VALUES := ["", "#8c0003", "#0d0508", "#2f8f12", "#5b148f", "#1240a8", "#b88a0a", "#d4307a"]
const DEFAULTS := {
	"resolution": 1, "fullscreen": false, "quality": 2, "vsync": true,
	"master": 0.8, "music": 0.6, "sfx": 0.8,
	"shake": true, "horror": true,
	"voices": true, "voice_volume": 1.0, "cheats": false,
	"horror_mode": false, "jumpscares": true, "show_moves": true, "show_grades": true,
	"coords": true, "board_theme": 0, "board_picture": "", "board_light": "#d9c9a3", "board_dark": "#4a2b63",
	"piece_style": 0, "piece_set": "", "white_color": "#e8e0c8", "black_color": "#3b0d12", "camera_view": 0, "speed": 1,
	"blood_amount": 3, "blood_color": 0, "blood_by": {}, "mouse_sensitivity": 1.0, "duel_flip": true,
}

var data: Dictionary = DEFAULTS.duplicate(true)


func _ready() -> void:
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			# A little room echo, so music and pieces sound like they are in one.
			var room := AudioEffectReverb.new()
			room.room_size = 0.75 if bus == "Music" else 0.4
			room.wet = 0.2 if bus == "Music" else 0.09
			room.dry = 0.95
			AudioServer.add_bus_effect(AudioServer.bus_count - 1, room)
	load_settings()
	apply()


func value(k: String):
	return data[k]


## Horror mode brings the horror effects with it.
func scary() -> bool:
	return data.horror or data.horror_mode


func set_value(k: String, v) -> void:
	data[k] = v
	apply(k)
	save_settings()
	changed.emit()


func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	for k in DEFAULTS:
		var v = c.get_value("settings", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]):
			data[k] = v
	# Older settings files only had blood on/off.
	if c.get_value("settings", "blood", true) == false and not c.has_section_key("settings", "blood_amount"):
		data.blood_amount = 0
	data.blood_amount = clampi(data.blood_amount, 0, BLOOD_AMOUNTS.size() - 1)
	data.blood_color = clampi(data.blood_color, 0, BLOOD_COLORS.size() - 1)
	data.board_theme = clampi(data.board_theme, 0, 8)
	data.piece_style = clampi(data.piece_style, 0, 6)
	data.camera_view = clampi(data.camera_view, 0, 1)
	data.speed = clampi(data.speed, 0, 2)
	data.resolution = clampi(data.resolution, 0, RESOLUTIONS.size() - 1)


## [amount index, colour index] chosen for a character.
func blood_choice(id: String) -> Array:
	var own = data.blood_by.get(id)
	if own is Array and own.size() == 2:
		return [clampi(own[0], 0, BLOOD_AMOUNTS.size() - 1), clampi(own[1], 0, BLOOD_COLORS.size() - 1)]
	return [data.blood_amount, data.blood_color]


## id "" means everyone, which also clears the per-character choices.
func set_blood(id: String, amount: int, colour: int) -> void:
	if id == "":
		data.blood_amount = amount
		data.blood_color = colour
		data.blood_by = {}
	else:
		data.blood_by[id] = [amount, colour]
	save_settings()
	changed.emit()


func blood_multiplier(id: String) -> float:
	return BLOOD_MULTIPLIER[blood_choice(id)[0]]


func blood_colour(id: String) -> Color:
	var index: int = blood_choice(id)[1]
	if index > 0:
		return Color(BLOOD_VALUES[index])
	return Opponents.DATA[id].blood_color if Opponents.DATA.has(id) else Color(BLOOD_VALUES[1])


func save_settings() -> void:
	var c := ConfigFile.new()
	for k in data:
		c.set_value("settings", k, data[k])
	c.save(PATH)


func apply(only: String = "") -> void:
	for pair in [["Master", "master"], ["Music", "music"], ["SFX", "sfx"]]:
		var i := AudioServer.get_bus_index(pair[0])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, data[pair[1]])))
		AudioServer.set_bus_mute(i, data[pair[1]] <= 0.001)
	if DisplayServer.get_name() == "headless":
		return
	if only in ["", "vsync"]:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if data.vsync else DisplayServer.VSYNC_DISABLED)
	if only in ["", "fullscreen", "resolution"]:
		var w := get_window()
		if data.fullscreen:
			w.mode = Window.MODE_FULLSCREEN
		else:
			w.mode = Window.MODE_WINDOWED
			var size: Vector2i = RESOLUTIONS[data.resolution]
			var screen := DisplayServer.screen_get_usable_rect(w.current_screen)
			size = Vector2i(mini(size.x, screen.size.x), mini(size.y, screen.size.y))
			w.size = size
			w.position = screen.position + (screen.size - size) / 2
	if only in ["", "quality"]:
		get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][data.quality]
