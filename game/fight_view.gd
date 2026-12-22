class_name FightView
extends Node3D
## Draws a Skirmish. It only ever reads from it, and smooths between its steps, so the picture can
## run at any frame rate over a simulation that always runs at one.

const CAMERA_FROM := Vector3(0, 19.0, 13.0)
## How far a head turns from its body, in radians, before the body has to come along.
const HEAD_TURNS := 1.75
## The least time between two flashes of the same fighter, so a stapler flickers and doesn't glow.
const FLASH_EVERY := 0.2
const FLASH_FOR := 0.08
## What flies off whoever is hit, by what hit them.
const BITS := {&"pea_shooter": Palette.PEA, &"stapler": Palette.STAPLE, &"tape": Palette.BLAST, &"bottle_rocket": Palette.BLAST, &"cannon": Palette.BLAST}

var skirmish: Skirmish
var camera := Camera3D.new()
var light := DirectionalLight3D.new()
var environment := Environment.new()
var debris_on := true
var shake_on := true
var flashes_on := true:
	set(on):
		flashes_on = on
		Shapes.horde_paint().set_shader_parameter("hurt_flash", 0.75 if on else 0.0)

var _fighters := {}
var _tanks := {}
var _boxes := {}
var _marks := {}
var _shots := {}
var _turrets := {}
var _horde := {}
var _bosses := {}
var _stacks: Array = [[], []]
var _strides := {}
## Whoever is still rocking from a hit or a shot of their own. Only drawn: nobody is slowed by it.
var _hits := {}
var _effects: Array[Dictionary] = []
var _moving := Node3D.new()
var _arena: MeshInstance3D
var _walls: MeshInstance3D
var _player_ring := Shapes.ring(0.75, 0.12, Palette.PLAYER)
var _target_ring := Shapes.ring(0.72, 0.1, Palette.MARK)
var _aim_line := Shapes.block(Vector3(1, 0.02, 0.07), Color(Palette.MARK, 0.5), Vector3.ZERO, true)
var _column := Shapes.block(Vector3(0.96, 0.05, 0.96), Color(1, 1, 1, 0.55), Vector3.ZERO, true)
## Where to look when nobody's playing. Left at zero, the camera drifts over the middle.
var watched := Vector2.ZERO

var _look := Vector3(ArenaMap.SIZE.x / 2.0, 0, ArenaMap.SIZE.y / 2.0)
var _shake := 0.0


func _ready() -> void:
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Palette.OUTSIDE
	# Cool from the ceiling and the window, warm off the floor, and nothing to see it in but metal.
	var room := ProceduralSkyMaterial.new()
	room.sky_top_color = Color("cdc6ea")
	room.sky_horizon_color = Color("cfc0cc")
	room.ground_horizon_color = Color("d8b8a4")
	room.ground_bottom_color = Color("a98a92")
	room.sun_angle_max = 0.0
	environment.sky = Sky.new()
	environment.sky.sky_material = room
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.72
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 1.8
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	light.rotation_degrees = Vector3(-58, -35, 0)
	light.light_energy = 1.9
	light.shadow_blur = 1.6
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# Compatibility adds light up brighter, enough to wash the cats white.
		light.light_energy = 0.5
		environment.ambient_light_energy = 0.34
	light.directional_shadow_max_distance = 44.0
	add_child(light)
	camera.fov = 42.0
	camera.position = _look + CAMERA_FROM
	add_child(camera)
	camera.look_at(_look)
	add_child(_moving)
	_player_ring.position.y = 0.04
	add_child(_player_ring)
	add_child(_column)
	add_child(_target_ring)
	add_child(_aim_line)


func show_fight(next: Skirmish) -> void:
	skirmish = next
	for child in _moving.get_children():
		child.queue_free()
	for kept: Dictionary in [_fighters, _tanks, _boxes, _marks, _shots, _strides, _turrets, _horde, _bosses, _hits]:
		kept.clear()
	_effects.clear()
	_stacks = [[], []]
	_build_arena()
	var from := skirmish.fighters[0].position
	if skirmish.seats.has(0):
		_look = Vector3(from.x, 0, from.y)


