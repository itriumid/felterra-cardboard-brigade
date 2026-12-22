class_name Endless
extends Skirmish
## One pad against wave after wave. Built on a squad fight, so stacking, weapons and teammates are the
## same; only the other side is different.

enum { BREATHER, WAVE }

const BREATHER_TIME := 14.0
const PAD := 1500.0
## No more than this many at once, whatever the wave asks for: the rest wait their turn.
const MOST_AT_ONCE := 200
const BOSS_EVERY := 5
## Rats keep this far apart, as a share of how wide they are together.
const PERSONAL_SPACE := 0.92

var phase := BREATHER
var phase_time := 0.0
var wave := 0
var waiting: Array[StringName] = []
var beaten := 0
var experience := 0
var level := 1
## Levels gained and not yet spent, and what the next one offers.
var picks := 0
var offers: Array[StringName] = []
var perks: Dictionary:
	get:
		return squads[0].perks

var _spawn_in := 0.0
var _steps := 0
var _flow := PackedVector2Array()
## The way to the pad for bosses, who don't fit close past a corner.
var _wide_flow := PackedVector2Array()
## The way out for a thief with a box.
var _way_out := PackedVector2Array()
var _grid := {}
## Beaten last step. They're looked up by whoever reads the events, so they go a step later.
var _gone: Array[int] = []


func _init(seed_number: int, player_squads: Array[int] = [0], map_seed := 0) -> void:
	super(seed_number, [&"normal", &"normal"], player_squads, map_seed)
	has_rival = false
	recipes = Recipes.WITH_TURRET
	for fighter: Fighter in fighters.duplicate():
		if fighter.squad == 1:
			fighters.erase(fighter)
	squads[0].health = PAD
	squads[0].most_health = PAD
	var pad: Array[Vector2i] = []
	for y in 2:
		for x in 2:
			pad.append(squads[0].corner + Vector2i(x, y))
	_flow = _map_flow(pad)
	var around_pad: Array[Vector2i] = []
	for y in range(-2, 4):
		for x in range(-2, 4):
			var cell := squads[0].corner + Vector2i(x, y)
			if not map.is_solid(cell) and not map._crowded(cell):
				around_pad.append(cell)
	_wide_flow = _map_flow(around_pad, true)
	var door: Array[Vector2i] = []
	for y in ArenaMap.SIZE.y:
		if not map.is_solid(Vector2i(ArenaMap.SIZE.x - 1, y)):
			door.append(Vector2i(ArenaMap.SIZE.x - 1, y))
	_way_out = _map_flow(door)


func _pads() -> int:
	return 1


func targets_for(squad: int) -> Array[Fighter]:
	var found: Array[Fighter] = []
	if squad == 0:
		found.assign(critters)
	return found


## Only those near a place, which with a full wave is what keeps shots and blasts cheap.
func targets_near(squad: int, at: Vector2, reach: float) -> Array[Fighter]:
	var found: Array[Fighter] = []
	if squad != 0:
		return super(squad, at, reach)
	var low := Vector2i((at - Vector2.ONE * (reach + 1.0)).floor())
	var high := Vector2i((at + Vector2.ONE * (reach + 1.0)).floor())
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var here: Variant = _grid.get(Vector2i(x, y))
			if here != null:
				found.append_array(here)
	return found


func step(delta: float, inputs: Dictionary) -> void:
	if finished:
		events.clear()
		return
	for id in _gone:
		_by_id.erase(id)
	_gone.clear()
	_fill_grid()
	super(delta, inputs)
	_step_wave(delta)
	_step_critters(delta)
	for index in range(critters.size() - 1, -1, -1):
		if critters[index].boxed:
			_beaten(critters[index])
			_gone.append(critters[index].id)
			critters.remove_at(index)


func needed() -> int:
	return 10 + level * 8


func pick(perk: StringName) -> void:
	if picks <= 0 or not offers.has(perk):
		return
	picks -= 1
	gain_perk(squads[0], perk)
	_offer()


func _offer() -> void:
	offers.clear()
	if picks > 0:
		offers = Perks.offer(perks, Perks.ALL.keys(), random)
	if offers.is_empty():
		picks = 0


func _beaten(critter: Critter) -> void:
	beaten += 1
	experience += int(Critter.KINDS[critter.kind].worth)
	if critter.loot or critter.is_boss():
		for box in 6 if critter.is_boss() else 1:
			_add_loose(critter.position)
	while experience >= needed():
		experience -= needed()
		level += 1
		picks += 1
		events.append({"kind": &"level"})
	if picks > 0 and offers.is_empty():
		_offer()


