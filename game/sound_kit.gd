class_name SoundKit
extends RefCounted
## Every sound in the game, synthesized when it starts: no recordings, nothing to license. A few
## shared building blocks, the same ones Tall Order uses, make every sound, so they all belong to one
## game. Each comes in a few variants, so a repeat never sounds quite the same.

const RATE := 22050
const VARIANTS := 3
const NAMES: Array[String] = [
	"pea_shooter", "stapler", "bottle_rocket", "cannon", "swipe", "hit", "hit_cat", "hit_rat", "pad", "clang", "miss",
	"blast", "lift", "stack", "land", "throw", "steal", "unpack", "unpack_tank", "refused", "boxed_cat", "boxed_rat",
	"release", "order", "swap", "win", "lose", "menu_move", "menu_choose", "step",
	"wave", "boss", "level", "tape", "hair_dryer", "splat", "tick",
]

static var _cache := {}


static func stream(sound_name: String, variant: int) -> AudioStreamWAV:
	return _cache.get("%s|%d" % [sound_name, variant])


## Makes every sound. Runs on a worker thread, so the title doesn't wait for it.
static func make_all() -> Dictionary:
	var made := {}
	for sound_name in NAMES:
		for variant in VARIANTS:
			var random := RandomNumberGenerator.new()
			random.seed = hash("%s|%d" % [sound_name, variant])
			made["%s|%d" % [sound_name, variant]] = _to_stream(_render(sound_name, random))
	return made


static func keep(made: Dictionary) -> void:
	_cache = made


