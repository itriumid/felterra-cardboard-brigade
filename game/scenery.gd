class_name Scenery
extends RefCounted
## Builds the room a fight happens in: the floor, what stands on it, what lines its edge, and what's
## been left lying about. Only the pieces are solid, and each fills its footprint; the rest is there to
## be looked at. The same arena always comes out the same.

## Each place's floor, sunlight and things. Pieces go by their footprint: square, one deep, five long,
## and the rest in lengths of two. A window is where its light falls, how large, how it's turned, and
## how many panes it has.
const PLACES := {
	&"garage": {
		"square": ["paint_can", "battery", "bricks", "flower_pot", "spray_cans", "rope", "oil_can", "cinder", "crate"],
		"thin": ["level", "timber", "pipes", "ladder"],
		"five": ["toolbox", "drill_case", "cement_sack"],
		"small": ["spray_can", "screw_jar"],
		"clutter": ["screw", "nut", "leaf", "screw", "leaf", "rag"],
		"sun": Color("ffedcc"),
		"window": {"at": Vector2(13, 15), "size": Vector2(10.0, 17.0), "turn": 0.42, "panes": Vector2(1, 1)},
	},
	&"kitchen": {
		"square": ["food_tin", "butter", "sponge", "apple", "teapot", "muffin", "cheese", "tea_box", "honey_jar"],
		"thin": ["pasta", "foil_box", "baguette", "rolling_pin"],
		"five": ["cereal", "toaster", "loaf", "egg_box"],
		"small": ["pepper_mill", "spice_jar", "egg_cup"],
		"clutter": ["crumbs", "bottle_cap", "crumbs", "note", "crumbs"],
		"sun": Color("fff2d6"),
		"window": {"at": Vector2(20, 12), "size": Vector2(12.0, 9.0), "turn": -0.36, "panes": Vector2(2, 2)},
	},
	&"living_room": {
		"square": ["mug", "clock", "toy_brick", "yarn", "plant_pot", "candle", "puzzle_cube", "letter_blocks", "camera"],
		"thin": ["remote", "dominoes", "pencils", "tapes"],
		"five": ["book", "speaker", "board_games", "slipper"],
		"small": ["chess_piece", "spool", "die", "bottle"],
		"clutter": ["crayon", "button", "puzzle_piece", "puzzle_piece", "crumbs", "note"],
		"sun": Color("ffe8c4"),
		"window": {"at": Vector2(25, 12), "size": Vector2(13.0, 11.0), "turn": 0.3, "panes": Vector2(3, 1)},
	},
}
## How many colors a thing comes in, as built by tools/build_models.py.
const SKINS := {
	"paint_can": 3, "toolbox": 2, "drill_case": 2, "spray_can": 3, "food_tin": 3, "cereal": 3, "pasta": 2, "spice_jar": 3, "mug": 3, "book": 3,
	"toy_brick": 3, "yarn": 2, "spool": 3, "candle": 2,
}
## Rows of small things in one arena, before they'd be all there is to see.
const MOST_ROWS := 2
## Of the larger litter, one or two is a mess and ten is a pattern.
const AT_MOST := {"rag": 2, "note": 3, "leaf": 5, "puzzle_piece": 5}
## The floor that's drawn, which runs in under the walls.
const ROOM := Rect2(-2, -2, 44, 29)
## How far behind the edge a wall stands: about a whisker.
const WALL_BACK := 0.3
## What a surface is made of, as in tools/build_models.py.
const TIMBER := 0.2
const CLOTH := 0.4
const STONE := 0.5
const PLAIN := 1.0

static var _parts := {}

var _tool := SurfaceTool.new()
var _random := RandomNumberGenerator.new()
var _piles := {}
var _rows := 0


## The garage has the layout that never changes; generated arenas take turns.
static func place_of(map_seed: int) -> StringName:
	return [&"garage", &"kitchen", &"living_room"][map_seed % 3]


## The soft shade on the floor round everything that stands on it, as a small picture of the arena.
static func contact(map: ArenaMap) -> ImageTexture:
	const PAST := 4
	const FINE := 4
	var image := Image.create((ArenaMap.SIZE.x + PAST * 2) * FINE, (ArenaMap.SIZE.y + PAST * 2) * FINE, false, Image.FORMAT_L8)
	image.fill(Color(0.3, 0.3, 0.3))
	image.fill_rect(Rect2i(Vector2i.ONE * PAST * FINE, ArenaMap.SIZE * FINE), Color.WHITE)
	for piece in map.pieces:
		image.fill_rect(Rect2i((piece.position + Vector2i.ONE * PAST) * FINE, piece.size * FINE), Color(0.12, 0.12, 0.12))
	# Shrinking and growing it back is a blur.
	var full := image.get_size()
	image.resize(full.x / 4, full.y / 4, Image.INTERPOLATE_TRILINEAR)
	image.resize(full.x, full.y, Image.INTERPOLATE_CUBIC)
	return ImageTexture.create_from_image(image)


