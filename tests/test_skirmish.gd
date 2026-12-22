extends TestCase


func test_the_arena_is_the_same_for_both_sides() -> void:
	var map := ArenaMap.new()
	var uneven := 0
	for y in ArenaMap.SIZE.y:
		for x in ArenaMap.SIZE.x:
			if map.is_solid(Vector2i(x, y)) != map.is_solid(ArenaMap.SIZE - Vector2i.ONE - Vector2i(x, y)):
				uneven += 1
	check(uneven == 0, "%d cells differ" % uneven)
	for wide: bool in [false, true]:
		check(map.path(Vector2(8, 12), Vector2(32, 12), wide).size() > 10, "no way across, wide: %s" % wide)


func test_generated_arenas_are_fair_and_all_different() -> void:
	var seen := {}
	var pieces := 0
	for number in range(1, 151):
		var map := ArenaMap.new(number)
		check(map.problem() == "", "arena %d: %s" % [number, map.problem()])
		pieces += map.pieces.size()
		seen[map.walls.hex_encode()] = true
		for y in ArenaMap.SIZE.y:
			for x in ArenaMap.SIZE.x:
				if map.is_wall(Vector2i(x, y)) != map.is_wall(ArenaMap.SIZE - Vector2i.ONE - Vector2i(x, y)):
					check(false, "arena %d isn't even at %d, %d" % [number, x, y])
	check(seen.size() == 150, "only %d of 150 differ" % seen.size())
	check(pieces / 150.0 > 7.0, "too empty: %.1f pieces" % (pieces / 150.0))


func test_a_box_is_lifted_stacked_and_unpacked() -> void:
	var skirmish := quiet_fight()
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	var squad := skirmish.squads[0]
	player.position = squad.center() + Vector2(1.8, 0)
	skirmish._add_loose(player.position + Vector2(0.8, 0))
	press(skirmish, "use", player.position + Vector2(1, 0))
	check(player.carrying and skirmish.boxes.is_empty(), "not lifted")
	press(skirmish, "use", squad.column_center(1))
	check(not player.carrying and squad.heights[1] == 1, "not stacked where aimed: %s" % [squad.heights])
	press(skirmish, "unpack", squad.center())
	check(player.weapon == &"pea_shooter" and squad.boxes() == 0, "not unpacked")


func test_a_box_can_be_stolen() -> void:
	var skirmish := quiet_fight()
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	skirmish.squads[1].heights[0] = 1
	player.position = skirmish.squads[1].center() - Vector2(1.8, 0)
	press(skirmish, "use", skirmish.squads[1].center())
	check(player.carrying and skirmish.squads[1].boxes() == 0, "not stolen")


func test_a_box_thrown_at_the_pad_stacks_and_at_a_rat_stuns() -> void:
	var skirmish := quiet_fight()
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	player.position = skirmish.squads[0].center() + Vector2(4.5, 0)
	player.carrying = true
	press(skirmish, "throw", skirmish.squads[0].center())
	wait(skirmish, 1.0)
	check(skirmish.squads[0].boxes() == 1, "didn't land on the pad")
	var rat := skirmish.fighters.back() as Fighter
	rat.boxed = false
	rat.position = player.position + Vector2(2.5, 0)
	player.carrying = true
	var intent := Intent.new()
	intent.aim = rat.position
	intent.throw = true
	skirmish._brains[rat.id]._until_thinking = 1000.0
	skirmish.step(STEP, {0: intent})
	wait(skirmish, 0.25)
	check(rat.stunned > 0.0 and rat.health < Fighter.MOST_HEALTH, "the rat didn't notice")


func test_shots_stop_at_walls() -> void:
	var skirmish := quiet_fight()
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	var rat := skirmish.fighters.back() as Fighter
	rat.boxed = false
	skirmish._brains[rat.id]._until_thinking = 1000.0
	player.position = Vector2(8.0, 6.5)
	rat.position = Vector2(12.0, 6.5)
	player.weapon = &"pea_shooter"
	player.rounds = 10
	for shot in 40:
		press(skirmish, "fire", rat.position)
	check(player.rounds < 10, "never fired")
	check(rat.health == Fighter.MOST_HEALTH, "shot through a wall")


func test_ammunition_runs_out_into_claws() -> void:
	var skirmish := quiet_fight()
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	player.weapon = &"stapler"
	player.rounds = 1
	press(skirmish, "fire", player.position + Vector2(5, 0))
	check(player.weapon == &"claws", "still %s" % player.weapon)


