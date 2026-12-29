class_name PieceFactory
extends RefCounted
## Builds original chess piece meshes: lathed profiles plus sculpted details.

const HEIGHTS := [0.0, 0.78, 0.98, 1.12, 0.94, 1.32, 1.46]
const PROFILES := {
	1: [[0.30,0.0],[0.31,0.08],[0.22,0.14],[0.15,0.22],[0.11,0.45],[0.20,0.49],[0.10,0.53],[0.15,0.60],[0.17,0.67],[0.13,0.74],[0.0,0.79]],
	2: [[0.34,0.0],[0.35,0.09],[0.26,0.15],[0.22,0.26],[0.24,0.30],[0.0,0.31]],
	3: [[0.33,0.0],[0.34,0.09],[0.23,0.16],[0.13,0.30],[0.10,0.62],[0.21,0.67],[0.10,0.72],[0.18,0.86],[0.16,0.96],[0.07,1.05],[0.04,1.08],[0.07,1.12],[0.0,1.16]],
	4: [[0.36,0.0],[0.37,0.10],[0.27,0.17],[0.22,0.28],[0.20,0.62],[0.29,0.68],[0.29,0.82],[0.20,0.82],[0.0,0.80]],
	5: [[0.37,0.0],[0.38,0.10],[0.27,0.18],[0.14,0.38],[0.11,0.84],[0.24,0.90],[0.12,0.96],[0.17,1.04],[0.25,1.20],[0.12,1.18],[0.08,1.27],[0.0,1.31]],
	6: [[0.38,0.0],[0.39,0.11],[0.28,0.19],[0.16,0.40],[0.13,0.90],[0.26,0.97],[0.13,1.02],[0.18,1.10],[0.23,1.24],[0.0,1.26]],
}

static var _cache := {}


