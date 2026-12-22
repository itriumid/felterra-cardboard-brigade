extends SceneTree
## Plays whole fights with no players and no screen, and says who won, how long they took, what was
## unpacked and whether anybody got stuck.
## Options, after --: --matches=<count>, --left=<difficulty>, --right=<difficulty>, --seed=<first>,
## --maps=1 for a generated arena in each, or --map=<number> for the same one every time.

func _init() -> void:
	var options := {"matches": "60", "left": "normal", "right": "normal", "seed": "1", "maps": "0", "map": "0"}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	var wins := {0: 0, 1: 0, -1: 0}
	var lengths: Array[float] = []
	var made := {}
	var winners_made := {}
	var counts := {}
	var stuck := 0
	var spent := 0
	var steps := 0
	var worst := 0
	for number in int(options.matches):
		var skirmish := Skirmish.new(int(options.seed) + number, [StringName(options.left), StringName(options.right)], [], int(options.map) + int(options.maps) * (int(options.seed) + number))
		var still := {}
		var here := []
		while not skirmish.finished:
			var before := Time.get_ticks_usec()
			skirmish.step(1.0 / 60.0, {})
			var took := Time.get_ticks_usec() - before
			spent += took
			worst = maxi(worst, took)
			steps += 1
			for event in skirmish.events:
				counts[event.kind] = counts.get(event.kind, 0) + 1
				if event.kind == &"unpack":
					made[event.recipe] = made.get(event.recipe, 0) + 1
					here.append([event.squad, event.recipe])
			for fighter in skirmish.fighters:
				var walking: bool = skirmish._brains[fighter.id].goal in [&"gather", &"deliver", &"steal", &"unpack", &"board"]
				var mark: Dictionary = still.get_or_add(fighter.id, {"at": fighter.position, "for": 0.0})
				if fighter.boxed or not walking or fighter.stunned > 0.0 or fighter.position.distance_to(mark.at) > 0.6:
					mark.at = fighter.position
					mark.for = 0.0
				else:
					mark.for += 1.0 / 60.0
					if mark.for > 5.0:
						stuck += 1
						if stuck <= 5:
							print("stuck: match %d at %.0f s, %s at %s, carrying %s, plan %s, pad %s" % [number, skirmish.time, skirmish._brains[fighter.id].goal, fighter.position, fighter.carrying, skirmish.squads[fighter.squad].plan, skirmish.squads[fighter.squad].heights])
						mark.for = 0.0
		wins[skirmish.winner] += 1
		lengths.append(skirmish.time)
		for entry in here:
			if entry[0] == skirmish.winner:
				winners_made[entry[1]] = winners_made.get(entry[1], 0) + 1
	lengths.sort()
	print("%s against %s: left %d, right %d, draws %d" % [options.left, options.right, wins[0], wins[1], wins[-1]])
	print("length: shortest %.0f s, middle %.0f s, longest %.0f s" % [lengths[0], lengths[lengths.size() / 2], lengths[-1]])
	print("unpacked: ", made, "\n  by winners: ", winners_made)
	print("events: ", counts)
	print("stuck for 5 s: %d; a step: %.3f ms on average, %.2f ms at worst" % [stuck, spent / 1000.0 / steps, worst / 1000.0])
	quit()
