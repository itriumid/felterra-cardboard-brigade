extends SceneTree
## Plays the real game through its real controls: every page, a setting, and a box picked up,
## stacked and unpacked. Pass a flag after -- (--seed=1) so the player's settings are left alone.

var _failed := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	_check(main.menus.page == "title", "opens on the title")
	_check(root.gui_get_focus_owner() is Button, "something on the title has focus")
	main.menus.open("settings")
	await _frames(2)
	main.menus.setting_changed.emit("shadows", "high")
	await _frames(2)
	_check(main.settings.values.shadows == "high" and main.settings.values.preset == "custom", "a setting changes")
	_check(main.view.light.shadow_enabled, "and reaches the light")
	main.menus.setting_changed.emit("window_mode", "borderless")
	await _frames(2)
	_check(main.menus.page == "keep", "a display change asks to be kept")
	await _tap("toggle_fullscreen")
	main.menus._undo_left = 0.0
	await _frames(3)
	_check(main.menus.page == "settings" and main.settings.values.window_mode == "windowed", "and undoes itself")
	main.menus.open("settings", {"tab": "controls"})
	await _frames(2)
	main.menus.find_child("use", true, false).pressed.emit()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(3)
	_check(main.settings.key_of("use") == KEY_F and main.settings.key_of("unpack") == KEY_E, "a control moves, and what had its key takes the old one")
	main.menus.keys_reset.emit()
	_check(main.settings.key_of("use") == KEY_E, "and the usual keys come back")
	await _tap("pause")
	_check(main.menus.page == "title", "escape goes back")
	main.menus.play.emit(&"easy")
	await _frames(3)
	_check(main.playing and not main.menus.visible, "a fight starts")
	_check(main.hud.step == 0, "with the first steps showing")
	var fight: Skirmish = main.skirmish
	var player := fight.fighter_by_id(fight.seats[0])
	for rat in fight.living(1):
		rat.boxed = true
		rat.boxed_for = -1000.0
	for cat in fight.living(0):
		if cat != player:
			cat.boxed = true
			cat.boxed_for = -1000.0
	var from := player.position
	Input.action_press("move_right")
	await _frames(20)
	Input.action_release("move_right")
	await _frames(10)
	_check(player.position.x > from.x + 0.5, "walking moves the cat")
	player.position = fight.squads[0].center() + Vector2(1.8, 0)
	fight._add_loose(player.position + Vector2(0.5, 0))
	await _tap("use")
	_check(player.carrying, "use picks up a box")
	await _tap("use")
	_check(fight.squads[0].boxes() == 1, "use stacks it")
	await _tap("unpack")
	_check(player.weapon == &"pea_shooter", "unpack makes a weapon")
	Input.action_press("fire")
	await _frames(20)
	Input.action_release("fire")
	_check(player.rounds < Weapons.ALL[&"pea_shooter"].rounds, "fire fires")
	await _tap("order_attack")
	_check(fight.squads[0].order == Squad.ATTACK, "orders reach the squad")
	await _tap("pause")
	_check(main.menus.page == "pause", "escape pauses")
	var stopped := fight.time
	await _frames(10)
	_check(fight.time == stopped, "and time stops")
	await _tap("pause")
	_check(not main.menus.visible, "escape carries on")
	fight.squads[1].health = 0.0
	await _frames(3)
	_check(main.menus.page == "result", "the fight ends on a result")
	var said: bool = main.menus.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text.begins_with("The First Battle of the Garage Floor."))
	_check(said, "and the historian names it")
	main.menus.give_up.emit()
	await _frames(3)
	_check(main.menus.page == "title", "and goes back to the title")
	main.menus.play_endless.emit()
	await _frames(3)
	var run: Endless = main.skirmish
	_check(main.playing and run != null, "Endless starts")
	run.wave = 3
	run.phase_time = Endless.BREATHER_TIME
	await _frames(90)
	_check(run.critters.size() > 1, "a wave comes")
	run.waiting.clear()
	for rat in run.critters:
		rat.boxed = true
	run.experience = run.needed()
	await _frames(5)
	_check(main.menus.page == "perks", "a level offers perks in the breather")
	await _tap("ui_accept")
	_check(main.menus.page == "perks" and run.perks.is_empty(), "a press meant for the fight doesn't pick a card")
	await create_timer(Menus.TOO_SOON + 0.1).timeout
	await _tap("ui_accept")
	_check(not main.menus.visible and run.perks.size() == 1, "and picking one goes on")
	run.squads[0].health = 0.0
	await _frames(3)
	_check(main.menus.page == "result" and main.records.best_wave == 4, "losing the pad ends it, and the best is kept")
	main.menus.give_up.emit()
	await _frames(3)
	main.menus.play_endless.emit()
	await _frames(3)
	(main.skirmish as Endless).wave = 6
	main.menus.give_up.emit()
	await _frames(3)
	_check(main.menus.page == "title" and main.menus.best_wave == 6, "a run given up still counts")
	main.menus.play_gauntlet.emit()
	await _frames(3)
	main.skirmish.squads[1].health = 0.0
	await _frames(3)
	_check(main.menus.page == "perks", "winning a fight in Gauntlet offers a perk")
	await create_timer(Menus.TOO_SOON + 0.1).timeout
	await _tap("ui_accept")
	_check(main.playing and main.gauntlet.round_number == 1 and main.skirmish.squads[0].perks.size() == 1, "and the next fight has it")
	main.skirmish.squads[0].health = 0.0
	await _frames(3)
	_check(main.menus.page == "result" and main.records.best_gauntlet == 1, "losing ends the Gauntlet, and the best is kept")
	main.menus.give_up.emit()
	await _frames(3)
	main.queue_free()
	await process_frame
	_check(errors.count() == 0, "no engine errors")
	print("%d failed" % _failed)
	quit(1 if _failed > 0 else 0)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame
		await process_frame


func _tap(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(3)
	event = InputEventAction.new()
	event.action = action
	Input.parse_input_event(event)
	await _frames(2)


func _check(passed: bool, what: String) -> void:
	print("%s  %s" % ["ok    " if passed else "FAILED", what])
	_failed += 0 if passed else 1
