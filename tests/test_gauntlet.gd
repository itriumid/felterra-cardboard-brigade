extends TestCase


func test_winning_goes_on_to_a_harder_fight_with_our_perk() -> void:
	var gauntlet := Gauntlet.new(3)
	gauntlet.take(0)
	check(gauntlet.round_number == 1 and gauntlet.offers.size() == 3, "round %d, %d offers" % [gauntlet.round_number, gauntlet.offers.size()])
	var chosen := gauntlet.offers[0]
	gauntlet.pick(chosen)
	gauntlet.pick(chosen)
	var fight := gauntlet.fight()
	check(fight.squads[0].perks == {chosen: 1}, "we have %s" % fight.squads[0].perks)
	check(fight._brains[fight.living(1)[0].id].difficulty == Gauntlet.ROUNDS[1].difficulty, "the wrong difficulty")


func test_losing_once_ends_it_and_a_draw_does_not() -> void:
	var gauntlet := Gauntlet.new(3)
	gauntlet.take(-1)
	check(gauntlet.round_number == 0 and not gauntlet.lost and gauntlet.offers.is_empty(), "a draw counted")
	gauntlet.take(1)
	check(gauntlet.lost and not gauntlet.won, "it goes on")


func test_the_last_fight_wins_it_and_rats_have_what_was_promised() -> void:
	for seed_number in 20:
		var gauntlet := Gauntlet.new(seed_number)
		for round_number in Gauntlet.ROUNDS.size():
			var count := 0
			for perk: StringName in gauntlet.rat_perks:
				count += gauntlet.rat_perks[perk]
				check(not Gauntlet.NOT_FOR_RATS.has(perk) and not Gauntlet.NOT_HERE.has(perk), "rats have %s" % perk)
			check(count == Gauntlet.ROUNDS[round_number].perks, "round %d: rats have %d" % [round_number, count])
			gauntlet.take(0)
			if not gauntlet.won:
				gauntlet.pick(gauntlet.offers[0])
		check(gauntlet.won, "never won")


func test_one_squads_perks_do_nothing_for_the_other() -> void:
	var fight := quiet_fight()
	fight.gain_perk(fight.squads[1], &"hot_peas")
	fight.gain_perk(fight.squads[1], &"spare_rounds")
	fight.gain_perk(fight.squads[1], &"new_pallet")
	check(fight._damage(&"pea_shooter", 0) == Weapons.ALL[&"pea_shooter"].damage, "our peas got hotter")
	check(fight._damage(&"pea_shooter", 1) > Weapons.ALL[&"pea_shooter"].damage, "theirs did not")
	check(fight._plenty(0) == 1.0 and fight._plenty(1) == 1.5, "rounds")
	check(fight.squads[0].most_health == Squad.PAD_HEALTH and fight.squads[1].health == Squad.PAD_HEALTH + 400.0, "pads")
