extends SceneTree
## Mashes every control at random in every mode, looking for engine errors and for anything the
## rules say can't happen. --runs=<count> --seed=<first> --minutes=<of play in each>

func _init() -> void:
	var options := {"runs": "6", "seed": "1", "minutes": "4"}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		options[parts[0]] = parts[1]
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var wrong := {}
	var played := 0.0
	var happened := {}
	for number in int(options.runs):
		var seed_number := int(options.seed) + number
		var random := RandomNumberGenerator.new()
		random.seed = seed_number
		var seats: Array[int] = [0]
		if number % 2 == 0:
			seats.append(0)
			seats.append(0)
		var fight: Skirmish
		if number % 3 == 0:
			fight = Endless.new(seed_number, seats, seed_number % 5)
			(fight as Endless).wave = random.randi_range(0, 14)
		else:
			fight = Skirmish.new(seed_number, [&"normal", &"hard"], seats, seed_number % 5)
			for perk: StringName in Perks.ALL:
				if random.randf() < 0.5:
					fight.gain_perk(fight.squads[random.randi_range(0, 1)], perk)
		# Mashing loses fast, and a lost fight never gets to its tanks and bosses.
		for squad in fight.squads:
			squad.most_health *= 8.0
			squad.health = squad.most_health
		var intents := {}
		for step in int(float(options.minutes) * 3600.0):
			for seat: int in fight.seats:
				if step % 7 == seat or not intents.has(seat):
					intents[seat] = _mash(random, fight)
				elif intents[seat].use or intents[seat].swap:
					intents[seat].use = false
					intents[seat].swap = false
			fight.step(1.0 / 60.0, intents)
			var run := fight as Endless
			if run and run.picks > 0 and random.randf() < 0.01:
				run.pick(run.offers[random.randi_range(0, run.offers.size() - 1)])
			for event in fight.events:
				happened[event.kind] = happened.get(event.kind, 0) + 1
			_look(fight, wrong)
			if fight.finished:
				break
		played += fight.time
	for what: String in wrong:
		print("FAILED  %s, %d times" % [what, wrong[what]])
	print("%d kinds of wrong, %d engine errors in %.0f minutes of play: %s" % [wrong.size(), errors.count(), played / 60.0, happened])
	quit(1 if errors.count() > 0 or not wrong.is_empty() else 0)


## Often near the pads, where most of the rules are.
func _mash(random: RandomNumberGenerator, fight: Skirmish) -> Intent:
	var intent := Intent.new()
	intent.move = Vector2.from_angle(random.randf() * TAU) * random.randf_range(0.0, 1.5)
	intent.aim = Vector2(random.randf_range(-5, 45), random.randf_range(-5, 29))
	if random.randf() < 0.5:
		var goal := fight.squads[0].center()
		if not fight.boxes.is_empty() and random.randf() < 0.5:
			goal = fight.boxes[random.randi_range(0, fight.boxes.size() - 1)].position
		intent.aim = goal
		intent.move = Vector2(20, 12).direction_to(goal) if random.randf() < 0.3 else intent.move
	intent.fire = random.randf() < 0.4
	intent.use = random.randf() < 0.4
	intent.throw = random.randf() < 0.1
	intent.unpack = random.randf() < 0.1
	intent.swap = random.randf() < 0.05
	intent.next_plan = random.randf() < 0.05
	intent.order = random.randi_range(0, 3) if random.randf() < 0.05 else -1
	return intent


func _look(fight: Skirmish, wrong: Dictionary) -> void:
	var inside := Rect2(Vector2.ZERO, Vector2(ArenaMap.SIZE))
	var everyone: Array[Fighter] = fight.fighters.duplicate()
	everyone.append_array(fight.critters)
	for fighter in everyone:
		if not fighter.position.is_finite() or not inside.has_point(fighter.position):
			_note(wrong, "someone left the arena")
		elif not fighter.boxed and fighter.driving < 0 and fight.map.is_wall(Vector2i(fighter.position)):
			_note(wrong, "someone is inside a wall")
		if fighter.spare and not fighter.carrying:
			_note(wrong, "a second box without a first")
		if not fighter.boxed and fighter.health <= 0.0:
			_note(wrong, "someone fights on with no health")
	for squad in fight.squads:
		var members := 0
		for fighter in fight.fighters:
			members += 1 if fighter.squad == squad.id else 0
		if members > 4:
			_note(wrong, "a squad of %d" % members)
		for height in squad.heights:
			if height < 0 or height > 2:
				_note(wrong, "a stack %d high" % height)
		if squad.health > squad.most_health:
			_note(wrong, "a pad with more than all its health")
	var drivers := {}
	for fighter in fight.fighters:
		if fighter.driving >= 0:
			if drivers.has(fighter.driving):
				_note(wrong, "two drivers in a tank")
			drivers[fighter.driving] = true
			if fight.tank_by_id(fighter.driving) == null:
				_note(wrong, "driving a tank that's gone")
	var seated := {}
	for seat: int in fight.seats:
		if seated.has(fight.seats[seat]):
			_note(wrong, "two players in one cat")
		seated[fight.seats[seat]] = true
	if fight.boxes.size() > 60:
		_note(wrong, "over sixty boxes about")


func _note(wrong: Dictionary, what: String) -> void:
	wrong[what] = wrong.get(what, 0) + 1
