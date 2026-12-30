class_name LaserEncounter
extends Node3D
## Reusable dodge encounter. Each attack is a list of timed hazards, so a new
## opponent only needs a new pattern function.

signal finished(survived: bool)

const HALF := Vector2(5.0, 3.6)
const RADIUS := 0.22
const INTRO := 2.4

var opponent := "grandmaster"
var lives := 3
var time := -INTRO
var hazards: Array = []
var done := false
var fx: HorrorFX
var camera: Camera3D
var _player: Node3D
var _player_pos := Vector2(0, 1.5)
var _invulnerable := 0.0
var _mouse_target := Vector2.INF
var _shake := 0.0
var _end := 0.0
var _title_until := 0.8
var _hud: CanvasLayer
var _title: Label
var _info: Label
var _color: Color
var _boss: Character


func _init(id: String, horror: HorrorFX) -> void:
	opponent = id
	fx = horror


func _ready() -> void:
	_color = Opponents.DATA[opponent].color
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = HALF * 2 + Vector2(0.6, 0.6)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.035, 0.02, 0.03)
	floor_mat.roughness = 0.3
	floor_mat.metallic = 0.4
	_mesh(floor_mesh, floor_mat)
	for i in range(-5, 6):
		_line(Vector2(i, -HALF.y), Vector2(i, HALF.y), 0.02, Color(0.18, 0.03, 0.05), 0.01)
	for i in range(-3, 4):
		_line(Vector2(-HALF.x, i), Vector2(HALF.x, i), 0.02, Color(0.18, 0.03, 0.05), 0.01)
	for edge in [[Vector2(-1, -1), Vector2(1, -1)], [Vector2(1, -1), Vector2(1, 1)], [Vector2(1, 1), Vector2(-1, 1)], [Vector2(-1, 1), Vector2(-1, -1)]]:
		_line(edge[0] * (HALF + Vector2(0.3, 0.3)), edge[1] * (HALF + Vector2(0.3, 0.3)), 0.08, Color(0.8, 0.0, 0.02), 0.05)
	_boss = Character.new(opponent)
	_boss.position = Vector3(0, -0.2, -HALF.y - 1.4)
	_boss.scale = Vector3(1.25, 1.25, 1.25)
	_boss.rotation.x = -0.35
	add_child(_boss)
	_boss.set_mood("threat", 2.5)
	var red := OmniLight3D.new()
	red.position = Vector3(0, 3.5, -3)
	red.light_color = _color
	red.omni_range = 14
	red.light_energy = 2.0
	add_child(red)
	var front := DirectionalLight3D.new()
	front.rotation = Vector3(-0.8, 0.2, 0)
	front.light_energy = 0.5
	add_child(front)
	_player = PieceFactory.create(ChessPosition.KING)
	_player.scale = Vector3(0.6, 0.6, 0.6)
	add_child(_player)
	var halo := OmniLight3D.new()
	halo.position.y = 1.4
	halo.light_color = Color(0.5, 0.8, 1.0)
	halo.omni_range = 3
	halo.light_energy = 2
	_player.add_child(halo)
	var ring := TorusMesh.new()
	ring.inner_radius = RADIUS / 0.6
	ring.outer_radius = (RADIUS + 0.05) / 0.6
	var r := MeshInstance3D.new()
	r.mesh = ring
	r.material_override = PieceFactory.glow(Color(0.3, 0.8, 1.0), 2.0)
	r.position.y = 0.05
	_player.add_child(r)
	camera = Camera3D.new()
	camera.position = Vector3(0, 9.3, 6.6)
	camera.fov = 50
	add_child(camera)
	camera.look_at_from_position(global_position + camera.position, global_position + Vector3(0, 0, -0.6))
	camera.current = true
	_hud = CanvasLayer.new()
	_hud.layer = 5
	add_child(_hud)
	_title = _hud_label(40, 40)
	_title.text = "%s\n%s" % [Opponents.DATA[opponent].name.to_upper(), _attack_name()]
	_info = _hud_label(820, 24)
	_build_pattern()
	_end = 0.0
	for h in hazards:
		_end = maxf(_end, h.at + h.warn + h.live)
	Audio.silence() # dramatic silence before the attack
	fx.blackout(1.0)
	fx.glitch(0.8)
	await get_tree().create_timer(1.2).timeout
	if is_inside_tree() and not done:
		Audio.voice(opponent)
		Audio.music("music_laser")


func _attack_name() -> String:
	return {"grid": "THE LATTICE", "spiral": "NIGHT WHEEL", "gaze": "THE UNBLINKING GAZE",
		"pounce": "THE RED DOT", "guillotine": "THE GUILLOTINE"}[Opponents.DATA[opponent].attack]


func _hud_label(y: float, size: int) -> Label:
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_TOP_WIDE)
	l.offset_top = y
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 0.82, 0.8))
	l.add_theme_color_override("font_outline_color", Color(0.25, 0, 0))
	l.add_theme_constant_override("outline_size", 10)
	_hud.add_child(l)
	return l


func _mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)
	return mi