## Where the mouse points on the ground.
func pointer() -> Vector2:
	var mouse := get_viewport().get_mouse_position()
	var hit: Variant = Plane(Vector3.UP, 0.5).intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	return Vector2(hit.x, hit.z) if hit != null else Vector2.ZERO


func listener() -> Vector2:
	return Vector2(_look.x, _look.z)


## Call after each step, while its events are still there.
func take_events() -> void:
	for event in skirmish.events:
		match event.kind:
			&"hurt":
				_show_hit(event)
				if skirmish.seats.get(0, -1) == event.who:
					_shake = maxf(_shake, 0.12)
			&"fire":
				if event.weapon == &"hair_dryer":
					_puff(event.at, event.way)
				else:
					_pop(event.at + event.way * 0.65, 0.65, Palette.SHOT, 0.2 if event.weapon != &"cannon" else 0.6)
				if event.shooter >= 0:
					_hit_of(event.shooter).kick = 1.0
			&"pad_hurt":
				_burst(event.at, 0.9, Palette.BOX, 1, 3.0)
			&"clang":
				_burst(event.at, 0.9, Palette.SHOT, 3, 3.0)
				_flash(event.who)
			&"miss":
				_burst(event.at, 0.5, Palette.WALL, 2, 1.5)
			&"land":
				_burst(event.at, 0.1, Palette.BOX, 4, 2.0)
			&"unpack":
				_burst(skirmish.squads[event.squad].center(), 0.8, Palette.BOX, 14, 5.0)
			&"boxed":
				_burst(event.at, 0.6, Palette.BOX, 8 if skirmish.critters.is_empty() else 3, 4.0)
			&"worn_out":
				_burst(event.at, 0.6, Palette.TAPE, 8, 4.0)
			&"blast":
				_burst(event.at, 0.4, Palette.BLAST, 10, 6.0)
				var flash := Shapes.ball(1.0, Color(Palette.BLAST, 0.6), Vector3(event.at.x, 0.4, event.at.y), true)
				flash.scale = Vector3.ONE * 0.3
				_moving.add_child(flash)
				_effects.append({"node": flash, "left": 0.22, "grows": event.size, "velocity": Vector3.ZERO})
				var distance := Vector2(_look.x, _look.z).distance_to(event.at)
				_shake = maxf(_shake, clampf(0.4 - distance * 0.03, 0.0, 0.35))


## Draws the moment a share of the way between the last step and the next.
func draw(delta: float, share: float, aim: Vector2, target := -1) -> void:
	if skirmish == null:
		return
	_settle_hits(delta)
	_draw_fighters(share, delta)
	_draw_tanks(share)
	_draw_turrets()
	_draw_horde(share, delta)
	_draw_boxes(share)
	_draw_shots(share)
	_draw_stacks()
	_draw_effects(delta)
	_draw_player(share, aim, delta)
	_draw_aim(share, aim, target)


## A line from the cat along its aim to whatever the shot would reach, and a ring around the enemy
## the aim has settled on, so it's plain where a shot will go before it's fired.
func _draw_aim(share: float, aim: Vector2, target: int) -> void:
	var player := skirmish.fighter_by_id(skirmish.seats.get(0, -1))
	var enemy := skirmish.fighter_by_id(target)
	_target_ring.visible = enemy != null and player != null and not player.boxed
	if _target_ring.visible:
		var under := enemy.previous.lerp(enemy.position, share)
		_target_ring.position = Vector3(under.x, 0.06, under.y)
	_aim_line.visible = player != null and not player.boxed and (player.is_armed() or player.driving >= 0) and not player.carrying
	if not _aim_line.visible:
		return
	var weapon: Dictionary = Weapons.ALL[&"cannon" if player.driving >= 0 else player.weapon]
	var from := player.previous.lerp(player.position, share)
	var way := from.direction_to(aim)
	var length: float = weapon.reach
	length *= skirmish.map.wall_along(from, from + way * length)
	if enemy:
		length = minf(length, from.distance_to(enemy.position))
	var start := 0.9
	_aim_line.visible = length > start
	var middle := from + way * (start + length) / 2.0
	_aim_line.position = Vector3(middle.x, 0.07, middle.y)
	_aim_line.rotation.y = -way.angle()
	_aim_line.scale.x = maxf(0.01, length - start)


