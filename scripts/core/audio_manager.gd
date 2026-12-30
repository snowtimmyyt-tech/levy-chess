extends Node
## Music cross-fading and pooled sound effects.

var _streams := {}
var _sfx: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _next := 0
var current_music := ""
var spoken: Array = [] # recent lines, newest last
var _voice: AudioStreamPlayer
var _record: AudioEffectRecord
var _mic: AudioStreamPlayer

const VOICE_DIR := "user://voices"
const VOICE_TYPES := ["wav", "ogg", "mp3"]


func _ready() -> void:
	for i in 8:
		_sfx.append(_player("SFX"))
	_music = _player("Music")
	_ambient = _player("SFX")
	_voice = _player("SFX")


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
		_voice.stop()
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


# ---- your own voice lines ---------------------------------------------------

## A character says one of its lines: your recording if there is one.
func line(id: String, key: String, text: String) -> void:
	if not Settings.value("voices"):
		return
	var path := voice_file(id, key)
	var clip: AudioStream = load_clip(path) if path != "" else null
	if clip == null:
		speak(text, id)
		return
	stop_voice()
	_voice.stream = clip
	_voice.volume_db = linear_to_db(maxf(0.0001, Settings.value("voice_volume")))
	_voice.play()
	spoken.append("file:" + path)
	if spoken.size() > 20:
		spoken.pop_front()


func stop_voice() -> void:
	_voice.stop()
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH) and DisplayServer.get_name() != "headless":
		DisplayServer.tts_stop()


func voice_file(id: String, key: String) -> String:
	for type in VOICE_TYPES:
		var path := "%s/%s/%s.%s" % [VOICE_DIR, id, key, type]
		if FileAccess.file_exists(path):
			return path
	return ""


func remove_voice(id: String, key: String) -> void:
	stop_voice()
	var path := voice_file(id, key)
	while path != "":
		if DirAccess.remove_absolute(path) != OK:
			return
		path = voice_file(id, key)


func import_voice(id: String, key: String, from: String) -> bool:
	var type := from.get_extension().to_lower()
	if type not in VOICE_TYPES or load_clip(from) == null:
		return false
	var bytes := FileAccess.get_file_as_bytes(from)
	remove_voice(id, key)
	DirAccess.make_dir_recursive_absolute(VOICE_DIR.path_join(id))
	var out := FileAccess.open("%s/%s/%s.%s" % [VOICE_DIR, id, key, type], FileAccess.WRITE)
	if out == null:
		return false
	out.store_buffer(bytes)
	return true


func load_clip(path: String) -> AudioStream:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 16 or bytes.size() > 8_000_000:
		return null
	match path.get_extension().to_lower():
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"mp3":
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			return mp3 if mp3.get_length() > 0 else null
		"wav":
			return _wav(bytes)
	return null


## Godot cannot open a WAV at run time, so read the plain PCM kind here.
func _wav(bytes: PackedByteArray) -> AudioStreamWAV:
	if bytes.slice(0, 4).get_string_from_ascii() != "RIFF" or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var at := 12
	var channels := 0
	var rate := 0
	var bits := 0
	while at + 8 <= bytes.size():
		var chunk := bytes.slice(at, at + 4).get_string_from_ascii()
		var size := bytes.decode_u32(at + 4)
		at += 8
		if chunk == "fmt " and at + 16 <= bytes.size():
			var format := bytes.decode_u16(at)
			if format != 1 and format != 0xFFFE:
				return null
			channels = bytes.decode_u16(at + 2)
			rate = bytes.decode_u32(at + 4)
			bits = bytes.decode_u16(at + 14)
		elif chunk == "data":
			if channels < 1 or channels > 2 or rate <= 0 or bits not in [8, 16]:
				return null
			var data := bytes.slice(at, mini(at + size, bytes.size()))
			if data.is_empty():
				return null
			var w := AudioStreamWAV.new()
			if bits == 8: # WAV stores 8 bit unsigned, Godot wants signed
				for i in data.size():
					data[i] = (data[i] + 128) & 255
				w.format = AudioStreamWAV.FORMAT_8_BITS
			else:
				w.format = AudioStreamWAV.FORMAT_16_BITS
			w.stereo = channels == 2
			w.mix_rate = rate
			w.data = data
			return w
		at += size + (size & 1)
	return null


## The microphone is only opened between start and stop.
func start_recording() -> bool:
	if AudioServer.get_input_device_list().is_empty():
		return false
	var bus := AudioServer.get_bus_index("Record")
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, "Record")
		AudioServer.set_bus_mute(bus, true) # never play the microphone back
		AudioServer.add_bus_effect(bus, AudioEffectRecord.new())
	_record = AudioServer.get_bus_effect(bus, 0)
	_mic = _player("Record")
	_mic.stream = AudioStreamMicrophone.new()
	_mic.play()
	_record.set_recording_active(true)
	return true


func stop_recording(id: String, key: String) -> bool:
	if _record == null:
		return false
	var take := _record.get_recording()
	cancel_recording()
	return save_take(take, id, key)


func cancel_recording() -> void:
	if _record:
		_record.set_recording_active(false)
		_record = null
	if _mic:
		_mic.stop()
		_mic.queue_free()
		_mic = null


## False for an empty or silent take.
func save_take(take: AudioStreamWAV, id: String, key: String) -> bool:
	if take == null or take.data.size() < 2000 or take.format != AudioStreamWAV.FORMAT_16_BITS:
		return false
	var data := take.data
	var loudest := 0
	for i in range(0, data.size() - 1, 2):
		loudest = maxi(loudest, absi(data.decode_s16(i)))
	if loudest < 300:
		return false
	remove_voice(id, key)
	DirAccess.make_dir_recursive_absolute(VOICE_DIR.path_join(id))
	return take.save_to_wav("%s/%s/%s.wav" % [VOICE_DIR, id, key]) == OK
