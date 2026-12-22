extends Node
## The game: a title over a fight nobody is playing, and the fights themselves.
##
## Development flags, after --:
## --play=<difficulty> goes straight into a fight, --endless=<wave> into Endless at that wave, and
## --fire holds the trigger down. --watch only looks on. --gauntlet=<fight> goes to that fight of a Gauntlet, and --won wins it, or
## the fight of --play.
## --page=<perks, result or settings> opens that page; settings on --tab=<play, display, graphics or
## controls>.
## --set=<setting>:<value>,<setting>:<value> tries settings out. --sound turns sound on, which is
## off in a run with flags.
## --weapon=<name> arms our squad. --seed=<number> repeats a fight, and --map=<number> picks a generated arena.
## --screenshot=<path>.png saves a picture after --after=<seconds> (4 unless given) and quits.
## A run with any flag never reads or writes the player's settings or records.

## The kitchen that's always the same: a generated arena we liked.
const KITCHEN := 7
const LIVING_ROOM := 8

var settings := Settings.new()
var records := Records.new()
## The run of fights being played, or null outside Gauntlet.
var gauntlet: Gauntlet
var view := FightView.new()
var hud := Hud.new()
var menus := Menus.new()
var controller := PlayerController.new()
var audio := AudioDirector.new()
var music := MusicDirector.new()
var historian := Historian.new()
## How many battles each floor has seen since the game was opened.
var battles := {}
var skirmish: Skirmish
var playing := false

var _flags := {}
## Steps left in which a press still belongs to the menu that just closed.
var _settling := 0
var _difficulty := &"normal"
var _aim := Vector2.ZERO
var _overlay := Label.new()
var _step_time := 0.0
var _before := {}


func _ready() -> void:
	InputActions.register()
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		_flags[parts[0]] = parts[1] if parts.size() > 1 else ""
	audio.silent = not _flags.is_empty() and not _flags.has("sound")
	add_child(audio)
	music.silent = audio.silent
	add_child(music)
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.view = view
	hud.controller = controller
	layer.add_child(hud)
	menus.settings = settings
	layer.add_child(menus)
	_overlay.position = Vector2(12, 12)
	_overlay.add_theme_color_override("font_outline_color", Palette.DARK)
	_overlay.add_theme_constant_override("outline_size", 6)
	layer.add_child(_overlay)
	hud.learned.connect(func() -> void:
		settings.values.first_steps = false
		_save())
	menus.play.connect(start)
	menus.play_endless.connect(start_endless)
	menus.play_gauntlet.connect(start_gauntlet)
	menus.perk_picked.connect(_pick_perk)
	menus.carry_on.connect(_resume)
	menus.give_up.connect(to_title)
	menus.leave.connect(get_tree().quit)
	menus.setting_changed.connect(_change_setting)
	menus.key_moved.connect(func(action: String, key: int) -> void:
		settings.move_key(action, key)
		_use_keys())
	menus.keys_reset.connect(func() -> void:
		settings.keys.clear()
		_use_keys())
	menus.moved.connect(audio.play.bind("menu_move"))
	menus.chosen.connect(audio.play.bind("menu_choose"))
	menus.keep_window.connect(_keep_window)
	menus.undo_window.connect(_undo_window)
	if _flags.is_empty():
		settings.read()
		records.read()
		InputActions.use_keys(settings.keys)
		settings.put_window_into_effect(get_window())
	for pair: String in _flags.get("set", "").split(",", false):
		var parts := pair.split(":")
		settings.change(parts[0], str_to_var(parts[1]) if parts[1].is_valid_float() or parts[1] in ["true", "false"] else parts[1])
	_use_graphics()
	to_title()
	if _flags.has("play"):
		start(StringName(_flags.play) if _flags.play != "" else &"normal")
		if _flags.has("won"):
			skirmish.squads[1].health = 0.0
	elif _flags.has("gauntlet"):
		start_gauntlet()
		# Won until the fight asked for, taking the first perk each time.
		while gauntlet.round_number < int(_flags.gauntlet) - 1:
			gauntlet.take(0)
			gauntlet.pick(gauntlet.offers[0])
		_next_fight()
		if _flags.has("won"):
			skirmish.squads[1].health = 0.0
	elif _flags.has("endless"):
		start_endless()
		_skip_to_wave(int(_flags.endless))
	if _flags.has("weapon") and playing:
		for cat in skirmish.living(0):
			skirmish._arm(cat, StringName(_flags.weapon))
	if _flags.has("watch"):
		menus.close()
	elif _flags.get("page", "") == "settings":
		menus.open("settings", {"tab": _flags.get("tab", "play")})
	elif _flags.get("page", "") == "perks":
		start_endless()
		var run := skirmish as Endless
		run.level = 2
		run.picks = 1
		run._offer()
	elif _flags.get("page", "") == "result":
		start_endless()
		(skirmish as Endless).wave = 7
		skirmish.squads[0].health = 0.0
	if _flags.has("screenshot"):
		_take_screenshot()


