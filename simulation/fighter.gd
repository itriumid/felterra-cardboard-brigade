class_name Fighter
extends RefCounted
## A cat of the Brigade or a rat of the gang. Both have the same numbers; only their looks differ.

const RADIUS := 0.4
const SPEED := 5.6
const CARRYING_SPEED := 4.6
const ACCELERATION := 48.0
const MOST_HEALTH := 100.0
## Health comes back this fast, once nothing has hurt them for a while.
const REST_BEFORE_HEALING := 5.0
const HEALING := 5.0
const CALMING_DOWN := 14.0
const SAFE_AFTER := 1.5

var id := 0
var squad := 0
var position := Vector2.ZERO
var previous := Vector2.ZERO
var velocity := Vector2.ZERO
var knock := Vector2.ZERO
var facing := Vector2.RIGHT
var health := MOST_HEALTH
var weapon := &"claws"
var rounds := 0
var cooldown := 0.0
var carrying := false
## A second box, for those with the back for it.
var spare := false
var stunned := 0.0
var since_hurt := 100.0
## The tank they're driving, or -1.
var driving := -1
## Beaten, and in a box calming down. A teammate recipe lets them out early.
var boxed := false
var boxed_for := 0.0
## Just out of the box: nothing hurts them for this long.
var safe := 0.0


func is_armed() -> bool:
	return weapon != &"claws"
