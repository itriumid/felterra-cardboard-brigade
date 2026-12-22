extends SceneTree
## Lays every model out close up, under the game's own light, and saves a picture:
## godot --path . --script tools/model_sheet.gd -- <path>.png

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := FightView.new()
	root.add_child(view)
	for child in view.get_children():
		if child is Node3D and child != view.camera and child != view.light:
			child.visible = false
	view.add_child(Shapes.block(Vector3(60, 0.1, 60), Palette.FLOOR, Vector3(0, -0.05, 0)))
	var place := 0
	for name: String in ["cat_ginger", "rat_slate", "cat_calico", "rat_umber", "box", "pea_shooter", "stapler", "bottle_rocket", "tank_cats", "tank_rats", "paint_can", "toolbox", "bricks", "level", "pad_cats"]:
		var made := Shapes.model(name)
		made.position = Vector3(place % 5 * 2.7, 0, place / 5 * 2.7)
		if name in ["pea_shooter", "stapler", "bottle_rocket"]:
			made.position.y = 0.4
		made.rotation.y = -0.7 if place < 2 else (2.4 if place < 4 else -0.5)
		view.add_child(made)
		place += 1
	view.camera.fov = 24
	view.camera.position = Vector3(5.4, 10.5, 15.5)
	view.camera.look_at(Vector3(5.4, 0.2, 2.6))
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
