class_name Skirmish
extends RefCounted
## One squad fight, stepped at a fixed rate and without a screen. Everything the view shows, it reads
## from here; everything players do comes in as an Intent.

const STARTING := 3
const REACH := 1.5
const PAD_REACH := 2.3
const THROW_DISTANCE := 7.0
const THROW_DAMAGE := 22.0
const THROW_STUN := 0.7
## A pair of boxes, one for each side, falls this often; every so often one falls in the middle too.
const DROP_EVERY := 3.2
const MIDDLE_EVERY := 3
const MOST_LOOSE := 22
## With both pads standing by then, the one in better shape wins.
const TIME_LIMIT := 480.0

var map: ArenaMap
var random := RandomNumberGenerator.new()
var time := 0.0
var squads: Array[Squad] = []
var fighters: Array[Fighter] = []
var boxes: Array[Box] = []
var shots: Array[Shot] = []
var tanks: Array[Tank] = []
var turrets: Array[Turret] = []
## The many in an Endless wave; a squad fight has none.
var critters: Array[Critter] = []
## Whether there's another squad, with a pad of its own to go for.
var has_rival := true
var recipes := Recipes.ALL
## Who each player is right now, by seat.
var seats := {}
var finished := false
## The squad that won, or -1 for a draw.
var winner := -1
## What happened this step, for the view and the tests.
var events: Array[Dictionary] = []

var _brains := {}
var _by_id := {}
var _next_id := 1
var _drop_in := 0.5
var _drops := 0


## Difficulties are for each squad's own fighters; seats says which squad each player joins.
func _init(seed_number: int, difficulties: Array[StringName], player_squads: Array[int] = [], map_seed := 0) -> void:
	random.seed = seed_number
	map = ArenaMap.new(map_seed, _pads())
	for index in 2:
		var squad := Squad.new()
		squad.id = index
		squad.corner = ArenaMap.PADS[index]
		squads.append(squad)
		for place in STARTING:
			_add_fighter(index, difficulties[index])
	for seat in player_squads.size():
		var squad := player_squads[seat]
		squads[squad].led = true
		for fighter in living(squad):
			if not seats.values().has(fighter.id):
				seats[seat] = fighter.id
				break


func _pads() -> int:
	return 2


## How long a beaten fighter sits in a box.
func calming_down(squad: int) -> float:
	return Fighter.CALMING_DOWN * (0.5 if squads[squad].perks.has(&"quick_calm") else 1.0)


func living(squad: int) -> Array[Fighter]:
	var found: Array[Fighter] = []
	for fighter in fighters:
		if fighter.squad == squad and not fighter.boxed:
			found.append(fighter)
	return found


func fighter_by_id(id: int) -> Fighter:
	return _by_id.get(id)


## Everyone a squad could be fighting.
func targets_for(squad: int) -> Array[Fighter]:
	return living(1 - squad)


## Those of them who might be within reach of a place; whoever asks still measures.
func targets_near(squad: int, _at: Vector2, _reach: float) -> Array[Fighter]:
	return living(1 - squad)


func tank_by_id(id: int) -> Tank:
	for tank in tanks:
		if tank.id == id:
			return tank
	return null


## The player leading a squad, or null.
func leader_of(squad: int) -> Fighter:
	for id: int in seats.values():
		var fighter := fighter_by_id(id)
		if fighter.squad == squad and not fighter.boxed:
			return fighter
	return null


func is_player(id: int) -> bool:
	return seats.values().has(id)


func near_pad(fighter: Fighter, squad: int) -> bool:
	return fighter.position.distance_to(squads[squad].center()) <= PAD_REACH


## What pressing use would do now. The view shows it as a hint, so the hint can't be wrong.
func use_choice(fighter: Fighter, aim: Vector2) -> Dictionary:
	if fighter.driving >= 0:
		return {"does": &"leave"}
	var own := squads[fighter.squad]
	var room := fighter.carrying and not fighter.spare and own.perks.has(&"strong_back") and not near_pad(fighter, fighter.squad)
	if room:
		var another := _box_near(fighter, aim)
		if another:
			return {"does": &"lift", "box": another.id}
	if fighter.carrying:
		if near_pad(fighter, fighter.squad):
			var column := own.column_near(aim, false)
			if column >= 0:
				return {"does": &"stack", "squad": own.id, "column": column}
		return {"does": &"put_down"}
	for tank in tanks:
		if tank.driver < 0 and tank.position.distance_to(fighter.position) < Tank.RADIUS + REACH:
			return {"does": &"board", "tank": tank.id}
	var best := _box_near(fighter, aim)
	if best:
		return {"does": &"lift", "box": best.id}
	for squad in squads:
		if near_pad(fighter, squad.id):
			var column := squad.column_near(aim, true)
			if column >= 0:
				return {"does": &"take", "squad": squad.id, "column": column}
	return {"does": &"nothing"}