func screen_point(at: Vector2, height: float) -> Vector2:
	return camera.unproject_position(Vector3(at.x, height, at.y))


func _draw_fighters(share: float, delta: float) -> void:
	for fighter in skirmish.fighters:
		if not _fighters.has(fighter.id):
			var made := Shapes.fighter(fighter.squad, _fighters.size())
			var calm := Shapes.cardboard()
			var face := Shapes.face(fighter.squad, _fighters.size())
			face.position = Vector3(0.1, 1.02, 0)
			calm.add_child(face)
			made.calm = calm
			made.painted = Shapes.painted_in(made.root)
			made.mouth_at = made.mouth.position
			_moving.add_child(made.root)
			_moving.add_child(calm)
			_fighters[fighter.id] = made
			_strides[fighter.id] = 0.0
		var parts: Dictionary = _fighters[fighter.id]
		var at := fighter.previous.lerp(fighter.position, share)
		parts.root.visible = not fighter.boxed
		parts.calm.visible = fighter.boxed
		if fighter.boxed:
			parts.calm.position = Vector3(at.x, 0, at.y)
			parts.calm.rotation.y = sin(skirmish.time * 9.0) * 0.08
			continue
		var before := Vector2(parts.root.position.x, parts.root.position.z)
		var stride := at - before
		parts.root.position = Vector3(at.x, 0.75 if fighter.driving >= 0 else 0.0, at.y)
		_turn(fighter, parts, delta)
		_walk(fighter, parts, stride.limit_length(0.5), delta)
		parts.tail.rotation.x = sin(skirmish.time * 3.0 + fighter.id) * 0.25
		parts.body.rotation.x = sin(skirmish.time * 40.0) * 0.12 if fighter.stunned > 0.0 else 0.0
		_rock(fighter.id, parts)
		parts.load.visible = fighter.carrying
		if fighter.spare and parts.load.get_child_count() == 1:
			var second := Shapes.cardboard()
			second.position.y = 0.92
			parts.load.add_child(second)
		if parts.load.get_child_count() > 1:
			parts.load.get_child(1).visible = fighter.spare
		if parts.weapon != fighter.weapon:
			parts.weapon = fighter.weapon
			for child in parts.mouth.get_children():
				child.queue_free()
			parts.mouth.add_child(Shapes.weapon(fighter.weapon))
		parts.mouth.visible = not fighter.carrying and fighter.driving < 0
		# Blinks while nothing can hurt them.
		parts.body.visible = fighter.safe <= 0.0 or fmod(skirmish.time, 0.2) < 0.13


## The body goes where the legs are taking it and the head goes where the aim is. Walking away from
## an aim that's behind it, a fighter backs up rather than running with its head on backward.
func _turn(fighter: Fighter, parts: Dictionary, delta: float) -> void:
	var aim := fighter.facing.angle()
	var body: float = -parts.root.rotation.y
	var wanted := body
	if fighter.driving >= 0:
		wanted = aim
	elif fighter.velocity.length() > 0.8:
		wanted = fighter.velocity.angle()
		if absf(angle_difference(wanted, aim)) > (HEAD_TURNS + 0.25 if not parts.backing else HEAD_TURNS - 0.25):
			parts.backing = true
			wanted += PI
		else:
			parts.backing = false
	elif absf(angle_difference(body, aim)) > HEAD_TURNS * 0.6:
		wanted = aim
	body = lerp_angle(body, wanted, 1.0 - exp(-11.0 * delta))
	parts.root.rotation.y = -body
	var turned := clampf(angle_difference(body, aim), -HEAD_TURNS, HEAD_TURNS)
	parts.head.rotation.y = lerp_angle(parts.head.rotation.y, -turned, 1.0 - exp(-22.0 * delta))


