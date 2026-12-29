class_name Character
extends Node3D
## Original 3D opponent busts, built from primitives, with moods and idle life.

var id := ""
var mood := "idle"
var _t := 0.0
var _mood_time := 0.0
var _head: Node3D
var _mouth: MeshInstance3D
var _eyes: Array = []
var _lids: Array = []
var _extra: Array = []
var _eye_mat: StandardMaterial3D
var _base_color: Color


func _init(opponent: String = "grandmaster") -> void:
	id = opponent
	_base_color = Opponents.DATA[id].color
	_build()


func _mat(c: Color, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.rim_enabled = true
	m.rim = 0.4
	return m


func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	return s


func _cone(bottom: float, top: float, h: float, sides: int = 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = bottom
	c.top_radius = top
	c.height = h
	c.radial_segments = sides
	return c


func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


func _eye(pos: Vector3, r: float, slit: bool = false) -> void:
	_part(_head, _sphere(r * 1.45), _mat(Color(0.01, 0.0, 0.0)), pos + Vector3(0, 0, -r * 0.8))
	var e := _part(_head, _sphere(r), _eye_mat, pos + Vector3(0, 0, r * 0.3))
	if slit:
		_part(e, _sphere(r * 0.5), _mat(Color.BLACK), Vector3(0, 0, r * 0.72), Vector3.ZERO, Vector3(0.35, 1.6, 0.5))
	_eyes.append(e)


func _build() -> void:
	_eye_mat = PieceFactory.glow(_base_color, 2.2)
	_head = Node3D.new()
	_head.position = Vector3(0, 1.45, 0)
	add_child(_head)
	var dark := _mat(Color(0.07, 0.05, 0.07))
	var bone := _mat(Color(0.82, 0.78, 0.66), 0.7)
	var tooth := _mat(Color(0.9, 0.86, 0.7), 0.4)
	var robe := dark
	var teeth := 0
	match id:
		"grandmaster":
			robe = _mat(Color(0.06, 0.14, 0.11))
			_part(_head, _sphere(0.55), bone, Vector3.ZERO, Vector3.ZERO, Vector3(0.95, 1.1, 0.9))
			_eye(Vector3(-0.19, 0.08, 0.46), 0.075)
			_eye(Vector3(0.19, 0.08, 0.46), 0.075)
			var gold := _mat(Color(0.85, 0.65, 0.2), 0.3, 0.8)
			for x in [-0.19, 0.19]:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.12
				ring.outer_radius = 0.145
				_part(_head, ring, gold, Vector3(x, 0.08, 0.53), Vector3(PI / 2, 0, 0))
			_part(_head, _box(0.1, 0.02, 0.02), gold, Vector3(0, 0.1, 0.54))
			_part(_head, _cone(0.65, 0.65, 0.07), dark, Vector3(0, 0.45, 0))
			_part(_head, _cone(0.4, 0.43, 0.62), dark, Vector3(0, 0.78, 0))
			_part(_head, _cone(0.43, 0.43, 0.1), _mat(Color(0.1, 0.5, 0.3)), Vector3(0, 0.55, 0))
			_part(_head, _cone(0.02, 0.26, 0.55, 8), _mat(Color(0.6, 0.6, 0.62)), Vector3(0, -0.6, 0.3))
			for x in [-0.14, 0.14]:
				_part(_head, _cone(0.0, 0.08, 0.3, 8), _mat(Color(0.6, 0.6, 0.62)), Vector3(x, -0.2, 0.52), Vector3(0, 0, PI / 2 * signf(x)))
		"nightmare":
			var flesh := _mat(Color(0.2, 0.02, 0.04), 0.45)
			_part(_head, _sphere(0.58), flesh, Vector3.ZERO, Vector3.ZERO, Vector3(1.05, 1.0, 0.9))
			_eye(Vector3(-0.22, 0.12, 0.47), 0.09)
			_eye(Vector3(0.22, 0.12, 0.47), 0.09)
			for x in [-1.0, 1.0]:
				_part(_head, _cone(0.15, 0.08, 0.5, 10), bone, Vector3(0.45 * x, 0.52, 0), Vector3(0, 0, -0.75 * x))
				_part(_head, _cone(0.08, 0.0, 0.45, 10), bone, Vector3(0.66 * x, 0.9, 0), Vector3(0, 0, -0.15 * x))
				_part(_head, _box(0.34, 0.07, 0.1), dark, Vector3(0.22 * x, 0.27, 0.5), Vector3(0, 0, 0.4 * x))
			teeth = 8
		"watcher":
			robe = _mat(Color(0.09, 0.05, 0.18))
			_part(_head, _sphere(0.62), _mat(Color(0.1, 0.07, 0.16), 0.3), Vector3.ZERO)
			_eye(Vector3(0, 0.06, 0.55), 0.22, true)
			for i in 6:
				var a := PI * (i + 0.5) / 6.0
				_eye(Vector3(cos(a) * 0.45, sin(a) * 0.45, 0.4), 0.045)
			for i in 9:
				var a := TAU * i / 9
				var orb := _part(self, _sphere(0.07), PieceFactory.glow(_base_color, 1.2), Vector3(cos(a) * 1.05, 1.5 + sin(a) * 0.8, -0.3))
				_extra.append(orb)
		"cat":
			var fur := _mat(Color(0.05, 0.045, 0.05), 0.9)
			robe = fur
			_part(_head, _sphere(0.56), fur, Vector3.ZERO, Vector3.ZERO, Vector3(1.15, 0.95, 0.95))
			for x in [-1.0, 1.0]:
				_part(_head, _cone(0.24, 0.0, 0.5, 4), fur, Vector3(0.38 * x, 0.57, 0), Vector3(0, PI / 4, -0.35 * x))
				_part(_head, _cone(0.12, 0.0, 0.3, 4), _mat(Color(0.35, 0.1, 0.14)), Vector3(0.38 * x, 0.55, 0.11), Vector3(0, PI / 4, -0.35 * x))
				for k in 3:
					_part(_head, _box(0.55, 0.008, 0.008), tooth, Vector3(0.48 * x, -0.12 - k * 0.06, 0.55), Vector3(0, 0, (k - 1) * 0.18 * x))
			_eye(Vector3(-0.24, 0.07, 0.48), 0.12, true)
			_eye(Vector3(0.24, 0.07, 0.48), 0.12, true)
			_part(_head, _sphere(0.05), _mat(Color(0.5, 0.15, 0.2)), Vector3(0, -0.1, 0.56))
			teeth = 2
		"executioner":
			var hood := _mat(Color(0.11, 0.015, 0.015), 0.85)
			robe = hood
			_part(_head, _sphere(0.52), _mat(Color(0.015, 0.01, 0.01), 1.0), Vector3(0, 0, -0.04))
			_part(_head, _cone(0.66, 0.0, 0.95, 16), hood, Vector3(0, 0.62, -0.08), Vector3(-0.12, 0, 0))
			for x in [-1.0, 1.0]:
				_part(_head, _box(0.18, 0.95, 0.75), hood, Vector3(0.53 * x, -0.05, -0.05), Vector3(0, 0, 0.12 * x))
				_part(_head, _box(0.2, 0.05, 0.06), _eye_mat, Vector3(0.19 * x, 0.08, 0.49), Vector3(0, 0, 0.28 * x))
				_eyes.append(_head.get_child(_head.get_child_count() - 1))
			var steel := _mat(Color(0.45, 0.45, 0.5), 0.25, 0.9)
			_part(self, _cone(0.05, 0.05, 2.4, 8), _mat(Color(0.2, 0.11, 0.05)), Vector3(1.15, 1.1, 0.1), Vector3(0, 0, -0.12))
			_part(self, _cone(0.42, 0.42, 0.07, 3), steel, Vector3(1.4, 2.0, 0.1), Vector3(PI / 2, 0, -PI / 2))
	# Body and shoulders.
	_part(self, _cone(1.15, 0.32, 1.15), robe, Vector3(0, 0.45, 0), Vector3.ZERO, Vector3(1, 1, 0.65))
	_part(self, _cone(0.36, 0.5, 0.16), _mat(_base_color.darkened(0.55)), Vector3(0, 0.95, 0))
	# Mouth with optional teeth.
	_mouth = _part(_head, _sphere(0.16), _mat(Color(0.0, 0.0, 0.0)), Vector3(0, -0.29, 0.46), Vector3.ZERO, Vector3(1.4, 0.25, 0.4))
	for i in teeth:
		var x := -0.17 + 0.34 * i / maxf(1, teeth - 1)
		_part(_head, _cone(0.0, 0.032, 0.11, 6), tooth, Vector3(x, -0.27, 0.53))


func set_mood(m: String, seconds: float = 2.6) -> void:
	mood = m
	_mood_time = seconds


func _process(delta: float) -> void:
	_t += delta
	if _mood_time > 0:
		_mood_time -= delta
		if _mood_time <= 0 and mood not in ["win", "lose"]:
			mood = "idle"
	var head_pos := Vector3(0, 1.45 + sin(_t * 1.6) * 0.03, 0)
	var rot := Vector3(0, sin(_t * 0.6) * 0.12, 0)
	var mouth := Vector3(1.4, 0.25, 0.4)
	var eye_scale := 1.0
	var color := _base_color
	match mood:
		"impressed":
			rot.x = -0.18 + sin(_t * 8) * 0.07
			eye_scale = 1.35
			mouth = Vector3(0.8, 0.8, 0.4)
		"laugh":
			head_pos.y += absf(sin(_t * 14)) * 0.12
			rot.x = -0.2
			mouth = Vector3(1.6, 0.5 + absf(sin(_t * 14)) * 0.8, 0.4)
			eye_scale = 0.6
		"angry":
			head_pos.x = sin(_t * 40) * 0.025
			rot.x = 0.2
			color = Color(1, 0.05, 0)
		"threat":
			head_pos.z = 0.35
			rot.x = 0.15
			rot.z = 0.22
			color = Color(1, 0.05, 0)
			mouth = Vector3(1.8, 0.7, 0.4)
			eye_scale = 0.8
		"drama":
			head_pos.x = sin(_t * 30) * 0.08
			rot.z = sin(_t * 9) * 0.35
			mouth = Vector3(1.1, 1.5, 0.4)
			eye_scale = 1.5
			color = Color.WHITE
		"check":
			head_pos.z = -0.15
			eye_scale = 1.4
			mouth = Vector3(1.0, 0.7, 0.4)
		"win":
			head_pos.y += 0.12 + sin(_t * 3) * 0.06
			rot.z = sin(_t * 2) * 0.2
			mouth = Vector3(1.9, 0.9, 0.4)
			eye_scale = 1.3
			color = Color(1, 0.05, 0)
		"lose":
			head_pos.y -= 0.35
			rot.x = 0.55
			rot.z = 0.3
			eye_scale = 0.35
			mouth = Vector3(0.9, 0.5, 0.4)
			color = _base_color.darkened(0.6)
	var k := minf(1.0, delta * 10)
	_head.position = _head.position.lerp(head_pos, k)
	_head.rotation = _head.rotation.lerp(rot, k)
	_mouth.scale = _mouth.scale.lerp(mouth, k)
	var blink := 0.12 if fmod(_t, 4.3) < 0.12 else 1.0
	for e in _eyes:
		e.scale = Vector3(eye_scale, eye_scale * blink, eye_scale)
	_eye_mat.albedo_color = _eye_mat.albedo_color.lerp(color, k)
	_eye_mat.emission = _eye_mat.albedo_color
	for i in _extra.size():
		var a := TAU * i / _extra.size() + _t * 0.4
		_extra[i].position = Vector3(cos(a) * 1.05, 1.5 + sin(a) * 0.8, -0.3)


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
	env.environment.background_color = (Opponents.DATA[opponent].color as Color).darkened(0.88)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.35, 0.3, 0.4)
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.7, 0.55, 0)
	key.light_energy = 1.2
	vp.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.6, 2.2, -0.8)
	rim.light_color = Opponents.DATA[opponent].color
	rim.light_energy = 4.0
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.55, 3.9)
	cam.fov = 36
	vp.add_child(cam)
	var c := Character.new(opponent)
	vp.add_child(c)
	box.set_meta("character", c)
	return box
