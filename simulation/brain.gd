class_name Brain
extends RefCounted
## How the game's own fighters think. Teammates and enemies share it: they decide every so often, as
## fast as their difficulty reacts, and steer toward what they decided on every step in between.

const SIGHT := 13.0
const LOW_HEALTH := 32.0
## How often, on average, a fighter changes which way it circles, in seconds. The same for every
## difficulty: changing with every thought made quick thinkers stand still.
const CIRCLES_FOR := 1.3
## How far from its target each weapon likes to be.
const RANGES := {&"claws": 0.8, &"pea_shooter": 6.5, &"stapler": 4.5, &"bottle_rocket": 7.0, &"hair_dryer": 3.2, &"cannon": 7.5}

var difficulty := &"normal"
## Which of the squad this is, from 0; the first always keeps gathering.
var place := 0
## What it's doing, for the tests and the development overlay.
var goal := &"wait"

var _until_thinking := 0.0
var _target := -1
var _spot := Vector2.ZERO
var _box := -1
var _path := PackedVector2Array()
var _path_to := Vector2i(-1, -1)
var _path_age := 0.0
## Which way round a tank they've chosen, and how much longer they'll stick to it.
var _round_tank := Vector2.ZERO
var _rounding := 0.0
var _aim_error := 0.0
var _side := 1.0
var _dodging := false


func decide(skirmish: Skirmish, me: Fighter, delta: float) -> Intent:
	_until_thinking -= delta
	_path_age += delta
	_rounding -= delta
	if _until_thinking <= 0.0:
		var skill := _skill()
		_until_thinking = skill.reaction * skirmish.random.randf_range(0.8, 1.2)
		_aim_error = skirmish.random.randf_range(-skill.aim_error, skill.aim_error)
		_dodging = skirmish.random.randf() < skill.dodges
		if skirmish.random.randf() < _until_thinking / CIRCLES_FOR:
			_side = -_side
		_think(skirmish, me)
	var intent := Intent.new()
	intent.aim = me.position + (me.velocity if me.velocity.length() > 0.5 else me.facing)
	match goal:
		&"fight":
			_fight(skirmish, me, intent)
		&"siege":
			_siege(skirmish, me, intent)
		&"deliver":
			_deliver(skirmish, me, intent)
		&"gather":
			_gather(skirmish, me, intent)
		&"steal":
			var other := skirmish.squads[1 - me.squad]
			if skirmish.near_pad(me, other.id):
				intent.aim = other.center()
				intent.use = other.boxes() > 0
				_until_thinking = 0.0
			else:
				_walk(skirmish, me, intent, other.center())
		&"unpack":
			if skirmish.near_pad(me, me.squad):
				var recipe := Recipes.made_by(skirmish.squads[me.squad].heights, skirmish.recipes)
				if me.carrying and Recipes.WEAPONS.has(recipe):
					# A weapon needs empty paws, so toss the box aside first.
					intent.aim = me.position + skirmish.squads[me.squad].center().direction_to(me.position) * 2.0
					intent.throw = true
				else:
					intent.unpack = true
				_until_thinking = 0.0
			else:
				_walk(skirmish, me, intent, skirmish.squads[me.squad].center())
		&"board":
			var tank := skirmish.tank_by_id(_target)
			if tank and tank.driver < 0:
				if me.position.distance_to(tank.position) < Tank.RADIUS + Skirmish.REACH - 0.2:
					intent.use = true
					_until_thinking = 0.0
				else:
					_walk(skirmish, me, intent, tank.position)
		&"go":
			if me.position.distance_to(_spot) > 2.0:
				_walk(skirmish, me, intent, _spot)
	if _dodging:
		_sidestep(skirmish, me, intent)
	return intent


## Steps out of the way of a shot that's about to arrive, to whichever side is shorter.
func _sidestep(skirmish: Skirmish, me: Fighter, intent: Intent) -> void:
	for shot in skirmish.shots:
		if shot.squad == me.squad:
			continue
		var gap := me.position - shot.position
		var way := shot.velocity.normalized()
		var ahead := gap.dot(way)
		if ahead <= 0.0 or ahead > shot.velocity.length() * 0.5:
			continue
		var across := gap - way * ahead
		var clear: float = Weapons.ALL[shot.weapon].get("blast", 0.0) * 0.6 + Fighter.RADIUS + 0.4
		if across.length() > clear:
			continue
		var side := across.normalized() if across.length() > 0.05 else way.orthogonal() * _side
		if skirmish.map.is_solid(Vector2i((me.position + side).floor())):
			side = -side
		intent.move = side
		return


func _skill() -> Dictionary:
	return Difficulty.ALL[difficulty]


