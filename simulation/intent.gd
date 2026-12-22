class_name Intent
extends RefCounted
## What someone wants their fighter to do for one step. Players, the game's own fighters and, later,
## players online all steer through this, so the simulation never knows who is holding the wheel.

## Which way to walk, no longer than 1.
var move := Vector2.ZERO
## The point on the ground being aimed at.
var aim := Vector2.ZERO
## Held down.
var fire := false
## Pressed this step: lift, stack, put down, board or leave a tank.
var use := false
var throw := false
var unpack := false
## Take over the next teammate.
var swap := false
## A new order for the squad, or -1 for none.
var order := -1
## Ask teammates to stack the next recipe on the list.
var next_plan := false
