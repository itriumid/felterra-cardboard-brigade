class_name Difficulty
extends RefCounted
## How well the game's own fighters play. It changes how they think, never their health, their
## damage or how many boxes they get.
##
## leads is how much of a target's movement they aim ahead of. More isn't better: targets circle and
## turn back, and leading them fully lost nearly three fights in four against leading them by 0.6.
##
## keeps_away is knowing better than to stand in front of a hair dryer.

const ALL := {
	&"easy": {"name": "Easy", "reaction": 0.5, "aim_error": 0.2, "leads": 0.0, "steals": false, "planning_noise": 4.0, "focus": false, "dodges": 0.0, "keeps_away": false},
	&"normal": {"name": "Normal", "reaction": 0.3, "aim_error": 0.1, "leads": 0.6, "steals": true, "planning_noise": 1.0, "focus": false, "dodges": 0.15, "keeps_away": false},
	&"hard": {"name": "Hard", "reaction": 0.15, "aim_error": 0.04, "leads": 0.6, "steals": true, "planning_noise": 0.0, "focus": true, "dodges": 0.35, "keeps_away": true},
}
