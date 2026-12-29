class_name CustomAssets
extends RefCounted
## The player's own boards and piece sets.
## Boards: boards/<name>.png|jpg|webp. Pieces: pieces/<set>/white_pawn.png (or
## .webp / .glb) and so on. Both folders work next to the .exe or in user://.

const PIECES := ["pawn", "knight", "bishop", "rook", "queen", "king"]
const SIDES := ["white", "black"]
const IMAGE_TYPES := ["png", "jpg", "jpeg", "webp"]
const MY_SET := "My pieces"

static var _cache := {}


static func _roots(kind: String) -> Array:
	return ["user://" + kind, OS.get_executable_path().get_base_dir().path_join(kind)]


static func boards() -> Dictionary: # name -> path
	var out := {}
	for root in _roots("boards"):
		if DirAccess.dir_exists_absolute(root):
			for f in DirAccess.get_files_at(root):
				if f.get_extension().to_lower() in IMAGE_TYPES:
					out[f.get_basename()] = root.path_join(f)
	return out


static func piece_sets() -> Dictionary: # name -> folder
	var out := {}
	for root in _roots("pieces"):
		if DirAccess.dir_exists_absolute(root):
			for d in DirAccess.get_directories_at(root):
				out[d] = root.path_join(d)
	return out


static func texture(path: String) -> Texture2D:
	if not _cache.has(path):
		var img := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		_cache[path] = ImageTexture.create_from_image(img) if img and not img.is_empty() else null
	return _cache[path]


static func forget() -> void:
	for v in _cache.values():
		if v is Node:
			v.free()
	_cache.clear()


## Copies a chosen picture or model into the game's folders. "" on failure.
static func import_file(source: String, folder: String, name: String) -> String:
	var ext := source.get_extension().to_lower()
	if ext not in IMAGE_TYPES and ext != "glb":
		return ""
	if ext != "glb" and Image.load_from_file(source) == null:
		return ""
	DirAccess.make_dir_recursive_absolute(folder)
	for old in IMAGE_TYPES + ["glb"]: # one file per slot
		if FileAccess.file_exists(folder.path_join(name + "." + old)):
			DirAccess.remove_absolute(folder.path_join(name + "." + old))
	var target := folder.path_join("%s.%s" % [name, ext])
	if DirAccess.copy_absolute(source, target) != OK:
		return ""
	forget()
	return target


static func _bounds(node: Node, xform: Transform3D, out: Array) -> void:
	if node is Node3D:
		xform = xform * node.transform
	if node is MeshInstance3D and node.mesh:
		out.append(xform * node.mesh.get_aabb())
	for c in node.get_children():
		_bounds(c, xform, out)


static func _load_model(path: String) -> Node:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return null
	var scene = doc.generate_scene(state)
	if is_instance_valid(scene):
		return scene
	# Godot 4.3 hands back a freed node when the file is a single bare mesh.
	var holder := Node3D.new()
	for m in state.get_meshes():
		var part := MeshInstance3D.new()
		part.mesh = m.mesh.get_mesh()
		holder.add_child(part)
	return holder


## A node for this piece from a custom set, sized to fit a square, or null.
static func piece_node(set_name: String, piece: int, height: float) -> Node3D:
	var folder: String = piece_sets().get(set_name, "")
	if folder == "":
		return null
	var base := folder.path_join("%s_%s" % [SIDES[0 if piece > 0 else 1], PIECES[absi(piece) - 1]])
	for ext in IMAGE_TYPES:
		var tex := texture(base + "." + ext)
		if tex:
			var s := Sprite3D.new()
			s.texture = tex
			s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			s.shaded = false
			s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			s.pixel_size = minf(height * 1.15 / tex.get_height(), 0.95 / tex.get_width())
			s.position.y = tex.get_height() * s.pixel_size / 2.0
			return s
	var path := base + ".glb"
	if not FileAccess.file_exists(path):
		return null
	if not _cache.has(path):
		_cache[path] = _load_model(path)
	if _cache[path] == null:
		return null
	var model: Node3D = _cache[path].duplicate()
	var found: Array = []
	_bounds(model, Transform3D.IDENTITY, found)
	if found.is_empty():
		model.free()
		return null
	var box: AABB = found[0]
	for b in found:
		box = box.merge(b)
	var scale: float = minf(height / maxf(box.size.y, 0.001), 0.85 / maxf(maxf(box.size.x, box.size.z), 0.001))
	var holder := Node3D.new()
	holder.add_child(model)
	model.position -= Vector3(box.get_center().x, box.position.y, box.get_center().z)
	holder.scale = Vector3.ONE * scale
	holder.rotation.y = PI if piece > 0 else 0.0 # white looks up the board
	return holder
