class_name Weapons
extends RefCounted
## What each weapon does. Distances are in boxes and times in seconds. Claws are what's left when
## the ammunition runs out.

const ALL := {
	&"claws": {"damage": 14.0, "every": 0.45, "reach": 1.5, "rounds": 0},
	&"pea_shooter": {"damage": 9.0, "every": 0.26, "reach": 12.0, "speed": 18.0, "spread": 0.03, "rounds": 45},
	&"stapler": {"damage": 5.5, "every": 0.1, "reach": 8.0, "speed": 21.0, "spread": 0.12, "rounds": 70},
	&"bottle_rocket": {"damage": 42.0, "every": 1.2, "reach": 14.0, "speed": 12.0, "spread": 0.0, "blast": 2.0, "rounds": 6},
	# Hot air has no shots: everyone in front, as wide as cone, is hurt and pushed back.
	&"hair_dryer": {"damage": 4.5, "every": 0.1, "reach": 4.6, "cone": 0.45, "push": 2.2, "rounds": 110},
	&"tape": {"damage": 7.0, "every": 0.16, "reach": 9.0, "speed": 20.0, "spread": 0.06, "rounds": 0},
	&"cannon": {"damage": 38.0, "every": 1.0, "reach": 14.0, "speed": 14.0, "spread": 0.0, "blast": 1.9, "rounds": 0},
}