func _think(skirmish: Skirmish, me: Fighter) -> void:
	var squad := skirmish.squads[me.squad]
	if squad.claims.get(_box, -1) == me.id:
		squad.claims.erase(_box)
	_box = -1
	_review_plan(skirmish, squad)
	var enemy := _choose_enemy(skirmish, me)
	var distance := me.position.distance_to(enemy.position) if enemy else INF
	var sees := enemy != null and distance < SIGHT and skirmish.map.is_clear(me.position, enemy.position)
	var dangerous := me.is_armed() or me.driving >= 0
	_target = enemy.id if enemy else -1

	if me.carrying:
		# A box in the paws is a weapon too, when somebody's right there.
		if sees and distance < 4.5:
			goal = &"fight"
		else:
			goal = &"unpack" if _should_unpack(skirmish, squad, me) else &"deliver"
		return
	if me.driving >= 0:
		goal = &"fight" if sees else &"siege"
		return
	if sees and me.health < LOW_HEALTH and distance > 3.0 and me.position.distance_to(squad.center()) > 5.0:
		goal = &"go"
		_spot = squad.center()
		return
	if sees and (distance < 3.0 or (dangerous and (distance < 9.0 or squad.order != Squad.GATHER or not squad.led))):
		goal = &"fight"
		return
	if _should_unpack(skirmish, squad, me):
		goal = &"unpack"
		return
	for tank in skirmish.tanks:
		if tank.driver < 0 and tank.position.distance_to(me.position) < 14.0:
			goal = &"board"
			_target = tank.id
			return
	var leader := skirmish.leader_of(me.squad)
	if squad.led and leader:
		match squad.order:
			Squad.FOLLOW:
				goal = &"go"
				_spot = leader.position
				return
			Squad.GUARD:
				goal = &"go"
				_spot = squad.center() + Vector2(0.0, (place - 1) * 3.0)
				return
			Squad.ATTACK:
				if dangerous:
					goal = &"siege"
					return
	elif dangerous and _should_attack(skirmish, me):
		goal = &"siege"
		return
	_choose_box(skirmish, squad, me)


## Without a player's orders, one stays home gathering while the others go looking for a fight.
func _should_attack(skirmish: Skirmish, me: Fighter) -> bool:
	var friends := skirmish.living(me.squad)
	var armed := 0
	for friend in friends:
		armed += 1 if friend.is_armed() or friend.driving >= 0 else 0
	if (skirmish.has_rival and friends.size() > skirmish.living(1 - me.squad).size() + 1) or friends.size() == 1:
		return true
	return armed >= 2 and friends[0].id != me.id


## Looking down a line at each of a whole wave would cost too much; the nearest are who matter.
func _nearest_few(me: Fighter, all: Array[Fighter]) -> Array[Fighter]:
	if all.size() <= 8:
		return all
	var order: Array = []
	for other in all:
		order.append([me.position.distance_squared_to(other.position), other.id, other])
	order.sort()
	var few: Array[Fighter] = []
	for index in 8:
		few.append(order[index][2])
	return few


func _choose_enemy(skirmish: Skirmish, me: Fighter) -> Fighter:
	var best: Fighter = null
	var best_score := INF
	for other in _nearest_few(me, skirmish.targets_for(me.squad)):
		var score := me.position.distance_to(other.position)
		if not skirmish.map.is_clear(me.position, other.position):
			score += 8.0
		if _skill().focus:
			score += other.health * 0.04
		if score < best_score:
			best = other
			best_score = score
	return best


func _should_unpack(skirmish: Skirmish, squad: Squad, me: Fighter) -> bool:
	# A recipe the player asked for is the player's to unpack.
	if squad.led and squad.asked != &"":
		return false
	var recipe := Recipes.made_by(squad.heights, skirmish.recipes)
	if recipe == &"" or recipe != squad.plan:
		return false
	if Recipes.WEAPONS.has(recipe):
		return not me.is_armed()
	if recipe == &"teammate" and skirmish.living(squad.id).size() >= Squad.MOST:
		return false
	for friend in skirmish.living(squad.id):
		if friend.id == me.id or skirmish.is_player(friend.id) or friend.driving >= 0:
			continue
		if friend.position.distance_to(squad.center()) < me.position.distance_to(squad.center()):
			return false
	return true


