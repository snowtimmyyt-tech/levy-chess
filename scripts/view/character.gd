class_name Character
extends Node3D
## Flat illustrated opponent with expressions, moods and idle life.

const FACES := {"idle": "idle", "impressed": "happy", "laugh": "laugh", "angry": "angry", "threat": "angry",
	"drama": "shock", "check": "shock", "win": "laugh", "lose": "lose"}

var id := ""
var mood := "idle"
var _t := 0.0
var _mood_time := 0.0
var _sprite: Sprite3D


func _init(opponent: String = "grandmaster") -> void:
	id = opponent
	_sprite = Sprite3D.new()
	_sprite.shaded = false
	_sprite.position.y = 1.55
	_show(_face("idle"))
	add_child(_sprite)


func _face(expression: String) -> Texture2D:
	var own: Dictionary = Opponents.DATA[id].images
	if not own.is_empty():
		return own.get(expression, own.idle)
	return load("res://assets/portraits/%s_%s.svg" % [id, expression])


## Any image size fits the same frame.
func _show(texture: Texture2D) -> void:
	_sprite.texture = texture
	_sprite.pixel_size = 2.46 / maxf(texture.get_width(), texture.get_height())


func set_mood(m: String, seconds: float = 2.6) -> void:
	mood = m
	_mood_time = seconds


func _process(delta: float) -> void:
	_t += delta
	if _mood_time > 0:
		_mood_time -= delta
		if _mood_time <= 0 and mood not in ["win", "lose"]:
			mood = "idle"
	var style: Dictionary = Opponents.DATA[id]
	var shake: float = style.shake
	var p := Vector3(0, 1.55 + sin(_t * style.bob_speed) * style.bob_height, 0)
	var roll := 0.0
	var size := 1.0
	match mood:
		"impressed": p.y += absf(sin(_t * 6)) * 0.06
		"laugh", "win":
			p.y += absf(sin(_t * 13)) * 0.09 * shake
			roll = sin(_t * 6) * 0.06 * shake
		"angry": p.x = sin(_t * 40) * 0.025 * shake
		"threat":
			size = 1.14
			roll = 0.09
		"drama":
			p.x = sin(_t * 30) * 0.07 * shake
			roll = sin(_t * 9) * 0.2 * shake
		"check": size = 1.07
		"lose":
			p.y -= 0.22
			roll = 0.16
	var k := minf(1.0, delta * 10)
	_sprite.position = _sprite.position.lerp(p, k)
	_sprite.rotation.z = lerpf(_sprite.rotation.z, roll, k)
	_sprite.scale = _sprite.scale.lerp(Vector3.ONE * size, k)
	var face: String = FACES[mood]
	if face == "idle" and fmod(_t, 4.3) < 0.13:
		face = "blink"
	_show(_face(face))


## A live portrait: the character rendered into its own viewport.
static func portrait(opponent: String, size: Vector2i) -> SubViewportContainer:
	var box := SubViewportContainer.new()
	box.custom_minimum_size = size
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	box.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = (Opponents.DATA[opponent].color as Color).darkened(0.55)
	vp.add_child(env)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.55, 3.9)
	cam.fov = 36
	vp.add_child(cam)
	var c := Character.new(opponent)
	vp.add_child(c)
	box.set_meta("character", c)
	return box
