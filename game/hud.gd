class_name Hud
extends Control
## What a player reads during a fight. It asks the simulation what a button would do, so a hint and
## what happens can't disagree.

## The player has done everything the first steps ask for.
signal learned

const MARGIN := 20.0
const GOAL_FOR := 9.0
const WARN_EVERY := 8.0
const FONT := preload("res://game/fonts/plus_jakarta_sans.woff2")

var skirmish: Skirmish
## Set while one is being played.
var gauntlet: Gauntlet
var view: FightView
var controller: PlayerController
var aim := Vector2.ZERO

## How far through the first steps the player is; at 4 there's nothing left to show.
var step := 4

## Off while a page covers the fight.
var counting := true
var _goal_left := GOAL_FOR
var _warn_in := 0.0
var _font: Font = FONT
var _message := ""
var _message_left := 0.0
## What each bar showed a moment ago, so what was just lost can be seen going.
var _lost := {}
## Marks on whoever the player just hit: where, how long is left, and whether it finished them.
var _marks: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_message_left -= delta
	for index in range(_marks.size() - 1, -1, -1):
		_marks[index].left -= delta
		if _marks[index].left <= 0.0:
			_marks.remove_at(index)
	_warn_in -= delta
	if step == 3 and visible and counting:
		_goal_left -= delta
		if _goal_left <= 0.0:
			step = 4
			learned.emit()
	queue_redraw()


func take_events() -> void:
	var player := _player()
	if player == null:
		return
	var replaced := false
	for event in skirmish.events:
		_take_step(event, player)
		match event.kind:
			&"hurt", &"boxed":
				if event.shooter == player.id:
					_mark(event)
			&"pad_hurt":
				if event.squad == player.squad and _warn_in <= 0.0:
					_warn_in = WARN_EVERY
					_say("Our pad is being hit!")
			&"unpack":
				if event.recipe == &"turret" and replaced:
					_say("Only %d turrets fit. The emptiest made room." % Turret.MOST)
				elif event.squad == player.squad:
					_say("%s!" % Recipes.NAMES[event.recipe])
				elif event.recipe == &"tank":
					_say("The rats have a tank.")
			&"worn_out":
				if event.has("replaced"):
					replaced = true
			&"refused":
				if event.by == player.id:
					if event.recipe == &"teammate":
						_say("The squad is full.")
					elif event.recipe != &"":
						_say("Put the box down first.")
					else:
						_say("That shape doesn't make anything.")
			&"steal":
				if skirmish.fighter_by_id(event.by).squad != player.squad:
					_say("They're stealing our boxes!")
			&"wave":
				_say("Wave %d" % event.number)
			&"wave_over":
				_say("Wave %d is over. Breathe." % event.number)
			&"boss":
				_say("%s is here." % event.name)
			&"got_away":
				_say("A thief got away with a box.")
			&"swap":
				_say("You're another cat now.")


## Moves on when the player does what a step asked. Doing a later one first counts too.
func _take_step(event: Dictionary, player: Fighter) -> void:
	if step >= 3 or event.get("by", -1) != player.id:
		return
	match event.kind:
		&"lift", &"steal":
			step = maxi(step, 1)
		&"stack":
			step = maxi(step, 2)
		&"unpack":
			step = 3


func _draw_steps() -> void:
	if step >= 4:
		return
	var goal := "Now destroy the rats' pad, at the far end, before they destroy ours."
	if skirmish is Endless:
		goal = "Now keep the rats off our pad. Every level offers something new."
	var said: String = [
		"First: walk up to a box and press %s to pick it up." % _prompt("use"),
		"Carry it to our pad, the pink one, and press %s to stack it." % _prompt("use"),
		"Press %s beside the pad to unpack the stack. More boxes make better things." % _prompt("unpack"),
		goal,
	][step]
	_notice(said, 112, Palette.ACCENT, Palette.DARK)


## Points at the pads and at bosses that are off the screen.
func _draw_edges() -> void:
	_draw_edge(skirmish.squads[0].center(), "Our pad", 0)
	if skirmish.has_rival:
		_draw_edge(skirmish.squads[1].center(), "Their pad", 1)
	for critter in skirmish.critters:
		if critter.is_boss():
			_draw_edge(critter.position, Critter.NAMES[critter.kind], 1)


