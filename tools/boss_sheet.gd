extends SceneTree
## The three bosses beside a cat, close up under the game's own light:
## godot --path . --script tools/boss_sheet.gd -- <path>.png

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := FightView.new()
	root.add_child(view)
	view.add_child(Shapes.block(Vector3(60, 0.1, 60), Palette.FLOOR, Vector3(0, -0.05, 0)))
	for place in Critter.BOSSES.size():
		var made := Shapes.boss(Critter.BOSSES[place])
		made.root.position = Vector3(place * 4.0, 0, 0)
		made.root.rotation.y = -0.6
		view.add_child(made.root)
	var cat := Shapes.fighter(0)
	cat.load.visible = false
	cat.root.position = Vector3(-2.6, 0, 1.0)
	view.add_child(cat.root)
	view.camera.fov = 30
	view.camera.position = Vector3(3.2, 9, 14)
	view.camera.look_at(Vector3(3.2, 0.7, 0))
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
