class_name Records
extends RefCounted
## The best Endless run and the best Gauntlet so far.

const FILE := "user://records.cfg"

var best_wave := 0
var most_beaten := 0
## Fights won in a row in Gauntlet.
var best_gauntlet := 0


func read(path := FILE) -> void:
	var file := ConfigFile.new()
	if file.load(path) == OK:
		best_wave = maxi(0, int(file.get_value("endless", "best_wave", 0)))
		most_beaten = maxi(0, int(file.get_value("endless", "most_beaten", 0)))
		best_gauntlet = clampi(int(file.get_value("gauntlet", "most_won", 0)), 0, Gauntlet.ROUNDS.size())


## Keeps a run if it's better, and says whether it reached a new best wave.
func take(wave: int, beaten: int) -> bool:
	var better := wave > best_wave
	best_wave = maxi(best_wave, wave)
	most_beaten = maxi(most_beaten, beaten)
	return better


func take_gauntlet(fights_won: int) -> bool:
	var better := fights_won > best_gauntlet
	best_gauntlet = maxi(best_gauntlet, fights_won)
	return better


func write(path := FILE) -> void:
	var file := ConfigFile.new()
	file.set_value("endless", "best_wave", best_wave)
	file.set_value("endless", "most_beaten", most_beaten)
	file.set_value("gauntlet", "most_won", best_gauntlet)
	file.save(path)