func _line(a: Vector2, b: Vector2, width: float, color: Color, y: float) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = Vector3(1, 1, 1)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	var mi := _mesh(box, mat)
	_place(mi, a, b, width, width, y)
	return mi


func _place(mi: MeshInstance3D, a: Vector2, b: Vector2, width: float, height: float, y: float) -> void:
	var d := b - a
	mi.transform = Transform3D(Basis(Vector3.UP, -d.angle()) * Basis.from_scale(Vector3(d.length(), height, width)),
		Vector3((a.x + b.x) / 2, y, (a.y + b.y) / 2))


# ---- patterns -------------------------------------------------------------

func _beam(at: float, a: Vector2, b: Vector2, width := 0.5, warn := 0.9, live := 0.45, spin := 0.0) -> void:
	hazards.append({"kind": "beam", "at": at, "a": a, "b": b, "width": width, "warn": warn, "live": live, "spin": spin})


func _spot(at: float, radius := 0.9, warn := 0.85) -> void:
	hazards.append({"kind": "spot", "at": at, "a": Vector2.ZERO, "width": radius * 2, "warn": warn, "live": 0.35, "aim": true})


func _aimed(at: float, from: Vector2, warn := 0.8) -> void:
	hazards.append({"kind": "beam", "at": at, "a": from, "b": from, "width": 0.45, "warn": warn, "live": 0.35, "spin": 0.0, "aim": true})


func _build_pattern() -> void:
	match Opponents.DATA[opponent].attack:
		"grid":
			for wave in 6:
				var gap := randi_range(0, 5)
				for i in 7:
					if i == gap or i == gap + 1:
						continue
					if wave % 2 == 0:
						var x := -4.5 + i * 1.5
						_beam(wave * 1.7, Vector2(x, -HALF.y), Vector2(x, HALF.y), 0.6, 1.0)
					else:
						var z := -3.3 + i * 1.1
						_beam(wave * 1.7, Vector2(-HALF.x, z), Vector2(HALF.x, z), 0.45, 1.0)
		"spiral":
			for i in 2:
				var d := Vector2.from_angle(PI * i / 2.0) * 7.0
				_beam(0.0, -d, d, 0.35, 1.4, 9.0, 0.55)
			for i in 6:
				_spot(2.0 + i * 1.3, 0.7, 1.0)
		"gaze":
			for i in 11:
				_aimed(i * 0.75, Vector2(-1.2 + (i % 3) * 1.2, -HALF.y - 0.4))
		"pounce":
			for i in 12:
				_spot(i * 0.65, 0.85, 0.8)
			for i in 3:
				var z := -2.0 + i * 2.0
				_beam(2.0 + i * 2.2, Vector2(-HALF.x, z), Vector2(HALF.x, z), 0.4, 1.0)
		"guillotine":
			for i in 5:
				var side := -1.0 if randf() < 0.5 else 1.0
				_beam(i * 2.3, Vector2(side * 2.5, -HALF.y), Vector2(side * 2.5, HALF.y), 4.6, 1.25, 0.4)
				_aimed(i * 2.3 + 1.5, Vector2(randf_range(-4, 4), -HALF.y - 0.4), 0.75)


# ---- simulation ------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and camera:
		var from := camera.project_ray_origin(e.position)
		var dir := camera.project_ray_normal(e.position)
		if dir.y < 0:
			var p := from - dir * (from.y / dir.y) - global_position
			_mouse_target = Vector2(p.x, p.z)


static func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


func _move_player(delta: float) -> void:
	var sens: float = Settings.value("mouse_sensitivity")
	var k := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_action_pressed("ui_right")) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_action_pressed("ui_left")),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_action_pressed("ui_down")) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_action_pressed("ui_up")))
	if k != Vector2.ZERO:
		_mouse_target = Vector2.INF
		_player_pos += k.normalized() * 5.2 * delta
	elif _mouse_target != Vector2.INF:
		_player_pos = _player_pos.move_toward(_mouse_target, 5.8 * sens * delta)
	_player_pos = _player_pos.clamp(-HALF, HALF)


func _process(delta: float) -> void:
	if done:
		return
	time += delta
	_invulnerable = maxf(0.0, _invulnerable - delta)
	_move_player(delta)
	_player.position = Vector3(_player_pos.x, 0, _player_pos.y)
	_player.visible = _invulnerable <= 0 or int(time * 12) % 2 == 0
	_info.text = "Dodge!  WASD / arrows / mouse      Lives: %s" % "♥ ".repeat(lives)
	_title.visible = time < _title_until
	for h in hazards:
		_update_hazard(h, delta)
		if done:
			return
	_shake = lerpf(_shake, 0.0, minf(1.0, delta * 6))
	camera.h_offset = randf_range(-_shake, _shake) if Settings.value("shake") else 0.0
	camera.v_offset = randf_range(-_shake, _shake) if Settings.value("shake") else 0.0
	if time > _end + 0.8:
		_finish(true)


