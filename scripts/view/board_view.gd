class_name BoardView
extends Node3D
## 3D board. It only draws: the ChessPosition is always the source of truth and
## sync() rebuilds the pieces from it after every animation.

signal square_clicked(sq: int)
signal splashed(colour: Color, power: float)

var pieces := {} # square -> Node3D
var camera: Camera3D
var flipped := false
var interactive := false
var menu_mode := true
var aside := 1.55 # how far the camera sits to the side of the board in a game
var yaw := 0.0
var shake := 0.0
var _t := 0.0
var _marks: Node3D
var _piece_root: Node3D
var _lamp: OmniLight3D
var _king_light: OmniLight3D
var _sun: DirectionalLight3D
var _anim: Tween
var _check_sq := -1
var _mated_sq := -1
var _dark_tile: StandardMaterial3D
var _light_tile: StandardMaterial3D
var _coords: Array = []
var _back: DirectionalLight3D
const THEMES := [[Color(0.16, 0.36, 0.2), Color(0.72, 0.74, 0.62)], [Color(0.33, 0.17, 0.08), Color(0.78, 0.62, 0.42)],
	[Color(0.12, 0.22, 0.42), Color(0.62, 0.7, 0.8)], [Color(0.2, 0.02, 0.04), Color(0.55, 0.52, 0.5)],
	[Color(0.16, 0.05, 0.28), Color(0.55, 0.45, 0.7)], [Color(0.25, 0.48, 0.6), Color(0.85, 0.93, 0.96)],
	[], # 6: the player's own colours
	[Color(0.3, 0.2, 0.03), Color(0.95, 0.76, 0.3)], [Color(0.015, 0.01, 0.03), Color(0.2, 0.12, 0.34)]]
var _picture: MeshInstance3D
var _look := ""
var hunter := 0 # colour whose captures are done by the opponent's hand and eyes
var hunter_color := Color(0.8, 0.1, 0.1)
var blood_id := "" # whose blood settings apply
var _gore: Node3D


static func square_pos(sq: int) -> Vector3:
	return Vector3(sq % 8 - 3.5, 0, 3.5 - sq / 8)


func _ready() -> void:
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.16, 0.36, 0.2)
	green.roughness = 0.6
	var white := green.duplicate()
	white.albedo_color = Color(0.72, 0.74, 0.62)
	_dark_tile = green
	_light_tile = white
	var tile := BoxMesh.new()
	tile.size = Vector3(1, 0.2, 1)
	for sq in 64:
		var m := _mesh(self, tile, white if (sq % 8 + sq / 8) % 2 else green)
		m.position = square_pos(sq) + Vector3(0, -0.1, 0)
	var frame := BoxMesh.new()
	frame.size = Vector3(9.0, 0.3, 9.0)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.09, 0.035, 0.035)
	wood.roughness = 0.35
	_mesh(self, frame, wood).position.y = -0.18
	for i in 4: # red trim
		var trim := BoxMesh.new()
		trim.size = Vector3(9.06, 0.05, 0.05)
		var t := _mesh(self, trim, PieceFactory.glow(Color(0.8, 0.02, 0.03), 1.6))
		t.rotation.y = i * PI / 2
		t.position = Vector3(0, -0.06, 4.5).rotated(Vector3.UP, i * PI / 2)
	for i in 8:
		_label("abcdefgh"[i], Vector3(i - 3.5, 0.0, 4.25))
		_label("abcdefgh"[i], Vector3(i - 3.5, 0.0, -4.25))
		_label(str(i + 1), Vector3(-4.25, 0.0, 3.5 - i))
		_label(str(i + 1), Vector3(4.25, 0.0, 3.5 - i))
	_piece_root = Node3D.new()
	add_child(_piece_root)
	_marks = Node3D.new()
	add_child(_marks)
	_gore = Node3D.new()
	add_child(_gore)
	_sun = DirectionalLight3D.new()
	_sun.rotation = Vector3(-0.95, 0.5, 0)
	_sun.light_energy = 0.6
	add_child(_sun)
	_back = DirectionalLight3D.new()
	var back := _back
	back.rotation = Vector3(-0.35, PI + 0.3, 0)
	back.light_color = Color(0.9, 0.15, 0.2)
	back.light_energy = 0.25
	add_child(back)
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(-6, 2.5, -3)
	_lamp.light_color = Color(1.0, 0.05, 0.03)
	_lamp.omni_range = 12
	_lamp.light_energy = 2.5
	add_child(_lamp)
	_king_light = OmniLight3D.new()
	_king_light.light_color = Color(1, 0, 0)
	_king_light.omni_range = 2.2
	_king_light.visible = false
	add_child(_king_light)
	camera = Camera3D.new()
	camera.fov = 45
	add_child(camera)
	set_quality(Settings.value("quality"))
	apply_look()
	Settings.changed.connect(apply_look)