func test_a_beaten_player_becomes_a_teammate_and_the_cat_comes_back() -> void:
	var skirmish := Skirmish.new(3, [&"normal", &"normal"], [0])
	var first: int = skirmish.seats[0]
	var cat := skirmish.fighter_by_id(first)
	skirmish._hurt(cat, 1000.0)
	check(cat.boxed and skirmish.seats[0] != first, "still playing the beaten cat")
	wait(skirmish, Fighter.CALMING_DOWN + 0.1)
	check(not cat.boxed, "never let out")


func test_a_whole_squad_can_be_boxed_and_the_player_gets_back_in() -> void:
	var skirmish := Skirmish.new(3, [&"normal", &"normal"], [0])
	for cat in skirmish.living(0):
		skirmish._hurt(cat, 1000.0)
	check(skirmish.living(0).is_empty() and not skirmish.finished, "the fight should go on")
	wait(skirmish, Fighter.CALMING_DOWN + 0.1)
	check(not skirmish.fighter_by_id(skirmish.seats[0]).boxed, "the player is left in a box")


func test_losing_the_pad_loses_the_fight() -> void:
	var skirmish := quiet_fight()
	skirmish._hurt_pad(skirmish.squads[1], Squad.PAD_HEALTH)
	wait(skirmish, 0.1)
	check(skirmish.finished and skirmish.winner == 0, "winner is %d" % skirmish.winner)


func test_a_full_squad_turns_a_teammate_away_and_keeps_the_boxes() -> void:
	var skirmish := Skirmish.new(3, [&"normal", &"normal"], [0])
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	player.position = skirmish.squads[0].center() + Vector2(2, 0)
	for wanted: int in [4, 4]:
		skirmish.squads[0].heights = [1, 1, 1, 1]
		skirmish._unpack(player)
		check(skirmish.living(0).size() == wanted, "%d cats" % skirmish.living(0).size())
	check(skirmish.squads[0].boxes() == 4, "the boxes are gone")


func test_a_tank_takes_the_hits_and_lets_its_driver_out() -> void:
	var skirmish := quiet_fight()
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	player.position = skirmish.squads[0].center() + Vector2(2, 0)
	skirmish.squads[0].heights = [2, 2, 2, 2]
	press(skirmish, "unpack", skirmish.squads[0].center())
	check(skirmish.tanks.size() == 1, "no tank")
	press(skirmish, "use", player.position + Vector2(1, 0))
	check(player.driving >= 0, "not aboard")
	skirmish._hurt_tank(skirmish.tanks[0], 1000.0)
	check(player.driving < 0 and player.health == Fighter.MOST_HEALTH and skirmish.tanks.is_empty(), "went down with it")


func test_supplies_are_even_while_nobody_moves() -> void:
	var skirmish := quiet_fight()
	skirmish._drop_in = 0.0
	wait(skirmish, 20.0)
	var sides := [0, 0]
	for box in skirmish.boxes:
		if box.position.x < 18.0:
			sides[0] += 1
		elif box.position.x > 22.0:
			sides[1] += 1
	check(sides[0] == sides[1] and sides[0] > 3, "sides got %s" % [sides])


func test_teammates_leave_a_stack_the_player_asked_for() -> void:
	var skirmish := Skirmish.new(11, [&"normal", &"normal"], [0])
	skirmish.squads[0].asked = &"teammate"
	skirmish.squads[0].heights = [1, 1, 1, 1]
	var opened := false
	for step in 600:
		skirmish.step(STEP, {})
		for event in skirmish.events:
			opened = opened or (event.kind == &"unpack" and event.squad == 0)
	check(not opened, "they unpacked it")


func test_fights_end_and_the_same_seed_plays_the_same() -> void:
	var ends: Array = []
	for run in 2:
		var skirmish := Skirmish.new(21, [&"normal", &"hard"])
		while not skirmish.finished and skirmish.time < Skirmish.TIME_LIMIT + 1.0:
			skirmish.step(STEP, {})
		check(skirmish.finished, "never ended")
		ends.append([skirmish.time, skirmish.winner, skirmish.squads[0].health])
	check(ends[0] == ends[1], "%s" % [ends])