func _draw_edge(where: Vector2, name: String, squad: int) -> void:
	var at := view.screen_point(where, 0.5)
	if Rect2(Vector2.ZERO, size).has_point(at):
		return
	var inside := Rect2(46, 160, size.x - 92, size.y - 320)
	var middle := size / 2.0
	var way := (at - middle).normalized()
	var reach := minf(
		inside.size.x / 2.0 / maxf(absf(way.x), 0.001),
		inside.size.y / 2.0 / maxf(absf(way.y), 0.001))
	var tip := middle + way * reach
	# The list of recipes has the lower right corner.
	if tip.x > size.x - 290:
		tip.y = minf(tip.y, _recipes_top() - 30)
	var side := way.orthogonal() * 11.0
	var color := Palette.squad_text(squad)
	draw_colored_polygon([tip + way * 24.0, tip + side * 1.4 - way * 3.0, tip - side * 1.4 - way * 3.0], Palette.DARK)
	draw_colored_polygon([tip + way * 19.0, tip + side, tip - side], color)
	var width := _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var left := clampf(tip.x - width / 2.0, MARGIN + 8, size.x - MARGIN - width - 8)
	draw_rect(Rect2(left - 8, tip.y - 38, width + 16, 22), Palette.PANEL)
	_text(Vector2(left, tip.y - 22), name, 15, color)


func _recipes_top() -> float:
	return size.y - MARGIN - 34.0 * skirmish.recipes.size() - 44


## One mark for each of them, renewed by every hit, so a stapler doesn't leave a heap.
func _mark(event: Dictionary) -> void:
	for mark in _marks:
		if mark.who == event.who:
			mark.at = event.at
			mark.left = maxf(mark.left, 0.14)
			if event.kind == &"boxed":
				mark.last = true
				mark.left = 0.3
			return
	if _marks.size() < 8:
		_marks.append({"who": event.who, "at": event.at, "left": 0.14, "last": false})


func _draw_marks() -> void:
	for mark in _marks:
		var middle := view.screen_point(mark.at, 0.6)
		var near := 17.0 if mark.last else 12.0
		for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var far := near + (11.0 if mark.last else 7.0)
			draw_line(middle + corner * (near - 1.0), middle + corner * (far + 1.0), Palette.DARK, 6.0)
			draw_line(middle + corner * near, middle + corner * far, Palette.BLAST if mark.last else Palette.LIGHT, 3.0)


func _say(text: String) -> void:
	_message = text
	_message_left = 2.2


func _player() -> Fighter:
	return skirmish.fighter_by_id(skirmish.seats.get(0, -1)) if skirmish else null


func _prompt(action: String) -> String:
	return InputActions.prompt(action, controller.on_gamepad)


func _draw() -> void:
	var player := _player()
	if player == null:
		return
	_draw_bars()
	_draw_marks()
	if skirmish is Endless:
		_draw_wave(skirmish)
	else:
		_draw_top()
	if gauntlet:
		_draw_gauntlet()
	_draw_edges()
	_draw_player_panel(player)
	_draw_recipes(player)
	_draw_hints(player)
	if not player.boxed and counting:
		_draw_steps()


func _draw_bars() -> void:
	for fighter in skirmish.fighters:
		if fighter.boxed:
			_text(view.screen_point(fighter.position, 1.6), "%d" % ceili(skirmish.calming_down(fighter.squad) - fighter.boxed_for), 16, Palette.LIGHT, true)
		elif fighter.driving < 0:
			_bar(view.screen_point(fighter.position, 1.75), 46.0, fighter.health / Fighter.MOST_HEALTH, fighter.squad, fighter.id)
	for turret in skirmish.turrets:
		_bar(view.screen_point(turret.position, 1.5), 34.0, float(turret.rounds) / Turret.ROUNDS, 0)
	for tank in skirmish.tanks:
		_bar(view.screen_point(tank.position, 2.2), 74.0, tank.health / Tank.MOST_HEALTH, tank.squad, tank.id)


func _draw_wave(run: Endless) -> void:
	var middle := size.x / 2.0
	var squad := run.squads[0]
	draw_rect(Rect2(middle - 330, 10, 660, 74), Palette.PANEL)
	var said := "Wave %d comes in %d seconds" % [run.wave + 1, ceili(Endless.BREATHER_TIME - run.phase_time)]
	if run.phase == Endless.WAVE:
		said = "Wave %d   %d rats left" % [run.wave, run.waiting.size() + run.critters.size()]
	_text(Vector2(middle - 315, 33), said, 20, Palette.LIGHT)
	var level := "Level %d" % run.level
	if run.picks > 0:
		level += "   %d to pick" % run.picks
	_text(Vector2(middle + 95, 33), level, 16, Palette.ACCENT if run.picks > 0 else Palette.MUTED)
	draw_rect(Rect2(middle + 95, 41, 220, 6), Palette.DARK)
	draw_rect(Rect2(middle + 95, 41, 220.0 * run.experience / run.needed(), 6), Palette.SHOT)
	_text(Vector2(middle - 315, 66), "Our pad  %d%%" % ceili(squad.health / squad.most_health * 100.0), 16, Palette.CATS)
	var bar := Rect2(middle - 185, 55, 500, 12)
	draw_rect(bar, Palette.DARK)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * squad.health / squad.most_health, 12)), Palette.CATS)
	draw_rect(bar, Palette.MUTED, false, 1.0)
	for critter in run.critters:
		if critter.is_boss():
			_bar(view.screen_point(critter.position, 2.6), 130.0, critter.health / critter.most_health, 1, critter.id)


