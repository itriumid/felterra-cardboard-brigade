extends SceneTree
## Plays the real game with nothing but the buttons and sticks of a made-up gamepad, menus included.
## Pass a flag after -- (--seed=1) so the player's settings are left alone.

var _failed := 0
var _gamepad := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	var first := root.gui_get_focus_owner()
	await _press(JOY_BUTTON_DPAD_DOWN)
	_check(root.gui_get_focus_owner() != first and root.gui_get_focus_owner() is Control, "down moves through the title")
	await _press(JOY_BUTTON_DPAD_UP)
	_check(root.gui_get_focus_owner() == first, "and up moves back")
	await _press(JOY_BUTTON_A)
	_check(main.playing and not main.menus.visible, "A starts a fight")
	var fight: Skirmish = main.skirmish
	var player := fight.fighter_by_id(fight.seats[0])
	for fighter in fight.fighters:
		if fighter != player:
			fighter.boxed = true
			fighter.boxed_for = -1000.0
	var from := player.position
	await _stick(JOY_AXIS_LEFT_X, 1.0, 20)
	_check(player.position.x > from.x + 0.5, "the left stick walks")
	_check(main.controller.on_gamepad, "and the game knows it's a gamepad")
	from = player.position
	await _stick(JOY_AXIS_LEFT_X, 0.08, 20)
	_check(player.position.distance_to(from) < 0.2, "a stick that doesn't quite center walks nowhere")
	player.position = fight.squads[0].center() + Vector2(1.8, 0)
	fight._add_loose(player.position + Vector2(0.5, 0))
	await _press(JOY_BUTTON_A)
	_check(player.carrying, "A picks up a box")
	await _stick(JOY_AXIS_RIGHT_X, -1.0, 5)
	await _press(JOY_BUTTON_A)
	_check(fight.squads[0].boxes() == 1, "A stacks it")
	await _press(JOY_BUTTON_X)
	_check(player.weapon == &"pea_shooter", "X unpacks")
	await _stick(JOY_AXIS_RIGHT_Y, -1.0, 12)
	_check(player.facing.y < -0.9, "the right stick turns the cat to face %s" % player.facing)
	await _stick(JOY_AXIS_TRIGGER_RIGHT, 1.0, 20)
	_check(player.rounds < Weapons.ALL[&"pea_shooter"].rounds, "the right trigger fires")
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_check(fight.squads[0].order == Squad.ATTACK, "right on the pad orders an attack")
	player.carrying = true
	await _press(JOY_BUTTON_START)
	_check(main.menus.page == "pause", "start pauses")
	await _press(JOY_BUTTON_B)
	_check(not main.menus.visible, "B carries on")
	_check(player.carrying, "without throwing the box")
	await _press(JOY_BUTTON_B)
	_check(not player.carrying, "and the next B throws it")
	_gamepad = 1
	from = player.position
	await _stick(JOY_AXIS_LEFT_X, 1.0, 20)
	_check(player.position.x > from.x + 0.5, "a gamepad that isn't the first works too")
	main.menus.play_endless.emit()
	await _frames(3)
	var run: Endless = main.skirmish
	run.wave = 3
	run.phase_time = Endless.BREATHER_TIME
	await _frames(90)
	run.waiting.clear()
	for rat in run.critters:
		rat.boxed = true
	run.experience = run.needed()
	await _frames(10)
	if main.menus.page == "perks":
		await create_timer(Menus.TOO_SOON + 0.1).timeout
		await _press(JOY_BUTTON_DPAD_RIGHT)
		await _press(JOY_BUTTON_A)
		_check(run.perks.size() == 1, "A picks a card")
	else:
		_check(false, "a level offers cards")
	main.queue_free()
	await process_frame
	_check(errors.count() == 0, "no engine errors")
	print("%d failed" % _failed)
	quit(1 if _failed > 0 else 0)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame
		await process_frame


func _press(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = _gamepad
		event.button_index = button
		event.pressed = down
		event.pressure = 1.0 if down else 0.0
		Input.parse_input_event(event)
		await _frames(3)


func _stick(axis: JoyAxis, value: float, frames: int) -> void:
	for tilt: float in [value, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.device = _gamepad
		event.axis = axis
		event.axis_value = tilt
		Input.parse_input_event(event)
		await _frames(frames if tilt != 0.0 else 2)


func _check(passed: bool, what: String) -> void:
	print("%s  %s" % ["ok    " if passed else "FAILED", what])
	_failed += 0 if passed else 1
