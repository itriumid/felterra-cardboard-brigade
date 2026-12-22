extends TestCase


func _heights(a: int, b: int, c: int, d: int) -> Array[int]:
	return [a, b, c, d]


func test_shapes_work_from_any_corner() -> void:
	for column in 4:
		var one := _heights(0, 0, 0, 0)
		one[column] = 1
		check(Recipes.made_by(one) == &"pea_shooter", "one box at %d" % column)
		one[column] = 2
		check(Recipes.made_by(one) == &"bottle_rocket", "two high at %d" % column)
	check(Recipes.made_by(_heights(1, 1, 1, 1)) == &"teammate", "a layer")
	check(Recipes.made_by(_heights(2, 2, 2, 2)) == &"tank", "a cube")
	check(Recipes.made_by(_heights(0, 2, 2, 0)) == &"hair_dryer", "two columns")
	check(Recipes.made_by(_heights(2, 1, 0, 0)) == &"", "a step makes nothing")
	check(Recipes.made_by(_heights(0, 0, 0, 0)) == &"", "nothing makes nothing")


func test_every_recipe_can_be_reached_by_its_own_steps() -> void:
	for recipe in Recipes.ALL:
		var heights := _heights(0, 0, 0, 0)
		for box in 8:
			var column := Recipes.next_column(heights, recipe)
			if column < 0:
				break
			heights[column] += 1
		check(Recipes.made_by(heights) == recipe, "%s ends as %s" % [recipe, heights])


func test_every_stack_can_still_become_something() -> void:
	for code in 81:
		var heights := _heights(code % 3, code / 3 % 3, code / 9 % 3, code / 27)
		check(Recipes.can_become(heights, &"tank"), "%s is a dead end" % [heights])
