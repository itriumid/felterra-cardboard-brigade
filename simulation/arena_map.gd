class_name ArenaMap
extends RefCounted
## The floor of the arena, in cells one box wide. The layout is the same when it's turned half
## around, so neither squad has the better side.

const SIZE := Vector2i(40, 24)
## The arena that never changes: walls for one half, each copied to the other side.
const GARAGE: Array[Rect2i] = [
	Rect2i(9, 4, 2, 5), Rect2i(9, 15, 2, 5),
	Rect2i(15, 9, 1, 6),
	Rect2i(14, 0, 2, 4), Rect2i(14, 20, 2, 4),
	Rect2i(19, 7, 2, 2),
]
## The corner of each squad's pad, two cells by two.
const PADS: Array[Vector2i] = [Vector2i(4, 11), Vector2i(34, 11)]

## What a generated arena is built from, as cells across and deep; each can lie either way.
const PIECES: Array[Vector2i] = [Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 4), Vector2i(2, 5), Vector2i(1, 5), Vector2i(1, 6)]
## Kept open around each base, and between any two pieces, so a tank always fits.
const BASE := Rect2i(1, 7, 10, 10)
const GAP := 3

## The seed it was made from; 0 is the garage.
var seed_number := 0
## Endless has one pad, so the other's place is open floor.
var pads := 2
## Every piece standing in the arena, both sides of it.
var pieces: Array[Rect2i] = []
var walls := PackedByteArray()
## Cells with nothing solid in them or beside them, where nobody under a cell in radius can touch
## anything. Most of the floor is, so most steps needn't look further.
var _roomy := PackedByteArray()
var _narrow := AStarGrid2D.new()
var _wide := AStarGrid2D.new()


func _init(from_seed := 0, pad_count := 2) -> void:
	seed_number = from_seed
	pads = pad_count
	if from_seed == 0:
		_build(GARAGE)
		return
	var random := RandomNumberGenerator.new()
	random.seed = from_seed
	for attempt in 60:
		_build(_scatter(random))
		if problem() == "":
			return
	# Never seen to happen, but a fight has to have somewhere to be.
	_build(GARAGE)


## What's wrong with the arena, or empty when it's fit to fight in.
func problem() -> String:
	var home := PADS[0] + Vector2i(4, 1)
	var away := SIZE - Vector2i.ONE - home
	if _narrow.get_id_path(home, away).is_empty() or _wide.get_id_path(home, away).is_empty():
		return "no way across"
	if is_clear(Vector2(PADS[0]) + Vector2.ONE, Vector2(PADS[1]) + Vector2.ONE):
		return "the pads can see each other"
	var reached := {home: true}
	var edge: Array[Vector2i] = [home]
	while not edge.is_empty():
		var cell: Vector2i = edge.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not reached.has(cell + step) and not is_solid(cell + step):
				reached[cell + step] = true
				edge.append(cell + step)
	var open := 0
	for y in SIZE.y:
		for x in SIZE.x:
			open += 0 if is_solid(Vector2i(x, y)) else 1
	if reached.size() != open:
		return "somewhere can't be reached"
	return ""


## Walks two routes from the base to the middle, then fills in around them. The other half is this
## one turned around, so the routes meet and the sides are equal.
func _scatter(random: RandomNumberGenerator) -> Array[Rect2i]:
	var kept := {}
	for route: Vector2i in [Vector2i(2, 9), Vector2i(14, 21)]:
		var at := Vector2(9, 11.5)
		var to := Vector2(20, random.randi_range(route.x, route.y))
		var bend := Vector2(random.randf_range(11, 16), random.randf_range(route.x, route.y))
		for goal: Vector2 in [bend, to]:
			while at.distance_to(goal) > 0.6:
				at += at.direction_to(goal).rotated(random.randf_range(-0.5, 0.5)) * 0.5
				for y in range(-1, 2):
					for x in range(-1, 2):
						kept[Vector2i(at.floor()) + Vector2i(x, y)] = true
	var half: Array[Rect2i] = []
	var both: Array[Rect2i] = []
	# One piece near the middle stops the bases shooting straight at each other.
	var screen := Rect2i(random.randi_range(13, 17), random.randi_range(8, 10), random.randi_range(1, 2), random.randi_range(4, 6))
	for attempt in 160:
		var size: Vector2i = PIECES[random.randi_range(0, PIECES.size() - 1)]
		if random.randf() < 0.5:
			size = Vector2i(size.y, size.x)
		var piece := Rect2i(Vector2i(random.randi_range(0, SIZE.x / 2 - 1), random.randi_range(0, SIZE.y - size.y)), size)
		if attempt == 0:
			piece = screen
		if _fits(piece, both, kept if attempt > 0 else {}):
			half.append(piece)
			both.append(piece)
			both.append(_turned_piece(piece))
		if half.size() >= 8:
			break
	return half


