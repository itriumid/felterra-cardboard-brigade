class_name Turret
extends RefCounted
## A tape dispenser on a tin, firing at whatever comes near until the roll runs out.

const REACH := 8.5
const ROUNDS := 150
const MOST := 4
## How far apart two of them stand, so neither hides the other.
const APART := 1.5

var id := 0
var squad := 0
var position := Vector2.ZERO
var facing := Vector2.RIGHT
var rounds := ROUNDS
var cooldown := 0.0
