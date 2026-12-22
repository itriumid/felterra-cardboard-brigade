class_name Box
extends RefCounted
## A box on the floor or in the air. Boxes being carried or stacked aren't objects of their own: a
## fighter knows it's carrying, and a pad knows how high it is.

enum { FALLING, THROWN, LOOSE }

## How far up supplies start, and how long they take to land.
const DROP_HEIGHT := 14.0
const DROP_TIME := 1.4

var id := 0
var state := FALLING
var position := Vector2.ZERO
var previous := Vector2.ZERO
var height := 0.0
var previous_height := 0.0
var from := Vector2.ZERO
var to := Vector2.ZERO
var time := 0.0
var duration := DROP_TIME
## Whose throw it is.
var squad := -1