func _box_near(fighter: Fighter, aim: Vector2) -> Box:
	var best: Box = null
	for box in boxes:
		if box.state != Box.LOOSE or box.position.distance_to(fighter.position) > REACH:
			continue
		if best == null or box.position.distance_squared_to(aim) < best.position.distance_squared_to(aim):
			best = box
	return best


## Lets go of one box; a second stays on the back.
func _give_up_box(fighter: Fighter) -> void:
	fighter.carrying = fighter.spare
	fighter.spare = false


func _drop_all(fighter: Fighter) -> void:
	while fighter.carrying:
		_give_up_box(fighter)
		_add_loose(fighter.position)


func step(delta: float, inputs: Dictionary) -> void:
	events.clear()
	if finished:
		return
	time += delta
	for fighter in fighters:
		fighter.previous = fighter.position
	for tank in tanks:
		tank.previous = tank.position
		tank.cooldown = maxf(0.0, tank.cooldown - delta)
	for squad in squads:
		squad.plan_age += delta
	for fighter in fighters:
		if fighter.boxed:
			fighter.boxed_for += delta
			if fighter.boxed_for >= calming_down(fighter.squad):
				_release(fighter)
	for seat: int in seats:
		if fighter_by_id(seats[seat]).boxed:
			_swap(seat)
	var intents := {}
	for seat: int in seats:
		if inputs.has(seat):
			intents[seats[seat]] = inputs[seat]
	for fighter in fighters:
		if not fighter.boxed and not is_player(fighter.id):
			intents[fighter.id] = _brains[fighter.id].decide(self, fighter, delta)
	for fighter in fighters:
		if not fighter.boxed:
			_act(fighter, intents.get(fighter.id, null), delta)
	for seat: int in seats:
		if inputs.has(seat) and inputs[seat].swap:
			_swap(seat)
	_keep_apart()
	_step_boxes(delta)
	_step_turrets(delta)
	_step_shots(delta)
	_drop_supplies(delta)
	_step_mending(delta)
	_check_finished()


func _act(fighter: Fighter, intent: Intent, delta: float) -> void:
	fighter.cooldown = maxf(0.0, fighter.cooldown - delta)
	fighter.since_hurt += delta
	fighter.safe = maxf(0.0, fighter.safe - delta)
	if fighter.since_hurt > Fighter.REST_BEFORE_HEALING:
		fighter.health = minf(Fighter.MOST_HEALTH, fighter.health + Fighter.HEALING * delta)
	fighter.stunned = maxf(0.0, fighter.stunned - delta)
	fighter.knock = fighter.knock.move_toward(Vector2.ZERO, 30.0 * delta)
	if intent == null or fighter.stunned > 0.0:
		intent = Intent.new()
		intent.aim = fighter.position + fighter.facing
	if intent.aim.distance_squared_to(fighter.position) > 0.01:
		fighter.facing = fighter.position.direction_to(intent.aim)
	var move := intent.move.limit_length(1.0)
	var tank := tank_by_id(fighter.driving)
	if tank:
		tank.velocity = tank.velocity.move_toward(move * Tank.SPEED, Tank.ACCELERATION * delta)
		tank.position = map.push_out(tank.position + tank.velocity * delta, Tank.RADIUS)
		tank.facing = fighter.facing
		fighter.position = tank.position
		fighter.velocity = tank.velocity
	else:
		var speed := Fighter.CARRYING_SPEED if fighter.carrying else Fighter.SPEED
		fighter.velocity = fighter.velocity.move_toward(move * speed, Fighter.ACCELERATION * delta)
		fighter.position = map.push_out(fighter.position + (fighter.velocity + fighter.knock) * delta, Fighter.RADIUS)
	var squad := squads[fighter.squad]
	if intent.order >= 0:
		squad.order = intent.order
		events.append({"kind": &"order", "squad": squad.id})
	if intent.next_plan:
		var place := recipes.find(squad.asked) + 1
		squad.asked = recipes[place] if place < recipes.size() else &""
		squad.plan_age = 100.0
	if intent.use:
		_use(fighter, intent.aim)
	if intent.unpack:
		_unpack(fighter)
	if intent.throw and fighter.carrying:
		_throw(fighter, intent.aim)
	if intent.fire and not fighter.carrying:
		_fire(fighter, tank)