func build(map: ArenaMap, has_rival: bool) -> ArrayMesh:
	var place := place_of(map.seed_number)
	var looks: Dictionary = PLACES[place]
	_random.seed = map.seed_number + 9
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match place:
		&"garage":
			_lay_concrete()
		&"kitchen":
			_lay_tiles()
		&"living_room":
			_lay_boards()
			_lay_rug()
	for piece in map.pieces:
		_stand(piece, looks)
	_drop_clutter(map, looks.clutter)
	for squad in 2 if has_rival else 1:
		var at := Vector2(ArenaMap.PADS[squad]) + Vector2.ONE
		_append("pad_cats" if squad == 0 else "pad_rats", Transform3D(Basis(), Vector3(at.x, 0, at.y)))
	return _tool.commit()


## Where the room ends. It's apart from the rest because it casts no shadow: the sun comes over the side
## that's cut away.
func build_walls(map: ArenaMap) -> ArrayMesh:
	var place := place_of(map.seed_number)
	var size := Vector2(ArenaMap.SIZE)
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append("%s_north" % place, Transform3D(Basis(), Vector3(size.x / 2.0, 0, -WALL_BACK)))
	_append("%s_west" % place, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-WALL_BACK, 0, size.y / 2.0)))
	_append("%s_east" % place, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(size.x + WALL_BACK, 0, size.y / 2.0)))
	_append("cut_wall", Transform3D(Basis(Vector3.UP, PI), Vector3(size.x / 2.0, 0, size.y + WALL_BACK)))
	return _tool.commit()


## Poured in big uneven bays, and since then driven over, spilled on and cracked.
func _lay_concrete() -> void:
	_slab(Vector3(ROOM.size.x, 0.2, ROOM.size.y), _middle(-0.125), Palette.FLOOR_LINE)
	var x := ROOM.position.x
	while x < ROOM.end.x:
		var wide := _random.randf_range(9, 15)
		var z := ROOM.position.y - _random.randf_range(0, 6)
		while z < ROOM.end.y:
			var deep := _random.randf_range(10, 17)
			_slab(Vector3(wide - 0.07, 0.2, deep - 0.07), Vector3(x + wide / 2.0, -0.1, z + deep / 2.0), Palette.FLOOR.lightened(_random.randf_range(0.0, 0.05)))
			z += deep
		x += wide
	for spill in 9:
		_stain(_anywhere(), _random.randf_range(0.6, 2.2), Palette.FLOOR.darkened(_random.randf_range(0.05, 0.12)))
	# What's left of a painted parking line.
	var along := Vector2(1, 0.16).normalized()
	for part in 16:
		if _random.randf() < 0.75:
			var at := Vector2(-6, 17.5) + along * part * 3.1
			_flat(at, Vector2(_random.randf_range(1.6, 3.0), 0.5), along.angle(), Palette.FLOOR.lerp(Palette.ROAD_PAINT, _random.randf_range(0.45, 0.75)), 0.004)
	for crack in 7:
		_crack(_anywhere(), _random.randf_range(4, 9))


## Laid cornerwise, which is how a kitchen avoids looking like a game of checkers.
func _lay_tiles() -> void:
	_slab(Vector3(ROOM.size.x, 0.2, ROOM.size.y), _middle(-0.125), Palette.TILE_OTHER.darkened(0.12))
	var side := 4.0
	var turn := Basis(Vector3.UP, PI / 4.0)
	for row in range(-18, 19):
		for column in range(-18, 19):
			var at := turn * Vector3(row * side, 0, column * side) + _middle(0.0)
			if not ROOM.grow(1.0).has_point(Vector2(at.x, at.z)):
				continue
			var tile := Palette.TILE.lerp(Palette.TILE_OTHER, _random.randf_range(0.0, 0.35))
			if _random.randf() < 0.3:
				tile = Palette.TILE_ODD
			_colored(_box(Vector3(side - 0.09, 0.2, side - 0.09)), Transform3D(turn, at + Vector3(0, -0.1, 0)), tile, PLAIN)
	# Milk, going by the cereal.
	var spilled := _anywhere()
	for drop in 6:
		_stain(spilled + Vector2(_random.randfn(0, 1.5), _random.randfn(0, 1.0)), _random.randf_range(0.2, 1.5), Palette.MILK)
	for smudge in 5:
		_stain(_anywhere(), _random.randf_range(0.5, 1.4), Palette.TILE.darkened(0.08))


