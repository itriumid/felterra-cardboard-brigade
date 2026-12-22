class_name Recipes
extends RefCounted
## What each shape of stack unpacks into. A shape is the height of the pad's four columns, tallest
## first, so it doesn't matter which corner a stack starts from.

const ALL: Array[StringName] = [&"pea_shooter", &"stapler", &"bottle_rocket", &"first_aid", &"hair_dryer", &"teammate", &"tank"]
## Endless adds one more.
const WITH_TURRET: Array[StringName] = [&"pea_shooter", &"stapler", &"bottle_rocket", &"first_aid", &"turret", &"hair_dryer", &"teammate", &"tank"]
const SHAPES := {
	&"pea_shooter": [1, 0, 0, 0],
	&"stapler": [1, 1, 0, 0],
	&"bottle_rocket": [2, 0, 0, 0],
	&"first_aid": [1, 1, 1, 0],
	&"turret": [2, 1, 0, 0],
	&"hair_dryer": [2, 2, 0, 0],
	&"teammate": [1, 1, 1, 1],
	&"tank": [2, 2, 2, 2],
}
const NAMES := {
	&"pea_shooter": "Pea shooter",
	&"stapler": "Stapler",
	&"bottle_rocket": "Bottle rockets",
	&"first_aid": "First aid",
	&"turret": "Tape turret",
	&"hair_dryer": "Hair dryer",
	&"teammate": "Teammate",
	&"tank": "Roller-skate tank",
}
const WEAPONS: Array[StringName] = [&"pea_shooter", &"stapler", &"bottle_rocket", &"hair_dryer"]


static func shape_of(heights: Array[int]) -> Array[int]:
	var shape := heights.duplicate()
	shape.sort()
	shape.reverse()
	return shape


## What a stack makes, or an empty name when it makes nothing.
static func made_by(heights: Array[int], known := ALL) -> StringName:
	var shape := shape_of(heights)
	for recipe in known:
		if shape == Array(SHAPES[recipe], TYPE_INT, &"", null):
			return recipe
	return &""


## Whether adding boxes, and never taking any away, can still turn a stack into the recipe.
static func can_become(heights: Array[int], recipe: StringName) -> bool:
	var shape := shape_of(heights)
	for column in 4:
		if shape[column] > SHAPES[recipe][column]:
			return false
	return true


static func boxes_needed(heights: Array[int], recipe: StringName) -> int:
	var count := 0
	for column in 4:
		count += int(SHAPES[recipe][column]) - heights[column]
	return count


## Which column the next box goes on to work toward the recipe, or -1.
static func next_column(heights: Array[int], recipe: StringName) -> int:
	for column in 4:
		var after := heights.duplicate()
		after[column] += 1
		if can_become(after, recipe):
			return column
	return -1