func _use(fighter: Fighter, aim: Vector2) -> void:
	var choice := use_choice(fighter, aim)
	match choice.does:
		&"leave":
			_leave_tank(fighter)
		&"board":
			var tank := tank_by_id(choice.tank)
			tank.driver = fighter.id
			tank.squad = fighter.squad
			fighter.driving = tank.id
			fighter.position = tank.position
			events.append({"kind": &"board", "at": tank.position})
		&"stack":
			_give_up_box(fighter)
			squads[choice.squad].heights[choice.column] += 1
			events.append({"kind": &"stack", "squad": choice.squad, "by": fighter.id})
		&"put_down":
			_give_up_box(fighter)
			_add_loose(fighter.position + fighter.facing * 0.8)
		&"lift":
			for box in boxes:
				if box.id == choice.box:
					boxes.erase(box)
					break
			fighter.spare = fighter.carrying
			fighter.carrying = true
			events.append({"kind": &"lift", "by": fighter.id})
		&"take":
			squads[choice.squad].heights[choice.column] -= 1
			fighter.carrying = true
			events.append({"kind": &"lift" if choice.squad == fighter.squad else &"steal", "by": fighter.id})


func _unpack(fighter: Fighter) -> void:
	var squad := squads[fighter.squad]
	if fighter.driving >= 0 or not near_pad(fighter, fighter.squad) or squad.boxes() == 0:
		return
	var recipe := Recipes.made_by(squad.heights, recipes)
	var refused := recipe == &"" or (recipe == &"teammate" and living(squad.id).size() >= Squad.MOST)
	if refused or (fighter.carrying and Recipes.WEAPONS.has(recipe)):
		events.append({"kind": &"refused", "by": fighter.id, "recipe": recipe})
		return
	squad.heights = [0, 0, 0, 0]
	squad.plan_age = 100.0
	var toward := _outward(squad)
	match recipe:
		&"first_aid":
			for other in living(squad.id):
				other.health = Fighter.MOST_HEALTH
			if not has_rival:
				squad.health = minf(squad.most_health, squad.health + 150.0)
		&"teammate":
			_let_out(squad)
		&"tank":
			var tank := Tank.new()
			tank.id = _take_id()
			tank.squad = squad.id
			tank.position = squad.center() + toward * 3.0
			tank.previous = tank.position
			tank.facing = toward
			tanks.append(tank)
		&"turret":
			if turrets.size() >= Turret.MOST:
				_retire_turret()
			var turret := Turret.new()
			turret.id = _take_id()
			turret.squad = squad.id
			turret.position = _turret_spot(fighter.position + fighter.facing * 1.2)
			turret.facing = fighter.facing
			turret.rounds = int(Turret.ROUNDS * _plenty(squad.id))
			turrets.append(turret)
		_:
			_arm(fighter, recipe)
			if squad.perks.has(&"two_for_one"):
				for other in living(squad.id):
					if not other.is_armed() and other.driving < 0:
						_arm(other, recipe)
						break
	events.append({"kind": &"unpack", "squad": squad.id, "recipe": recipe, "by": fighter.id})


## The nearest open cell with no other turret in the way.
func _turret_spot(near: Vector2) -> Vector2:
	var best := ArenaMap.center(map.nearest_free(Vector2i(near.floor())))
	var best_distance := INF
	for y in range(-4, 5):
		for x in range(-4, 5):
			var cell := Vector2i(near.floor()) + Vector2i(x, y)
			var at := ArenaMap.center(cell)
			var distance := at.distance_to(near)
			if distance >= best_distance or map.is_solid(cell) or not map.is_clear(near, at):
				continue
			if turrets.any(func(other: Turret) -> bool: return other.position.distance_to(at) < Turret.APART):
				continue
			best = at
			best_distance = distance
	return best


