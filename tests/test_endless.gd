extends TestCase


## A run with only the player in it, and no wave coming.
func _quiet_run() -> Endless:
	var run := Endless.new(5, [0])
	for cat: Fighter in run.fighters.duplicate():
		if not run.is_player(cat.id):
			run.fighters.erase(cat)
	run.phase_time = -100000.0
	run._drop_in = 100000.0
	return run


func _rat(run: Endless, kind: StringName, at: Vector2) -> Critter:
	run._spawn(kind)
	var critter := run.critters.back() as Critter
	critter.position = at
	critter.previous = at
	return critter


func test_a_rat_finds_the_pad_from_anywhere_in_any_arena() -> void:
	for map_seed in [0, 3, 9, 27]:
		var run := Endless.new(5, [0], map_seed)
		var lost := 0
		for y in ArenaMap.SIZE.y:
			for x in ArenaMap.SIZE.x:
				var cell := Vector2i(x, y)
				if not run.map.is_solid(cell) and run._flow[y * ArenaMap.SIZE.x + x] == Vector2.ZERO:
					lost += 1
		check(lost == 0, "arena %d: no way from %d cells" % [map_seed, lost])


func test_rats_reach_the_pad_and_it_can_be_lost() -> void:
	var run := _quiet_run()
	run.fighters[0].position = Vector2(20, 2)
	_rat(run, &"runner", Vector2(30, 12))
	wait(run, 14.0)
	check(run.squads[0].health < run.squads[0].most_health, "nothing bit it")
	run._hurt_pad(run.squads[0], 100000.0)
	wait(run, 0.1)
	check(run.finished, "it goes on without a pad")


func test_a_thief_takes_a_box_and_drops_it_when_caught() -> void:
	var run := _quiet_run()
	run.fighters[0].position = Vector2(20, 2)
	run.squads[0].heights = [1, 0, 0, 0]
	var thief := _rat(run, &"thief", run.squads[0].center() + Vector2(2.0, 0))
	wait(run, 0.5)
	check(thief.loot and run.squads[0].boxes() == 0, "took nothing")
	run._hurt(thief, 1000.0)
	wait(run, 0.05)
	check(run.boxes.size() == 1 and run.critters.is_empty(), "the box is gone")


func test_shots_blasts_and_claws_reach_the_horde() -> void:
	for weapon: StringName in [&"claws", &"pea_shooter", &"stapler", &"bottle_rocket"]:
		var run := _quiet_run()
		var cat := run.fighters[0]
		cat.position = Vector2(28, 12)
		cat.weapon = weapon
		cat.rounds = 20
		var rat := _rat(run, &"bruiser", Vector2(29.2, 12))
		for step in 40:
			press(run, "fire", rat.position)
		check(rat.health < rat.most_health, "%s did nothing" % weapon)


func test_a_level_offers_three_different_perks_and_each_can_be_had() -> void:
	var run := _quiet_run()
	run.experience = run.needed()
	run._beaten(_rat(run, &"runner", Vector2(30, 12)))
	check(run.picks == 1 and run.offers.size() == 3, "%d picks, offers %s" % [run.picks, run.offers])
	check(run.offers[0] != run.offers[1] and run.offers[1] != run.offers[2] and run.offers[0] != run.offers[2], "offers repeat")
	for time in 40:
		if run.picks == 0:
			run.picks = 1
			run._offer()
		if not run.offers.is_empty():
			run.pick(run.offers[0])
	for perk: StringName in Perks.ALL:
		check(run.perks.get(perk, 0) == Perks.ALL[perk].most, "%s stops at %d" % [perk, run.perks.get(perk, 0)])


func test_strong_backs_carry_two_and_stack_them_one_by_one() -> void:
	var run := _quiet_run()
	run.perks[&"strong_back"] = 1
	var cat := run.fighters[0]
	cat.position = Vector2(20.5, 12.5)
	run._add_loose(Vector2(21.5, 12.5))
	run._add_loose(Vector2(20.5, 13.5))
	press(run, "use", Vector2(21.5, 12.5))
	press(run, "use", Vector2(20.5, 13.5))
	check(cat.carrying and cat.spare and run.boxes.is_empty(), "not carrying two")
	cat.position = run.squads[0].center() + Vector2(1.9, 0)
	press(run, "use", run.squads[0].column_center(0))
	press(run, "use", run.squads[0].column_center(1))
	check(not cat.carrying and run.squads[0].boxes() == 2, "stacked %d" % run.squads[0].boxes())