## Picks what to stack next, from what the stack can still become.
func _review_plan(skirmish: Skirmish, squad: Squad) -> void:
	if squad.led and squad.asked != &"" and Recipes.can_become(squad.heights, squad.asked):
		squad.plan = squad.asked
		return
	var possible := Recipes.can_become(squad.heights, squad.plan)
	if possible and squad.plan_age < 2.5:
		return
	squad.plan_age = 0.0
	var friends := skirmish.living(squad.id)
	var unarmed := 0
	var hurt := 0.0
	var staplers := 0
	var rockets := 0
	var dryers := 0
	for friend in friends:
		staplers += 1 if friend.weapon == &"stapler" else 0
		rockets += 1 if friend.weapon == &"bottle_rocket" else 0
		dryers += 1 if friend.weapon == &"hair_dryer" else 0
		hurt += 1.0 - friend.health / Fighter.MOST_HEALTH
		if not friend.is_armed() and friend.driving < 0 and not skirmish.is_player(friend.id):
			unarmed += 1
	var enemy_tank := false
	for tank in skirmish.tanks:
		enemy_tank = enemy_tank or tank.squad != squad.id
	var worth := {
		&"pea_shooter": 1.8 if unarmed > 0 else -2.0,
		# A squad that mixes its weapons does better than one that repeats itself.
		&"stapler": 3.0 - staplers * 0.5 if unarmed > 0 else -2.0,
		&"bottle_rocket": (4.5 if enemy_tank else 3.1 - rockets * 0.6) if unarmed > 0 else -2.0,
		&"first_aid": hurt * 2.0,
		&"hair_dryer": (3.5 if dryers == 0 else 1.6) if unarmed > 0 else -2.0,
		# Another pair of paws is worth less while the ones here have nothing to fight with.
		&"teammate": (3.8 if unarmed == 0 else 2.4) if friends.size() < Squad.MOST else -9.0,
		&"turret": 3.4 - skirmish.turrets.size() * 0.5,
		&"tank": 3.4 if unarmed == 0 else 2.2,
	}
	# A finished stack still here after a while has no taker, so build it into something bigger.
	var ignored := squad.plan if possible and Recipes.boxes_needed(squad.heights, squad.plan) == 0 else &""
	var noise: float = _skill().planning_noise
	var best := -INF
	for recipe in skirmish.recipes:
		if recipe == ignored or not Recipes.can_become(squad.heights, recipe):
			continue
		var score: float = worth[recipe] - Recipes.boxes_needed(squad.heights, recipe) * 0.4
		score += skirmish.random.randf_range(0.0, noise) + (0.5 if recipe == squad.plan else 0.0)
		if score > best:
			best = score
			squad.plan = recipe


func _choose_box(skirmish: Skirmish, squad: Squad, me: Fighter) -> void:
	var best := INF
	goal = &"go"
	_spot = squad.center()
	for box in skirmish.boxes:
		if box.state == Box.THROWN:
			continue
		var claimant := skirmish.fighter_by_id(squad.claims.get(box.id, -1))
		if claimant and claimant.id != me.id and not claimant.boxed:
			continue
		var cost := me.position.distance_to(box.position) + box.position.distance_to(squad.center()) * 0.6
		if cost < best:
			best = cost
			goal = &"gather"
			_box = box.id
	var other := skirmish.squads[1 - me.squad]
	if _skill().steals and other.boxes() > 0 and place > 0:
		var cost := me.position.distance_to(other.center()) + other.center().distance_to(squad.center()) * 0.6
		if cost - other.boxes() * 3.0 < best:
			goal = &"steal"
			_box = -1
	if _box >= 0:
		squad.claims[_box] = me.id


func _gather(skirmish: Skirmish, me: Fighter, intent: Intent) -> void:
	for box in skirmish.boxes:
		if box.id != _box:
			continue
		if box.state == Box.LOOSE and me.position.distance_to(box.position) < Skirmish.REACH - 0.2:
			intent.aim = box.position
			intent.use = true
			_until_thinking = 0.0
		elif me.position.distance_to(box.position) > 0.8:
			_walk(skirmish, me, intent, box.position)
		return
	_until_thinking = 0.0


func _deliver(skirmish: Skirmish, me: Fighter, intent: Intent) -> void:
	var squad := skirmish.squads[me.squad]
	if not skirmish.near_pad(me, squad.id):
		_walk(skirmish, me, intent, squad.center())
		return
	var column := Recipes.next_column(squad.heights, squad.plan)
	if column >= 0:
		intent.aim = squad.column_center(column)
		intent.use = true
		_until_thinking = 0.0
	elif squad.boxes() >= 8:
		# No room: leave it beside the pad and get on with something else.
		intent.aim = me.position + squad.center().direction_to(me.position)
		intent.throw = true


