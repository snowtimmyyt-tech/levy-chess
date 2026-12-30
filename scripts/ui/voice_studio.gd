class_name VoiceStudio
extends Control
## Record, import, play and delete your own voice lines for each opponent.

const LABELS := {
	"intro": "Start of a game", "good": "You played well", "bad": "You played badly",
	"hang": "You left a piece hanging", "queen": "A queen is taken", "check": "Check",
	"win": "They win", "lose": "They lose", "laser": "Laser warning", "laser_hit": "Lasers hit you",
	"laser_miss": "Lasers miss you", "ascend": "All-queen attack", "ascend_break": "Attack broken",
	"cheating": "You cheat",
}
const LIMIT := 10.0 # seconds

var opponent := ""
var recording := "" # line being recorded
var note: Label
var _rows: VBoxContainer
var _mic: AudioStreamPlayer
var _left := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if opponent == "":
		opponent = Opponents.ORDER[0]
	var v := UIKit.vbox(UIKit.panel(UIKit.full_center(self)), 6)
	UIKit.title(v, "Voice Studio", 36)
	UIKit.label(v, "Give a character your own voice. A recorded line replaces the computer voice.\nRecording uses your microphone, only while you press Record. Files stay on this computer.", 15)
	var pick := OptionButton.new()
	pick.name = "studio_character"
	for id in Opponents.ORDER:
		pick.add_item(Opponents.DATA[id].name)
	pick.select(Opponents.ORDER.find(opponent))
	pick.item_selected.connect(func(i):
		stop_recording()
		opponent = Opponents.ORDER[i]
		refresh())
	v.add_child(pick)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1000, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_rows = UIKit.vbox(scroll, 4)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note = UIKit.label(v, "", 15, Color(1, 0.6, 0.55))
	refresh()


func refresh() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for key in Opponents.LINES:
		var row := UIKit.hbox(_rows, 8)
		var text := UIKit.label(row, "%s\n“%s”" % [LABELS[key], Opponents.DATA[opponent].lines[key]], 15, UIKit.INK, false)
		text.custom_minimum_size.x = 520
		var has := Audio.voice_file(opponent, key) != ""
		var rec := UIKit.button(row, "Stop" if recording == key else "Record", func(): toggle(key), 110)
		rec.name = "record_" + key
		var play := UIKit.button(row, "Play", func(): Audio.line(opponent, key, Opponents.DATA[opponent].lines[key]), 80)
		play.name = "play_" + key
		UIKit.button(row, "File…", func(): choose_file(key), 90).name = "file_" + key
		var remove := UIKit.button(row, "Delete", func():
			Audio.remove_voice(opponent, key)
			refresh(), 90)
		remove.name = "delete_" + key
		remove.disabled = not has
		if has:
			text.add_theme_color_override("font_color", Color(0.6, 1, 0.6))


func toggle(key: String) -> void:
	if recording == key:
		stop_recording()
		return
	stop_recording()
	Audio.stop_voice()
	if not Audio.start_recording():
		note.text = "No microphone was found."
		return
	recording = key
	_left = LIMIT
	note.text = "Recording… speak now, then press Stop (%d seconds at most)." % int(LIMIT)
	refresh()


func stop_recording() -> void:
	if recording == "":
		return
	var key := recording
	recording = ""
	if Audio.stop_recording(opponent, key):
		note.text = "Saved."
		Save.unlock("voice")
	else:
		note.text = "Nothing was heard. Check that Windows allows this app to use the microphone."
	refresh()


func choose_file(key: String) -> void:
	stop_recording()
	var d := FileDialog.new()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray(["*.wav, *.ogg, *.mp3 ; Sound files"])
	d.use_native_dialog = true
	d.file_selected.connect(func(path): add_file(key, path))
	d.visibility_changed.connect(func():
		if not d.visible:
			d.queue_free.call_deferred())
	add_child(d)
	d.popup_centered(Vector2i(900, 600))


func add_file(key: String, path: String) -> void:
	if Audio.import_voice(opponent, key, path):
		note.text = "Added."
		Save.unlock("voice")
	else:
		note.text = "That file could not be read. Use WAV (8 or 16 bit), OGG or MP3."
	refresh()


func _process(delta: float) -> void:
	if recording != "":
		_left -= delta
		if _left <= 0:
			stop_recording()


func _exit_tree() -> void:
	if recording != "":
		recording = ""
		Audio.cancel_recording()