## Steps by the distance covered, never by a clock, so paws don't slide. Opposite corners move
## together, as in a trot.
func _walk(fighter: Fighter, parts: Dictionary, stride: Vector2, delta: float) -> void:
	var forward := Vector2.from_angle(-parts.root.rotation.y)
	_strides[fighter.id] += stride.dot(forward) if absf(stride.dot(forward)) > stride.length() * 0.3 else stride.length()
	var phase: float = _strides[fighter.id] * 3.6
	var effort := 0.0 if fighter.driving >= 0 else clampf(fighter.velocity.length() / 3.0, 0.0, 1.0)
	parts.effort = lerpf(parts.effort, effort, 1.0 - exp(-14.0 * delta))
	var much: float = parts.effort
	for leg in 4:
		var turn := phase + (0.0 if leg < 2 else PI)
		parts.legs[leg].rotation.z = sin(turn) * 0.75 * much
		# A paw is off the floor while it swings forward.
		parts.legs[leg].position.y = parts.leg_height + maxf(0.0, cos(turn)) * 0.1 * much
	parts.body.position.y = absf(sin(phase)) * 0.06 * much
	parts.body.rotation.z = sin(phase * 2.0) * 0.045 * much
	parts.tail.rotation.y = sin(phase) * 0.3 * much


func _draw_tanks(share: float) -> void:
	var seen := {}
	for tank in skirmish.tanks:
		seen[tank.id] = true
		if not _tanks.has(tank.id) or _tanks[tank.id].squad != tank.squad:
			if _tanks.has(tank.id):
				_tanks[tank.id].node.queue_free()
			var node := Shapes.tank(tank.squad)
			_moving.add_child(node)
			_tanks[tank.id] = {"node": node, "squad": tank.squad, "painted": Shapes.painted_in(node)}
		_paint_hit(tank.id, _tanks[tank.id])
		var at := tank.previous.lerp(tank.position, share)
		_tanks[tank.id].node.position = Vector3(at.x, 0, at.y)
		_tanks[tank.id].node.rotation.y = lerp_angle(_tanks[tank.id].node.rotation.y, -tank.facing.angle(), 0.25)
	for id: int in _tanks.keys():
		if not seen.has(id):
			_tanks[id].node.queue_free()
			_tanks.erase(id)


func _draw_turrets() -> void:
	var seen := {}
	for turret in skirmish.turrets:
		seen[turret.id] = true
		if not _turrets.has(turret.id):
			var made := Shapes.model("turret")
			made.position = Vector3(turret.position.x, 0, turret.position.y)
			_moving.add_child(made)
			_turrets[turret.id] = {"node": made, "top": made.find_child("top", true, false)}
		_turrets[turret.id].top.rotation.y = lerp_angle(_turrets[turret.id].top.rotation.y, -turret.facing.angle(), 0.35)
	_forget(_turrets, seen)


func _forget(kept: Dictionary, seen: Dictionary) -> void:
	for id: int in kept.keys():
		if not seen.has(id):
			(kept[id].node as Node).queue_free()
			kept.erase(id)


func _draw_horde(share: float, delta: float) -> void:
	if skirmish.has_rival:
		return
	var counts := {}
	var seen := {}
	for critter in skirmish.critters:
		var at := critter.previous.lerp(critter.position, share)
		var walked: float = _strides.get(critter.id, float(critter.id)) + critter.velocity.length() * delta
		_strides[critter.id] = walked
		if critter.is_boss():
			seen[critter.id] = true
			if not _bosses.has(critter.id):
				var made := Shapes.boss(critter.kind)
				_moving.add_child(made.root)
				made.node = made.root
				made.painted = Shapes.painted_in(made.root)
				made.mouth_at = made.mouth.position
				_bosses[critter.id] = made
			var parts: Dictionary = _bosses[critter.id]
			parts.root.position = Vector3(at.x, 0, at.y)
			parts.root.rotation.y = lerp_angle(parts.root.rotation.y, -critter.facing.angle(), 1.0 - exp(-8.0 * delta))
			_rock(critter.id, parts)
			for leg in 4:
				parts.legs[leg].rotation.z = sin(walked * 2.2 + (0.0 if leg < 2 else PI)) * 0.6 * minf(1.0, critter.velocity.length())
			continue
		if not _horde.has(critter.kind):
			_horde[critter.kind] = Shapes.horde(critter.kind)
			_moving.add_child(_horde[critter.kind])
		var many: MultiMesh = _horde[critter.kind].multimesh
		var place: int = counts.get(critter.kind, 0)
		if place >= many.instance_count:
			continue
		counts[critter.kind] = place + 1
		var size: float = Critter.KINDS[critter.kind].size * Shapes.DRAWN
		var tilt := sin(skirmish.time * 40.0) * 0.3 if critter.stunned > 0.0 else 0.0
		var turn := Basis(Vector3.UP, -critter.facing.angle()) * Basis(Vector3.RIGHT, tilt)
		# A hit squashes them for a moment.
		var squash := 0.22 * clampf(1.0 - critter.since_hurt * 7.0, 0.0, 1.0)
		many.set_instance_transform(place, Transform3D(turn.scaled(Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash) * size), Vector3(at.x, 0, at.y)))
		many.set_instance_custom_data(place, Color(walked * 6.0, minf(1.0, critter.velocity.length() / 1.5), clampf(1.0 - critter.since_hurt * 7.0, 0.0, 1.0), 0.0))
	for kind: StringName in _horde:
		_horde[kind].multimesh.visible_instance_count = counts.get(kind, 0)
	_forget(_bosses, seen)


