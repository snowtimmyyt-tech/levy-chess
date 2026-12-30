class_name HorrorFX
extends CanvasLayer
## Screen-space distortion, flashes and jumpscares. Obeys the settings.

var _mat: ShaderMaterial
var _glitch := 0.0
var _flash := 0.0
var _dark := 0.0
var _scare: Control
var _drips: Control

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float glitch = 0.0;
uniform float flash = 0.0;
uniform float dark = 0.0;
uniform float vignette = 0.55;
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	float band = floor(uv.y * 28.0);
	float t = floor(TIME * 22.0);
	uv.x += (rnd(vec2(band, t)) - 0.5) * 0.09 * glitch * step(0.65, rnd(vec2(t, band)));
	float split = 0.009 * glitch;
	vec3 c = vec3(texture(screen_tex, uv + vec2(split, 0.0)).r, texture(screen_tex, uv).g, texture(screen_tex, uv - vec2(split, 0.0)).b);
	float d = distance(SCREEN_UV, vec2(0.5));
	c *= 1.0 - smoothstep(0.38, 0.85, d) * vignette;
	c = mix(c, vec3(0.75, 0.0, 0.02), flash);
	c *= 1.0 - dark;
	COLOR = vec4(c, 1.0);
}
"""


func _ready() -> void:
	layer = 10
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = SHADER
	rect.material = _mat
	add_child(rect)
	_drips = Control.new()
	_drips.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_drips)


func glitch(strength: float = 1.0) -> void:
	if Settings.scary():
		_glitch = strength
		Audio.play("glitch", 1.0, -8)


func flash(strength: float = 0.5) -> void:
	_flash = strength if Settings.scary() else strength * 0.25


func blackout(strength: float = 0.9) -> void:
	_dark = strength if Settings.scary() else 0.0


## Blood on the screen itself, only at the higher amounts. Stays at the edges
## so the board remains readable, then runs down and fades.
func splatter(colour: Color, power: float) -> void:
	if power < 1:
		return
	var view := _drips.get_viewport_rect().size
	for i in mini(int(power * 6), 70):
		if _drips.get_child_count() > 160:
			break
		var blot := Polygon2D.new()
		var points := PackedVector2Array()
		var radius := randf_range(14, 24 + minf(power, 10.0) * 14)
		for k in 14:
			points.append(Vector2.from_angle(TAU * k / 14) * radius * randf_range(0.6, 1.25))
		blot.polygon = points
		blot.color = Color(colour, 0.85)
		var x := randf_range(0.0, 0.14) if randf() < 0.5 else randf_range(0.86, 1.0)
		blot.position = Vector2(x * view.x, randf() * view.y * 0.85)
		# At the highest settings some of it hits the middle of the screen too.
		if power >= 8 and i % 6 == 0:
			blot.position.x = randf_range(0.15, 0.85) * view.x
			blot.position.y = randf_range(0.0, 0.25) * view.y
			blot.color.a = 0.6
		_drips.add_child(blot)
		var t := blot.create_tween().set_parallel()
		t.tween_property(blot, "position:y", blot.position.y + randf_range(30, 160), 2.6)
		t.tween_property(blot, "scale", Vector2(0.8, 1.7), 2.6)
		t.tween_property(blot, "modulate:a", 0.0, 1.2).set_delay(1.4)
		t.chain().tween_callback(blot.queue_free)


func jumpscare(opponent: String) -> void:
	if not Settings.scary() or not Settings.value("jumpscares") or _scare:
		return
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := Character.portrait(opponent, Vector2i(900, 900))
	holder.add_child(view)
	add_child(holder)
	move_child(holder, 0) # beneath the distortion shader
	_scare = holder
	var c: Character = view.get_meta("character")
	c.set_mood("threat", 5.0)
	view.pivot_offset = Vector2(450, 450)
	view.scale = Vector2(0.5, 0.5)
	create_tween().tween_property(view, "scale", Vector2(1.7, 1.7), 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	Audio.play("jumpscare")
	_glitch = 1.0
	_flash = 0.5
	await get_tree().create_timer(0.85).timeout
	holder.queue_free()
	_scare = null


func _process(delta: float) -> void:
	_glitch = move_toward(_glitch, 0.0, delta * 1.8)
	_flash = move_toward(_flash, 0.0, delta * 1.6)
	_dark = move_toward(_dark, 0.0, delta * 0.8)
	_mat.set_shader_parameter("glitch", _glitch)
	_mat.set_shader_parameter("flash", _flash)
	_mat.set_shader_parameter("dark", _dark)
	_mat.set_shader_parameter("vignette", 1.25 if Settings.value("horror_mode") else (0.75 if Settings.scary() else 0.3))
