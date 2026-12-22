extends SceneTree
## Draws the game's icon from its own models, a cat on the box it fought for:
## godot --path . --script tools/draw_icon.gd -- icon.png

const SIDE := 512


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var frame := SubViewport.new()
	frame.size = Vector2i(SIDE, SIDE)
	frame.msaa_3d = Viewport.MSAA_8X
	frame.own_world_3d = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(frame)
	var view := FightView.new()
	frame.add_child(view)
	for child in view.get_children():
		if child is Node3D and child != view.camera and child != view.light:
			child.visible = false
	view.add_child(Shapes.block(Vector3(60, 0.1, 60), Palette.TILE_ODD, Vector3(0, -0.05, 0)))
	var box := Shapes.model("box")
	box.scale = Vector3.ONE * 1.15
	box.rotation.y = 0.35
	view.add_child(box)
	var cat: Dictionary = Shapes.fighter(0, 0)
	cat.root.position.y = 1.07
	cat.root.rotation.y = -1.0
	cat.load.visible = false
	cat.head.rotation.y = -0.25
	view.add_child(cat.root)
	view.camera.fov = 15.5
	view.camera.position = Vector3(0, 5.2, 8.6)
	view.camera.look_at(Vector3(0.08, 1.3, 0))
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	var path := OS.get_cmdline_user_args()[0]
	var failed := frame.get_texture().get_image().save_png(path)
	print("Couldn't save %s" % path if failed else "Saved %s" % path)
	quit(1 if failed else 0)
