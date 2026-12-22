class_name Historian
extends RefCounted
## Watches a fight and writes it up afterward, far too seriously. Everything they say is true: a line is
## only picked when what it claims happened.

## What each arena is called in the books.
const FLOORS := {&"garage": "Garage Floor", &"kitchen": "Kitchen Floor", &"living_room": "Living Room Rug"}

## By squad.
var stacked: Array[int] = [0, 0]
var stolen: Array[int] = [0, 0]
var boxed: Array[int] = [0, 0]
var unpacked: Array[Dictionary] = [{}, {}]
## How often the player was put in a box.
var player_boxed := 0

## Who the player was before this step. Being boxed moves them to another cat at once.
var _was := -1


## Call after each step, while its events are still there.
func watch(skirmish: Skirmish) -> void:
	for event in skirmish.events:
		match event.kind:
			&"stack":
				stacked[event.squad] += 1
			&"steal":
				var thief := skirmish.fighter_by_id(event.by)
				if thief:
					stolen[thief.squad] += 1
			&"unpack":
				var made := unpacked[event.squad]
				made[event.recipe] = made.get(event.recipe, 0) + 1
			&"boxed":
				var who := skirmish.fighter_by_id(event.who)
				if who:
					boxed[who.squad] += 1
				if event.who == _was:
					player_boxed += 1
	_was = skirmish.seats.get(0, -1)


## What each side did, ours first, for a fight with two sides.
func tally(skirmish: Skirmish) -> Array[Array]:
	var left: Array[String] = []
	for squad in skirmish.squads:
		left.append("%d%%" % ceili(squad.health / squad.most_health * 100.0))
	return [
		["Pad left", left[0], left[1]],
		["Boxes stacked", stacked[0], stacked[1]],
		["Boxes stolen", stolen[0], stolen[1]],
		["Opponents boxed", boxed[1], boxed[0]],
	]


static func title(floor_name: StringName, number: int) -> String:
	return "The %s Battle of the %s" % [_ordinal(number), FLOORS[floor_name]]


## One thing worth remembering about a fight.
func remark(skirmish: Skirmish, random: RandomNumberGenerator) -> String:
	var said := remarks(skirmish)
	return said[random.randi_range(0, said.size() - 1)]


## Everything true that could be said. What rarely happens crowds out what could be said of any fight.
func remarks(skirmish: Skirmish) -> Array[String]:
	var said: Array[String] = []
	var ours: Dictionary = unpacked[0]
	var theirs: Dictionary = unpacked[1]
	var pad := ceili(skirmish.squads[0].health / skirmish.squads[0].most_health * 100.0)
	if ours.get(&"tank", 0) > 0:
		said.append("We went to war on roller skates. The sources insist it was planned.")
	if theirs.get(&"tank", 0) > 0:
		said.append("The rats built a tank. Our scholars had said they couldn't, and have been spoken to.")
	if ours.get(&"hair_dryer", 0) >= 2:
		said.append("Survivors speak of a hot wind, and of how good everyone's fur looked.")
	if stolen[0] >= 3:
		said.append("%d boxes changed sides that day. The rats say stolen. We say reorganized." % stolen[0])
	if player_boxed >= 4:
		said.append("You were put in a box %d times. It's said you had begun to furnish it." % player_boxed)
	if skirmish is Endless:
		if (skirmish as Endless).wave >= 10:
			said.append("They came in their hundreds. We had tape.")
	else:
		if skirmish.winner == 0 and pad <= 20:
			said.append("Our pad stood by %d%%. Historians prefer a wider margin." % pad)
		if skirmish.winner == 0 and pad >= 90:
			said.append("Our pad was barely scratched, which is more than our sofas can say.")
		if skirmish.finished and skirmish.time < 150.0:
			said.append("It was over so quickly that several of us are still on our way there.")
		if stolen[1] >= 3:
			said.append("The rats took %d boxes from our pad. Negotiations for their return have stalled." % stolen[1])
		if player_boxed == 0 and skirmish.time > 60.0:
			said.append("You were never once put in a box, which for a cat takes real discipline.")
	if not said.is_empty():
		return said
	if skirmish is Endless:
		return ["The pad fell. The boxes, being boxes, took no side.", "No cat ran. Several strolled."]
	match skirmish.winner:
		0:
			return ["Great empires have been built on less than cardboard. Not many.", "The cats napped where they stood. This was also the plan before the battle."]
		1:
			return ["It wasn't a defeat, our generals explain, but a nap with witnesses.", "The rats celebrated until dinner, which was also ours."]
	return ["Nobody won. Both sides have since published memoirs saying otherwise."]


static func _ordinal(number: int) -> String:
	var words := ["First", "Second", "Third", "Fourth", "Fifth", "Sixth", "Seventh", "Eighth", "Ninth", "Tenth"]
	if number <= words.size():
		return words[number - 1]
	var ending: String = "th" if number % 100 in [11, 12, 13] else {1: "st", 2: "nd", 3: "rd"}.get(number % 10, "th")
	return "%d%s" % [number, ending]
