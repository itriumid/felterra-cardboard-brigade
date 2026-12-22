class_name Shot
extends RefCounted
## Something fired, until it hits or runs out of reach.

const RADIUS := 0.12

var id := 0
var squad := 0
var weapon := &"pea_shooter"
## Who fired it, or -1 for a turret.
var shooter := -1
var position := Vector2.ZERO
var previous := Vector2.ZERO
var velocity := Vector2.ZERO
var left := 0.0
