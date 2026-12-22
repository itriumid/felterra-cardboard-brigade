extends SceneTree
## Starts and leaves fight after fight, and says what piles up: anything that grows every time would
## slow a long evening down. Pass a flag after -- (--seed=1), as the player's settings aren't for this.

const FIGHTS := 24


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	var marks: Array[Dictionary] = []
	for number in FIGHTS:
		if number % 2 == 0:
			main.menus.play_endless.emit()
			(main.skirmish as Endless).wave = 9
			(main.skirmish as Endless).phase_time = Endless.BREATHER_TIME
		else:
			main.menus.play.emit(&"hard")
		for frame in 150:
			await physics_frame
			await process_frame
		main.menus.give_up.emit()
		for frame in 10:
			await process_frame
		if number % 2 == 1:
			marks.append({"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "objects": Performance.get_monitor(Performance.OBJECT_COUNT), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), "megabytes": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1)})
	for mark in marks:
		print(mark)
	# The first few fill caches, so growth is counted from the middle on.
	var middle: Dictionary = marks[marks.size() / 2]
	var last: Dictionary = marks[-1]
	var grew: bool = last.objects > middle.objects * 1.1 + 50 or last.nodes > middle.nodes * 1.1 + 20 or last.orphans > middle.orphans + 5
	print("FAILED  something piles up" if grew else "ok      nothing piles up")
	quit(1 if grew else 0)
