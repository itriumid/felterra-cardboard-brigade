class_name Critter
extends Fighter
## One of the many in an Endless wave. It's a fighter to whatever aims at it or hits it, but it has
## no weapon, squad plan or thoughts to speak of: it follows the way to our pad and bites.

const KINDS := {
	&"runner": {"health": 16.0, "speed": 3.7, "bite": 7.0, "worth": 1, "size": 0.75, "hunts": 3.5},
	&"thief": {"health": 24.0, "speed": 4.3, "bite": 3.0, "worth": 2, "size": 0.8, "hunts": 0.0},
	&"bruiser": {"health": 90.0, "speed": 2.2, "bite": 16.0, "worth": 4, "size": 1.2, "hunts": 3.0},
	# The bosses, each against a different habit.
	&"collector": {"health": 700.0, "speed": 2.6, "bite": 14.0, "worth": 25, "size": 2.3, "hunts": 0.0},
	&"flattener": {"health": 720.0, "speed": 1.9, "bite": 45.0, "worth": 25, "size": 2.6, "hunts": 0.0},
	&"hunter": {"health": 800.0, "speed": 3.6, "bite": 20.0, "worth": 25, "size": 2.1, "hunts": 100.0},
}
const BOSSES: Array[StringName] = [&"collector", &"flattener", &"hunter"]
const NAMES := {&"collector": "The Collector", &"flattener": "The Flattener", &"hunter": "The Hunter"}
const BITE_EVERY := 0.9

var kind := &"runner"
var radius := 0.35
var most_health := 16.0
var bites_in := 0.0
## Which way it last decided to go.
var way := Vector2.ZERO
## How the ones around it are elbowing it aside.
var push := Vector2.ZERO
## A thief on its way out with one of our boxes.
var loot := false


func set_kind(name: StringName, toughness: float) -> void:
	kind = name
	most_health = KINDS[name].health * toughness
	health = most_health
	radius = 0.36 * float(KINDS[name].size)


func is_boss() -> bool:
	return BOSSES.has(kind)