func _bar(at: Vector2, width: float, share: float, squad: int, id := -1) -> void:
	var place := Rect2(at - Vector2(width / 2.0, 0), Vector2(width, 7))
	draw_rect(place.grow(2), Palette.DARK)
	if id >= 0:
		var before: float = _lost.get(id, share)
		_lost[id] = maxf(share, move_toward(before, share, get_process_delta_time() * maxf(0.25, (before - share) * 5.0)))
		draw_rect(Rect2(place.position, Vector2(width * clampf(_lost[id], 0.0, 1.0), 7)), Palette.LIGHT)
	draw_rect(Rect2(place.position, Vector2(width * clampf(share, 0.0, 1.0), 7)), Palette.squad_text(squad))


func _draw_top() -> void:
	var middle := size.x / 2.0
	var width := minf(340.0, size.x * 0.28)
	draw_rect(Rect2(middle - width - 60, 10, width * 2 + 120, 50), Palette.PANEL)
	var left := maxf(0.0, Skirmish.TIME_LIMIT - skirmish.time)
	_text(Vector2(middle, 43), "%d:%02d" % [int(left / 60.0), int(left) % 60], 22, Palette.LIGHT, true)
	for squad in 2:
		var health := skirmish.squads[squad].health / skirmish.squads[squad].most_health
		var from := middle - width - 45 if squad == 0 else middle + 45
		draw_rect(Rect2(from, 38, width, 12), Palette.DARK)
		# Both drain toward the outside, so the clock sits between what's left.
		var start := from + width * (1.0 - health) if squad == 0 else from
		draw_rect(Rect2(start, 38, width * health, 12), Palette.squad_text(squad))
		draw_rect(Rect2(from, 38, width, 12), Palette.MUTED, false, 1.0)
		var name := "Our pad" if squad == 0 else "Their pad"
		_text(Vector2(from, 31), "%s  %d%%" % [name, ceili(health * 100.0)], 16, Palette.squad_text(squad))