func _lay_boards() -> void:
	_slab(Vector3(ROOM.size.x, 0.2, ROOM.size.y), _middle(-0.125), Palette.BOARD_GAP)
	var z := ROOM.position.y
	while z < ROOM.end.y:
		var x := ROOM.position.x - _random.randf_range(0, 14)
		while x < ROOM.end.x:
			var long := _random.randf_range(11, 19)
			_slab(Vector3(long - 0.06, 0.2, 2.12), Vector3(x + long / 2.0, -0.1, z + 1.1), Palette.BOARD.lerp(Palette.BOARD_OTHER, _random.randf()), TIMBER)
			x += long
		z += 2.2


## Smaller than the fight and not quite straight, as rugs are.
func _lay_rug() -> void:
	var turn := Basis(Vector3.UP, 0.07)
	var where := Transform3D(turn, Vector3(20.5, 0, 12.2))
	var half := Vector2(15.5, 9.0)
	_colored(_box(Vector3(half.x * 2, 0.04, half.y * 2)), where, Palette.RUG_THREAD, CLOTH)
	for band in 8:
		var z := -half.y + 1.2 + band * 2.0
		var tint := (Palette.RUG if band % 2 == 0 else Palette.RUG_BAND).lightened(_random.randf_range(0.0, 0.03))
		_colored(_box(Vector3(half.x * 2 - 1.2, 0.05, 1.86)), where * Transform3D(Basis(), Vector3(0, 0, z + 0.8)), tint, CLOTH)
		if band % 2 == 1:
			for step in 8:
				for inner: Array in [[1.15, Palette.RUG_THREAD.lerp(tint, 0.45), 0.055], [0.65, tint, 0.06]]:
					_colored(_box(Vector3(inner[0], inner[2], inner[0])), where * Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(-13.1 + step * 3.75, 0, z + 0.8)), inner[1], CLOTH)
	for side: float in [-1.0, 1.0]:
		for thread in 30:
			var at := Vector3(side * (half.x + 0.45), 0, -half.y + 0.3 + thread * 0.6)
			_colored(_box(Vector3(0.95, 0.03, 0.16)), where * Transform3D(Basis(Vector3.UP, _random.randf_range(-0.3, 0.3)), at), Palette.RUG_THREAD.lightened(0.08), CLOTH)


## Picks what a piece is by its footprint, so it looks as solid as it is, and sets it down the way a
## person would: nearly straight.
func _stand(piece: Rect2i, looks: Dictionary) -> void:
	var center := Vector2(piece.position) + Vector2(piece.size) / 2.0
	var at := Vector3(center.x, 0, center.y)
	var long := maxi(piece.size.x, piece.size.y)
	var short := mini(piece.size.x, piece.size.y)
	var way := Basis() if piece.size.x >= piece.size.y else Basis(Vector3.UP, PI / 2.0)
	way = Basis(Vector3.UP, _random.randf_range(-0.035, 0.035)) * way
	if _random.randf() < 0.5:
		way = way * Basis(Vector3.UP, PI)
	if short == 1 and _rows < MOST_ROWS and _random.randf() < 0.45:
		_rows += 1
		# A row of small things, each turned its own way.
		for cell in long:
			var turn := Basis(Vector3.UP, _random.randf_range(-0.25, 0.25) + PI / 2.0 * _random.randi_range(0, 3))
			_append(_deal("small", looks.small), Transform3D(turn, at + way * Vector3(cell - long / 2.0 + 0.5, 0, 0)))
	elif short == 1:
		# Made five long, so at most a fifth longer or shorter than it was.
		_append(_deal("thin", looks.thin), Transform3D(way * Basis.from_scale(Vector3(long / 5.0, 1, 1)), at))
	elif long == 5:
		_append(_deal("five", looks.five), Transform3D(way, at))
	else:
		for part in long / 2:
			var turn := Basis(Vector3.UP, _random.randf_range(-0.04, 0.04) + PI / 2.0 * _random.randi_range(0, 3))
			_append(_deal("square", looks.square), Transform3D(way * turn, at + way * Vector3(part * 2.0 - long / 2.0 + 1.0, 0, 0)))


