extends TestCase


func _armed_fight() -> Skirmish:
	var skirmish := quiet_fight()
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	player.position = Vector2(12.5, 12.0)
	player.weapon = &"pea_shooter"
	player.rounds = 40
	return skirmish


func _rat(skirmish: Skirmish, at: Vector2, which := 0) -> Fighter:
	var rats: Array[Fighter] = []
	for fighter in skirmish.fighters:
		if fighter.squad == 1:
			rats.append(fighter)
	rats[which].boxed = false
	rats[which].position = at
	return rats[which]


func test_a_trackpad_gets_more_help_than_a_mouse() -> void:
	var skirmish := _armed_fight()
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	var rat := _rat(skirmish, Vector2(7.0, 12.0))
	var off := player.position + Vector2.LEFT.rotated(deg_to_rad(10.0)) * 2.5
	var controller := PlayerController.new()
	controller.aiming = "mouse"
	check(controller.aim_point(skirmish, player, off) == off, "a mouse aim was moved")
	controller.aiming = "trackpad"
	check(controller.aim_point(skirmish, player, off).is_equal_approx(rat.position), "a trackpad aim wasn't")
	check(controller.aim_point(skirmish, player, player.position + Vector2.RIGHT * 5.0).x > player.position.x, "it turned the cat around")


func test_automatic_aim_finds_the_nearest_it_can_see_and_holds_on() -> void:
	var skirmish := _armed_fight()
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	var near := _rat(skirmish, Vector2(9.0, 12.0), 0)
	var far := _rat(skirmish, Vector2(12.5, 17.0), 1)
	var hidden := _rat(skirmish, Vector2(16.5, 12.0), 2)
	var controller := PlayerController.new()
	controller.aiming = "automatic"
	controller.aim_point(skirmish, player, Vector2.ZERO)
	check(controller.target == near.id, "aimed at %d" % controller.target)
	far.position = Vector2(12.5, 15.0)
	controller.aim_point(skirmish, player, Vector2.ZERO)
	check(controller.target == near.id, "let go too soon")
	near.boxed = true
	far.boxed = true
	controller.aim_point(skirmish, player, Vector2.ZERO)
	check(controller.target != hidden.id, "aimed through a wall")


func test_automatic_aim_stacks_what_was_asked_for() -> void:
	var skirmish := quiet_fight()
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	var squad := skirmish.squads[0]
	player.position = squad.center() + Vector2(1.9, 0)
	var controller := PlayerController.new()
	controller.aiming = "automatic"
	for recipe in Recipes.ALL:
		squad.heights = [0, 0, 0, 0]
		squad.asked = recipe
		for box in 8:
			if Recipes.next_column(squad.heights, recipe) < 0:
				break
			player.carrying = true
			press(skirmish, "use", controller.aim_point(skirmish, player, Vector2.ZERO))
		check(Recipes.made_by(squad.heights) == recipe, "%s became %s" % [recipe, squad.heights])


func test_no_control_is_ever_left_without_a_key() -> void:
	var settings := Settings.new()
	settings.move_key("use", KEY_W)
	check(settings.key_of("use") == KEY_W and settings.key_of("move_up") == KEY_E, "not traded")
	settings.move_key("use", KEY_F3)
	check(settings.key_of("use") == KEY_W, "took a key that can't be moved")
	var seen := {}
	for action: String in InputActions.NAMES:
		check(not seen.has(settings.key_of(action)), "%s shares a key" % action)
		seen[settings.key_of(action)] = true