func start(difficulty: StringName) -> void:
	gauntlet = null
	_difficulty = difficulty
	# Teammates stay at Normal, so a harder setting means better rats and not better help.
	skirmish = Skirmish.new(_seed(), [&"normal", difficulty], [0], _map_seed())
	_begin(true)
	menus.close()


func start_gauntlet() -> void:
	gauntlet = Gauntlet.new(_seed())
	_next_fight()


func _next_fight() -> void:
	_difficulty = Gauntlet.ROUNDS[gauntlet.round_number].difficulty
	skirmish = gauntlet.fight()
	_begin(true)
	menus.close()


func start_endless() -> void:
	gauntlet = null
	_difficulty = &""
	skirmish = Endless.new(_seed(), [0], _map_seed())
	_begin(true)
	menus.close()


## For looking at a later wave without playing up to it.
func _skip_to_wave(number: int) -> void:
	var run := skirmish as Endless
	run.wave = maxi(0, number - 1)
	run.phase_time = Endless.BREATHER_TIME - 1.0


func _pick_perk(perk: StringName) -> void:
	if gauntlet:
		gauntlet.pick(perk)
		_next_fight()
		return
	(skirmish as Endless).pick(perk)
	menus.close()


func to_title() -> void:
	# A run given up still got as far as it got.
	if playing and skirmish is Endless:
		records.take((skirmish as Endless).wave, (skirmish as Endless).beaten)
		if _flags.is_empty():
			records.write()
	skirmish = Skirmish.new(_seed(), [&"normal", &"normal"], [], _map_seed())
	_begin(false)
	gauntlet = null
	menus.best_wave = records.best_wave
	menus.best_gauntlet = records.best_gauntlet
	menus.open("title")


func _begin(with_player: bool) -> void:
	playing = with_player
	hud.skirmish = skirmish
	hud.gauntlet = gauntlet
	hud.step = 0 if settings.values.first_steps else 4
	hud._goal_left = Hud.GOAL_FOR
	hud.visible = with_player
	view.show_fight(skirmish)
	historian = Historian.new()
	if with_player:
		var place := Scenery.place_of(skirmish.map.seed_number)
		battles[place] = battles.get(place, 0) + 1


## --map=<number> asks for one arena; otherwise the setting decides.
func _map_seed() -> int:
	if _flags.has("map"):
		return int(_flags.map)
	match settings.values.arena:
		"random":
			return randi_range(1, 999999)
		"kitchen":
			return KITCHEN
		"living_room":
			return LIVING_ROOM
	return 0


func _seed() -> int:
	return int(_flags.seed) if _flags.has("seed") else randi()


func _physics_process(_delta: float) -> void:
	if playing and menus.visible:
		_settling = 2
		return
	var inputs := {}
	if playing:
		var player := skirmish.fighter_by_id(skirmish.seats[0])
		inputs[0] = controller.read(skirmish, player, view.pointer())
		if _settling > 0:
			_settling -= 1
			inputs[0].use = false
			inputs[0].throw = false
			inputs[0].unpack = false
		if _flags.has("fire"):
			inputs[0].fire = true
	var before := Time.get_ticks_usec()
	skirmish.step(1.0 / Engine.physics_ticks_per_second, inputs)
	_step_time = lerpf(_step_time, (Time.get_ticks_usec() - before) / 1000.0, 0.05)
	view.take_events()
	historian.watch(skirmish)
	if playing or not menus.visible:
		audio.take_events(skirmish, view.listener())
	if playing:
		hud.take_events()
	var run := skirmish as Endless
	# Cards wait for the breather, so nobody has to read in the middle of a wave.
	if playing and run and run.picks > 0 and run.phase == Endless.BREATHER and not run.finished:
		menus.open("perks", {"title": "Level %d. Pick one." % (run.level - run.picks + 1), "offers": run.offers})
	if skirmish.finished:
		if playing:
			_show_result()
		else:
			skirmish = Skirmish.new(_seed(), [&"normal", &"normal"], [], _map_seed())
			_begin(false)


func _process(delta: float) -> void:
	hud.counting = playing and not menus.visible
	music.follow(skirmish, playing, menus.visible, delta)
	if playing:
		var player := skirmish.fighter_by_id(skirmish.seats[0])
		_aim = controller.aim_point(skirmish, player, view.pointer())
		hud.aim = _aim
	var share := 1.0 if playing and menus.visible else Engine.get_physics_interpolation_fraction()
	view.draw(delta, share, _aim, controller.target)
	_overlay.visible = settings.values.show_performance
	if _overlay.visible:
		_overlay.text = "%d frames a second   %.1f ms a frame   %.2f ms a step" % [Engine.get_frames_per_second(), delta * 1000.0, _step_time]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and playing and not menus.visible:
		menus.open("pause")
	elif event.is_action_pressed("toggle_overlay"):
		_change_setting("show_performance", not settings.values.show_performance)
	# Not while a display change waits to be kept, or there'd be nothing right to go back to.
	elif event.is_action_pressed("toggle_fullscreen") and menus.page != "keep":
		_change_setting("window_mode", "borderless" if settings.values.window_mode == "windowed" else "windowed")


