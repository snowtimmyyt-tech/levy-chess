class_name PieceFactory
extends RefCounted
## Builds original chess piece meshes: lathed profiles plus sculpted details.

const HEIGHTS := [0.0, 0.78, 0.98, 1.12, 0.94, 1.32, 1.46]
# [radius, height] from the base up. Turned-wood silhouettes with rings.
const BASE := [[0.0,0.0],[0.36,0.0],[0.375,0.02],[0.375,0.065],[0.35,0.09],[0.31,0.095],[0.315,0.12],[0.30,0.14],[0.25,0.15]]
const PROFILES := {
	1: [[0.21,0.18],[0.16,0.23],[0.125,0.31],[0.105,0.42],[0.105,0.45],[0.19,0.465],[0.205,0.49],[0.19,0.515],[0.11,0.53],[0.09,0.55],[0.135,0.575],[0.165,0.62],[0.175,0.665],[0.165,0.71],[0.135,0.755],[0.085,0.782],[0.0,0.793]],
	2: [[0.27,0.17],[0.285,0.20],[0.275,0.235],[0.235,0.245],[0.24,0.28],[0.22,0.31],[0.0,0.315]],
	3: [[0.22,0.19],[0.155,0.27],[0.115,0.40],[0.095,0.55],[0.095,0.61],[0.19,0.63],[0.215,0.66],[0.19,0.69],[0.11,0.70],[0.10,0.73],[0.14,0.77],[0.185,0.85],[0.18,0.91],[0.145,0.98],[0.085,1.05],[0.04,1.08],[0.035,1.095],[0.062,1.11],[0.07,1.135],[0.055,1.165],[0.0,1.175]],
	4: [[0.27,0.18],[0.235,0.22],[0.215,0.32],[0.20,0.52],[0.195,0.60],[0.215,0.63],[0.28,0.66],[0.295,0.69],[0.295,0.84],[0.28,0.855],[0.215,0.855],[0.205,0.82],[0.19,0.805],[0.0,0.80]],
	5: [[0.26,0.19],[0.17,0.30],[0.125,0.48],[0.10,0.72],[0.095,0.83],[0.20,0.85],[0.235,0.88],[0.20,0.91],[0.125,0.925],[0.12,0.96],[0.165,0.975],[0.165,1.0],[0.13,1.015],[0.15,1.08],[0.20,1.16],[0.25,1.215],[0.235,1.23],[0.17,1.21],[0.12,1.235],[0.09,1.265],[0.05,1.275],[0.06,1.30],[0.045,1.33],[0.0,1.34]],
	6: [[0.27,0.19],[0.185,0.31],[0.14,0.50],[0.115,0.76],[0.11,0.88],[0.215,0.90],[0.25,0.93],[0.215,0.96],[0.135,0.975],[0.13,1.01],[0.175,1.025],[0.175,1.05],[0.14,1.07],[0.165,1.12],[0.22,1.22],[0.23,1.245],[0.20,1.262],[0.10,1.285],[0.06,1.30],[0.0,1.305]],
}

static var _cache := {}


## Spins a profile round the Y axis. Gentle bends are shaded smoothly; sharp
## ones keep a crisp edge.
static func _lathe(profile: Array, segments: int = 56) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normals: Array = []
	for i in profile.size() - 1:
		var d := Vector2(profile[i + 1][0] - profile[i][0], profile[i + 1][1] - profile[i][1])
		normals.append(Vector2(d.y, -d.x).normalized())
	for i in profile.size() - 1:
		var n0: Vector2 = normals[i]
		var n1: Vector2 = normals[i]
		if i > 0 and normals[i].dot(normals[i - 1]) > 0.6:
			n0 = (normals[i] + normals[i - 1]).normalized()
		if i < normals.size() - 1 and normals[i].dot(normals[i + 1]) > 0.6:
			n1 = (normals[i] + normals[i + 1]).normalized()
		for s in segments:
			var a0 := TAU * s / segments
			var a1 := TAU * (s + 1) / segments
			var corners := [[i, n0, a0], [i, n0, a1], [i + 1, n1, a1], [i, n0, a0], [i + 1, n1, a1], [i + 1, n1, a0]]
			for c in corners:
				var point: Array = profile[c[0]]
				st.set_normal(Vector3(cos(c[2]) * c[1].x, c[1].y, sin(c[2]) * c[1].x))
				st.add_vertex(Vector3(cos(c[2]) * point[0], point[1], sin(c[2]) * point[0]))
	return st.commit()


