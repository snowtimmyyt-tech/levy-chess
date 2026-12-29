extends SceneTree
## Renders every piece in a row: godot -s tools/preview_pieces.gd -- out.png
func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.2, 0.24)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.45, 0.42, 0.45)
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	world.add_child(sun)
	for side in [1, -1]:
		for t in 6:
			var n: Node3D = load("res://scripts/view/piece_factory.gd").create((t + 1) * side)
			n.position = Vector3(t * 1.0 - 2.5, 0.0 if side > 0 else -1.8, 0)
			n.rotation.y = 0.0 if side < 0 else PI
			world.add_child(n)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.3, 7.2)
	cam.fov = 35
	world.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, -0.2, 0))
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
