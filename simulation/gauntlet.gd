class_name Gauntlet
extends RefCounted
## Six squad fights in a row, each in a new arena, with a perk to pick after every one we win. The
## rats think better as it goes on and pick perks from the same deck, so nothing they have is
## something we couldn't. Lose once and it's over.

const ROUNDS := [
	{"difficulty": &"easy", "perks": 0},
	{"difficulty": &"easy", "perks": 1},
	{"difficulty": &"normal", "perks": 1},
	{"difficulty": &"hard", "perks": 1},
	{"difficulty": &"hard", "perks": 2},
	{"difficulty": &"hard", "perks": 4},
]
## More boxes fall for both sides alike, so that one is no help here.
const NOT_HERE: Array[StringName] = [&"airmail"]
## Only a player knows what to do with a second box.
const NOT_FOR_RATS: Array[StringName] = [&"strong_back"]

## The tools try others.
var rounds: Array = ROUNDS
## Counted from zero.
var round_number := 0
var won := false
var lost := false
var perks := {}
var rat_perks := {}
var offers: Array[StringName] = []
var random := RandomNumberGenerator.new()


func _init(seed_number: int, other_rounds: Array = ROUNDS) -> void:
	random.seed = seed_number
	rounds = other_rounds
	_draw_rat_perks()


func fight(player_squads: Array[int] = [0]) -> Skirmish:
	var made := Skirmish.new(random.randi_range(1, 1 << 30), [&"normal", rounds[round_number].difficulty], player_squads, random.randi_range(1, 1 << 30))
	for side in 2:
		var has: Dictionary = [perks, rat_perks][side]
		for perk: StringName in has:
			for time: int in has[perk]:
				made.gain_perk(made.squads[side], perk)
	return made


## What a finished fight means. A draw is fought again.
func take(winner: int) -> void:
	if winner == 1:
		lost = true
	elif winner == 0 and round_number == rounds.size() - 1:
		won = true
	elif winner == 0:
		round_number += 1
		_draw_rat_perks()
		offers = Perks.offer(perks, _deck(NOT_HERE), random)


func pick(perk: StringName) -> void:
	if offers.has(perk):
		perks[perk] = perks.get(perk, 0) + 1
		offers.clear()


func _draw_rat_perks() -> void:
	rat_perks.clear()
	for time: int in rounds[round_number].perks:
		var drawn := Perks.offer(rat_perks, _deck(NOT_HERE + NOT_FOR_RATS), random)
		rat_perks[drawn[0]] = rat_perks.get(drawn[0], 0) + 1


func _deck(without: Array[StringName]) -> Array:
	return Perks.ALL.keys().filter(func(perk: StringName) -> bool: return not without.has(perk))