func _fight(skirmish: Skirmish, me: Fighter, intent: Intent) -> void:
	var enemy := skirmish.fighter_by_id(_target)
	if enemy == null or enemy.boxed:
		_until_thinking = 0.0
		return
	var weapon := &"cannon" if me.driving >= 0 else me.weapon
	var distance := me.position.distance_to(enemy.position)
	var away := me.position.direction_to(enemy.position)
	var clear := skirmish.map.is_clear(me.position, enemy.position)
	if not clear:
		_walk(skirmish, me, intent, enemy.position)
		return
	var like: float = RANGES[weapon]
	if _skill().keeps_away and enemy.weapon == &"hair_dryer" and weapon != &"hair_dryer" and weapon != &"claws":
		like = maxf(like, float(Weapons.ALL[&"hair_dryer"].reach) + 1.2)
	var forward := clampf((distance - like) / 1.5, -1.0, 1.0)
	var sideways := 0.0 if weapon == &"claws" else 0.7 * _side
	intent.move = (away * forward + away.orthogonal() * sideways).limit_length(1.0)
	var ahead := 0.0
	if weapon != &"claws":
		ahead = distance / float(Weapons.ALL[weapon].get("speed", 100.0)) * float(_skill().leads)
	var at := enemy.position + enemy.velocity * ahead
	intent.aim = me.position + (at - me.position).rotated(_aim_error)
	if me.carrying:
		intent.move = away
		intent.throw = distance < 4.5
		return
	intent.fire = distance < float(Weapons.ALL[weapon].reach) + 0.2


## Goes for the other side's pad, which is what wins.
func _siege(skirmish: Skirmish, me: Fighter, intent: Intent) -> void:
	if not skirmish.has_rival:
		# Nothing of theirs to go for, so hold the ground in front of ours.
		var hold := skirmish.squads[me.squad].center() + Vector2(6.0, (place - 1) * 3.0)
		if me.position.distance_to(hold) > 1.5:
			_walk(skirmish, me, intent, hold)
		return
	var pad := skirmish.squads[1 - me.squad].center()
	var weapon := &"cannon" if me.driving >= 0 else me.weapon
	var distance := me.position.distance_to(pad) - Squad.PAD_RADIUS
	if distance > minf(float(Weapons.ALL[weapon].reach) - 0.3, 8.0) or not skirmish.map.is_clear(me.position, pad):
		_walk(skirmish, me, intent, pad)
		return
	intent.aim = pad
	intent.move = me.position.direction_to(pad).orthogonal() * _side * (0.0 if weapon == &"claws" else 0.5)
	intent.fire = true


## Follows the path to a place, cutting corners it can see past.
## Two of a squad meeting head-on each step to the side the other isn't on, or they'd push each other
## forever. Always keeping right would do too, but favors one side of a mirrored arena.
func _past_friends(skirmish: Skirmish, me: Fighter, way: Vector2) -> Vector2:
	for friend in skirmish.living(me.squad):
		if friend == me or friend.driving >= 0:
			continue
		var toward := friend.position - me.position
		if toward.length() < 1.2 and toward.normalized().dot(way) > 0.4 and friend.velocity.dot(way) < 0.0:
			var side := way.orthogonal()
			return (way + (side if side.dot(toward) <= 0.0 else -side)).normalized()
	return way


## Paths know the walls but not the tanks, so walk around one that's in the way.
func _around_tanks(skirmish: Skirmish, me: Fighter, way: Vector2) -> Vector2:
	for tank in skirmish.tanks:
		var toward := tank.position - me.position
		if toward.length() > Tank.RADIUS + Fighter.RADIUS + 0.35 or way.dot(toward.normalized()) < 0.35:
			continue
		var side := toward.normalized().orthogonal()
		if side.dot(way) < 0.0:
			side = -side
		# Stay on the side that was open, or they'd dither between the two.
		if not skirmish.map.is_clear(me.position, me.position + side * 1.1):
			_round_tank = -side
			_rounding = 1.2
		elif _rounding <= 0.0:
			_round_tank = side
			_rounding = 1.2
		return _round_tank
	return way


func _walk(skirmish: Skirmish, me: Fighter, intent: Intent, to: Vector2) -> void:
	var wide := me.driving >= 0
	var cell := Vector2i(to.floor())
	if cell != _path_to or _path_age > 0.7:
		_path = skirmish.map.path(me.position, to, wide)
		_path_to = cell
		_path_age = 0.0
	var reach := 1.0 if wide else 0.45
	while _path.size() > 1 and me.position.distance_to(_path[0]) < reach:
		_path.remove_at(0)
	# The path starts in the cell they stand in, which is often already behind them.
	if _path.size() > 1 and me.position.distance_to(_path[1]) < _path[0].distance_to(_path[1]):
		_path.remove_at(0)
	if not _path.is_empty():
		intent.move = me.position.direction_to(_path[0])
		if not wide:
			intent.move = _past_friends(skirmish, me, _around_tanks(skirmish, me, intent.move))
			intent.aim = me.position + intent.move * 2.0