func test_a_turret_fires_until_its_roll_runs_out() -> void:
	var run := _quiet_run()
	run.fighters[0].position = run.squads[0].center() + Vector2(2, 0)
	run.squads[0].heights = [2, 1, 0, 0]
	press(run, "unpack", run.squads[0].center())
	check(run.turrets.size() == 1, "no turret")
	var rat := _rat(run, &"flattener", run.turrets[0].position + Vector2(5, 0))
	run.turrets[0].rounds = 5
	wait(run, 2.0)
	check(rat.health < rat.most_health and run.turrets.is_empty(), "still there, or never fired")


func test_every_fifth_wave_has_a_boss_and_waves_grow() -> void:
	for number in range(1, 31):
		var bosses := 0
		for kind in Endless.what_comes(number):
			bosses += 1 if Critter.BOSSES.has(kind) else 0
		check(bosses == (1 if number % 5 == 0 else 0), "wave %d has %d" % [number, bosses])
		check(Endless.what_comes(number + 1).size() >= Endless.what_comes(number).size() - 1, "wave %d shrinks" % (number + 1))


func test_records_keep_the_best() -> void:
	var path := "user://test_records.cfg"
	var records := Records.new()
	check(records.take(7, 100) and not records.take(5, 150), "wrong about what's better")
	records.write(path)
	var again := Records.new()
	again.read(path)
	DirAccess.remove_absolute(path)
	check(again.best_wave == 7 and again.most_beaten == 150, "kept %d and %d" % [again.best_wave, again.most_beaten])


func test_airmail_brings_more_boxes() -> void:
	var fallen: Array[int] = []
	for count in [0, 3]:
		var run := _quiet_run()
		run._drop_in = 0.0
		if count > 0:
			run.perks[&"airmail"] = count
		for step in 60 * 40:
			run.boxes.clear()
			run.step(STEP, {})
		fallen.append(run._drops)
	check(fallen[1] > fallen[0] * 1.5, "%d drops became %d" % [fallen[0], fallen[1]])


func test_fuller_boxes_hold_more() -> void:
	var run := _quiet_run()
	run.perks[&"spare_rounds"] = 2
	run._arm(run.fighters[0], &"pea_shooter")
	check(run.fighters[0].rounds == 2 * Weapons.ALL[&"pea_shooter"].rounds, "%d rounds" % run.fighters[0].rounds)


func test_hot_peas_only_help_the_pea_shooter() -> void:
	var run := _quiet_run()
	run.perks[&"hot_peas"] = 1
	check(run._damage(&"pea_shooter", 0) > Weapons.ALL[&"pea_shooter"].damage * 1.6, "peas are no hotter")
	check(run._damage(&"stapler", 0) == Weapons.ALL[&"stapler"].damage, "staples are")


func test_fireworks_reach_farther() -> void:
	var reached: Array[bool] = []
	for count in [0, 2]:
		var run := _quiet_run()
		if count > 0:
			run.perks[&"fireworks"] = count
		var rat := _rat(run, &"bruiser", Vector2(31.0, 12))
		run._fill_grid()
		var shot := Shot.new()
		shot.position = Vector2(28.0, 12)
		run._blast(shot, Weapons.ALL[&"bottle_rocket"])
		reached.append(rat.health < rat.most_health)
	check(reached == [false, true], "reached: %s" % [reached])


func test_two_for_one_arms_a_teammate() -> void:
	for has_it in [false, true]:
		var run := _quiet_run()
		var friend := run._add_fighter(0, &"normal")
		friend.position = Vector2(20, 2)
		if has_it:
			run.perks[&"two_for_one"] = 1
		run.fighters[0].position = run.squads[0].center() + Vector2(1.9, 0)
		run.squads[0].heights = [1, 0, 0, 0]
		press(run, "unpack", run.squads[0].center())
		check(run.fighters[0].is_armed() and friend.is_armed() == has_it, "with it %s, the friend is armed %s" % [has_it, friend.is_armed()])


func test_boxed_cats_come_back_sooner_and_armed() -> void:
	var run := _quiet_run()
	run.perks[&"quick_calm"] = 1
	run.perks[&"welcome_gift"] = 1
	run.fighters[0].boxed = true
	wait(run, Fighter.CALMING_DOWN * 0.5 + 0.2)
	check(not run.fighters[0].boxed and run.fighters[0].weapon == &"pea_shooter", "still boxed, or unarmed")


