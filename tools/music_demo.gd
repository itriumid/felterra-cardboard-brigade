extends SceneTree
## Renders the music through a made-up fight to one file, to hear the layers come and go:
## godot --headless --path . --script tools/music_demo.gd -- <path>.wav

## One loop each: the title, a quiet start, enemies near, and a boss.
const PARTS := [
	{"bass": 0.7, "chords": 0.6, "bronze": 1.0},
	{"drums": 1.0, "bass": 1.0, "chords": 0.4, "bronze": 0.35},
	{"drums": 1.0, "bass": 1.0, "chords": 1.0, "lead": 1.0, "bronze": 0.35},
	{"drums": 1.0, "bass": 1.0, "chords": 1.0, "lead": 1.0, "bronze": 0.35, "rock": 1.0},
]


func _init() -> void:
	var before := Time.get_ticks_msec()
	var layers := MusicKit.make_all()
	print("made in %.1f s" % ((Time.get_ticks_msec() - before) / 1000.0))
	var loop := MusicKit.loop_samples()
	var data := PackedByteArray()
	data.resize(loop * PARTS.size() * 2)
	var loudest := 0.0
	for part in PARTS.size():
		for index in loop:
			var sum := 0.0
			for layer: String in PARTS[part]:
				sum += layers[layer].data.decode_s16(index * 2) / 32768.0 * PARTS[part][layer]
			loudest = maxf(loudest, absf(sum * 0.5))
			data.encode_s16((part * loop + index) * 2, int(clampf(sum * 0.5, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MusicKit.RATE
	wav.data = data
	wav.save_to_wav(OS.get_cmdline_user_args()[0])
	print("%.0f s, peaks at %.2f of full" % [loop * PARTS.size() / float(MusicKit.RATE), loudest])
	quit()