func _draw_boxes(share: float) -> void:
	var seen := {}
	for box in skirmish.boxes:
		seen[box.id] = true
		if not _boxes.has(box.id):
			_boxes[box.id] = Shapes.cardboard()
			_moving.add_child(_boxes[box.id])
		var at := box.previous.lerp(box.position, share)
		_boxes[box.id].position = Vector3(at.x, lerpf(box.previous_height, box.height, share), at.y)
		_boxes[box.id].rotation.y = box.time * 7.0 if box.state == Box.THROWN else 0.0
		if box.state == Box.FALLING:
			if not _marks.has(box.id):
				_marks[box.id] = Shapes.landing_mark(Vector3(at.x, 0.04, at.y))
				_moving.add_child(_marks[box.id])
			# The square closes in on where it lands.
			var left := 1.0 + 1.2 * (1.0 - box.time / box.duration)
			_marks[box.id].scale = Vector3(left, 1, left)
		elif _marks.has(box.id):
			_marks[box.id].queue_free()
			_marks.erase(box.id)
	for id: int in _boxes.keys():
		if not seen.has(id):
			_boxes[id].queue_free()
			_boxes.erase(id)
			if _marks.has(id):
				_marks[id].queue_free()
				_marks.erase(id)


func _draw_shots(share: float) -> void:
	var seen := {}
	for shot in skirmish.shots:
		seen[shot.id] = true
		if not _shots.has(shot.id):
			var node := Shapes.shot(shot.weapon)
			node.rotation.y = -shot.velocity.angle()
			_moving.add_child(node)
			_shots[shot.id] = node
		var at := shot.previous.lerp(shot.position, share)
		_shots[shot.id].position = Vector3(at.x, 0.65, at.y)
	for id: int in _shots.keys():
		if not seen.has(id):
			_shots[id].queue_free()
			_shots.erase(id)


func _draw_stacks() -> void:
	for squad in skirmish.squads:
		if squad.id == 1 and not skirmish.has_rival:
			continue
		if _stacks[squad.id].is_empty():
			for place in 8:
				var node := Shapes.cardboard()
				var at := squad.column_center(place % 4)
				node.position = Vector3(at.x, 0.13 + floorf(place / 4.0) * 0.92, at.y)
				_moving.add_child(node)
				_stacks[squad.id].append(node)
		for place in 8:
			_stacks[squad.id][place].visible = squad.heights[place % 4] > place / 4


func _draw_effects(delta: float) -> void:
	for index in range(_effects.size() - 1, -1, -1):
		var effect := _effects[index]
		effect.left -= delta
		if effect.left <= 0.0:
			effect.node.queue_free()
			_effects.remove_at(index)
			continue
		if effect.has("grows"):
			effect.node.scale = Vector3.ONE * lerpf(effect.grows, 0.3 * minf(1.0, effect.grows), effect.left / effect.get("whole", 0.22))
			continue
		if not effect.has("floats"):
			effect.velocity.y -= 16.0 * delta
		effect.node.position += effect.velocity * delta
		if effect.node.position.y < 0.06:
			effect.node.position.y = 0.06
			effect.velocity = Vector3(effect.velocity.x * 0.5, absf(effect.velocity.y) * 0.35, effect.velocity.z * 0.5)
		effect.node.scale = Vector3.ONE * minf(1.0, effect.left * 3.0)