func _input(event: InputEvent) -> void:
	controller.notice(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and playing and not menus.visible and _flags.is_empty():
		menus.open("pause")


func _resume() -> void:
	menus.close()


func _show_result() -> void:
	var run := skirmish as Endless
	if run:
		var better := records.take(run.wave, run.beaten)
		if _flags.is_empty():
			records.write()
		menus.open("result", {
			"title": "The pad is lost",
			"said": _remark(),
			"text": "Wave %d, level %d, %d rats sent home. %s" % [run.wave, run.level, run.beaten, "Your best yet." if better else "Your best is wave %d." % records.best_wave],
			"again": start_endless,
		})
		return
	var title := "A draw"
	if skirmish.winner == 0:
		title = "The Brigade wins"
	elif skirmish.winner == 1:
		title = "The rats win"
	var minutes := int(skirmish.time / 60.0)
	var text := "%d:%02d against %s rats." % [minutes, int(skirmish.time) % 60, Difficulty.ALL[_difficulty].name]
	if gauntlet:
		_show_gauntlet_result(text)
		return
	menus.open("result", {"title": title, "said": _remark(), "tally": historian.tally(skirmish), "text": text, "again": start.bind(_difficulty)})


func _remark() -> String:
	var random := RandomNumberGenerator.new()
	random.randomize()
	var place := Scenery.place_of(skirmish.map.seed_number)
	return "%s.\n%s" % [Historian.title(place, battles[place]), historian.remark(skirmish, random)]


func _show_gauntlet_result(text: String) -> void:
	var fought := gauntlet.round_number + 1
	gauntlet.take(skirmish.winner)
	if skirmish.winner < 0:
		menus.open("result", {"title": "A draw", "said": _remark(), "tally": historian.tally(skirmish), "text": text, "again": _next_fight, "again_text": "Fight it again"})
		return
	var better := records.take_gauntlet(fought if skirmish.winner == 0 else fought - 1)
	if _flags.is_empty():
		records.write()
	if not gauntlet.won and not gauntlet.lost:
		var next: Dictionary = Gauntlet.ROUNDS[gauntlet.round_number]
		var rats := "Next: %s rats" % Difficulty.ALL[next.difficulty].name
		if not gauntlet.rat_perks.is_empty():
			rats += " with " + Perks.names(gauntlet.rat_perks)
		menus.open("perks", {
			"title": "Fight %d of %d won. Pick one." % [fought, Gauntlet.ROUNDS.size()],
			"text": rats + ".",
			"offers": gauntlet.offers,
		})
		return
	if gauntlet.lost:
		text += "\nLost in fight %d of %d. %s" % [fought, Gauntlet.ROUNDS.size(), "Your best yet." if better else "Your best is %d won." % records.best_gauntlet]
	menus.open("result", {
		"title": "The whole gang goes home" if gauntlet.won else "The Gauntlet is over",
		"said": _remark(),
		"tally": historian.tally(skirmish),
		"text": text,
		"again": start_gauntlet,
	})


func _change_setting(key: String, value: Variant) -> void:
	if key in Settings.RISKY:
		_before = settings.values.duplicate()
	settings.change(key, value)
	if key in Settings.RISKY:
		settings.put_window_into_effect(get_window())
		if menus.page == "settings":
			menus.open("keep")
			return
	_use_graphics()
	_save()
	if menus.page == "settings":
		menus.open("settings", {"focus": key})


func _keep_window() -> void:
	_save()
	menus.open("settings", {"focus": "window_mode"})


func _undo_window() -> void:
	settings.values = _before
	settings.put_window_into_effect(get_window())
	menus.open("settings", {"focus": "window_mode"})


func _use_graphics() -> void:
	settings.put_graphics_into_effect(get_viewport(), view.light, view.environment)
	controller.aiming = settings.values.aiming
	audio.volume = settings.values.volume
	music.volume = settings.values.music
	get_window().content_scale_factor = settings.values.text_size
	view.debris_on = settings.values.debris
	view.shake_on = settings.values.camera_shake
	view.flashes_on = settings.values.hit_flashes


func _use_keys() -> void:
	InputActions.use_keys(settings.keys)
	_save()


func _save() -> void:
	if _flags.is_empty():
		settings.write()


func _take_screenshot() -> void:
	await get_tree().create_timer(float(_flags.get("after", "4"))).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_flags.screenshot)
	print("frames a second: %d, a step: %.2f ms, renderer: %s" % [Engine.get_frames_per_second(), _step_time, RenderingServer.get_current_rendering_method()])
	get_tree().quit()