## Makes room for a new turret: the one with the least tape left goes.
func _retire_turret() -> void:
	var emptiest := turrets[0]
	for turret in turrets:
		if turret.rounds < emptiest.rounds:
			emptiest = turret
	turrets.erase(emptiest)
	events.append({"kind": &"worn_out", "at": emptiest.position, "replaced": true})


func _arm(fighter: Fighter, weapon: StringName) -> void:
	fighter.weapon = weapon
	fighter.rounds = int(Weapons.ALL[weapon].rounds * _plenty(fighter.squad))


func _plenty(squad: int) -> float:
	return 1.0 + 0.5 * squads[squad].perks.get(&"spare_rounds", 0)


## Lets a beaten teammate out of their box, or brings in a new one when there's a place left.
func _let_out(squad: Squad) -> void:
	for fighter in fighters:
		if fighter.squad == squad.id and fighter.boxed:
			_release(fighter)
			return
	for other in fighters:
		if other.squad == squad.id:
			_release(_add_fighter(squad.id, _brains[other.id].difficulty))
			return


func _release(fighter: Fighter) -> void:
	var squad := squads[fighter.squad]
	fighter.boxed = false
	fighter.boxed_for = 0.0
	fighter.health = Fighter.MOST_HEALTH
	fighter.safe = Fighter.SAFE_AFTER
	fighter.weapon = &"claws"
	fighter.rounds = 0
	fighter.stunned = 0.0
	fighter.velocity = Vector2.ZERO
	fighter.knock = Vector2.ZERO
	fighter.position = squad.center() + _outward(squad) * 2.0
	fighter.previous = fighter.position
	if squad.perks.has(&"welcome_gift"):
		_arm(fighter, &"pea_shooter")
	events.append({"kind": &"release", "who": fighter.id, "at": fighter.position})


## From a pad toward the middle of the arena.
func _outward(squad: Squad) -> Vector2:
	return squad.center().direction_to(Vector2(ArenaMap.SIZE) / 2.0)


func _throw(fighter: Fighter, aim: Vector2) -> void:
	_give_up_box(fighter)
	var box := Box.new()
	box.id = _take_id()
	box.state = Box.THROWN
	box.squad = fighter.squad
	box.from = fighter.position
	var distance := clampf(fighter.position.distance_to(aim), 2.0, THROW_DISTANCE)
	var to := fighter.position + fighter.facing * distance
	box.to = fighter.position.lerp(to, map.wall_along(fighter.position, to))
	box.duration = maxf(0.15, box.from.distance_to(box.to) / 13.0)
	box.position = box.from
	box.previous = box.from
	box.height = 1.0
	box.previous_height = 1.0
	boxes.append(box)
	events.append({"kind": &"throw", "by": fighter.id})


func _fire(fighter: Fighter, tank: Tank) -> void:
	var name := &"cannon" if tank else fighter.weapon
	var weapon: Dictionary = Weapons.ALL[name]
	if (tank.cooldown if tank else fighter.cooldown) > 0.0:
		return
	if tank:
		tank.cooldown = weapon.every
	else:
		fighter.cooldown = weapon.every
	if name == &"claws":
		events.append({"kind": &"swipe", "by": fighter.id})
		for other in targets_near(fighter.squad, fighter.position, weapon.reach):
			if other.boxed or other.driving >= 0:
				continue
			var away := other.position - fighter.position
			if away.length() < weapon.reach + _width(other) - Fighter.RADIUS and away.normalized().dot(fighter.facing) > 0.4:
				_hurt(other, weapon.damage, away.normalized() * 4.0, &"claws", fighter.id)
		for other in tanks:
			if other.squad != fighter.squad and other.position.distance_to(fighter.position) < weapon.reach + Tank.RADIUS:
				_hurt_tank(other, weapon.damage)
		var rival := squads[1 - fighter.squad]
		if has_rival and fighter.position.distance_to(rival.center()) < weapon.reach + Squad.PAD_RADIUS:
			_hurt_pad(rival, weapon.damage)
		return
	if weapon.has("cone"):
		_blow(fighter, name, weapon)
	else:
		_shoot(fighter.squad, name, fighter.position, fighter.facing, 1.0 if tank else 0.5, fighter.id)
	if not tank:
		fighter.rounds -= 1
		if fighter.rounds <= 0:
			fighter.weapon = &"claws"


