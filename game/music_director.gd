class_name MusicDirector
extends Node
## Plays the music's layers together, in step, and fades each to what's happening: drums and bass
## through a fight, chords and then the tune as enemies close in, and the guitar for a boss, a tank or
## a pad about to go. The title has the quiet ones, and a page over a fight turns it all down.

const FADE := 1.2
const PAUSED_SHARE := 0.35
const NEAR := 9.0

var volume := 0.5
var silent := false

var _players := {}
var _levels := {}
var _task := -1
var _made := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not silent:
		_task = WorkerThreadPool.add_task(func() -> void: _made = MusicKit.make_all())


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


## How loud each layer should be, from 0 to 1.
static func targets(skirmish: Skirmish, playing: bool, paused: bool) -> Dictionary:
	if not playing:
		return {"drums": 0.0, "bass": 0.7, "chords": 0.6, "lead": 0.0, "bronze": 1.0, "rock": 0.0}
	var heat := 0.0
	var player := skirmish.fighter_by_id(skirmish.seats.get(0, -1))
	if player:
		for enemy in skirmish.targets_near(0, player.position, NEAR):
			if not enemy.boxed and enemy.position.distance_to(player.position) < NEAR:
				# A fighter with a mind of its own counts for several of a wave.
				heat += 0.06 if enemy is Critter else 0.4
	var danger := skirmish.squads[0].health < skirmish.squads[0].most_health * 0.3
	for critter in skirmish.critters:
		danger = danger or critter.is_boss()
	for tank in skirmish.tanks:
		danger = danger or tank.squad == 1
	var run := skirmish as Endless
	var resting := run != null and run.phase == Endless.BREATHER
	var levels := {
		"drums": 0.45 if resting else 1.0, "bass": 1.0,
		"chords": 0.4 + 0.6 * minf(1.0, heat * 2.0),
		"lead": 0.0 if resting else minf(1.0, heat * 1.3),
		"bronze": 1.0 if resting else 0.35,
		"rock": 1.0 if danger and not resting else 0.0,
	}
	if paused:
		for layer: String in levels:
			levels[layer] *= PAUSED_SHARE
	return levels


## Call every frame.
func follow(skirmish: Skirmish, playing: bool, paused: bool, delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_start()
	if _players.is_empty():
		return
	var wanted := targets(skirmish, playing, paused)
	for layer: String in _players:
		_levels[layer] = move_toward(_levels[layer], wanted[layer], delta * FADE)
		_players[layer].volume_db = linear_to_db(maxf(0.0001, _levels[layer] * volume * 0.5))


## All in the same frame, so they keep one beat; the unwanted ones play on, too quiet to hear.
func _start() -> void:
	for layer: String in _made:
		var player := AudioStreamPlayer.new()
		player.stream = _made[layer]
		player.volume_db = -80.0
		add_child(player)
		_players[layer] = player
		_levels[layer] = 0.0
	for layer: String in _players:
		_players[layer].play()
	_made = {}
