extends TestCase


func _size(name: String) -> AABB:
	var model := Shapes.model(name)
	var all := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		all = all.merge(mesh.transform * mesh.mesh.get_aabb())
	model.free()
	return all


## Nobody can walk through a wall, so nothing on one may stand out past where the fight stops.
func test_walls_stay_behind_the_edge() -> void:
	var names := ["cut_wall"]
	for place: StringName in Scenery.PLACES:
		for side: String in ["north", "west", "east"]:
			names.append("%s_%s" % [place, side])
	for name: String in names:
		var box := _size(name)
		check(box.end.z <= Scenery.WALL_BACK + 0.02, "%s stands %.2f out" % [name, box.end.z])
		check(box.position.y > -0.05, "%s goes under the floor" % name)
		check(box.size.x >= (ArenaMap.SIZE.x if name.ends_with("north") or name == "cut_wall" else ArenaMap.SIZE.y), "%s leaves a gap" % name)


## What's drawn is what's solid: pieces fill their footprint, give or take a paw.
func test_pieces_fill_their_footprints() -> void:
	var sizes := {"square": Vector2(2, 2), "thin": Vector2(5, 1), "five": Vector2(5, 2), "small": Vector2(1, 1)}
	for place: StringName in Scenery.PLACES:
		for shape: String in sizes:
			var full: Vector2 = sizes[shape]
			for name: String in Scenery.PLACES[place][shape]:
				for skin in range(1, Scenery.SKINS.get(name, 1) + 1):
					var box := _size(name if skin == 1 else "%s_%d" % [name, skin])
					check(box.size.x > full.x * 0.88 and box.size.z > full.y * 0.84, "%s leaves gaps: %s" % [name, box.size])
					check(box.size.x < full.x * 1.05 + 0.05 and box.size.z < full.y * 1.05 + 0.05, "%s sticks out: %s" % [name, box.size])
					check(box.end.y > 0.9, "%s is too low to hide behind: %.2f" % [name, box.end.y])


func test_nothing_comes_up_twice_before_everything_has() -> void:
	var scenery := Scenery.new()
	var names: Array = Scenery.PLACES[&"kitchen"].square
	for round_number in 3:
		var seen := {}
		for draw in names.size():
			var name := scenery._deal("square", names)
			seen[name.rstrip("0123456789").trim_suffix("_")] = true
		check(seen.size() == names.size(), "only %d of %d came up" % [seen.size(), names.size()])


## Litter isn't solid, so it has to look like something to walk over.
func test_litter_lies_flat() -> void:
	for place: StringName in Scenery.PLACES:
		for name: String in Scenery.PLACES[place].clutter:
			check(_size(name).end.y < 0.25, "%s is %.2f tall" % [name, _size(name).end.y])
