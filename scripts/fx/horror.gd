class_name HorrorFX
extends CanvasLayer
## Screen-space distortion, flashes and jumpscares. Obeys the settings.

var _mat: ShaderMaterial
var _glitch := 0.0
var _flash := 0.0
var _dark := 0.0
var _scare: Control
var force_horror := false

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


func glitch(strength: float = 1.0) -> void:
	if Settings.value("horror") or force_horror:
		_glitch = strength
		Audio.play("glitch", 1.0, -8)


func flash(strength: float = 0.5) -> void:
	_flash = strength if Settings.value("horror") or force_horror else strength * 0.25


func blackout(strength: float = 0.9) -> void:
	_dark = strength if Settings.value("horror") or force_horror else 0.0


func jumpscare(opponent: String) -> void:
	if (not Settings.value("horror") and not force_horror) or _scare:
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
	_mat.set_shader_parameter("vignette", 0.75 if Settings.value("horror") or force_horror else 0.3)