## Which fight of the Gauntlet this is, and what each side has picked up on the way.
func _draw_gauntlet() -> void:
	var said := ["Fight %d of %d" % [gauntlet.round_number + 1, Gauntlet.ROUNDS.size()]]
	if not gauntlet.perks.is_empty():
		said.append("We have %s" % Perks.names(gauntlet.perks))
	if not gauntlet.rat_perks.is_empty():
		said.append("They have %s" % Perks.names(gauntlet.rat_perks))
	var wide := 0.0
	for line: String in said:
		wide = maxf(wide, FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
	draw_rect(Rect2(MARGIN, 70, wide + 28, 22 * said.size() + 12), Palette.PANEL)
	for index in said.size():
		_text(Vector2(MARGIN + 14, 92 + 22 * index), said[index], 15, [Palette.LIGHT, Palette.squad_text(0), Palette.squad_text(1)][index if gauntlet.perks.size() > 0 or index == 0 else 2])


func _draw_player_panel(player: Fighter) -> void:
	var panel := Rect2(MARGIN, size.y - 118 - MARGIN, 300, 118)
	draw_rect(panel, Palette.PANEL)
	var at := panel.position + Vector2(14, 28)
	_text(at, "Health  %d" % ceili(player.health), 18, Palette.LIGHT if player.health > 35.0 else Palette.BAD)
	draw_rect(Rect2(at + Vector2(110, -13), Vector2(160, 12)), Palette.DARK)
	draw_rect(Rect2(at + Vector2(110, -13), Vector2(160 * player.health / Fighter.MOST_HEALTH, 12)), Palette.CATS)
	draw_rect(Rect2(at + Vector2(110, -13), Vector2(160, 12)), Palette.MUTED, false, 1.0)
	var weapon := "Claws"
	if player.driving >= 0:
		weapon = "Cannon"
	elif player.carrying:
		weapon = "Carrying two boxes" if player.spare else "Carrying a box"
	elif player.is_armed():
		weapon = "%s  %d left" % [Recipes.NAMES[player.weapon], player.rounds]
	_text(at + Vector2(0, 26), weapon, 18, Palette.LIGHT)
	var squad := skirmish.squads[player.squad]
	_text(at + Vector2(0, 52), "Squad: %s  (%s)" % [Squad.ORDER_NAMES[squad.order], "D-pad" if controller.on_gamepad else "%s to %s" % [_prompt("order_follow"), _prompt("order_attack")]], 16, Palette.MUTED)
	var asked: String = Recipes.NAMES[squad.asked] if squad.asked != &"" else "their choice"
	_text(at + Vector2(0, 76), "Stacking: %s  (%s)" % [asked, _prompt("next_plan")], 16, Palette.MUTED)


func _draw_recipes(player: Fighter) -> void:
	var squad := skirmish.squads[player.squad]
	var made := Recipes.made_by(squad.heights, skirmish.recipes)
	var row := 34.0
	var tall := row * skirmish.recipes.size() + 44
	var panel := Rect2(size.x - 250 - MARGIN, size.y - tall - MARGIN, 250, tall)
	draw_rect(panel, Palette.PANEL)
	_text(panel.position + Vector2(14, 25), "What a stack makes", 16, Palette.MUTED)
	for index in skirmish.recipes.size():
		var recipe := skirmish.recipes[index]
		var at := panel.position + Vector2(14, 38 + index * row)
		var ready := recipe == made
		if ready:
			draw_rect(Rect2(at - Vector2(8, 1), Vector2(238, row - 2)), Palette.ACCENT)
		var possible := squad.boxes() == 0 or Recipes.can_become(squad.heights, recipe)
		var ink := Palette.DARK if ready else (Palette.LIGHT if possible else Palette.DIM)
		for column in 4:
			var cell := Rect2(at + Vector2(column % 2 * 14, column / 2 * 14 + 2), Vector2(12, 12))
			var height: int = Recipes.SHAPES[recipe][column]
			if height > 0:
				draw_rect(cell, ink)
			else:
				draw_rect(cell, ink, false, 1.0)
			if height == 2:
				_text(cell.position + Vector2(6, 11), "2", 12, Palette.ACCENT if ready else Palette.DARK, true)
		_text(at + Vector2(40, 21), Recipes.NAMES[recipe], 16, ink)


func _draw_hints(player: Fighter) -> void:
	var lines: Array[String] = []
	if player.boxed:
		lines.append("Everyone's in a box. Back in %d." % ceili(skirmish.calming_down(player.squad) - player.boxed_for))
	else:
		var does := {
			&"stack": "stack it here", &"put_down": "put it down", &"lift": "pick up the box",
			&"board": "drive the tank", &"leave": "get out", &"take": "take a box",
		}
		var choice := skirmish.use_choice(player, aim)
		if does.has(choice.does):
			var what: String = does[choice.does]
			if choice.does == &"take" and choice.squad != player.squad:
				what = "steal a box"
			lines.append("%s: %s" % [_prompt("use"), what])
		if player.carrying:
			lines.append("%s: throw it" % _prompt("throw"))
		var recipe := Recipes.made_by(skirmish.squads[player.squad].heights, skirmish.recipes)
		if player.driving < 0 and recipe != &"" and skirmish.near_pad(player, player.squad):
			lines.append("%s: unpack (%s)" % [_prompt("unpack"), Recipes.NAMES[recipe]])
	if not lines.is_empty():
		_notice("     ".join(lines), 66, Palette.PANEL, Palette.LIGHT)
	if _message_left > 0.0:
		var width := _font.get_string_size(_message, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_rect(Rect2(size.x / 2.0 - width / 2.0 - 16, 96, width + 32, 42), Palette.PANEL)
		_text(Vector2(size.x / 2.0, 125), _message, 24, Palette.ACCENT, true)


## A line in the middle, this far from the bottom: between the two panels, or above ours when it's too
## wide for that.
func _notice(said: String, from_bottom: float, back: Color, ink: Color) -> void:
	var width := _font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 28.0
	var left := size.x / 2.0 - width / 2.0
	if left < MARGIN + 310 or left + width > size.x - MARGIN - 260:
		from_bottom += 110.0
		left = maxf(MARGIN, minf(left, size.x - MARGIN - 260 - width))
	draw_rect(Rect2(left, size.y - from_bottom, width, 34), back)
	_text(Vector2(left + 14, size.y - from_bottom + 23), said, 18, ink)


func _text(at: Vector2, text: String, points: int, color: Color, centered := false) -> void:
	if centered:
		at.x -= _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x / 2.0
	draw_string(_font, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)