## Hurts everyone in a cone at once, unless something solid stands between.
func _blow(fighter: Fighter, name: StringName, weapon: Dictionary) -> void:
	events.append({"kind": &"fire", "weapon": name, "at": fighter.position + fighter.facing * 0.6, "way": fighter.facing, "shooter": fighter.id})
	for other in targets_near(fighter.squad, fighter.position, weapon.reach):
		if other.boxed or other.driving >= 0:
			continue
		if _blown(fighter, other.position, _width(other), weapon):
			_hurt(other, _damage(name, fighter.squad), fighter.position.direction_to(other.position) * float(weapon.push), name, fighter.id)
	for tank: Tank in tanks.duplicate():
		if tank.squad != fighter.squad and _blown(fighter, tank.position, Tank.RADIUS, weapon):
			_hurt_tank(tank, weapon.damage)
	var rival := squads[1 - fighter.squad]
	if has_rival and _blown(fighter, rival.center(), Squad.PAD_RADIUS, weapon):
		_hurt_pad(rival, weapon.damage)


func _blown(fighter: Fighter, at: Vector2, width: float, weapon: Dictionary) -> bool:
	var away := at - fighter.position
	if away.length() > float(weapon.reach) + width or not map.is_clear(fighter.position, at):
		return false
	# Someone wide, or right in front, is caught by their edge.
	return absf(fighter.facing.angle_to(away)) < float(weapon.cone) + atan2(width, away.length())


func _shoot(squad: int, name: StringName, from: Vector2, facing: Vector2, muzzle: float, shooter := -1) -> void:
	var weapon: Dictionary = Weapons.ALL[name]
	var shot := Shot.new()
	shot.id = _take_id()
	shot.squad = squad
	shot.weapon = name
	shot.shooter = shooter
	shot.position = from + facing * muzzle
	# A muzzle poked into a wall fires from where its owner stands instead.
	if not map.is_clear(from, shot.position):
		shot.position = from
	shot.previous = shot.position
	shot.velocity = facing.rotated(random.randf_range(-weapon.spread, weapon.spread)) * weapon.speed
	shot.left = weapon.reach
	shots.append(shot)
	events.append({"kind": &"fire", "weapon": name, "at": shot.position, "way": facing, "shooter": shooter})


## How wide someone is, which matters once some of them are bosses.
static func _width(fighter: Fighter) -> float:
	return (fighter as Critter).radius if fighter is Critter else Fighter.RADIUS


## What a weapon does, with its squad's perks counted.
func _damage(name: StringName, squad: int) -> float:
	return float(Weapons.ALL[name].damage) * (1.0 + (0.67 * squads[squad].perks.get(&"hot_peas", 0) if name == &"pea_shooter" else 0.0))


func _step_turrets(delta: float) -> void:
	for index in range(turrets.size() - 1, -1, -1):
		var turret := turrets[index]
		turret.cooldown -= delta
		if turret.cooldown > 0.0:
			continue
		var best: Fighter = null
		var nearest := Turret.REACH
		for enemy in targets_near(turret.squad, turret.position, Turret.REACH):
			var distance := turret.position.distance_to(enemy.position)
			if distance < nearest and not enemy.boxed and map.is_clear(turret.position, enemy.position):
				nearest = distance
				best = enemy
		if best == null:
			turret.cooldown = 0.1
			continue
		turret.cooldown = Weapons.ALL[&"tape"].every
		turret.facing = turret.position.direction_to(best.position + best.velocity * nearest / Weapons.ALL[&"tape"].speed)
		_shoot(turret.squad, &"tape", turret.position, turret.facing, 0.4)
		turret.rounds -= 1
		if turret.rounds <= 0:
			turrets.remove_at(index)
			events.append({"kind": &"worn_out", "at": turret.position})


func _hurt_pad(squad: Squad, damage: float) -> void:
	squad.health = maxf(0.0, squad.health - damage)
	events.append({"kind": &"pad_hurt", "squad": squad.id, "at": squad.center(), "damage": damage})