func test_handy_paws_mend_the_pad() -> void:
	var run := _quiet_run()
	run.perks[&"menders"] = 1
	run.squads[0].health = 500.0
	run.fighters[0].since_hurt = 10.0
	run.fighters[0].position = run.squads[0].center() + Vector2(1.9, 0)
	wait(run, 2.0)
	check(absf(run.squads[0].health - 510.0) < 1.0, "%.1f" % run.squads[0].health)


func test_a_heavy_box_floors_everyone_near() -> void:
	for has_it in [false, true]:
		var run := _quiet_run()
		if has_it:
			run.perks[&"heavy_boxes"] = 1
		run.fighters[0].position = Vector2(28, 12)
		run.fighters[0].facing = Vector2.RIGHT
		run.fighters[0].carrying = true
		var first := _rat(run, &"bruiser", Vector2(31, 12))
		var second := _rat(run, &"bruiser", Vector2(32.2, 12.6))
		for rat: Critter in [first, second]:
			rat.stunned = 0.6
		press(run, "throw", Vector2(33, 12))
		wait(run, 0.5)
		check(first.health < first.most_health, "missed the first")
		check((second.health < second.most_health) == has_it, "with it %s, the second was hit %s" % [has_it, not has_it])


## The whole wave can't be allowed past what the drawing has room for.
func test_no_more_rats_at_once_than_can_be_drawn() -> void:
	var run := _quiet_run()
	run.phase = Endless.WAVE
	run.wave = 40
	run.waiting = Endless.what_comes(40)
	run.squads[0].health = 1.0e9
	var most := 0
	for step in 60 * 20:
		run.step(STEP, {})
		most = maxi(most, run.critters.size())
	check(most > 150 and most <= Endless.MOST_AT_ONCE, "%d at once" % most)


## One rat stuck behind something would mean a wave that never ends.
func test_every_kind_gets_in_and_thieves_get_out_in_every_arena() -> void:
	for map_seed in [0, 2, 3, 4, 5, 6, 7, 21, 40, 60, 80, 81]:
		var run := Endless.new(5, [0], map_seed)
		for cat: Fighter in run.fighters.duplicate():
			run.fighters.erase(cat)
		run.seats.clear()
		run.phase_time = -100000.0
		run._drop_in = 100000.0
		run.squads[0].health = 1.0e9
		run.wave = 6
		for kind: StringName in Critter.KINDS:
			for time in 4:
				run._spawn(kind)
		wait(run, 45.0)
		for critter in run.critters:
			var away := critter.position.distance_to(run.squads[0].center())
			check(away < 6.0, "arena %d: a %s is still at %s" % [map_seed, critter.kind, critter.position])
			critter.loot = critter.kind == &"thief"
		# The rest would stand around the pad and pen the thieves in, which is a cat's problem to solve.
		for critter in run.critters:
			critter.boxed = not critter.loot
		wait(run, 25.0)
		for critter in run.critters:
			check(not critter.loot, "arena %d: a thief is still at %s" % [map_seed, critter.position])


func test_every_turret_gets_a_place_of_its_own_and_the_emptiest_makes_room() -> void:
	for map_seed in [0, 7, 8, 11]:
		var run := Endless.new(5, [0], map_seed)
		var cat := run.fighter_by_id(run.seats[0])
		cat.position = run.squads[0].center() + Vector2(1.9, 0)
		for facing: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP]:
			run.turrets.clear()
			cat.facing = facing
			for time in Turret.MOST:
				run.squads[0].heights = [2, 1, 0, 0] as Array[int]
				run._unpack(cat)
			check(run.turrets.size() == Turret.MOST, "arena %d: %d turrets" % [map_seed, run.turrets.size()])
			for one in run.turrets:
				check(not run.map.is_solid(Vector2i(one.position.floor())), "one stands in something solid")
				for other in run.turrets:
					check(one == other or one.position.distance_to(other.position) >= Turret.APART, "two share a place at %s" % one.position)
		var emptiest := run.turrets[2]
		emptiest.rounds = 3
		run.squads[0].heights = [2, 1, 0, 0] as Array[int]
		run._unpack(cat)
		check(run.turrets.size() == Turret.MOST and not run.turrets.has(emptiest), "the wrong one made room")