static func _lathe(profile: Array, segments: int = 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in profile.size() - 1:
		for s in segments:
			var a0 := TAU * s / segments
			var a1 := TAU * (s + 1) / segments
			var p := func(j: int, a: float) -> Vector3:
				return Vector3(cos(a) * profile[j][0], profile[j][1], sin(a) * profile[j][0])
			for v in [p.call(i, a0), p.call(i, a1), p.call(i + 1, a1), p.call(i, a0), p.call(i + 1, a1), p.call(i + 1, a0)]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Flat outline extruded along Z: used for the horse head.
static func _extrude(outline: PackedVector2Array, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var tris := Geometry2D.triangulate_polygon(outline)
	for side in [1.0, -1.0]:
		var z: float = depth * 0.5 * side
		for i in range(0, tris.size(), 3):
			var order := [0, 1, 2] if side > 0 else [0, 2, 1]
			for k in order:
				var v := outline[tris[i + k]]
				st.add_vertex(Vector3(v.x, v.y, z))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var h := depth * 0.5
		for v in [Vector3(a.x, a.y, h), Vector3(b.x, b.y, h), Vector3(b.x, b.y, -h), Vector3(a.x, a.y, h), Vector3(b.x, b.y, -h), Vector3(a.x, a.y, -h)]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func material(color: int) -> StandardMaterial3D:
	var style: int = Settings.value("piece_style")
	var white := color > 0
	var own := Color.from_string(Settings.value("white_color" if white else "black_color"), Color.GRAY)
	var k := "mat%d/%d/%s" % [color, style, own.to_html() if style == 4 else ""]
	if not _cache.has(k):
		var m := StandardMaterial3D.new()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0.8, 0.74, 0.62) if white else Color(0.11, 0.07, 0.09)
		m.roughness = 0.35 if white else 0.22
		m.metallic = 0.05 if white else 0.5
		m.rim_enabled = true
		m.rim = 0.5
		match style:
			1: # glass
				m.albedo_color = Color(0.75, 0.92, 1.0, 0.55) if white else Color(0.45, 0.05, 0.12, 0.65)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
				m.roughness = 0.05
			2: # neon
				m.albedo_color = Color(0.1, 0.8, 0.9) if white else Color(0.9, 0.05, 0.6)
				m.emission_enabled = true
				m.emission = m.albedo_color
				m.emission_energy_multiplier = 0.7
			3: # gold and silver
				m.albedo_color = Color(0.95, 0.72, 0.22) if white else Color(0.45, 0.47, 0.52)
				m.metallic = 0.9
				m.roughness = 0.25
			4:
				m.albedo_color = own
		_cache[k] = m
	return _cache[k]


static func glow(color: Color, energy: float = 2.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func _add(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 12
	s.rings = 6
	return s


## piece: signed piece code. Returns a node whose "body" child can be animated.
static func create(piece: int) -> Node3D:
	var t := absi(piece)
	var color := signi(piece)
	var mat := material(color)
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "body"
	root.add_child(body)
	var set_name: String = Settings.value("piece_set")
	if set_name != "":
		var custom := CustomAssets.piece_node(set_name, piece, HEIGHTS[t])
		if custom:
			body.add_child(custom)
			root.set_meta("eyes", [])
			root.set_meta("piece", piece)
			return root
	if not _cache.has(t):
		_cache[t] = _lathe(PROFILES[t])
	_add(body, _cache[t], mat)
	var eye_y: float = [0, 0.66, 0.82, 0.90, 0.74, 1.10, 1.17][t]
	var eye_z: float = [0, 0.165, 0.12, 0.175, 0.285, 0.21, 0.205][t]
	var front := -color # white faces -Z (towards black), black faces +Z
	match t:
		2:
			if not _cache.has("horse"):
				var o := PackedVector2Array()
				for p in [[-0.22,0.28],[0.18,0.28],[0.14,0.52],[0.36,0.60],[0.38,0.73],[0.20,0.80],[0.10,0.90],[0.09,1.05],[-0.02,0.94],[-0.14,0.90],[-0.25,0.70],[-0.27,0.48]]:
					o.append(Vector2(p[0], p[1]))
				_cache["horse"] = _extrude(o, 0.26)
			# Nearly side-on so the horse silhouette reads from the camera.
			var head := Node3D.new()
			head.rotation.y = -front * 0.45
			body.add_child(head)
			_add(head, _cache["horse"], mat)
			for side in [-1.0, 1.0]:
				_add(head, _ball(0.035), glow(Color(1.0, 0.04, 0.02) if color < 0 else Color(0.25, 0.7, 1.0), 3.0), Vector3(0.12, 0.81, 0.135 * side))
		3:
			_add(body, _box(Vector3(0.03, 0.2, 0.36)), glow(Color(0.7, 0.05, 0.08), 0.8), Vector3(0, 0.95, 0), Vector3(0, 0, 0.6))
		4:
			for i in 6:
				var a := TAU * i / 6
				_add(body, _box(Vector3(0.14, 0.14, 0.1)), mat, Vector3(cos(a) * 0.23, 0.88, sin(a) * 0.23), Vector3(0, -a + PI / 2, 0))
		5:
			for i in 8:
				var a := TAU * i / 8
				_add(body, _ball(0.045), mat, Vector3(cos(a) * 0.24, 1.23, sin(a) * 0.24))
		6:
			_add(body, _box(Vector3(0.07, 0.24, 0.07)), mat, Vector3(0, 1.36, 0))
			_add(body, _box(Vector3(0.2, 0.07, 0.07)), mat, Vector3(0, 1.38, 0))
	# Eyes: red for black, pale cold blue for white.
	var eye_mat := glow(Color(1.0, 0.04, 0.02) if color < 0 else Color(0.25, 0.7, 1.0), 3.0)
	var eyes: Array = []
	for side in [-1.0, 1.0]:
		if t == 2:
			break
		var p := Vector3(0.065 * side, eye_y, eye_z * front)
		eyes.append(_add(body, _ball(0.028), eye_mat, p))
	root.set_meta("eyes", eyes)
	root.set_meta("piece", piece)
	return root