## Board colours, coordinates and horror-mode lighting.
func apply_look() -> void:
	var index: int = Settings.value("board_theme")
	var theme: Array = THEMES[index] if index != 6 else [
		Color.from_string(Settings.value("board_dark"), Color.BLACK), Color.from_string(Settings.value("board_light"), Color.WHITE)]
	var tex: Texture2D = null
	var path: String = CustomAssets.boards().get(Settings.value("board_picture"), "")
	if path != "":
		tex = CustomAssets.texture(path)
	if _picture == null:
		var plane := PlaneMesh.new()
		plane.size = Vector2(8, 8)
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.6
		_picture = _mesh(self, plane, mat)
		_picture.position.y = 0.002
	_picture.visible = tex != null
	_picture.material_override.albedo_texture = tex
	_rebuild_pieces()
	_dark_tile.albedo_color = theme[0]
	_light_tile.albedo_color = theme[1]
	for l in _coords:
		l.visible = Settings.value("coords")
	var dark: bool = Settings.value("horror_mode")
	_sun.light_energy = 0.28 if dark else 0.6
	_back.light_energy = 0.55 if dark else 0.25


func set_quality(q: int) -> void:
	_sun.shadow_enabled = q >= 1


## Redraws the pieces when their look changes. A move in progress is left
## alone: sync() redraws everything when it lands.
func _rebuild_pieces() -> void:
	var look := str([Settings.value("piece_style"), Settings.value("piece_set"), Settings.value("white_color"), Settings.value("black_color")])
	if look == _look or (_anim and _anim.is_running()):
		return
	_look = look
	for sq in pieces.keys():
		var old: Node3D = pieces[sq]
		var fresh := PieceFactory.create(old.get_meta("piece"))
		fresh.position = old.position
		_piece_root.remove_child(old)
		old.queue_free()
		_piece_root.add_child(fresh)
		pieces[sq] = fresh