## What did it and who, if anyone, only go into the event, for whoever shows it.
func _hurt(fighter: Fighter, damage: float, push := Vector2.ZERO, weapon := &"", shooter := -1) -> void:
	if fighter.safe > 0.0:
		return
	fighter.health -= damage
	fighter.since_hurt = 0.0
	fighter.knock += push
	events.append({"kind": &"hurt", "who": fighter.id, "at": fighter.position, "damage": damage, "way": push.normalized(), "weapon": weapon, "shooter": shooter})
	if fighter.health > 0.0 or fighter.boxed:
		return
	fighter.health = 0.0
	fighter.boxed = true
	fighter.boxed_for = 0.0
	_drop_all(fighter)
	events.append({"kind": &"boxed", "who": fighter.id, "at": fighter.position, "shooter": shooter})
	for seat: int in seats:
		if seats[seat] == fighter.id:
			_swap(seat)


func _hurt_tank(tank: Tank, damage: float) -> void:
	if tank.health <= 0.0:
		return
	tank.health -= damage
	events.append({"kind": &"clang", "who": tank.id, "at": tank.position, "damage": damage})
	if tank.health > 0.0:
		return
	var driver := fighter_by_id(tank.driver)
	if driver:
		driver.driving = -1
		driver.stunned = 0.5
	tanks.erase(tank)
	events.append({"kind": &"blast", "at": tank.position, "size": 2.5})


func _leave_tank(fighter: Fighter) -> void:
	var tank := tank_by_id(fighter.driving)
	fighter.driving = -1
	if tank:
		tank.driver = -1
		tank.velocity = Vector2.ZERO
		fighter.position = map.push_out(tank.position + fighter.facing.orthogonal() * 1.3, Fighter.RADIUS)


## Moves a player to the nearest teammate nobody else is playing.
func _swap(seat: int) -> void:
	var now := fighter_by_id(seats[seat])
	var candidates: Array[Fighter] = []
	for fighter in living(now.squad):
		if fighter.id != now.id and not is_player(fighter.id):
			candidates.append(fighter)
	if candidates.is_empty():
		return
	var next := candidates[0]
	if now.boxed:
		for fighter in candidates:
			if fighter.position.distance_squared_to(now.position) < next.position.distance_squared_to(now.position):
				next = fighter
	else:
		# Going around in order reaches everyone, where the nearest would only swap two back and forth.
		for fighter in candidates:
			if fighter.id > now.id:
				next = fighter
				break
	seats[seat] = next.id
	events.append({"kind": &"swap", "seat": seat, "to": next.id})


func _keep_apart() -> void:
	for first in fighters.size():
		var one := fighters[first]
		if one.boxed or one.driving >= 0:
			continue
		for second in range(first + 1, fighters.size()):
			var other := fighters[second]
			if other.boxed or other.driving >= 0:
				continue
			var away := other.position - one.position
			var overlap := Fighter.RADIUS * 2.0 - away.length()
			if overlap > 0.0:
				var push := (away.normalized() if away.length() > 0.001 else Vector2.RIGHT) * overlap * 0.5
				one.position = map.push_out(one.position - push, Fighter.RADIUS)
				other.position = map.push_out(other.position + push, Fighter.RADIUS)
		for tank in tanks:
			var away := one.position - tank.position
			var overlap := Fighter.RADIUS + Tank.RADIUS - away.length()
			if overlap > 0.0:
				var push := (away.normalized() if away.length() > 0.001 else Vector2.RIGHT) * overlap
				one.position = map.push_out(one.position + push, Fighter.RADIUS)


func _step_boxes(delta: float) -> void:
	for index in range(boxes.size() - 1, -1, -1):
		var box := boxes[index]
		box.previous = box.position
		box.previous_height = box.height
		if box.state == Box.LOOSE:
			continue
		box.time += delta
		var share := minf(1.0, box.time / box.duration)
		if box.state == Box.FALLING:
			box.height = Box.DROP_HEIGHT * (1.0 - share * share)
		else:
			box.position = box.from.lerp(box.to, share)
			box.height = lerpf(1.0, 0.0, share) + sin(share * PI) * 1.1
			if _box_hits(box):
				share = 1.0
		if share >= 1.0:
			boxes.remove_at(index)
			_land(box)


func _box_hits(box: Box) -> bool:
	var way := box.from.direction_to(box.to) * 7.0
	for fighter in targets_near(box.squad, box.position, 1.0):
		if fighter.boxed or fighter.driving >= 0 or fighter.position.distance_to(box.position) >= _width(fighter) + 0.5:
			continue
		if squads[box.squad].perks.has(&"heavy_boxes"):
			for other in targets_near(box.squad, box.position, 2.2):
				if other != fighter and other.position.distance_to(box.position) < 2.2:
					_floor(other, way)
		_floor(fighter, way)
		return true
	return false


