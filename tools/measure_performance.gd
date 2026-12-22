extends SceneTree
## Measures what a frame of a busy fight costs the graphics card and the processor, under each
## preset. Frame rates are capped by some systems, so time is what's measured, not frames.
## godot --path . --script tools/measure_performance.gd -- [--size=1920x1080] [--seconds=6]
## [--horde=200], which measures that many rats crowding the pad in Endless instead of a squad fight,
## and [--picture=<path>.png], which saves the last frame, to check it measured what it should have

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var options := {"size": "1920x1080", "seconds": "6", "horde": "0", "picture": ""}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		options[parts[0]] = parts[1]
	var size: PackedStringArray = options.size.split("x")
	# Drawn into a picture of exactly that size, whatever the window or the screen is.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(int(size[0]), int(size[1]))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var view := FightView.new()
	viewport.add_child(view)
	RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), true)
	print("%s, %s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), options.size])
	for test: Array in [["low", {}], ["medium", {}], ["high", {}], ["high", {"upscaler": "fsr2", "render_scale": 0.67}]]:
		var settings := Settings.new()
		settings.change("preset", test[0])
		for key: String in test[1]:
			settings.change(key, test[1][key])
		settings.values.vertical_sync = false
		settings.put_graphics_into_effect(viewport, view.light, view.environment)
		view.debris_on = settings.values.debris
		var skirmish := _crowd(int(options.horde)) if int(options.horde) > 0 else Skirmish.new(5, [&"normal", &"normal"])
		for step in 60 * (12 if skirmish is Endless else 25):
			_keep_going(skirmish)
			skirmish.step(1.0 / 60.0, {})
		view.show_fight(skirmish)
		if skirmish is Endless:
			view.watched = skirmish.squads[0].center() + Vector2(3, 0)
		var graphics: Array[float] = []
		var drawing: Array[float] = []
		# The first frames build shaders, which can take longer than the measuring does.
		for frame in 30:
			await process_frame
			view.draw(1.0 / 60.0, 0.5, Vector2.ZERO)
		var until := Time.get_ticks_msec() + int(float(options.seconds) * 1000.0)
		while Time.get_ticks_msec() < until:
			await process_frame
			_keep_going(skirmish)
			skirmish.step(1.0 / 60.0, {})
			view.take_events()
			var before := Time.get_ticks_usec()
			view.draw(1.0 / 60.0, 0.5, Vector2.ZERO)
			drawing.append((Time.get_ticks_usec() - before) / 1000.0 + RenderingServer.viewport_get_measured_render_time_cpu(viewport.get_viewport_rid()))
			graphics.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport.get_viewport_rid()))
		graphics = graphics.slice(20)
		drawing = drawing.slice(20)
		graphics.sort()
		drawing.sort()
		var calls := RenderingServer.viewport_get_render_info(viewport.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		print("%-7s %-22s graphics %.2f ms, worst 1%% %.2f   processor %.2f ms, worst 1%% %.2f   %d draw calls" % [
			test[0], "" if test[1].is_empty() else "with FSR 2 at 67%", graphics[graphics.size() / 2], graphics[graphics.size() * 99 / 100],
			drawing[drawing.size() / 2], drawing[drawing.size() * 99 / 100], calls])
	if options.picture != "":
		viewport.get_texture().get_image().save_png(options.picture)
	quit()


## Keeps a crowd's four cats on their feet and firing rockets.
func _keep_going(skirmish: Skirmish) -> void:
	if skirmish is Endless:
		for cat in skirmish.living(0):
			cat.health = Fighter.MOST_HEALTH
			if not cat.is_armed():
				skirmish._arm(cat, &"bottle_rocket")


## A wave that never thins out, biting a pad that never breaks.
func _crowd(count: int) -> Endless:
	var run := Endless.new(3, [])
	run.phase = Endless.WAVE
	run.wave = 8
	for index in count:
		run._spawn([&"runner", &"runner", &"thief", &"bruiser"][index % 4])
	for critter in run.critters:
		critter.health = 1.0e9
	run.squads[0].health = 1.0e9
	return run
