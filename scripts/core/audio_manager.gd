extends Node
## Music cross-fading and pooled sound effects.

var _streams := {}
var _sfx: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _next := 0
var current_music := ""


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
		var path := "res://assets/audio/%s.wav" % n
		if not ResourceLoader.exists(path) and n.begins_with("voice_"):
			var character := n.trim_prefix("voice_")
			var fallback := {
				"levy": "voice_grandmaster", "magnus": "voice_grandmaster",
				"evil_levy": "voice_nightmare", "evil_mittens": "voice_nightmare",
				"levy_mittensman": "voice_nightmare", "mittens": "voice_cat",
				"snow_leopard": "voice_watcher"
			}.get(character, "voice_grandmaster")
			path = "res://assets/audio/%s.wav" % fallback
		var s: AudioStreamWAV = load(path)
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