## Deals things like cards: none comes up again until all of them have. Then picks a color.
func _deal(pile: String, names: Array) -> String:
	if _piles.get(pile, []).is_empty():
		var fresh := names.duplicate()
		for place in range(fresh.size() - 1, 0, -1):
			var other := _random.randi_range(0, place)
			var held: String = fresh[place]
			fresh[place] = fresh[other]
			fresh[other] = held
		_piles[pile] = fresh
	var name: String = _piles[pile].pop_back()
	var skin := _random.randi_range(1, SKINS.get(name, 1))
	return name if skin == 1 else "%s_%d" % [name, skin]


## Little things, mostly beside bigger ones, where they roll to and get forgotten.
func _drop_clutter(map: ArenaMap, things: Array) -> void:
	var dropped := {}
	for thing in 34:
		var at := _anywhere()
		if thing % 3 > 0:
			var piece: Rect2i = map.pieces[_random.randi_range(0, map.pieces.size() - 1)]
			at = Vector2(piece.get_center()) + Vector2(piece.size).length() * 0.5 * Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(1.1, 1.6)
		var cell := Vector2i(at.floor())
		if at.x < 0.6 or at.y < 0.6 or at.x > ArenaMap.SIZE.x - 0.6 or at.y > ArenaMap.SIZE.y - 0.6 or map.is_solid(cell):
			continue
		var name := _one_of(things)
		dropped[name] = dropped.get(name, 0) + 1
		if dropped[name] > AT_MOST.get(name, 99):
			continue
		_append(name, Transform3D(Basis(Vector3.UP, _random.randf() * TAU), Vector3(at.x, 0.03, at.y)))


func _crack(at: Vector2, long: float) -> void:
	var way := _random.randf() * TAU
	while long > 0.0:
		var part := _random.randf_range(0.5, 1.3)
		way += _random.randf_range(-0.6, 0.6)
		var next := at + Vector2.from_angle(way) * part
		_flat((at + next) / 2.0, Vector2(part + 0.05, 0.03 + long * 0.008), way, Palette.FLOOR_LINE.darkened(0.12), 0.003)
		at = next
		long -= part


func _anywhere() -> Vector2:
	return Vector2(_random.randf_range(1, ArenaMap.SIZE.x - 1), _random.randf_range(1, ArenaMap.SIZE.y - 1))


func _one_of(names: Array) -> String:
	return names[_random.randi_range(0, names.size() - 1)]


func _middle(height: float) -> Vector3:
	return Vector3(ROOM.get_center().x, height, ROOM.get_center().y)


func _append(name: String, where: Transform3D) -> void:
	if not _parts.has(name):
		var found: Array = []
		var model := Shapes.model(name)
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			found.append([mesh.mesh, mesh.transform])
		model.free()
		_parts[name] = found
	for part: Array in _parts[name]:
		_tool.append_from(part[0], 0, where * part[1])


func _box(size: Vector3) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	return box


func _slab(size: Vector3, at: Vector3, color: Color, made_of := STONE) -> void:
	_colored(_box(size), Transform3D(Basis(), at), color, made_of)


## Paint on the floor: no thickness to speak of.
func _flat(at: Vector2, size: Vector2, turn: float, color: Color, height: float) -> void:
	_colored(_box(Vector3(size.x, 0.01, size.y)), Transform3D(Basis(Vector3.UP, -turn), Vector3(at.x, height, at.y)), color)


func _stain(at: Vector2, radius: float, color: Color) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.01
	disc.radial_segments = 9
	disc.rings = 0
	var turn := Basis(Vector3.UP, _random.randf() * TAU) * Basis.from_scale(Vector3(1.0, 1.0, _random.randf_range(0.5, 0.9)))
	_colored(disc, Transform3D(turn, Vector3(at.x, _random.randf_range(0.0, 0.004), at.y)), color)


## Plain shapes carry no color, so it's painted onto every corner here, like the models' own.
func _colored(mesh: PrimitiveMesh, where: Transform3D, color: Color, made_of := STONE) -> void:
	var arrays := mesh.get_mesh_arrays()
	var colors := PackedColorArray()
	colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
	colors.fill(Color(color.srgb_to_linear(), made_of))
	# Grain lies across the floor as one sheet, started somewhere else on each piece.
	var places := PackedVector2Array()
	var start := Vector2(_random.randf(), _random.randf()) if made_of == TIMBER else Vector2.ZERO
	for corner: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		var at := (corner if made_of == CLOTH else where * corner) * 0.22
		places.append(Vector2(at.x + at.y, at.z + at.y) + start)
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TANGENT] = null
	arrays[Mesh.ARRAY_TEX_UV] = places
	var painted := ArrayMesh.new()
	painted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_tool.append_from(painted, 0, where)