## Sidestepping is what sets the difficulties apart, so it has to follow them.
func test_harder_fighters_step_out_of_the_way_more_often() -> void:
	check(Difficulty.ALL[&"easy"].dodges == 0.0, "easy dodges")
	check(Difficulty.ALL[&"normal"].dodges < Difficulty.ALL[&"hard"].dodges, "normal dodges as much as hard")
	var hits := {}
	for difficulty: StringName in [&"easy", &"hard"]:
		hits[difficulty] = 0
		for time in 60:
			var skirmish := Skirmish.new(time + 1, [&"normal", difficulty], [0])
			var target := skirmish.living(1)[0]
			for fighter: Fighter in skirmish.fighters.duplicate():
				if fighter != target and not skirmish.is_player(fighter.id):
					skirmish.fighters.erase(fighter)
			target.position = Vector2(30, 12)
			var shot := Shot.new()
			shot.id = 100000
			shot.squad = 0
			shot.weapon = &"bottle_rocket"
			shot.position = Vector2(26, 12)
			shot.velocity = Vector2.RIGHT * Weapons.ALL[&"bottle_rocket"].speed
			shot.left = 20.0
			skirmish.shots.append(shot)
			wait(skirmish, 1.0)
			hits[difficulty] += 1 if target.health < Fighter.MOST_HEALTH else 0
	check(hits[&"easy"] > 20 and hits[&"hard"] < hits[&"easy"] * 0.85, "hit, of 60: %s" % hits)


## The quick way out of push_out has to agree with looking at every cell.
func test_skipping_the_look_around_changes_nothing() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 4
	for map_seed in [0, 3, 8]:
		var map := ArenaMap.new(map_seed)
		var roomy := map._roomy.duplicate()
		var none := PackedByteArray()
		none.resize(roomy.size())
		check(roomy.count(1) > roomy.size() / 4, "arena %d is hardly ever roomy" % map_seed)
		for time in 3000:
			var at := Vector2(random.randf_range(-1, 41), random.randf_range(-1, 25))
			var radius := random.randf_range(0.2, 0.99)
			map._roomy = roomy
			var quick := map.push_out(at, radius)
			map._roomy = none
			if quick != map.push_out(at, radius):
				check(false, "arena %d, %s: differs" % [map_seed, at])
				return


func test_the_hair_dryer_catches_everyone_in_front_and_nobody_else() -> void:
	var skirmish := quiet_fight()
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	player.position = Vector2(28, 12)
	player.weapon = &"hair_dryer"
	player.rounds = 50
	var rats: Array[Fighter] = []
	for fighter in skirmish.fighters:
		if fighter.squad == 1:
			fighter.boxed = false
			fighter.boxed_for = 0.0
			fighter.stunned = 5.0
			rats.append(fighter)
	rats[0].position = Vector2(30, 12.5)
	rats[1].position = Vector2(31, 11.3)
	rats[2].position = Vector2(26.5, 12)
	press(skirmish, "fire", Vector2(32, 12))
	check(rats[0].health < Fighter.MOST_HEALTH and rats[1].health < Fighter.MOST_HEALTH, "missed someone in front")
	check(rats[2].health == Fighter.MOST_HEALTH, "hit someone behind")
	check(rats[0].knock.x > 0.0, "pushed nobody")
	check(player.rounds == 49, "%d left" % player.rounds)


func test_hot_air_stops_at_a_wall() -> void:
	var skirmish := quiet_fight()
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	var rat: Fighter = null
	for fighter in skirmish.fighters:
		if fighter.squad == 1 and rat == null:
			rat = fighter
	rat.boxed = false
	rat.stunned = 5.0
	# The thin wall at 15 stands between them.
	player.position = Vector2(14.4, 12)
	rat.position = Vector2(16.6, 12)
	player.weapon = &"hair_dryer"
	player.rounds = 50
	press(skirmish, "fire", rat.position)
	check(rat.health == Fighter.MOST_HEALTH, "through a wall")


func test_everyone_finds_the_way_home_from_anywhere() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	for map_seed in [0, 95, 7, 12]:
		var skirmish := quiet_fight()
		skirmish.map = ArenaMap.new(map_seed)
		var walker := skirmish.fighter_by_id(skirmish.seats[0])
		var brain: Brain = skirmish._brains[walker.id]
		var home := skirmish.squads[0].center() + Vector2(2, 0)
		var starts: Array[Vector2] = [Vector2(12.94458, 14.39614)]
		for time in 24:
			starts.append(Vector2(random.randf_range(0.5, 39.5), random.randf_range(0.5, 23.5)))
		for start in starts:
			walker.position = skirmish.map.push_out(start, Fighter.RADIUS)
			walker.velocity = Vector2.ZERO
			var began := walker.position
			var steps := 0
			while walker.position.distance_to(home) > 1.0 and steps < 60 * 25:
				var intent := Intent.new()
				brain._path_age += STEP
				brain._walk(skirmish, walker, intent, home)
				skirmish.step(STEP, {0: intent})
				steps += 1
			check(steps < 60 * 25, "arena %d: from %s got no closer than %s" % [map_seed, began, walker.position])


