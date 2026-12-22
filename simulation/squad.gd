class_name Squad
extends RefCounted
## One side: its pad, its orders, and what its teammates have agreed to stack.

enum { FOLLOW, GUARD, GATHER, ATTACK }

const MOST := 4
## What the pad can take. The squad that loses its pad loses the fight.
const PAD_HEALTH := 2400.0
## How far from the pad's middle a hit still counts.
const PAD_RADIUS := 1.1
const ORDER_NAMES := ["Follow", "Guard", "Gather", "Attack"]

var id := 0
var corner := Vector2i.ZERO
var health := PAD_HEALTH
var most_health := PAD_HEALTH
## How many of each perk the squad has. Only Endless and Gauntlet hand them out.
var perks := {}
var heights: Array[int] = [0, 0, 0, 0]
## Whether a player leads it. Without one, its fighters choose for themselves.
var led := false
var order := GATHER
## The recipe the player asked for, or empty to let teammates choose.
var asked := &""
## What teammates are stacking.
var plan := &"pea_shooter"
var plan_age := 0.0
## Which teammate is on the way to which box, so two don't run for the same one.
var claims := {}


func center() -> Vector2:
	return Vector2(corner) + Vector2.ONE


func column_center(column: int) -> Vector2:
	return Vector2(corner) + Vector2(column % 2 + 0.5, floorf(column / 2.0) + 0.5)


func boxes() -> int:
	return heights[0] + heights[1] + heights[2] + heights[3]


## The column nearest a point that has room to add to, or a box to take. -1 when there's none.
func column_near(at: Vector2, to_lift: bool) -> int:
	var best := -1
	var best_distance := INF
	for column in 4:
		if heights[column] == (0 if to_lift else 2):
			continue
		var distance := column_center(column).distance_squared_to(at)
		if distance < best_distance:
			best = column
			best_distance = distance
	return best