func _floor(fighter: Fighter, push: Vector2) -> void:
	fighter.stunned = THROW_STUN
	_drop_all(fighter)
	_hurt(fighter, THROW_DAMAGE, push)


## A box thrown onto its own squad's pad stacks itself; any other lands on the floor.
func _land(box: Box) -> void:
	if box.state == Box.THROWN:
		var squad := squads[box.squad]
		if box.position.distance_to(squad.center()) < 1.6:
			var column := squad.column_near(box.position, false)
			if column >= 0:
				squad.heights[column] += 1
				events.append({"kind": &"stack", "squad": squad.id, "by": -1})
				return
	_add_loose(box.position)
	events.append({"kind": &"land", "at": box.position})


func _add_loose(at: Vector2) -> void:
	var box := Box.new()
	box.id = _take_id()
	box.state = Box.LOOSE
	box.position = ArenaMap.center(_free_cell(Vector2i(at.floor())))
	box.previous = box.position
	boxes.append(box)


## The nearest open cell with no box in it.
func _free_cell(cell: Vector2i) -> Vector2i:
	var taken := {}
	for box in boxes:
		if box.state != Box.THROWN:
			taken[Vector2i(box.position.floor())] = true
	for ring in 8:
		for y in range(cell.y - ring, cell.y + ring + 1):
			for x in range(cell.x - ring, cell.x + ring + 1):
				var other := Vector2i(x, y)
				if maxi(absi(x - cell.x), absi(y - cell.y)) == ring and not map.is_solid(other) and not taken.has(other):
					return other
	return map.nearest_free(cell)


func _step_shots(delta: float) -> void:
	for index in range(shots.size() - 1, -1, -1):
		var shot := shots[index]
		shot.previous = shot.position
		var to := shot.position + shot.velocity * delta
		var open := map.wall_along(shot.position, to)
		var nearest := open
		var who: Fighter = null
		var what: Tank = null
		for fighter in targets_near(shot.squad, shot.position, 0.6):
			if fighter.boxed or fighter.driving >= 0:
				continue
			var share := _meets(shot.position, to, fighter.position, _width(fighter) + Shot.RADIUS)
			if share <= nearest and share < 1.0:
				nearest = share
				who = fighter
		for tank in tanks:
			if tank.squad == shot.squad:
				continue
			var share := _meets(shot.position, to, tank.position, Tank.RADIUS + Shot.RADIUS)
			if share <= nearest and share < 1.0:
				nearest = share
				who = null
				what = tank
		var rival := squads[1 - shot.squad]
		var pad_share := _meets(shot.position, to, rival.center(), Squad.PAD_RADIUS)
		var hits_pad := has_rival and pad_share <= nearest and pad_share < 1.0
		if hits_pad:
			nearest = pad_share
			who = null
			what = null
		shot.position = shot.position.lerp(to, nearest)
		shot.left -= shot.velocity.length() * delta
		if nearest >= 1.0 and shot.left > 0.0:
			continue
		shots.remove_at(index)
		var weapon: Dictionary = Weapons.ALL[shot.weapon]
		if weapon.has("blast"):
			_blast(shot, weapon)
		elif hits_pad:
			_hurt_pad(rival, _damage(shot.weapon, shot.squad))
		elif who:
			_hurt(who, _damage(shot.weapon, shot.squad), shot.velocity.normalized() * 1.5, shot.weapon, shot.shooter)
		elif what:
			_hurt_tank(what, _damage(shot.weapon, shot.squad))
		else:
			events.append({"kind": &"miss", "at": shot.position})