func _fits(piece: Rect2i, others: Array[Rect2i], kept: Dictionary) -> bool:
	if piece.intersects(BASE) or piece.intersects(_turned_piece(BASE)):
		return false
	# Against the edge or well away from it, never a gap too thin to use.
	for side: int in [piece.position.x, piece.position.y, SIZE.x - piece.end.x, SIZE.y - piece.end.y]:
		if side < 0 or (side > 0 and side < GAP):
			return false
	var around := piece.grow(GAP)
	var twin := _turned_piece(piece)
	if around.intersects(twin):
		return false
	for other in others:
		if around.intersects(other):
			return false
	for y in range(piece.position.y, piece.end.y):
		for x in range(piece.position.x, piece.end.x):
			if kept.has(Vector2i(x, y)):
				return false
	return true


static func _turned_piece(piece: Rect2i) -> Rect2i:
	return Rect2i(SIZE - piece.end, piece.size)


func _build(half: Array[Rect2i]) -> void:
	pieces.clear()
	walls.resize(SIZE.x * SIZE.y)
	walls.fill(0)
	for each in half:
		for piece: Rect2i in [each, _turned_piece(each)]:
			pieces.append(piece)
			for y in range(piece.position.y, piece.end.y):
				for x in range(piece.position.x, piece.end.x):
					walls[y * SIZE.x + x] = 1
	for grid: AStarGrid2D in [_narrow, _wide]:
		grid.region = Rect2i(Vector2i.ZERO, SIZE)
		grid.cell_size = Vector2.ONE
		grid.offset = Vector2(0.5, 0.5)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
	for y in SIZE.y:
		for x in SIZE.x:
			var cell := Vector2i(x, y)
			_narrow.set_point_solid(cell, is_solid(cell))
			_wide.set_point_solid(cell, _crowded(cell))
	_roomy.resize(SIZE.x * SIZE.y)
	for y in SIZE.y:
		for x in SIZE.x:
			var free := 1
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if is_solid(Vector2i(x + dx, y + dy)):
						free = 0
			_roomy[y * SIZE.x + x] = free


func is_wall(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= SIZE.x or cell.y >= SIZE.y:
		return true
	return walls[cell.y * SIZE.x + cell.x] == 1


func is_pad(cell: Vector2i) -> bool:
	for corner in PADS.slice(0, pads):
		if Rect2i(corner, Vector2i(2, 2)).has_point(cell):
			return true
	return false


## Whether nobody can walk there: walls, the edge and the pads.
func is_solid(cell: Vector2i) -> bool:
	return is_wall(cell) or is_pad(cell)


## Pushes a circle out of anything solid.
func push_out(at: Vector2, radius: float) -> Vector2:
	if radius < 1.0 and at.x >= 0.0 and at.y >= 0.0 and at.x < SIZE.x and at.y < SIZE.y and _roomy[int(at.y) * SIZE.x + int(at.x)] == 1:
		return at
	var low := Vector2i((at - Vector2.ONE * radius).floor())
	var high := Vector2i((at + Vector2.ONE * radius).floor())
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			if not is_solid(Vector2i(x, y)):
				continue
			var nearest := Vector2(clampf(at.x, x, x + 1.0), clampf(at.y, y, y + 1.0))
			var away := at - nearest
			var distance := away.length()
			if distance >= radius:
				continue
			if distance > 0.0001:
				at = nearest + away / distance * radius
			else:
				at = center(nearest_free(Vector2i(x, y)))
	return at


## Whether nothing stands between two points. Pads are low, so shots pass over them.
func is_clear(from: Vector2, to: Vector2) -> bool:
	return wall_along(from, to) >= 1.0


## How much of the way from one point to another is open, from 0 to 1.
func wall_along(from: Vector2, to: Vector2) -> float:
	var steps := maxi(1, ceili(from.distance_to(to) / 0.2))
	for step in range(1, steps + 1):
		var share := float(step) / steps
		if is_wall(Vector2i(from.lerp(to, share).floor())):
			return float(step - 1) / steps
	return 1.0


## The way on foot, or for a tank, which needs more room. Empty when there's none.
func path(from: Vector2, to: Vector2, wide := false) -> PackedVector2Array:
	var grid := _wide if wide else _narrow
	var start := nearest_free(Vector2i(from.floor()), wide)
	var end := nearest_free(Vector2i(to.floor()), wide)
	return grid.get_point_path(start, end)


func nearest_free(cell: Vector2i, wide := false) -> Vector2i:
	var grid := _wide if wide else _narrow
	cell = cell.clamp(Vector2i.ZERO, SIZE - Vector2i.ONE)
	for ring in range(0, SIZE.x):
		var best := Vector2i(-1, -1)
		var best_distance := INF
		for y in range(cell.y - ring, cell.y + ring + 1):
			for x in range(cell.x - ring, cell.x + ring + 1):
				if maxi(absi(x - cell.x), absi(y - cell.y)) != ring:
					continue
				var other := Vector2i(x, y)
				if not grid.is_in_boundsv(other) or grid.is_point_solid(other):
					continue
				var distance := Vector2(other - cell).length_squared()
				if distance < best_distance:
					best = other
					best_distance = distance
		if best.x >= 0:
			return best
	return cell


static func center(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)


## The same place from the other squad's side.
static func turned(at: Vector2) -> Vector2:
	return Vector2(SIZE) - at


func _crowded(cell: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if is_solid(cell + Vector2i(x, y)):
				return true
	return false