static func _render(sound_name: String, random: RandomNumberGenerator) -> PackedFloat32Array:
	var wobble := random.randf_range(0.93, 1.07)
	match sound_name:
		"pea_shooter":
			return _mix([_sweep(0.09, 620.0 * wobble, 210.0, 0.03), _noise(0.06, 0.012, 3000.0, random, 1)], [0.6, 0.4])
		"stapler":
			return _mix([_noise(0.06, 0.012, 4200.0 * wobble, random, 2), _chirp(0.03, [900.0 * wobble, 600.0], 0.3)], [0.6, 0.18])
		"bottle_rocket":
			return _mix([_whoosh(0.45, 900.0, 3800.0 * wobble, random, 0.5), _sweep(0.12, 240.0, 90.0, 0.05)], [0.8, 0.6])
		"cannon":
			return _mix([_sweep(0.4, 130.0 * wobble, 40.0, 0.14), _noise(0.25, 0.07, 900.0, random, 1)], [1.0, 0.6])
		"swipe":
			return _whoosh(0.14, 900.0, 2800.0 * wobble, random, 0.35)
		"hit":
			return _mix([_sweep(0.1, 260.0 * wobble, 100.0, 0.035), _noise(0.05, 0.012, 1800.0, random, 1)], [0.7, 0.4])
		"hit_cat":
			return _mix([_chirp(0.16, [620.0 * wobble, 760.0 * wobble, 520.0 * wobble], 0.3), _sweep(0.1, 220.0, 90.0, 0.04)], [0.22, 0.8])
		"hit_rat":
			return _mix([_chirp(0.1, [1500.0 * wobble, 1900.0 * wobble, 1300.0 * wobble], 0.35), _sweep(0.09, 260.0, 110.0, 0.03)], [0.16, 0.7])
		"pad":
			return _mix([_sweep(0.12, 170.0 * wobble, 75.0, 0.04), _noise(0.08, 0.02, 1100.0, random, 1)], [0.7, 0.5])
		"clang":
			return _mix([_chirp(0.14, [1240.0 * wobble, 1180.0 * wobble], 0.3), _noise(0.04, 0.008, 5000.0, random, 1)], [0.25, 0.5])
		"miss":
			return _noise(0.05, 0.01, 2400.0 * wobble, random, 1)
		"blast":
			return _mix([_sweep(0.6, 95.0 * wobble, 30.0, 0.2), _noise(0.6, 0.17, 1000.0, random, 1), _crackle(0.5, random)], [1.0, 0.8, 0.35])
		"lift":
			return _mix([_noise(0.1, 0.03, 1500.0 * wobble, random, 1), _sweep(0.1, 180.0, 300.0 * wobble, 0.06)], [0.5, 0.4])
		"stack":
			return _mix([_sweep(0.14, 210.0 * wobble, 95.0, 0.05), _noise(0.09, 0.02, 1300.0, random, 1)], [0.9, 0.6])
		"land":
			return _mix([_sweep(0.18, 130.0 * wobble, 60.0, 0.06), _noise(0.12, 0.03, 900.0, random, 1)], [0.8, 0.6])
		"throw":
			return _whoosh(0.25, 400.0, 1500.0 * wobble, random, 0.4)
		"steal":
			return _arpeggio(["E5", "C5", "G4"], 0.07, 0.3)
		"unpack":
			return _mix([_noise(0.3, 0.09, 2600.0, random, 2), _arpeggio(["G4", "C5", "E5"], 0.06, 0.4)], [0.5, 0.7])
		"unpack_tank":
			return _mix([_noise(0.4, 0.12, 1800.0, random, 2), _arpeggio(["C4", "G4", "C5", "G5"], 0.08, 0.45), _sweep(0.5, 90.0, 50.0, 0.2)], [0.5, 0.8, 0.7])
		"refused":
			return _chirp(0.16, [220.0, 170.0], 0.4)
		"boxed_cat":
			return _chirp(0.4, [700.0 * wobble, 880.0 * wobble, 520.0 * wobble, 380.0], 0.25)
		"boxed_rat":
			return _chirp(0.28, [1700.0 * wobble, 2100.0 * wobble, 900.0 * wobble], 0.3)
		"release":
			return _arpeggio(["C5", "G5"], 0.06, 0.35)
		"order":
			return _arpeggio(["A4", "E5"], 0.05, 0.3)
		"swap":
			return _arpeggio(["E5", "A5"], 0.05, 0.25)
		"win":
			return _arpeggio(["C4", "E4", "G4", "C5", "E5", "G5"], 0.11, 0.45)
		"lose":
			return _arpeggio(["G4", "E4", "C4", "A3"], 0.16, 0.45)
		"menu_move":
			return _arpeggio(["A4"], 0.03, 0.3)
		"menu_choose":
			return _arpeggio(["A4", "D5"], 0.04, 0.3)
		"wave":
			return _arpeggio(["A3", "A3", "E4"], 0.12, 0.45)
		"boss":
			return _mix([_arpeggio(["E3", "D3", "C3", "A2"], 0.2, 0.45), _sweep(1.0, 80.0, 38.0, 0.4)], [0.8, 0.9])
		"level":
			return _arpeggio(["C5", "E5", "G5", "C6"], 0.06, 0.35)
		"hair_dryer":
			return _mix([_noise(0.16, 0.09, 1500.0 * wobble, random, 2), _chirp(0.15, [190.0 * wobble, 200.0 * wobble], 0.25)], [0.4, 0.22])
		"tape":
			return _mix([_noise(0.07, 0.02, 3200.0 * wobble, random, 3), _sweep(0.05, 400.0, 200.0, 0.02)], [0.5, 0.35])
		"splat":
			return _mix([_sweep(0.09, 520.0 * wobble, 130.0, 0.03), _noise(0.08, 0.02, 1500.0 * wobble, random, 2)], [0.6, 0.7])
		"tick":
			return _chirp(0.035, [1750.0 * wobble, 1500.0 * wobble], 0.3)
		"step":
			return _noise(0.03, 0.007, 900.0 * wobble, random, 1)
	return PackedFloat32Array()


