extends SceneTree
## Plays Endless with no players and no screen: how far a squad gets, what beat it, and what a step
## costs. --runs=<count>, --seed=<first>, --maps=1; or --horde=<count> to measure that many rats
## crowding the pad, which is as expensive as they get.

func _init() -> void:
	var options := {"runs": "6", "seed": "1", "maps": "0", "horde": "0", "minutes": "20"}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		options[parts[0]] = parts[1]
	if int(options.horde) > 0:
		_measure(int(options.horde))
	else:
		_play(options)
	quit()


func _play(options: Dictionary) -> void:
	for number in int(options.runs):
		var run := Endless.new(int(options.seed) + number, [], int(options.maps) * (int(options.seed) + number))
		var made := {}
		var lows: Array[String] = []
		var worst := 0
		while not run.finished and run.time < float(options.minutes) * 60.0:
			var before := Time.get_ticks_usec()
			run.step(1.0 / 60.0, {})
			worst = maxi(worst, Time.get_ticks_usec() - before)
			while run.picks > 0:
				run.pick(run.offers[0])
			for event in run.events:
				if event.kind == &"unpack":
					made[event.recipe] = made.get(event.recipe, 0) + 1
				elif event.kind == &"wave_over":
					lows.append("%d%%" % (100.0 * run.squads[0].health / run.squads[0].most_health))
		print("run %d: wave %d, %.0f s, level %d, %d beaten, worst step %.1f ms\n  pad after each wave: %s\n  unpacked: %s" % [
			number, run.wave, run.time, run.level, run.beaten, worst / 1000.0, " ".join(lows), made])


func _measure(count: int) -> void:
	var run := Endless.new(3, [])
	run.phase = Endless.WAVE
	run.wave = 8
	for index in count:
		run._spawn([&"runner", &"runner", &"thief", &"bruiser"][index % 4])
	for critter in run.critters:
		critter.health = 1.0e9
	run.squads[0].health = 1.0e9
	var took: Array[int] = []
	for step in 60 * 30:
		for cat in run.living(0):
			cat.health = 100.0
			if step % 120 == 0:
				run._arm(cat, &"bottle_rocket")
		var before := Time.get_ticks_usec()
		run.step(1.0 / 60.0, {})
		if step > 60 * 14:
			took.append(Time.get_ticks_usec() - before)
	took.sort()
	print("%d rats at the pad, four cats firing rockets: %.2f ms a step, worst 1%% %.2f ms" % [count, took[took.size() / 2] / 1000.0, took[took.size() * 99 / 100] / 1000.0])