func _step_wave(delta: float) -> void:
	phase_time += delta
	if phase == BREATHER:
		if phase_time < BREATHER_TIME:
			return
		phase = WAVE
		phase_time = 0.0
		wave += 1
		waiting = what_comes(wave)
		_spawn_in = 0.0
		events.append({"kind": &"wave", "number": wave})
		return
	_spawn_in -= delta
	if not waiting.is_empty() and _spawn_in <= 0.0 and critters.size() < MOST_AT_ONCE:
		_spawn_in = maxf(0.05, 0.5 * pow(0.86, wave - 1))
		_spawn(waiting.pop_back())
	if waiting.is_empty() and critters.is_empty():
		phase = BREATHER
		phase_time = 0.0
		events.append({"kind": &"wave_over", "number": wave})


## Everyone in a wave, last to first.
static func what_comes(number: int) -> Array[StringName]:
	var coming: Array[StringName] = []
	for index in 8 + number * 6 + number * number / 3:
		var name := &"runner"
		if number >= 2 and index % 7 == 3:
			name = &"thief"
		elif number >= 3 and index % 6 == 5:
			name = &"bruiser"
		coming.append(name)
	if number % BOSS_EVERY == 0:
		coming.insert(coming.size() / 2, Critter.BOSSES[(number / BOSS_EVERY - 1) % Critter.BOSSES.size()])
	return coming


func _spawn(kind: StringName) -> void:
	var critter := Critter.new()
	critter.id = _take_id()
	critter.squad = 1
	critter.set_kind(kind, 1.0 + (wave - 1) * 0.07)
	# From the far end, and once we've settled in, from the top and bottom too.
	var side := random.randi_range(0, 2 if wave < 4 else 4)
	var at := Vector2(ArenaMap.SIZE.x - 1.0, random.randf_range(1.0, ArenaMap.SIZE.y - 1.0))
	if side >= 3:
		at = Vector2(random.randf_range(20.0, 34.0), 1.0 if side == 3 else ArenaMap.SIZE.y - 1.0)
	critter.position = map.push_out(at, critter.radius)
	critter.previous = critter.position
	critters.append(critter)
	_by_id[critter.id] = critter
	if critter.is_boss():
		events.append({"kind": &"boss", "name": Critter.NAMES[kind]})


## Works out, once, which way leads to the nearest of some cells from every cell. A wide way only
## goes where a tank would fit, and from anywhere tighter it leads out to there.
func _map_flow(goals: Array[Vector2i], wide := false) -> PackedVector2Array:
	var size := ArenaMap.SIZE
	var flow := PackedVector2Array()
	flow.resize(size.x * size.y)
	var far := PackedInt32Array()
	far.resize(size.x * size.y)
	far.fill(1 << 20)
	var edge: Array[Vector2i] = goals.duplicate()
	for cell in goals:
		far[cell.y * size.x + cell.x] = 0
	var next := 0
	var tight := {}
	while next < edge.size() or not tight.is_empty():
		if next == edge.size():
			# Everywhere wide is done, so now the tight places beside it.
			for cell: Vector2i in tight:
				if far[cell.y * size.x + cell.x] == 1 << 20:
					far[cell.y * size.x + cell.x] = tight[cell]
					edge.append(cell)
			tight.clear()
			wide = false
			continue
		var cell := edge[next]
		next += 1
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other := cell + way
			if map.is_solid(other) or far[other.y * size.x + other.x] <= far[cell.y * size.x + cell.x] + 1:
				continue
			if wide and map._crowded(other):
				# Counted as far off, so nothing wide is ever led through it.
				tight[other] = 1000 + far[cell.y * size.x + cell.x]
				continue
			far[other.y * size.x + other.x] = far[cell.y * size.x + cell.x] + 1
			edge.append(other)
	for y in size.y:
		for x in size.x:
			var cell := Vector2i(x, y)
			var best := far[y * size.x + x]
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var other := cell + Vector2i(dx, dy)
					if map.is_wall(other) or (dx != 0 and dy != 0 and (map.is_wall(cell + Vector2i(dx, 0)) or map.is_wall(cell + Vector2i(0, dy)))):
						continue
					if far[other.y * size.x + other.x] < best:
						best = far[other.y * size.x + other.x]
						flow[y * size.x + x] = Vector2(dx, dy).normalized()
	return flow


func _fill_grid() -> void:
	_grid.clear()
	for critter in critters:
		var cell := Vector2i(critter.position)
		var here: Variant = _grid.get(cell)
		if here == null:
			_grid[cell] = [critter]
		else:
			here.append(critter)