func _draw_player(share: float, aim: Vector2, delta: float) -> void:
	var id: int = skirmish.seats.get(0, -1)
	var player := skirmish.fighter_by_id(id)
	_player_ring.visible = player != null and not player.boxed
	_column.visible = false
	var toward := Vector3(ArenaMap.SIZE.x / 2.0, 0, ArenaMap.SIZE.y / 2.0)
	if player:
		var at := player.previous.lerp(player.position, share)
		_player_ring.position = Vector3(at.x, 0.05, at.y)
		var ahead := (aim - at).limit_length(9.0) * 0.22
		toward = Vector3(at.x + ahead.x, 0, at.y + ahead.y)
		var choice := skirmish.use_choice(player, aim) if not player.boxed else {"does": &"nothing"}
		if choice.does in [&"stack", &"take"]:
			var squad := skirmish.squads[choice.squad]
			var spot := squad.column_center(choice.column)
			_column.visible = true
			_column.position = Vector3(spot.x, 0.18 + squad.heights[choice.column] * 0.88, spot.y)
	elif watched != Vector2.ZERO:
		toward = Vector3(watched.x, 0, watched.y)
	else:
		# Nobody's playing: the title circles over a fight of its own.
		toward.x += sin(skirmish.time * 0.12) * 7.0
	# Near an edge the camera stays in, so the screen shows arena and not garage.
	toward.x = clampf(toward.x, 11.5, ArenaMap.SIZE.x - 11.5)
	toward.z = clampf(toward.z, 6.0, ArenaMap.SIZE.y - 7.0)
	_look = _look.lerp(toward, 1.0 - exp(-6.0 * delta))
	_shake = maxf(0.0, _shake - delta * 0.9)
	var wobble := Vector3.ZERO
	if shake_on:
		wobble = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake
	camera.position = _look + CAMERA_FROM + wobble


## Hot air: a gust that sweeps the very ground it burns, so its reach can be seen, with sparks in it.
func _puff(at: Vector2, way: Vector2) -> void:
	var weapon: Dictionary = Weapons.ALL[&"hair_dryer"]
	var from := at - way * 0.6
	var reach := 0.8
	while reach < float(weapon.reach) and skirmish.map.is_clear(from, from + way * reach):
		reach += 0.4
	var gust := Shapes.gust(weapon.cone, Color(Palette.SHOT, 0.38))
	gust.position = Vector3(from.x, 0.35, from.y)
	gust.rotation.y = -way.angle()
	gust.scale = Vector3.ONE * 0.3
	_moving.add_child(gust)
	_effects.append({"node": gust, "left": 0.22, "grows": minf(reach, weapon.reach), "velocity": Vector3.ZERO})
	for piece in 2 if debris_on else 1:
		var side := way.rotated(randf_range(-0.42, 0.42))
		var node := Shapes.block(Vector3.ONE * randf_range(0.1, 0.24), Palette.SHOT if randf() < 0.6 else Palette.BLAST, Vector3(at.x, 0.45, at.y), true)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_moving.add_child(node)
		_effects.append({"node": node, "left": 0.34, "velocity": Vector3(side.x, 0.12, side.y) * 13.0, "floats": true})


## A hit is shown on whoever took it: they flash and rock away from it, and bits of what hit them fly
## back off. In a crowd there's less of it, or a wave would be nothing but confetti.
func _show_hit(event: Dictionary) -> void:
	var crowd := not skirmish.critters.is_empty()
	var way: Vector2 = event.way
	var hit := _hit_of(event.who)
	hit.way = way
	hit.rock = minf(1.0, 0.55 + float(event.damage) / 40.0)
	_flash(event.who)
	if event.weapon == &"hair_dryer":
		return
	var color: Color = BITS.get(event.weapon, Palette.LIGHT)
	var at: Vector2 = event.at - way * 0.4
	_pop(at, 0.65, color, 0.32)
	_burst(at, 0.65, color, 1 if crowd else 5, 2.4, -way)


