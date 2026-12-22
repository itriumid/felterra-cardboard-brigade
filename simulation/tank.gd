class_name Tank
extends RefCounted
## A roller skate with a cannon on it. It takes the hits meant for whoever drives it.

const RADIUS := 0.8
const SPEED := 3.8
const ACCELERATION := 14.0
const MOST_HEALTH := 260.0

var id := 0
var squad := 0
var position := Vector2.ZERO
var previous := Vector2.ZERO
var velocity := Vector2.ZERO
var facing := Vector2.RIGHT
var health := MOST_HEALTH
var cooldown := 0.0
## Who's driving, or -1.
var driver := -1
