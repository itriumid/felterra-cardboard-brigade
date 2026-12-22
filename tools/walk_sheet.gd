extends SceneTree
## Walks a cat and a rat in one direction while they aim all around, close up, as one picture of
## twelve moments: godot --path . --script tools/walk_sheet.gd -- <path>.png

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(480, 360)
	var view := FightView.new()
	root.add_child(view)
	var skirmish := Skirmish.new(1, [&"normal", &"normal"])
	skirmish.fighters = [skirmish.fighters[0], skirmish.fighters[3]]
	skirmish.fighters[0].weapon = &"pea_shooter"
	view.show_fight(skirmish)
	view.camera.fov = 20
	var sheet := Image.create(480 * 4, 360 * 3, false, Image.FORMAT_RGB8)
	for moment in 12:
		for step in 14:
			for index in 2:
				var fighter := skirmish.fighters[index]
				fighter.previous = fighter.position
				fighter.velocity = Vector2(4.5, 0)
				fighter.position = Vector2(12.0 + (moment * 14 + step) * 0.075, 11.0 + index * 1.6)
				fighter.facing = Vector2.from_angle(TAU * (moment * 14 + step) / 168.0)
			view.draw(1.0 / 60.0, 1.0, Vector2.ZERO)
			var at := Vector3(skirmish.fighters[0].position.x, 0.4, 11.8)
			view.camera.position = at + Vector3(0, 7.5, 8.5)
			view.camera.look_at(at)
			await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(480, 360)
		sheet.blit_rect(picture, Rect2i(0, 0, 480, 360), Vector2i(moment % 4 * 480, moment / 4 * 360))
	sheet.resize(1440, 810)
	sheet.save_png(OS.get_cmdline_user_args()[0])
	quit()
