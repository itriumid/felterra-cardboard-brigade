class_name TestCase
extends RefCounted

const STEP := 1.0 / 60.0

var checks := 0
var failures: Array[String] = []


func check(passed: bool, what: String) -> void:
	checks += 1
	if not passed:
		failures.append(what)


## A fight with a player in the first cat, and nobody else moving.
func quiet_fight() -> Skirmish:
	var skirmish := Skirmish.new(7, [&"normal", &"normal"], [0])
	var player := skirmish.fighter_by_id(skirmish.seats[0])
	for fighter: Fighter in skirmish.fighters.duplicate():
		if fighter.squad == 0 and fighter != player:
			skirmish.fighters.erase(fighter)
	for fighter in skirmish.living(1):
		fighter.boxed = true
		fighter.boxed_for = -100000.0
	skirmish._drop_in = 100000.0
	return skirmish


func press(skirmish: Skirmish, action: String, aim: Vector2) -> void:
	var intent := Intent.new()
	intent.aim = aim
	intent.set(action, true)
	skirmish.step(STEP, {0: intent})


func wait(skirmish: Skirmish, seconds: float) -> void:
	for step in roundi(seconds / STEP):
		skirmish.step(STEP, {})
