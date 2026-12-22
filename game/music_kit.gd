class_name MusicKit
extends RefCounted
## The placeholder soundtrack: a small march that takes itself far too seriously, synthesized like the
## sound effects, with the same instruments as Tall Order's music. Every layer is the same loop of
## eight bars, so they stay in step and the director can fade any in or out. A note that rings past the
## end wraps round to the start, so the loop has no seam. Real music would replace the layers one for
## one.

const RATE := 22050
const TEMPO := 126.0
const BARS := 8
const LAYERS: Array[String] = ["drums", "bass", "chords", "lead", "bronze", "rock"]
const CHORDS := [
	["G2", "B2", "D3"], ["C3", "E3", "G3"], ["G2", "B2", "D3"], ["D3", "F#3", "A3"],
	["E3", "G3", "B3"], ["C3", "E3", "G3"], ["D3", "F#3", "A3"], ["G2", "B2", "D3"],
]
## Eight steps to a bar; an empty one rests.
const TUNE := [
	"G5", "", "B5", "", "D6", "", "B5", "", "C6", "B5", "A5", "", "E5", "", "", "",
	"D5", "", "G5", "", "B5", "", "G5", "", "A5", "G5", "F#5", "", "D5", "", "", "",
	"E5", "", "G5", "", "B5", "", "G5", "", "C6", "B5", "A5", "G5", "E5", "", "", "",
	"F#5", "", "A5", "", "C6", "B5", "A5", "F#5", "G5", "", "", "", "D5", "", "G5", "",
]

static var _random := RandomNumberGenerator.new()


static func loop_samples() -> int:
	return int(BARS * 4 * 60.0 / TEMPO * RATE)


## Every layer, as a looping stream. Slow enough to make that it belongs on a worker thread.
static func make_all() -> Dictionary:
	_random.seed = 39
	var layers := {}
	for layer in LAYERS:
		layers[layer] = make(layer)
	return layers


static func make(layer: String) -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(loop_samples())
	var beat := 60.0 / TEMPO
	var notes := {}
	for bar in BARS:
		var chord: Array = CHORDS[bar]
		var root := _pitch(chord[0]) / 2.0
		var fifth := _pitch(chord[2]) / 2.0
		for count in 4:
			var at := (bar * 4 + count) * beat
			match layer:
				"drums":
					_place(mix, _cached(notes, "kick", func() -> PackedFloat32Array: return _kick()), at, 0.8 if count % 2 == 0 else 0.45)
					if count % 2 == 1:
						_place(mix, _cached(notes, "snare", func() -> PackedFloat32Array: return _noise_snare()), at, 0.5)
					for eighth in 2:
						_place(mix, _cached(notes, "hat", func() -> PackedFloat32Array: return _hat()), at + eighth * beat / 2.0, 0.35 - 0.15 * eighth)
					# A roll into every fourth bar's end, as marches do.
					if bar % 4 == 3 and count >= 2:
						for sixteenth in 4:
							_place(mix, _cached(notes, "snare", func() -> PackedFloat32Array: return _noise_snare()), at + sixteenth * beat / 4.0, 0.16 + 0.05 * sixteenth + 0.1 * (count - 2))
				"bass":
					# Oom on one and three.
					if count % 2 == 0:
						var pitch := root if count == 0 else fifth
						_place(mix, _cached(notes, "bass%.1f" % pitch, func() -> PackedFloat32Array: return _bass(pitch, beat * 0.9)), at, 0.55)
				"chords":
					# And pah on two and four.
					if count % 2 == 1:
						for name: String in chord:
							var pitch := _pitch(name) * 2.0
							_place(mix, _cached(notes, "stab" + name, func() -> PackedFloat32Array: return _fm_stab(pitch, beat * 0.4)), at, 0.15)
				"bronze":
					var name: String = chord[[0, 2, 1, 2][count]]
					var pitch := _pitch(name) * 2.0
					_place(mix, _cached(notes, "bronze" + name, func() -> PackedFloat32Array: return _bronze(pitch)), at, 0.2 if count == 0 else 0.12)
				"rock":
					if count % 2 == 0:
						_place(mix, _cached(notes, "power%.1f" % root, func() -> PackedFloat32Array: return _power_chord(root, beat * 1.9)), at, 0.24)
		if layer == "lead":
			for step in 8:
				var name: String = TUNE[bar * 8 + step]
				if name.is_empty():
					continue
				# Held a little when the next step rests.
				var length := beat / 2.0 * (1.7 if (TUNE[(bar * 8 + step + 1) % TUNE.size()] as String).is_empty() else 0.9)
				var pitch := _pitch(name)
				_place(mix, _cached(notes, "lead%s%.2f" % [name, length], func() -> PackedFloat32Array: return _chip_lead(pitch, length)), (bar * 4 + step / 2.0) * beat, 0.13)
	return _to_loop(mix)


static func _cached(notes: Dictionary, key: String, make_note: Callable) -> PackedFloat32Array:
	if not notes.has(key):
		notes[key] = make_note.call()
	return notes[key]


