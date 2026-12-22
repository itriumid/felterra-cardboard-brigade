extends TestCase


func test_every_sound_can_be_heard_and_none_clips() -> void:
	var made := SoundKit.make_all()
	for sound_name in SoundKit.NAMES:
		var wav: AudioStreamWAV = made["%s|0" % sound_name]
		var loudest := 0
		for index in range(0, wav.data.size(), 2):
			loudest = maxi(loudest, absi(wav.data.decode_s16(index)))
		check(loudest > 1500 and loudest < 32000, "%s peaks at %d" % [sound_name, loudest])
	for sound_name: String in AudioDirector.LEVELS:
		check(SoundKit.NAMES.has(sound_name), "%s has a level and no sound" % sound_name)


func test_the_music_keeps_step_and_never_clips() -> void:
	var layers := MusicKit.make_all()
	var length: int = layers["drums"].data.size()
	for layer in MusicKit.LAYERS:
		var wav: AudioStreamWAV = layers[layer]
		check(wav.data.size() == length and wav.loop_end == length / 2, "%s is another length" % layer)
		var loudest := 0
		for index in range(0, length, 2):
			loudest = maxi(loudest, absi(wav.data.decode_s16(index)))
		check(loudest > 2000 and loudest < 32000, "%s peaks at %d" % [layer, loudest])


func test_the_music_follows_the_fight() -> void:
	var run := Endless.new(5, [0])
	run.phase = Endless.WAVE
	var quiet := MusicDirector.targets(run, true, false)
	run.wave = 1
	for time in 12:
		run._spawn(&"runner")
		run.critters[-1].position = run.fighters[0].position + Vector2(2, 0)
	run._spawn(&"hunter")
	run._fill_grid()
	var loud := MusicDirector.targets(run, true, false)
	check(quiet.lead == 0.0 and quiet.rock == 0.0, "loud with nobody there")
	check(loud.lead > 0.5 and loud.rock == 1.0, "quiet in a crowd with a boss")
	check(MusicDirector.targets(run, true, true).lead < loud.lead, "a page doesn't turn it down")
	check(MusicDirector.targets(run, false, false).drums == 0.0, "drums on the title")
	for state: Dictionary in [quiet, loud]:
		for layer in MusicKit.LAYERS:
			check(state.has(layer), "%s has no level" % layer)