func _hit_of(id: int) -> Dictionary:
	if not _hits.has(id):
		_hits[id] = {"way": Vector2.ZERO, "rock": 0.0, "kick": 0.0, "since": FLASH_EVERY}
	return _hits[id]


func _flash(id: int) -> void:
	var hit := _hit_of(id)
	if flashes_on and hit.since >= FLASH_EVERY:
		hit.since = 0.0


func _settle_hits(delta: float) -> void:
	for id: int in _hits.keys():
		var hit: Dictionary = _hits[id]
		hit.rock = move_toward(hit.rock, 0.0, delta * 6.0)
		hit.kick = move_toward(hit.kick, 0.0, delta * 9.0)
		hit.since += delta
		# One more turn after it's all over, so it's drawn at rest.
		if hit.since > FLASH_EVERY + 0.1 and hit.rock <= 0.0 and hit.kick <= 0.0:
			_hits.erase(id)


## Leans the body over paws that stay where they are, and pushes the weapon back as it fires.
func _rock(id: int, parts: Dictionary) -> void:
	_paint_hit(id, parts)
	var hit: Dictionary = _hits.get(id, {})
	var much: float = hit.get("rock", 0.0)
	var way: Vector2 = hit.get("way", Vector2.ZERO).rotated(parts.root.rotation.y)
	parts.body.position.x = way.x * 0.2 * much
	parts.body.position.z = way.y * 0.2 * much
	parts.body.scale = Vector3(1.0 + 0.1 * much, 1.0 - 0.14 * much, 1.0 + 0.1 * much)
	parts.mouth.position = parts.mouth_at - Vector3(0.16 * float(hit.get("kick", 0.0)), 0, 0)


func _paint_hit(id: int, parts: Dictionary) -> void:
	var lit: bool = _hits.has(id) and _hits[id].since < FLASH_FOR
	if parts.get("lit", false) == lit:
		return
	parts.lit = lit
	for mesh: MeshInstance3D in parts.painted:
		mesh.material_override = Shapes.hurt_paint() if lit else Shapes.paint()


## A quick bright spot, where something was fired or landed.
func _pop(at: Vector2, height: float, color: Color, size: float) -> void:
	if _effects.size() > 120:
		return
	var node := Shapes.ball(1.0, Color(color, 0.8), Vector3(at.x, height, at.y), true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3.ONE * size * 0.3
	_moving.add_child(node)
	_effects.append({"node": node, "left": 0.09, "whole": 0.09, "grows": size, "velocity": Vector3.ZERO})


func _burst(at: Vector2, height: float, color: Color, count: int, speed: float, toward := Vector2.ZERO) -> void:
	if not debris_on or _effects.size() > 160:
		return
	for piece in count:
		var node := Shapes.block(Vector3.ONE * 0.12, color, Vector3(at.x, height, at.y))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_moving.add_child(node)
		var way := Vector3(randf_range(-1, 1), randf_range(0.4, 1.4), randf_range(-1, 1)) * speed + Vector3(toward.x, 0, toward.y) * speed
		_effects.append({"node": node, "left": randf_range(0.4, 0.9), "velocity": way})


## Everything that stands still is one mesh, so the whole room is a single thing to draw.
func _build_arena() -> void:
	if _arena:
		_arena.queue_free()
		_walls.queue_free()
	_arena = MeshInstance3D.new()
	_arena.mesh = Scenery.new().build(skirmish.map, skirmish.has_rival)
	_arena.material_override = Shapes.paint()
	add_child(_arena)
	_walls = MeshInstance3D.new()
	_walls.mesh = Scenery.new().build_walls(skirmish.map)
	_walls.material_override = Shapes.paint()
	_walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_walls)
	var place := Scenery.place_of(skirmish.map.seed_number)
	light.light_color = Scenery.PLACES[place].sun
	Shapes.let_the_sun_in(Scenery.PLACES[place].window, -light.basis.z, Scenery.contact(skirmish.map))