func _mesh(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _label(text: String, p: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = 0.005
	l.position = p
	l.rotation.x = -PI / 2
	l.modulate = Color(0.75, 0.6, 0.55)
	_coords.append(l)
	add_child(l)


func sync(pos: ChessPosition) -> void:
	if _anim:
		_anim.kill()
	for c in _piece_root.get_children():
		_piece_root.remove_child(c)
		c.queue_free()
	pieces.clear()
	for sq in 64:
		if pos.board[sq] != 0:
			var n := PieceFactory.create(pos.board[sq])
			n.position = square_pos(sq)
			_piece_root.add_child(n)
			pieces[sq] = n
	_mated_sq = -1
	_check_sq = pos.kings[0 if pos.turn == 1 else 1] if pos.in_check() else -1
	_king_light.visible = _check_sq >= 0
	if _check_sq >= 0:
		_king_light.position = square_pos(_check_sq) + Vector3(0, 0.6, 0)
		if pos.legal_moves().is_empty():
			_mated_sq = _check_sq
			var king: Node3D = pieces[_check_sq]
			create_tween().tween_property(king.get_node("body"), "rotation:z", 1.45, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Animates move m (pos is the position BEFORE the move). Await the result.
func animate(pos: ChessPosition, m: int) -> void:
	clear_marks()
	var turn := pos.turn
	var from := ChessPosition.m_from(m)
	var to := ChessPosition.m_to(m)
	var flag := ChessPosition.m_flag(m)
	var victim_sq := to - 8 * pos.turn if flag == ChessPosition.F_EP else to
	var mover: Node3D = pieces[from]
	var victim: Node3D = pieces.get(victim_sq)
	_anim = create_tween()
	var hop := 1.3 if absi(pos.board[from]) == 2 or victim else 0.25
	var a := square_pos(from)
	var b := square_pos(to)
	var path := func(k: float): mover.position = a.lerp(b, k) + Vector3(0, sin(PI * k) * hop, 0)
	var time: float = [0.65, 0.38, 0.18][Settings.value("speed")]
	_anim.tween_method(path, 0.0, 1.0, time).set_trans(Tween.TRANS_SINE)
	if flag == ChessPosition.F_CASTLE:
		var rf := to + 1 if to > from else to - 2
		var rt := to - 1 if to > from else to + 1
		_anim.parallel().tween_property(pieces[rf], "position", square_pos(rt), time)
	await get_tree().create_timer(time).timeout
	if victim and is_instance_valid(victim):
		burst(square_pos(victim_sq), Color(0.9, 0.05, 0.05) if pos.board[victim_sq] < 0 else Color(0.9, 0.85, 0.7))
		if turn == hunter:
			eye_beams(square_pos(victim_sq))
			await crush(square_pos(victim_sq), victim)
		blood(square_pos(victim_sq))
		if is_instance_valid(victim):
			victim.visible = false
		shake = maxf(shake, 0.18)
		Audio.play("capture")
	else:
		Audio.play("castle" if flag == ChessPosition.F_CASTLE else "move")


func burst(at: Vector3, color: Color, amount: int = 40) -> void:
	var p := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.07, 0.07, 0.07)
	p.mesh = mesh
	p.material_override = PieceFactory.glow(color, 1.5)
	p.amount = amount if Settings.value("quality") > 0 else amount / 3
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 70
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.5
	p.position = at + Vector3(0, 0.4, 0)
	p.emitting = true
	add_child(p)
	get_tree().create_timer(1.4).timeout.connect(p.queue_free)


## A geyser that keeps pumping for a moment after the piece is gone.
func _fountain(at: Vector3, colour: Color, power: float) -> void:
	var p := CPUParticles3D.new()
	var drop := SphereMesh.new()
	drop.radius = 0.045
	drop.height = 0.09
	drop.radial_segments = 6
	drop.rings = 3
	p.mesh = drop
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.1
	p.material_override = mat
	p.amount = [60, 140, 240][Settings.value("quality")] + mini(int(20 * power), 260)
	p.lifetime = 0.9
	p.direction = Vector3.UP
	p.spread = 14.0 + power
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 4.0 + minf(power, 14.0) * 0.25
	p.position = at + Vector3(0, 0.15, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2 + minf(power, 14.0) * 0.12).timeout.connect(func():
		p.emitting = false
		get_tree().create_timer(1.0).timeout.connect(p.queue_free))


## A puddle that spreads outwards from where the piece died.
func _pool(at: Vector3, colour: Color, power: float) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.004
	disc.radial_segments = 24
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour.darkened(0.2)
	mat.roughness = 0.05
	var pool := _mesh(_gore, disc, mat)
	pool.position = Vector3(at.x, 0.004 + randf() * 0.001, at.z)
	pool.scale = Vector3(0.1, 1, 0.1)
	var size := 0.4 + minf(power, 14.0) * 0.06
	pool.create_tween().tween_property(pool, "scale", Vector3(size, 1, size * randf_range(0.8, 1.0)), 2.0).set_ease(Tween.EASE_OUT)


## Spray, pools and stains that stay on the board for the rest of the match.
func blood(at: Vector3) -> void:
	var power: float = Settings.blood_multiplier(blood_id)
	if power <= 0:
		return
	var colour: Color = Settings.blood_colour(blood_id)
	var quality: int = Settings.value("quality")
	Audio.play("splat", randf_range(0.85, 1.15))
	if power > 2:
		Audio.play("splat", randf_range(0.6, 0.8))
	burst(at, colour, mini(int(160 * power), 1200))
	_fountain(at, colour, power)
	_pool(at, colour, power)
	# A few shades of one shared disc keeps hundreds of stains cheap.
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.006
	disc.radial_segments = 10
	var shades: Array = []
	for shade in [-0.25, 0.0, 0.2]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colour.darkened(-shade) if shade < 0 else colour.lightened(shade * 0.4)
		mat.roughness = 0.1
		shades.append(mat)
	var count := int([14, 28, 44][quality] * power)
	for i in count:
		var pool: bool = i < 3 * power
		var radius := randf_range(0.2, 0.42) if pool else randf_range(0.03, 0.13)
		var reach := randf_range(0.0, 0.3 * power) if pool else randf_range(0.2, 1.4 + power * 0.8)
		var p := at + Vector3(reach, 0, 0).rotated(Vector3.UP, randf() * TAU)
		p.x = clampf(p.x, -4.4, 4.4)
		p.z = clampf(p.z, -4.4, 4.4)
		p.y = 0.005 + randf() * 0.01
		var stain := _mesh(_gore, disc, shades[randi() % 3])
		stain.position = p
		stain.scale = Vector3(radius, 1, radius * randf_range(0.6, 1.0))
		stain.rotation.y = randf() * TAU
	var limit: int = [500, 1400, 2600][quality]
	while _gore.get_child_count() > limit:
		var old := _gore.get_child(0)
		_gore.remove_child(old)
		old.queue_free()
	splashed.emit(colour, power)


func clear_blood() -> void:
	for c in _gore.get_children():
		_gore.remove_child(c)
		c.queue_free()


## A burning rock drops from above and lands on a square.
func meteor(at: Vector3) -> void:
	var rock := SphereMesh.new()
	rock.radius = 0.28
	rock.height = 0.56
	rock.radial_segments = 8
	rock.rings = 5
	var mi := _mesh(self, rock, PieceFactory.glow(Color(1.0, 0.35, 0.02), 3.0))
	mi.position = at + Vector3(randf_range(-2.0, 2.0), 7.0, randf_range(-1.0, 1.0))
	var t := create_tween()
	t.tween_property(mi, "position", at + Vector3(0, 0.2, 0), 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func():
		burst(at, Color(1, 0.5, 0.05), 90)
		blood(at)
		mi.queue_free())


## Two beams from the opponent's side of the table to a square.
func eye_beams(target: Vector3) -> void:
	Audio.play("laser", 1.2, -4)
	var side := -1.0 if hunter < 0 else 1.0 # black sits at -Z, white at +Z
	for x in [-0.6, 0.6]:
		var from := Vector3(x, 3.2, -5.2 if side < 0 else 5.2)
		var to := target + Vector3(0, 0.4, 0)
		var beam := BoxMesh.new()
		beam.size = Vector3(0.09, 0.09, from.distance_to(to))
		var mi := _mesh(self, beam, PieceFactory.glow(Color(1, 0.05, 0.02), 4.0))
		mi.look_at_from_position((from + to) / 2, to)
		create_tween().tween_property(mi, "scale", Vector3(0.05, 0.05, 1), 0.45)
		get_tree().create_timer(0.45).timeout.connect(mi.queue_free)


## A hand reaches down, grabs the piece and squeezes it.
func crush(at: Vector3, victim: Node3D) -> void:
	var hand := Node3D.new()
	var skin := StandardMaterial3D.new()
	skin.albedo_color = hunter_color.darkened(0.45)
	skin.roughness = 0.6
	var palm := BoxMesh.new()
	palm.size = Vector3(0.8, 0.28, 0.7)
	_mesh(hand, palm, skin).position.y = 0.3
	var arm := BoxMesh.new()
	arm.size = Vector3(0.4, 2.4, 0.4)
	_mesh(hand, arm, skin).position.y = 1.6
	var fingers: Array = []
	for d in [Vector3(-0.3, 0, -0.34), Vector3(0, 0, -0.38), Vector3(0.3, 0, -0.34), Vector3(0, 0, 0.38)]:
		var finger := CapsuleMesh.new()
		finger.radius = 0.09
		finger.height = 0.75
		var f := _mesh(hand, finger, skin)
		f.position = d * 1.35 + Vector3(0, -0.05, 0)
		fingers.append(f)
	hand.position = at + Vector3(0, 4.0, 0)
	add_child(hand)
	var t := create_tween()
	t.tween_property(hand, "position:y", at.y + 0.6, 0.22).set_ease(Tween.EASE_IN)
	for f in fingers:
		t.parallel().tween_property(f, "position", f.position * Vector3(0.45, 1, 0.45), 0.22)
	await t.finished
	if is_instance_valid(victim):
		victim.scale = Vector3(1.4, 0.25, 1.4)
	shake = maxf(shake, 0.35)
	var lift := create_tween()
	lift.tween_interval(0.18)
	lift.tween_property(hand, "position:y", 6.0, 0.3)
	lift.tween_callback(hand.queue_free)


## Every piece is flung away.
func delete_board() -> void:
	clear_marks()
	for sq in pieces:
		var n: Node3D = pieces[sq]
		var t := create_tween().set_parallel()
		t.tween_property(n, "position", n.position + Vector3(randf_range(-6, 6), randf_range(3, 8), randf_range(-6, 6)), 1.1)
		t.tween_property(n, "rotation", Vector3(randf() * 9, randf() * 9, randf() * 9), 1.1)
		t.tween_property(n, "scale", Vector3.ZERO, 1.1).set_ease(Tween.EASE_IN)
	shake = 0.8


func clear_marks() -> void:
	for c in _marks.get_children():
		c.queue_free()


func mark(sq: int, color: Color, dot: bool = false) -> void:
	var mesh: Mesh
	if dot:
		var c := CylinderMesh.new()
		c.top_radius = 0.15
		c.bottom_radius = 0.15
		c.height = 0.03
		mesh = c
	else:
		var q := BoxMesh.new()
		q.size = Vector3(0.98, 0.02, 0.98)
		mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	_mesh(_marks, mesh, mat).position = square_pos(sq) + Vector3(0, 0.02, 0)


## Square under a screen point, or -1.
func pick(screen: Vector2) -> int:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	# Try the height of a piece's middle first so clicking a tall piece works.
	for h in [0.55, 0.0]:
		var hit: Vector3 = from + dir * ((h - from.y) / dir.y)
		var f := int(floor(hit.x + 4.0))
		var r := int(floor(4.0 - hit.z))
		if f >= 0 and f < 8 and r >= 0 and r < 8 and (h == 0.0 or pieces.has(r * 8 + f)):
			return r * 8 + f
	return -1


func _unhandled_input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT and not menu_mode:
		yaw = clampf(yaw - e.relative.x * 0.004 * Settings.value("mouse_sensitivity"), -0.8, 0.8)
	if interactive and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var sq := pick(e.position)
		if sq >= 0:
			square_clicked.emit(sq)


func _process(delta: float) -> void:
	_t += delta
	var base := Vector3(0, 9.4, 7.4)
	var angle := yaw + (PI if flipped else 0.0)
	var look := Vector3(0, 0, 0.45)
	if menu_mode:
		base = Vector3(0, 4.4, 9.0)
		angle = sin(_t * 0.09) * 0.7
		look = Vector3(0, 0.3, 0)
	elif Settings.value("camera_view") == 1:
		base = Vector3(0, 11.8, 0.9)
		look = Vector3(0, 0, 0.1)
	var p := base.rotated(Vector3.UP, angle)
	camera.position = p
	camera.look_at_from_position(p, look.rotated(Vector3.UP, angle if flipped else 0.0))
	camera.h_offset = -3.2 if menu_mode else aside
	if shake > 0.001 and Settings.value("shake"):
		camera.h_offset += randf_range(-shake, shake)
		camera.v_offset = randf_range(-shake, shake)
	else:
		camera.v_offset = 0
	shake = lerpf(shake, 0.0, minf(1.0, delta * 6))
	var flicker := 1.0
	if Settings.scary() and randf() < (0.05 if Settings.value("horror_mode") else 0.012):
		flicker = 0.2
	_lamp.light_energy = (2.3 + sin(_t * 2.1) * 0.8) * flicker
	_king_light.light_energy = 2.0 + sin(_t * 9) * 1.5
	for sq in pieces:
		var body: Node3D = pieces[sq].get_node("body")
		var idle := sin(_t * 1.7 + sq * 0.9)
		body.position.y = maxf(0.0, idle) * (0.09 if menu_mode else 0.012)
		body.scale.y = 1.0 + idle * 0.012
		if sq == _check_sq and sq != _mated_sq:
			body.position.x = sin(_t * 38) * 0.035
