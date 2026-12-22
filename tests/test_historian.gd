extends TestCase


func test_every_floor_has_a_name_and_battles_are_counted() -> void:
	for place: StringName in Scenery.PLACES:
		check(Historian.FLOORS.has(place), "%s has no name" % place)
	for pair: Array in [[1, "First"], [10, "Tenth"], [11, "11th"], [12, "12th"], [21, "21st"], [22, "22nd"], [103, "103rd"], [111, "111th"]]:
		check(Historian._ordinal(pair[0]) == pair[1], "%d is %s" % [pair[0], Historian._ordinal(pair[0])])


func test_it_counts_what_happened_to_the_player_even_as_they_become_another_cat() -> void:
	var skirmish := Skirmish.new(7, [&"normal", &"normal"], [0])
	var historian := Historian.new()
	skirmish.step(STEP, {0: Intent.new()})
	historian.watch(skirmish)
	var first: int = skirmish.seats[0]
	skirmish.events.clear()
	skirmish._hurt(skirmish.fighter_by_id(first), 1000.0, Vector2.ZERO)
	check(skirmish.seats[0] != first, "still the same cat")
	historian.watch(skirmish)
	check(historian.player_boxed == 1 and historian.boxed[0] == 1 and historian.boxed[1] == 0, "boxed %d, %s" % [historian.player_boxed, historian.boxed])


func test_there_is_something_to_say_about_any_ending() -> void:
	for winner in [-1, 0, 1]:
		var skirmish := quiet_fight()
		skirmish.winner = winner
		skirmish.finished = true
		skirmish.time = 200.0
		skirmish.squads[0].health = 1000.0
		var historian := Historian.new()
		historian.player_boxed = 1
		check(not historian.remarks(skirmish).is_empty(), "nothing about %d" % winner)
	check(not Historian.new().remarks(Endless.new(5, [0])).is_empty(), "nothing about Endless")


func test_what_it_says_is_true() -> void:
	var skirmish := quiet_fight()
	skirmish.finished = true
	skirmish.winner = 0
	skirmish.time = 200.0
	skirmish.squads[0].health = Squad.PAD_HEALTH * 0.1
	var historian := Historian.new()
	historian.player_boxed = 1
	check(historian.remarks(skirmish) == (["Our pad stood by 10%. Historians prefer a wider margin."] as Array[String]), "said %s" % [historian.remarks(skirmish)])
	historian.unpacked[1][&"tank"] = 1
	check(historian.remarks(skirmish).size() == 2, "forgot the tank")
