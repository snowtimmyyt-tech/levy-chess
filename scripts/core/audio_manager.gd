extends Node
## Music cross-fading and pooled sound effects.

var _streams := {}
var _sfx: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _next := 0
var current_music := ""
var spoken: Array = [] # recent lines, newest last


func _ready() -> void:
	for i in 8:
		_sfx.append(_player("SFX"))
	_music = _player("Music")
	_ambient = _player("SFX")


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func stream(n: String, loop: bool = false) -> AudioStreamWAV:
	if not _streams.has(n):
		var s: AudioStreamWAV = load("res://assets/audio/%s.wav" % n)
		if loop:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate)
		_streams[n] = s
	return _streams[n]


func play(n: String, pitch: float = 1.0, db: float = 0.0) -> void:
	var p := _sfx[_next]
	_next = (_next + 1) % _sfx.size()
	p.stream = stream(n)
	p.pitch_scale = pitch
	p.volume_db = db
	p.play()


## An opponent's own voice.ogg if it has one, otherwise a built-in sound.
func voice(id: String, db: float = 0.0) -> void:
	var own = Opponents.DATA[id].voice
	if own == null:
		var like: Array = {"gambit": ["grandmaster", 1.5], "pudding": ["cat", 1.45], "frostbite": ["nightmare", 1.2],
			"champion": ["grandmaster", 0.85]}.get(id, [id if id in Opponents.BUILT_IN else "watcher", 1.0])
		play("voice_" + like[0], like[1], db)
		return
	var p := _sfx[_next]
	_next = (_next + 1) % _sfx.size()
	p.stream = own
	p.pitch_scale = 1.0
	p.volume_db = db
	p.play()


## Reads text aloud with the system's voices. id "" is the narrator.
func speak(text: String, id: String = "", interrupt: bool = true) -> void:
	if not Settings.value("voices"):
		return
	var words := text
	for symbol in ["“", "”", "*", "⚠", "•", "♥"]:
		words = words.replace(symbol, "")
	words = words.replace("—", ", ").to_lower().strip_edges()
	if words == "" or words == "...":
		return
	spoken.append(words)
	if spoken.size() > 20:
		spoken.pop_front()
	if DisplayServer.get_name() == "headless" or not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	var voices := DisplayServer.tts_get_voices_for_language("en")
	if voices.is_empty():
		return
	var d: Dictionary = Opponents.DATA.get(id, {})
	var index := maxi(0, Opponents.ORDER.find(id)) % voices.size()
	var volume := int(100 * Settings.value("master") * Settings.value("voice_volume"))
	if interrupt:
		DisplayServer.tts_stop()
	DisplayServer.tts_speak(words, voices[index], volume, d.get("speech_pitch", 1.0), d.get("speech_rate", 1.0), 0, false)


func music(n: String) -> void:
	if current_music == n and _music.playing:
		return
	current_music = n
	_music.stream = stream(n, true)
	_music.volume_db = -30
	_music.play()
	create_tween().tween_property(_music, "volume_db", 0.0, 1.0)
	if not _ambient.playing:
		_ambient.stream = stream("ambient", true)
		_ambient.volume_db = -8
		_ambient.play()


## Dramatic silence before an attack.
func silence() -> void:
	current_music = ""
	_music.stop()
	_ambient.stop()