## A tone gliding from one pitch to another as it fades: thumps, thuds and booms.
static func _sweep(seconds: float, from: float, to: float, decay: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	var phase := 0.0
	for index in samples.size():
		var time := float(index) / RATE
		phase += TAU * (to + (from - to) * exp(-time / (decay * 0.6))) / RATE
		samples[index] = sin(phase) * exp(-time / decay) * minf(time / 0.002, 1.0)
	return samples


## Noise through a one-pole low-pass filter, fading. Steps above 1 hold each value that many
## samples, the coarse grain of an old sound chip.
static func _noise(seconds: float, decay: float, cutoff: float, random: RandomNumberGenerator, steps: int) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	var smoothing := exp(-TAU * cutoff / RATE)
	var level := 0.0
	var held := 0.0
	for index in samples.size():
		if index % steps == 0:
			held = random.randf_range(-1.0, 1.0)
		level = (1.0 - smoothing) * held + smoothing * level
		var time := float(index) / RATE
		samples[index] = level * exp(-time / decay) * minf(time / 0.001, 1.0) * 2.0
	return samples


## Air moving: noise whose brightness rises and falls, loudest in the middle.
static func _whoosh(seconds: float, low: float, high: float, random: RandomNumberGenerator, gain: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	var level := 0.0
	for index in samples.size():
		var along := float(index) / samples.size()
		var cutoff := low + (high - low) * sin(along * PI)
		var smoothing := exp(-TAU * cutoff / RATE)
		level = (1.0 - smoothing) * random.randf_range(-1.0, 1.0) + smoothing * level
		samples[index] = level * sin(along * PI) * gain * 3.0
	return samples


## A pulse wave through a run of pitches, for squeaks and yowls.
static func _chirp(seconds: float, pitches: Array[float], width: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	var phase := 0.0
	for index in samples.size():
		var along := float(index) / samples.size() * (pitches.size() - 1)
		var part := mini(int(along), pitches.size() - 2)
		var pitch := lerpf(pitches[part], pitches[part + 1], along - part)
		phase = fmod(phase + pitch / RATE, 1.0)
		var time := float(index) / RATE
		samples[index] = (1.0 if phase < width else -1.0) * 0.5 * minf(time / 0.004, 1.0) * (1.0 - float(index) / samples.size())
	return samples


## Debris settling: sparse clicks thinning out.
static func _crackle(seconds: float, random: RandomNumberGenerator) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	for index in samples.size():
		var along := float(index) / samples.size()
		if random.randf() < 0.004 * (1.0 - along):
			for click in mini(40, samples.size() - index):
				samples[index + click] += random.randf_range(-1.0, 1.0) * exp(-click / 8.0)
	return samples


## Square-wave notes one after another, the chiptune voice of the interface.
static func _arpeggio(notes: Array[String], note_seconds: float, width: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	var per_note := int(note_seconds * RATE)
	samples.resize(per_note * notes.size() + per_note)
	for at in notes.size():
		var pitch := _pitch(notes[at])
		var phase := 0.0
		for index in per_note * 2:
			var target := at * per_note + index
			if target >= samples.size():
				break
			phase = fmod(phase + pitch / RATE, 1.0)
			samples[target] += (0.4 if phase < width else -0.4) * exp(-float(index) / (per_note * 0.6))
	return samples


static func _pitch(note_name: String) -> float:
	var steps := {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
	var octave := int(note_name.right(1))
	var semitones: int = steps[note_name.left(1)] + (1 if note_name.contains("#") else 0) + (octave - 4) * 12
	return 440.0 * pow(2.0, semitones / 12.0)


static func _mix(parts: Array[PackedFloat32Array], gains: Array[float]) -> PackedFloat32Array:
	var length := 0
	for part in parts:
		length = maxi(length, part.size())
	var samples := PackedFloat32Array()
	samples.resize(length)
	for at in parts.size():
		for index in parts[at].size():
			samples[index] += parts[at][index] * gains[at]
	return samples


## Into a stream Godot can play: softly limited so nothing clips, then 16-bit.
static func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for index in samples.size():
		data.encode_s16(index * 2, int(tanh(samples[index]) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