func _update_hazard(h: Dictionary, delta: float) -> void:
	var local: float = time - h.at
	if local < 0 or h.get("over", false):
		return
	if not h.has("node"):
		# Aimed hazards lock onto the player when the warning appears.
		if h.get("aim", false):
			if h.kind == "spot":
				h.a = _player_pos
			else:
				h.b = h.a + (_player_pos - h.a).normalized() * 14.0
		if h.kind == "spot":
			var c := CylinderMesh.new()
			c.top_radius = h.width / 2
			c.bottom_radius = h.width / 2
			c.height = 1
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			h.node = _mesh(c, m)
		else:
			h.node = _line(h.a, h.b, h.width, Color.RED, 0.05)
		h.mat = h.node.material_override
		Audio.play("charge", 1.4, -16)
	var firing: bool = local >= h.warn
	if firing and h.kind == "beam" and h.spin != 0.0:
		h.a = h.a.rotated(h.spin * delta)
		h.b = h.b.rotated(h.spin * delta)
	var pulse: float = 0.5 + 0.5 * sin(time * 25)
	h.mat.albedo_color = Color(1.0, 0.85, 0.85, 0.95) if firing else Color(_color.r, _color.g * 0.3, _color.b * 0.3, 0.14 + 0.2 * pulse * (local / h.warn))
	h.mat.emission_enabled = firing
	h.mat.emission = Color(1, 0.05, 0.02)
	h.mat.emission_energy_multiplier = 3.0
	if h.kind == "spot":
		h.node.position = Vector3(h.a.x, 0.25 if firing else 0.02, h.a.y)
		h.node.scale = Vector3(1, 0.5 if firing else 0.02, 1)
	else:
		var height := 0.35 if firing else 0.02
		_place(h.node, h.a, h.b, h.width, height, height / 2 + 0.02)
	if firing and not h.get("fired", false):
		h.fired = true
		_eye_lasers(h.a if h.kind == "spot" else (h.a + h.b) / 2)
		Audio.play("laser", randf_range(0.9, 1.15), -6)
		_shake = 0.08
		_sparks(h.a if h.kind == "spot" else (h.a + h.b) / 2)
	if firing and _invulnerable <= 0:
		var hit := false
		if h.kind == "spot":
			hit = _player_pos.distance_to(h.a) < h.width / 2 + RADIUS * 0.5
		else:
			hit = _segment_distance(_player_pos, h.a, h.b) < h.width / 2 + RADIUS * 0.6
		if hit:
			_hit()
	if local > h.warn + h.live:
		h.over = true
		h.node.queue_free()


func _sparks(at: Vector2) -> void:
	var p := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.05, 0.05, 0.05)
	p.mesh = mesh
	p.material_override = PieceFactory.glow(Color(1, 0.25, 0.1), 2.0)
	p.amount = [8, 20, 40][Settings.value("quality")]
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = 0.6
	p.spread = 80
	p.direction = Vector3.UP
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.position = Vector3(at.x, 0.2, at.y)
	p.emitting = true
	add_child(p)
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## Beams from the boss's eyes down to where the strike lands.
func _eye_lasers(at: Vector2) -> void:
	var to := global_position + Vector3(at.x, 0.2, at.y)
	for x in [-0.25, 0.25]:
		var from := _boss._sprite.to_global(Vector3(x, 0.15, 0.05))
		var beam := BoxMesh.new()
		beam.size = Vector3(0.06, 0.06, from.distance_to(to))
		var mi := _mesh(beam, PieceFactory.glow(Color(1, 0.05, 0.02), 4.0))
		mi.look_at_from_position((from + to) / 2, to)
		get_tree().create_timer(0.3).timeout.connect(mi.queue_free)


func _blood(at: Vector2) -> void:
	var power: float = Settings.blood_multiplier(opponent)
	if power <= 0:
		return
	Audio.play("splat")
	var colour: Color = Settings.blood_colour(opponent)
	fx.splatter(colour, power)
	for i in int(30 * power):
		var drop := CylinderMesh.new()
		drop.top_radius = randf_range(0.03, 0.16)
		drop.bottom_radius = drop.top_radius
		drop.height = 0.008
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colour.lightened(randf_range(0.0, 0.15))
		var p := at + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 0.8 + power * 0.35)
		_mesh(drop, mat).position = Vector3(p.x, 0.015, p.y)


func _hit() -> void:
	lives -= 1
	_invulnerable = 1.2
	_shake = 0.3
	Audio.play("hit")
	fx.flash(0.5)
	fx.glitch(0.6)
	_sparks(_player_pos)
	_blood(_player_pos)
	_boss.set_mood("laugh", 1.2)
	_title.text = "“%s”" % Opponents.DATA[opponent].lines.laser_hit
	_title_until = time + 1.2
	Audio.line(opponent, "laser_hit", _title.text)
	if lives <= 0:
		_finish(false)


func _finish(survived: bool) -> void:
	if done:
		return
	done = true
	_title.visible = true
	_title.text = "YOU SURVIVED" if survived else "STRUCK DOWN"
	Audio.speak(_title.text)
	_boss.set_mood("lose" if survived else "win", 99)
	await get_tree().create_timer(1.3).timeout
	finished.emit(survived)
