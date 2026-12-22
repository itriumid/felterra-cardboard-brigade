class_name AudioDirector
extends Node
## Plays a sound because the simulation did something, never on a timer. Things farther from the
## camera are quieter, and a burst of the same sound counts as one.

const VOICES := 20
const HEARD := 26.0
## The same sound isn't started again within this long, in seconds.
const APART := 0.045
## What a whole wave does at once needs more room, or it turns into a drill.
const APART_IN_A_CROWD := {"pad": 0.14, "hit_rat": 0.07, "boxed_rat": 0.09, "miss": 0.09, "steal": 0.2, "splat": 0.07, "tick": 0.07}
## Louder or softer than the rest, in decibels.
const LEVELS := {
	"stapler": -9.0, "tape": -15.0, "hair_dryer": -13.0, "pea_shooter": -8.0, "miss": -20.0, "pad": -11.0, "hit": -8.0, "step": -26.0, "land": -9.0,
	"clang": -9.0, "swipe": -10.0, "menu_move": -14.0, "menu_choose": -10.0, "hit_rat": -9.0, "hit_cat": -8.0,
	"splat": -8.0, "tick": -15.0,
}

var volume := 0.75
var silent := false

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}
var _task := -1
var _made := {}
var _strides := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for voice in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_voices.append(player)
	if not silent:
		_task = WorkerThreadPool.add_task(func() -> void: _made = SoundKit.make_all())


func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		SoundKit.keep(_made)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


func play(sound: String, distance := 0.0) -> void:
	if silent or volume <= 0.0 or distance > HEARD:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last.get(sound, -1.0) < APART_IN_A_CROWD.get(sound, APART):
		return
	var stream := SoundKit.stream(sound, randi() % SoundKit.VARIANTS)
	if stream == null:
		return
	_last[sound] = now
	var voice := _free_voice()
	voice.stream = stream
	voice.volume_db = LEVELS.get(sound, -5.0) + linear_to_db(volume) - 20.0 * distance / HEARD
	voice.play()


## One that's silent, or else the one that started longest ago.
func _free_voice() -> AudioStreamPlayer:
	for turn in VOICES:
		var place := (_next + turn) % VOICES
		if not _voices[place].playing:
			_next = (place + 1) % VOICES
			return _voices[place]
	var oldest := _voices[_next]
	_next = (_next + 1) % VOICES
	return oldest


func take_events(skirmish: Skirmish, listener: Vector2) -> void:
	var player: int = skirmish.seats.get(0, -1)
	for event in skirmish.events:
		var at: Vector2 = event.get("at", listener)
		if event.has("by") and event.by >= 0:
			at = skirmish.fighter_by_id(event.by).position
		var away := at.distance_to(listener)
		match event.kind:
			&"fire":
				play(event.weapon, away)
			&"hurt":
				play("hit_cat" if skirmish.fighter_by_id(event.who).squad == 0 else "hit_rat", away)
				if event.weapon == &"pea_shooter":
					play("splat", away)
				if event.shooter == player and player >= 0:
					play("tick")
			&"pad_hurt":
				play("pad", away)
			&"boxed":
				play("boxed_cat" if skirmish.fighter_by_id(event.who).squad == 0 else "boxed_rat", away * 0.6)
			&"unpack":
				# Ours is always worth hearing; so is a tank, whoever's it is.
				var near := 0.0 if event.squad == 0 and player >= 0 else away
				play("unpack_tank" if event.recipe == &"tank" else "unpack", minf(near, 14.0) if event.recipe == &"tank" else near)
			&"refused":
				if event.by == player:
					play("refused")
			&"order":
				if event.squad == 0:
					play("order")
			&"wave", &"boss":
				play("boss" if event.kind == &"boss" else "wave")
			&"level":
				play("level")
			&"worn_out":
				play("refused", away)
			&"finish":
				if player >= 0:
					play("win" if event.winner == 0 else "lose")
			&"swipe", &"clang", &"miss", &"blast", &"lift", &"stack", &"land", &"throw", &"steal", &"release", &"swap":
				play(String(event.kind), away)
	for fighter in skirmish.fighters:
		var stride: float = _strides.get(fighter.id, 0.0) + fighter.position.distance_to(fighter.previous)
		if stride > 1.1:
			stride = 0.0
			if fighter.driving < 0 and not fighter.boxed:
				play("step", fighter.position.distance_to(listener) * 2.0)
		_strides[fighter.id] = stride
