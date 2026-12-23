class_name PlayerController
extends RefCounted
## Turns a keyboard and mouse, a trackpad, or a gamepad into an Intent.

## How far off an enemy an aim may be, in degrees, and still be bent onto them. Automatic is well past
## 180: an enemy exactly behind can measure a hair more than that, by rounding.
const HELP := {"mouse": 2.5, "trackpad": 16.0, "automatic": 360.0}
const GAMEPAD_HELP := 11.0
## How much closer another enemy has to be before automatic aiming lets go of the one it has, so it
## doesn't flicker between two.
const HOLDS_ON := 2.0

var on_gamepad := false
## "mouse", "trackpad" (much more help) or "automatic" (no pointing at all).
var aiming := "mouse"
## Who the aim is bent toward right now, or -1. The view marks them.
var target := -1

var _last_way := Vector2.RIGHT
var _held := -1


func notice(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		on_gamepad = true
	elif event is InputEventKey or event is InputEventMouse:
		on_gamepad = false


## Call once for each step of the simulation. pointer is where the mouse points on the ground.
func read(skirmish: Skirmish, fighter: Fighter, pointer: Vector2) -> Intent:
	var intent := Intent.new()
	intent.move = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	intent.fire = Input.is_action_pressed("fire")
	intent.use = Input.is_action_just_pressed("use")
	intent.throw = Input.is_action_just_pressed("throw")
	intent.unpack = Input.is_action_just_pressed("unpack")
	intent.swap = Input.is_action_just_pressed("swap")
	intent.next_plan = Input.is_action_just_pressed("next_plan")
	for order in 4:
		if Input.is_action_just_pressed(["order_follow", "order_guard", "order_gather", "order_attack"][order]):
			intent.order = order
	intent.aim = aim_point(skirmish, fighter, pointer)
	return intent


func aim_point(skirmish: Skirmish, fighter: Fighter, pointer: Vector2) -> Vector2:
	target = -1
	var automatic := aiming == "automatic" and not on_gamepad
	var aim := pointer
	if on_gamepad or automatic:
		var stick := Vector2.ZERO if automatic else Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		if stick.length() < 0.3:
			stick = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if stick.length() > 0.3:
			_last_way = stick.normalized()
		aim = fighter.position + _last_way * 1.8
	var squad := skirmish.squads[fighter.squad]
	if fighter.carrying and skirmish.near_pad(fighter, squad.id):
		if automatic and squad.asked != &"":
			var column := Recipes.next_column(squad.heights, squad.asked)
			if column >= 0:
				return squad.column_center(column)
		return aim
	if fighter.carrying and (on_gamepad or automatic):
		aim = fighter.position + _last_way * Skirmish.THROW_DISTANCE
		if automatic and fighter.position.distance_to(squad.center()) < Skirmish.THROW_DISTANCE:
			aim = squad.center()
	var degrees: float = GAMEPAD_HELP if on_gamepad else HELP[aiming]
	return _helped(skirmish, fighter, aim, degrees, automatic)


## Bends an aim onto the enemy it's nearest to, a little ahead of them when they're running.
func _helped(skirmish: Skirmish, fighter: Fighter, aim: Vector2, degrees: float, automatic: bool) -> Vector2:
	var weapon: Dictionary = Weapons.ALL[&"cannon" if fighter.driving >= 0 else fighter.weapon]
	var reach: float = Skirmish.THROW_DISTANCE if fighter.carrying else float(weapon.reach) + 1.5
	var direction := fighter.position.direction_to(aim)
	var best := INF
	var result := aim
	for enemy in skirmish.targets_near(fighter.squad, fighter.position, reach):
		var distance := fighter.position.distance_to(enemy.position)
		if enemy.boxed or distance > reach or not skirmish.map.is_clear(fighter.position, enemy.position):
			continue
		var angle := absf(direction.angle_to(fighter.position.direction_to(enemy.position)))
		# A pointer right on top of somebody counts, however close they both are to the cat.
		var touching := not automatic and aim.distance_to(enemy.position) < 1.2
		if angle > deg_to_rad(degrees) and not touching:
			continue
		var score := distance - (HOLDS_ON if enemy.id == _held else 0.0) if automatic else angle
		if score < best:
			best = score
			target = enemy.id
			result = enemy.position + enemy.velocity * 0.5 * distance / float(weapon.get("speed", 60.0))
	_held = target
	if target < 0 and not fighter.carrying and skirmish.has_rival:
		# Nobody to aim at: their pad is what wins, so that's next.
		var pad := skirmish.squads[1 - fighter.squad].center()
		var angle := absf(direction.angle_to(fighter.position.direction_to(pad)))
		if angle <= deg_to_rad(degrees) and fighter.position.distance_to(pad) < reach and skirmish.map.is_clear(fighter.position, pad):
			result = pad
	return result