## Adds a note into the loop, wrapping what runs past the end round to the start.
static func _place(mix: PackedFloat32Array, note: PackedFloat32Array, seconds: float, gain: float) -> void:
	var start := int(seconds * RATE)
	var length := mix.size()
	for index in note.size():
		mix[(start + index) % length] += note[index] * gain


static func _envelope(index: int, attack: float, decay: float) -> float:
	var time := float(index) / RATE
	return minf(time / attack, 1.0) * exp(-time / decay)


static func _samples(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	return samples


static func _kick() -> PackedFloat32Array:
	var samples := _samples(0.28)
	var phase := 0.0
	for index in samples.size():
		var time := float(index) / RATE
		phase += TAU * (50.0 + 115.0 * exp(-time / 0.03)) / RATE
		samples[index] = sin(phase) * _envelope(index, 0.001, 0.12)
	return samples


## The noise of an old sound chip: held in steps.
static func _noise_snare() -> PackedFloat32Array:
	var samples := _samples(0.18)
	var held := 0.0
	for index in samples.size():
		if index % 6 == 0:
			held = _random.randf_range(-1.0, 1.0)
		samples[index] = held * 0.7 * _envelope(index, 0.001, 0.06)
	return samples


static func _hat() -> PackedFloat32Array:
	var samples := _samples(0.03)
	var last := 0.0
	for index in samples.size():
		var noise := _random.randf_range(-1.0, 1.0)
		samples[index] = (noise - last) * 0.35 * _envelope(index, 0.0005, 0.012)
		last = noise
	return samples


static func _bass(pitch: float, seconds: float) -> PackedFloat32Array:
	var samples := _samples(seconds)
	var level := 0.0
	var smoothing := exp(-TAU * 900.0 / RATE)
	for index in samples.size():
		var square := 1.0 if fmod(index * pitch / RATE, 1.0) < 0.5 else -1.0
		level = (1.0 - smoothing) * square + smoothing * level
		samples[index] = level * _envelope(index, 0.002, 0.07)
	return samples


## A staccato FM chord tone: a sine bent by another, bright, then gone.
static func _fm_stab(pitch: float, seconds: float) -> PackedFloat32Array:
	var samples := _samples(seconds)
	for index in samples.size():
		var time := float(index) / RATE
		var shape := _envelope(index, 0.001, 0.06)
		samples[index] = sin(TAU * pitch * time + 2.5 * shape * sin(TAU * pitch * 2.0 * time)) * shape
	return samples


## The chiptune lead: a pulse wave with a fast vibrato that grows in.
static func _chip_lead(pitch: float, seconds: float) -> PackedFloat32Array:
	var samples := _samples(seconds)
	var phase := 0.0
	for index in samples.size():
		var time := float(index) / RATE
		phase = fmod(phase + pitch * (1.0 + 0.012 * sin(TAU * 7.0 * time) * minf(time / 0.08, 1.0)) / RATE, 1.0)
		samples[index] = (1.0 if phase < 0.25 else -1.0) * _envelope(index, 0.002, 0.14)
	return samples


## A bronze bar: partials that ring out of tune with each other, as a saron or bonang does.
static func _bronze(pitch: float) -> PackedFloat32Array:
	var samples := _samples(0.6)
	for index in samples.size():
		var time := float(index) / RATE
		var value := 0.0
		for partial: Array in [[1.0, 1.0, 0.25], [2.76, 0.45, 0.12], [5.4, 0.25, 0.06]]:
			value += partial[1] * sin(TAU * pitch * partial[0] * time) * exp(-time / partial[2])
		samples[index] = value * minf(time / 0.002, 1.0)
	return samples


## A distorted guitar: root and fifth, driven hard.
static func _power_chord(root: float, seconds: float) -> PackedFloat32Array:
	var samples := _samples(seconds)
	var level := 0.0
	var smoothing := exp(-TAU * 2200.0 / RATE)
	for index in samples.size():
		var time := float(index) / RATE
		var saw := 0.0
		for harmonic: Array in [[1.0, 1.0], [1.5, 1.0], [2.0, 0.5]]:
			saw += harmonic[1] * (2.0 * fmod(time * root * harmonic[0], 1.0) - 1.0)
		level = (1.0 - smoothing) * saw + smoothing * level
		samples[index] = tanh(level * 3.0) * _envelope(index, 0.004, seconds * 0.9)
	return samples


static func _pitch(note_name: String) -> float:
	var steps := {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
	var octave := int(note_name.right(1))
	var semitones: int = steps[note_name.left(1)] + (1 if note_name.contains("#") else 0) + (octave - 4) * 12
	return 440.0 * pow(2.0, semitones / 12.0)


## Softly limited so nothing clips, as 16-bit, set to loop from end to start.
static func _to_loop(mix: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(mix.size() * 2)
	for index in mix.size():
		data.encode_s16(index * 2, int(tanh(mix[index]) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = mix.size()
	return wav