## Full damage at the middle, half at the edge, and none behind a wall.
func _blast(shot: Shot, weapon: Dictionary) -> void:
	var wide: float = weapon.blast * (1.0 + 0.33 * squads[shot.squad].perks.get(&"fireworks", 0))
	events.append({"kind": &"blast", "at": shot.position, "size": wide})
	for fighter in targets_near(shot.squad, shot.position, wide):
		if fighter.boxed or fighter.driving >= 0:
			continue
		var distance := maxf(0.0, fighter.position.distance_to(shot.position) - _width(fighter))
		if distance < wide and map.is_clear(shot.position, fighter.position):
			var push := shot.position.direction_to(fighter.position) * 9.0
			_hurt(fighter, weapon.damage * (1.0 - 0.5 * distance / wide), push, shot.weapon, shot.shooter)
	for tank: Tank in tanks.duplicate():
		if tank.squad == shot.squad:
			continue
		var distance := maxf(0.0, tank.position.distance_to(shot.position) - Tank.RADIUS)
		if distance < wide:
			_hurt_tank(tank, weapon.damage * (1.0 - 0.5 * distance / wide))
	var rival := squads[1 - shot.squad]
	if has_rival and rival.center().distance_to(shot.position) < wide + Squad.PAD_RADIUS:
		_hurt_pad(rival, weapon.damage)


## How far along a line it first touches a circle, or 1 when it doesn't.
static func _meets(from: Vector2, to: Vector2, center: Vector2, radius: float) -> float:
	if from.distance_squared_to(center) <= radius * radius:
		return 0.0
	var share := Geometry2D.segment_intersects_circle(from, to, center, radius)
	return share if share >= 0.0 else 1.0


func gain_perk(squad: Squad, perk: StringName) -> void:
	squad.perks[perk] = squad.perks.get(perk, 0) + 1
	if perk == &"new_pallet":
		squad.most_health += 400.0
		squad.health = squad.most_health


func _step_mending(delta: float) -> void:
	for squad in squads:
		if not squad.perks.has(&"menders") or squad.health <= 0.0:
			continue
		for fighter in living(squad.id):
			if near_pad(fighter, squad.id) and fighter.since_hurt > 2.0:
				squad.health = minf(squad.most_health, squad.health + 5.0 * squad.perks[&"menders"] * delta)


func _drop_supplies(delta: float) -> void:
	_drop_in -= delta
	if _drop_in > 0.0:
		return
	_drop_in = DROP_EVERY / (1.0 + 0.25 * squads[0].perks.get(&"airmail", 0))
	if boxes.size() >= MOST_LOOSE:
		return
	_drops += 1
	# Both sides get the same place, turned around, so luck never picks a winner.
	for attempt in 20:
		var cell := Vector2i(random.randi_range(2, 17), random.randi_range(1, ArenaMap.SIZE.y - 2))
		if map.is_solid(cell) or _free_cell(cell) != cell:
			continue
		var at := ArenaMap.center(cell)
		_add_falling(at)
		_add_falling(ArenaMap.turned(at))
		break
	if _drops % MIDDLE_EVERY == 0:
		_add_falling(ArenaMap.center(_free_cell(Vector2i(19 + random.randi_range(0, 1), 11 + random.randi_range(0, 1)))))


func _add_falling(at: Vector2) -> void:
	var box := Box.new()
	box.id = _take_id()
	box.position = at
	box.previous = at
	box.height = Box.DROP_HEIGHT
	box.previous_height = box.height
	boxes.append(box)


func _check_finished() -> void:
	if squads[0].health > 0.0 and squads[1].health > 0.0 and time < TIME_LIMIT:
		return
	finished = true
	# When time runs out, the pad with the greater share left wins, which is what the bars show.
	var ours := squads[0].health / squads[0].most_health
	var theirs := squads[1].health / squads[1].most_health
	winner = -1 if is_equal_approx(ours, theirs) else (0 if ours > theirs else 1)
	events.append({"kind": &"finish", "winner": winner})


func _add_fighter(squad: int, difficulty: StringName) -> Fighter:
	var fighter := Fighter.new()
	fighter.id = _take_id()
	fighter.squad = squad
	var place := 0
	for other in fighters:
		place += 1 if other.squad == squad else 0
	var at := Vector2(7.5, 10.0 + place * 1.5)
	fighter.position = at if squad == 0 else ArenaMap.turned(at)
	fighter.previous = fighter.position
	fighter.facing = Vector2.RIGHT if squad == 0 else Vector2.LEFT
	fighters.append(fighter)
	_by_id[fighter.id] = fighter
	var brain := Brain.new()
	brain.difficulty = difficulty
	brain.place = place
	_brains[fighter.id] = brain
	return fighter


func _take_id() -> int:
	_next_id += 1
	return _next_id