## Curved battlements round the top of the rook.
static func _merlons(count: int, inner: float, outer: float, low: float, high: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var point := func(r: float, y: float, a: float) -> Vector3:
		return Vector3(cos(a) * r, y, sin(a) * r)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3):
		for v in [a, b, c, a, c, d]:
			st.add_vertex(v)
	for i in count:
		var start := TAU * i / count
		var step := TAU / count * 0.62 / 5
		for k in 5:
			var a := start + step * k
			var b := a + step
			quad.call(point.call(outer, low, a), point.call(outer, low, b), point.call(outer, high, b), point.call(outer, high, a))
			quad.call(point.call(inner, low, b), point.call(inner, low, a), point.call(inner, high, a), point.call(inner, high, b))
			quad.call(point.call(outer, high, a), point.call(outer, high, b), point.call(inner, high, b), point.call(inner, high, a))
		for edge in [start, start + step * 5]:
			quad.call(point.call(inner, low, edge), point.call(outer, low, edge), point.call(outer, high, edge), point.call(inner, high, edge))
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
			5: # obsidian and ember
				m.albedo_color = Color(0.85, 0.22, 0.05) if white else Color(0.03, 0.02, 0.04)
				m.metallic = 0.7
				m.roughness = 0.08
				m.emission_enabled = white
				m.emission = Color(0.7, 0.12, 0.0)
				m.emission_energy_multiplier = 0.35
			6: # ghost
				m.albedo_color = Color(0.95, 0.98, 1.0, 0.72) if white else Color(0.2, 0.9, 0.5, 0.6)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
				m.emission_enabled = true
				m.emission = Color(m.albedo_color, 1.0)
				m.emission_energy_multiplier = 0.45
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
		_cache[t] = _lathe(BASE + PROFILES[t])
	_add(body, _cache[t], mat)
	var eye_y: float = [0, 0.66, 0.82, 0.90, 0.74, 1.10, 1.17][t]
	var eye_z: float = [0, 0.165, 0.12, 0.175, 0.285, 0.21, 0.205][t]
	var front := -color # white faces -Z (towards black), black faces +Z
	match t:
		2:
			if not _cache.has("horse"):
				var o := PackedVector2Array()
				for p in [[-0.21,0.30],[0.19,0.30],[0.17,0.38],[0.12,0.46],[0.105,0.55],[0.15,0.60],[0.24,0.60],[0.31,0.575],[0.37,0.59],[0.40,0.65],[0.385,0.71],[0.33,0.75],[0.24,0.79],[0.18,0.85],[0.13,0.92],[0.09,0.96],[0.085,1.06],[0.02,0.975],[-0.05,0.955],[-0.13,0.92],[-0.20,0.85],[-0.25,0.75],[-0.27,0.63],[-0.265,0.50],[-0.245,0.39]]:
					o.append(Vector2(p[0], p[1]))
				_cache["horse"] = _extrude(o, 0.17)
			# Nearly side-on so the horse silhouette reads from the camera.
			var head := Node3D.new()
			head.rotation.y = -front * 0.45
			body.add_child(head)
			_add(head, _cache["horse"], mat)
			# Rounded cheeks, a mane of ridges, ears and nostrils give it depth.
			for side in [-1.0, 1.0]:
				var cheek := _add(head, _ball(0.12), mat, Vector3(0.02, 0.76, 0.055 * side))
				cheek.scale = Vector3(1.3, 1.15, 0.65)
				var neck := _add(head, _ball(0.17), mat, Vector3(-0.06, 0.50, 0.03 * side))
				neck.scale = Vector3(1.05, 1.7, 0.55)
				var muzzle := _add(head, _ball(0.075), mat, Vector3(0.29, 0.66, 0.045 * side))
				muzzle.scale = Vector3(1.35, 0.95, 0.75)
				_add(head, _lathe([[0.0,0.0],[0.045,0.0],[0.03,0.07],[0.0,0.14]], 12), mat, Vector3(0.03, 0.93, 0.055 * side), Vector3(-0.25 * side, 0, 0.1))
				_add(head, _ball(0.016), material(-color), Vector3(0.355, 0.665, 0.085 * side))
			for k in 7:
				var at := [Vector3(-0.02,0.97,0),Vector3(-0.11,0.94,0),Vector3(-0.18,0.88,0),Vector3(-0.235,0.80,0),Vector3(-0.265,0.70,0),Vector3(-0.27,0.59,0),Vector3(-0.26,0.48,0)]
				var tuft := _add(head, _ball(0.05), mat, at[k])
				tuft.scale = Vector3(1.0, 1.35, 0.8)
			for side in [-1.0, 1.0]:
				_add(head, _ball(0.03), glow(Color(1.0, 0.04, 0.02) if color < 0 else Color(0.25, 0.7, 1.0), 3.0), Vector3(0.11, 0.82, 0.125 * side))
		3:
			_add(body, _box(Vector3(0.03, 0.2, 0.36)), glow(Color(0.7, 0.05, 0.08), 0.8), Vector3(0, 0.95, 0), Vector3(0, 0, 0.6))
		4:
			if not _cache.has("merlons"):
				_cache["merlons"] = _merlons(6, 0.215, 0.29, 0.85, 0.95)
			_add(body, _cache["merlons"], mat)
		5:
			if not _cache.has("spike"):
				_cache["spike"] = _lathe([[0.0,0.0],[0.055,0.0],[0.028,0.08],[0.012,0.13],[0.0,0.135]], 14)
			for i in 9:
				var a := TAU * i / 9
				var out := Vector3(cos(a), 0, sin(a))
				var spike := _add(body, _cache["spike"], mat, out * 0.215 + Vector3(0, 1.19, 0))
				spike.quaternion = Quaternion(Vector3.UP, (Vector3.UP * 2.0 + out).normalized())
				_add(body, _ball(0.028), mat, out * 0.285 + Vector3(0, 1.33, 0))
		6:
			# Flared cross.
			_add(body, _ball(0.05), mat, Vector3(0, 1.33, 0))
			for arm in [[Vector3(0, 1.45, 0), 0.0], [Vector3(-0.07, 1.42, 0), PI / 2], [Vector3(0.07, 1.42, 0), -PI / 2]]:
				_add(body, _lathe([[0.0,-0.08],[0.022,-0.08],[0.048,0.06],[0.0,0.07]], 4), mat, arm[0], Vector3(0, 0, arm[1]))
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
