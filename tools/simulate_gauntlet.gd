extends SceneTree
## Plays Gauntlet with a squad of the game's own fighters on both sides, and says how often ours wins
## each fight. Every fight is played, whatever came before it: counting only the runs that got that
## far would make the late ones look easy.
## --runs=<count> --seed=<first> --rounds=<difficulty>:<perks>,... tries another six fights.

func _init() -> void:
	var options := {"runs": "10", "seed": "1", "rounds": ""}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		options[parts[0]] = parts[1]
	var rounds: Array = Gauntlet.ROUNDS
	if options.rounds != "":
		rounds = Array(options.rounds.split(",")).map(func(each: String) -> Dictionary:
			return {"difficulty": StringName(each.get_slice(":", 0)), "perks": int(each.get_slice(":", 1))})
	var wins: Array[int] = []
	wins.resize(rounds.size())
	var through := 0
	var took := 0.0
	for number in int(options.runs):
		var gauntlet := Gauntlet.new(int(options.seed) + number, rounds)
		var lost := false
		while not gauntlet.won:
			var fight := gauntlet.fight([])
			while not fight.finished:
				fight.step(1.0 / 60.0, {})
			took += fight.time
			if fight.winner == 0:
				wins[gauntlet.round_number] += 1
			elif fight.winner == 1:
				lost = true
			else:
				continue
			gauntlet.take(0)
			if not gauntlet.offers.is_empty():
				gauntlet.pick(gauntlet.offers[0])
		through += 0 if lost else 1
	print("won each fight: %s, all six: %d, of %d; %.0f minutes for six" % [wins, through, int(options.runs), took / 60.0 / int(options.runs)])
	quit()