func _step_critters(delta: float) -> void:
	var pad := squads[0].center()
	var cats := living(0)
	_steps += 1
	for critter in critters:
		critter.previous = critter.position
		critter.since_hurt += delta
		critter.bites_in -= delta
		if critter.knock != Vector2.ZERO:
			critter.knock = critter.knock.move_toward(Vector2.ZERO, 30.0 * delta)
		if critter.boxed:
			continue
		if critter.stunned > 0.0:
			critter.stunned -= delta
			critter.position = map.push_out(critter.position + critter.knock * delta, critter.radius)
			continue
		var about: Dictionary = Critter.KINDS[critter.kind]
		# A third of them look around each step, and the rest go by what they last saw.
		if (critter.id + _steps) % 3 == 0:
			critter.way = _critter_way(critter, about, pad, cats)
			critter.push = _elbow_room(critter)
		critter.velocity = critter.velocity.lerp(critter.way * float(about.speed), minf(1.0, delta * 8.0))
		if critter.velocity.length_squared() > 0.1:
			critter.facing = critter.velocity.normalized()
		var knock := critter.knock * (0.15 if critter.is_boss() else 1.0)
		critter.position = map.push_out(critter.position + (critter.velocity + knock) * delta + critter.push, critter.radius)


## Which way to go, and whom to bite on arriving.
func _critter_way(critter: Critter, about: Dictionary, pad: Vector2, cats: Array[Fighter]) -> Vector2:
	if critter.loot:
		if critter.position.x > ArenaMap.SIZE.x - 1.5:
			critter.loot = false
			critter.boxed = true
			events.append({"kind": &"got_away"})
			return Vector2.ZERO
		return _follow(critter, _way_out)
	var near: Fighter = null
	var nearest: float = about.hunts
	for cat in cats:
		var distance := critter.position.distance_to(cat.position)
		if distance < nearest:
			nearest = distance
			near = cat
		if distance < critter.radius + 0.75 and critter.bites_in <= 0.0 and cat.safe <= 0.0:
			critter.bites_in = Critter.BITE_EVERY
			var tank := tank_by_id(cat.driving)
			if tank:
				_hurt_tank(tank, about.bite)
			else:
				_hurt(cat, about.bite, critter.position.direction_to(cat.position) * 3.0)
	var to_pad := critter.position.distance_to(pad)
	if to_pad < critter.radius + Squad.PAD_RADIUS + 0.45:
		_at_the_pad(critter, about)
		return Vector2.ZERO if near == null else critter.position.direction_to(near.position)
	if near and (nearest < 1.5 or map.is_clear(critter.position, near.position)):
		return critter.position.direction_to(near.position)
	if critter.is_boss():
		return critter.position.direction_to(pad) if to_pad < 4.5 else _follow(critter, _wide_flow)
	return _follow(critter, _flow)


## Each leans a little to its own side, or they'd all come in one long line, unless there's a wall there.
func _follow(critter: Critter, flow: PackedVector2Array) -> Vector2:
	var way := flow[int(critter.position.y) * ArenaMap.SIZE.x + int(critter.position.x)]
	var leaning := (way + way.orthogonal() * sin(critter.id * 2.4) * 0.55).normalized()
	return leaning if map.is_clear(critter.position, critter.position + leaning * (critter.radius + 0.7)) else way


func _at_the_pad(critter: Critter, about: Dictionary) -> void:
	if critter.bites_in > 0.0:
		return
	critter.bites_in = Critter.BITE_EVERY
	var takes := critter.kind == &"thief" or critter.kind == &"collector"
	if takes and squads[0].boxes() > 0:
		squads[0].heights[squads[0].column_near(critter.position, true)] -= 1
		critter.loot = critter.kind == &"thief"
		events.append({"kind": &"steal", "by": critter.id})
		return
	if critter.kind == &"flattener":
		critter.bites_in = 2.2
		for column in 4:
			squads[0].heights[column] = mini(squads[0].heights[column], 1)
		events.append({"kind": &"blast", "at": critter.position, "size": 2.5})
	_hurt_pad(squads[0], about.bite)


func _elbow_room(critter: Critter) -> Vector2:
	var push := Vector2.ZERO
	var cell := Vector2i(critter.position)
	for y in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			var here: Variant = _grid.get(Vector2i(x, y))
			if here == null:
				continue
			for other: Critter in here:
				if other == critter:
					continue
				var apart := critter.position - other.position
				var room := (critter.radius + other.radius) * PERSONAL_SPACE
				var distance := apart.length_squared()
				if distance < room * room and distance > 0.0001:
					distance = sqrt(distance)
					push += apart / distance * (room - distance) * 0.25 * other.radius / critter.radius
	return push.limit_length(0.12)


func _check_finished() -> void:
	if squads[0].health > 0.0:
		return
	finished = true
	winner = 1
	events.append({"kind": &"finish", "winner": 1})
