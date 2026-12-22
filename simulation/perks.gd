class_name Perks
extends RefCounted
## What a level in Endless, or a fight won in Gauntlet, offers. They change what stacking gets us,
## and each lasts for the run.

const ALL := {
	&"strong_back": {"name": "Strong backs", "text": "Everyone carries two boxes.", "most": 1},
	&"airmail": {"name": "Airmail", "text": "Boxes fall a quarter more often.", "most": 3},
	&"spare_rounds": {"name": "Fuller boxes", "text": "Weapons and turrets come with half as much again.", "most": 3},
	&"hot_peas": {"name": "Hot peas", "text": "Pea shooters hit two thirds harder.", "most": 2},
	&"fireworks": {"name": "Fireworks", "text": "Rockets and cannons blast a third wider.", "most": 2},
	&"two_for_one": {"name": "Two for one", "text": "Unpacking a weapon arms a teammate too.", "most": 1},
	&"quick_calm": {"name": "Quick to calm", "text": "Boxed cats are back in half the time.", "most": 1},
	&"welcome_gift": {"name": "Welcome gift", "text": "Cats come out of their box with a pea shooter.", "most": 1},
	&"new_pallet": {"name": "A better pallet", "text": "The pad takes 400 more, and is mended now.", "most": 4},
	&"menders": {"name": "Handy paws", "text": "Cats beside the pad mend it.", "most": 2},
	&"heavy_boxes": {"name": "Heavy boxes", "text": "A thrown box knocks down everyone it lands among.", "most": 1},
}

## Three different ones, or as many as are left, from those a squad can still take.
static func offer(have: Dictionary, from: Array, random: RandomNumberGenerator) -> Array[StringName]:
	var possible: Array[StringName] = []
	for perk: StringName in from:
		if have.get(perk, 0) < ALL[perk].most:
			possible.append(perk)
	var offered: Array[StringName] = []
	while offered.size() < 3 and not possible.is_empty():
		offered.append(possible.pop_at(random.randi_range(0, possible.size() - 1)))
	return offered


## What a squad has, for reading: "Hot peas and Airmail (2)".
static func names(have: Dictionary) -> String:
	var said: Array[String] = []
	for perk: StringName in have:
		said.append(ALL[perk].name + (" (%d)" % have[perk] if have[perk] > 1 else ""))
	if said.size() < 2:
		return "".join(said)
	return ", ".join(said.slice(0, -1)) + " and " + said[-1]
