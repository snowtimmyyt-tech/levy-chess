extends Node
## Player settings, saved to user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const DEFAULTS := {
	"resolution": 1, "fullscreen": false, "quality": 2, "vsync": true,
	"master": 0.8, "music": 0.6, "sfx": 0.8,
	"shake": true, "horror": true, "blood": true, "mouse_sensitivity": 1.0,
}

var data: Dictionary = DEFAULTS.duplicate()


func _ready() -> void:
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	load_settings()
	apply()


func value(k: String):
	return data[k]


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
	data.resolution = clampi(data.resolution, 0, RESOLUTIONS.size() - 1)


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