## Seen in a real fight: a tank parked by the end of a wall, and its own teammate walking into it.
func test_walkers_go_around_a_parked_tank() -> void:
	for at: Vector2 in [Vector2(13.66, 14.8), Vector2(13.4, 15.1), Vector2(13.2, 15.7), Vector2(14.1, 14.8)]:
		var skirmish := quiet_fight()
		skirmish.map = ArenaMap.new(95)
		var walker := skirmish.fighter_by_id(skirmish.seats[0])
		var brain: Brain = skirmish._brains[walker.id]
		var tank := Tank.new()
		tank.id = 100000
		tank.position = at
		tank.previous = at
		skirmish.tanks.append(tank)
		walker.position = Vector2(12.94458, 14.39614)
		var goal := Vector2(20.5, 14.5)
		var steps := 0
		while walker.position.distance_to(goal) > 1.5 and steps < 60 * 8:
			var intent := Intent.new()
			brain._path_age += STEP
			brain._rounding -= STEP
			brain._walk(skirmish, walker, intent, goal)
			skirmish.step(STEP, {0: intent})
			steps += 1
		check(steps < 60 * 8, "tank at %s: got to %s" % [at, walker.position])


## Seen in a real fight: one cat firing rockets from the end of a wall, at the very edge of their reach,
## and another who couldn't get past with a box.
func test_a_carrier_gets_past_a_teammate_who_holds_a_corner() -> void:
	for start: Vector2 in [Vector2(26.96, 14.68), Vector2(26.95, 14.6), Vector2(27.0, 14.75)]:
		var skirmish := Skirmish.new(7, [&"normal", &"normal"], [0, 0], 7)
		skirmish._drop_in = 100000.0
		for rat in skirmish.living(1):
			rat.boxed = true
			rat.boxed_for = -100000.0
		var carrier := skirmish.fighter_by_id(skirmish.seats[0])
		var gunner := skirmish.fighter_by_id(skirmish.seats[1])
		for cat: Fighter in skirmish.fighters.duplicate():
			if cat.squad == 0 and cat != carrier and cat != gunner:
				skirmish.fighters.erase(cat)
		carrier.position = start
		carrier.carrying = true
		gunner.position = Vector2(26.22, 14.4)
		gunner.weapon = &"bottle_rocket"
		var steps := 0
		while carrier.position.x > 24.0 and steps < 60 * 5:
			gunner.rounds = 6
			var walk := Intent.new()
			var hold := Intent.new()
			for each: Fighter in [carrier, gunner]:
				skirmish._brains[each.id]._path_age += STEP
			skirmish._brains[carrier.id]._walk(skirmish, carrier, walk, skirmish.squads[0].center())
			skirmish._brains[gunner.id]._siege(skirmish, gunner, hold)
			skirmish.step(STEP, {0: walk, 1: hold})
			steps += 1
		check(steps < 60 * 5, "from %s only got to %s" % [start, carrier.position])


## A hit is shown on screen, never felt in the paws: peas may push, but nobody stops for them.
func test_peas_say_who_hit_whom_and_never_stun() -> void:
	var skirmish := Skirmish.new(5, [&"normal", &"normal"])
	var cat := skirmish.fighters[0]
	var rat := skirmish.fighters.filter(func(one: Fighter) -> bool: return one.squad == 1)[0] as Fighter
	var shot := Shot.new()
	shot.shooter = cat.id
	shot.position = rat.position - Vector2(0.5, 0)
	shot.velocity = Vector2(18, 0)
	shot.left = 5.0
	skirmish.shots.append(shot)
	skirmish.events.clear()
	skirmish._step_shots(1.0 / 60.0)
	var hits := skirmish.events.filter(func(event: Dictionary) -> bool: return event.kind == &"hurt")
	check(hits.size() == 1, "%d hits" % hits.size())
	if hits.size() == 1:
		check(hits[0].shooter == cat.id and hits[0].who == rat.id and hits[0].weapon == &"pea_shooter", "wrong names: %s" % hits[0])
		check(hits[0].way.is_equal_approx(Vector2.RIGHT), "pushed %s" % hits[0].way)
	check(rat.stunned == 0.0, "a pea stunned them")
