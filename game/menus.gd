class_name Menus
extends Control
## The pages around a fight: title, settings, controls, pause and result. All of it works with a
## keyboard or a gamepad alone.

signal play(difficulty: StringName)
signal play_endless
signal play_gauntlet
signal perk_picked(perk: StringName)
signal carry_on
signal give_up
signal leave
signal setting_changed(key: String, value: Variant)
signal key_moved(action: String, key: int)
signal keys_reset
signal keep_window
signal undo_window
signal moved
signal chosen

const SETTINGS_TABS := {"play": "Playing", "display": "Display", "graphics": "Graphics", "controls": "Controls"}
const HELP := {
	"aiming": "Automatic aims and picks the spot on the pad for you: move with WASD, fire with Space.",
	"render_scale": "Lower draws the arena smaller and enlarges it, which is faster. Text stays sharp.",
	"upscaler": "How the smaller picture is enlarged. FSR 2 and MetalFX look best, and need a render scale\nunder 100%. They take time of their own, so on a fast computer 100% can be quicker.",
	"resolution": "For windows only. Full screen uses the screen's own; lower the render scale instead.",
}

var settings: Settings
var page := ""
var best_wave := 0
var best_gauntlet := 0
## Pages that open by themselves can open mid-shot, so a press this soon after isn't a choice.
const TOO_SOON := 0.5
var _opened_at := 0

var _back_to := "title"
var _tab := "play"
var _panel := PanelContainer.new()
var _undo_left := 0.0
var _undo_label: Label
## The control waiting for its new key, or empty.
var _waiting := ""
var _quiet := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _build_theme()
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.add_child(_panel)


func _process(delta: float) -> void:
	if page != "keep":
		return
	_undo_left -= delta
	_undo_label.text = "Going back in %d seconds." % ceili(maxf(0.0, _undo_left))
	if _undo_left <= 0.0:
		undo_window.emit()


func _input(event: InputEvent) -> void:
	if page == "":
		return
	if _waiting != "":
		if event is InputEventKey and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			var action := _waiting
			_waiting = ""
			# Escape always means back, so no control can take it.
			if event.physical_keycode != KEY_ESCAPE:
				key_moved.emit(action, event.physical_keycode)
			open("settings", {"focus": action})
		elif event is InputEventMouseButton or event is InputEventJoypadButton:
			var action := _waiting
			_waiting = ""
			open("settings", {"focus": action})
		return
	if not (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		return
	match page:
		"settings":
			get_viewport().set_input_as_handled()
			open(_back_to)
		"pause":
			get_viewport().set_input_as_handled()
			carry_on.emit()
		"keep":
			get_viewport().set_input_as_handled()
			undo_window.emit()


func close() -> void:
	page = ""
	visible = false


func open(next: String, detail := {}) -> void:
	if next == "settings" and page != "keep" and page != "settings":
		_back_to = page
	page = next
	visible = true
	_opened_at = Time.get_ticks_msec()
	for child in _panel.get_children():
		_panel.remove_child(child)
		child.queue_free()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size.x = 440
	_panel.add_child(column)
	match next:
		"title":
			_title(column, "Felterra: Cardboard Brigade")
			_line(column, "Stack boxes, unpack trouble, and destroy the rats' pad.")
			_gap(column, 8)
			for difficulty: StringName in Difficulty.ALL:
				_button(column, "Squad fight: %s" % Difficulty.ALL[difficulty].name, play.emit.bind(difficulty))
			var most := "" if best_gauntlet == 0 else "  (best: %d of %d won)" % [best_gauntlet, Gauntlet.ROUNDS.size()]
			_button(column, "Gauntlet: six fights in a row%s" % most, play_gauntlet.emit)
			var best := "" if best_wave == 0 else "  (best: wave %d)" % best_wave
			_button(column, "Endless: defend the pad%s" % best, play_endless.emit)
			_gap(column, 8)
			_setting(column, "arena")
			_setting(column, "aiming")
			# It's in the settings too, for when large text leaves no room here.
			if get_viewport_rect().size.y > 620.0:
				_line(column, HELP.aiming)
			_gap(column, 8)
			_button(column, "Settings", open.bind("settings"))
			_button(column, "Quit", leave.emit)
		"pause":
			_title(column, "Paused")
			_button(column, "Carry on", carry_on.emit)
			_button(column, "Settings", open.bind("settings"))
			_button(column, "Give up", give_up.emit)
		"result":
			column.custom_minimum_size.x = 560
			_title(column, detail.title)
			_line(column, detail.said, 18).add_theme_color_override("font_color", Palette.LIGHT)
			_gap(column, 2)
			_line(column, detail.text)
			if detail.has("tally"):
				_tally(column, detail.tally)
			_gap(column, 8)
			_button(column, detail.get("again_text", "Play again"), _unless_too_soon(detail.again))
			_button(column, "Back to the title", _unless_too_soon(give_up.emit))
		"perks":
			column.custom_minimum_size.x = 520
			_title(column, detail.title)
			if detail.has("text"):
				_line(column, detail.text)
				_gap(column, 4)
			for perk: StringName in detail.offers:
				_button(column, Perks.ALL[perk].name, _unless_too_soon(perk_picked.emit.bind(perk)))
				_line(column, Perks.ALL[perk].text, 15)
				_gap(column, 4)
		"keep":
			_title(column, "Keep this display?")
			_undo_left = 10.0
			_undo_label = _line(column, "")
			_button(column, "Go back", undo_window.emit)
			_button(column, "Keep it", keep_window.emit)
		"settings":
			_build_settings(column, detail)
			return
	_focus_first(column)


func _unless_too_soon(choice: Callable) -> Callable:
	return func() -> void:
		if Time.get_ticks_msec() - _opened_at >= TOO_SOON * 1000.0:
			choice.call()


func _build_settings(column: VBoxContainer, detail: Dictionary) -> void:
	_tab = detail.get("tab", _tab)
	var focus: String = detail.get("focus", "")
	column.custom_minimum_size = Vector2(620, minf(520, get_viewport_rect().size.y - 70))
	_title(column, "Settings")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	column.add_child(tabs)
	var group := ButtonGroup.new()
	for tab: String in SETTINGS_TABS:
		var button := Button.new()
		button.text = SETTINGS_TABS[tab]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = tab == _tab
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.name = "tab_" + tab
		button.pressed.connect(func() -> void: open("settings", {"tab": tab, "focus": "tab_" + tab}))
		_listen(button)
		tabs.add_child(button)
	_gap(column, 6)
	# Large text on a small window doesn't leave room for a whole page.
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	# Room for the ring around whatever has focus, which scrolling would cut off.
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "top", "right", "bottom"]:
		room.add_theme_constant_override("margin_" + side, 5)
	scroll.add_child(room)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	room.add_child(list)
	if _tab == "controls":
		_build_controls(list)
	else:
		for key: String in Settings.PAGES[_tab]:
			_setting(list, key)
			if HELP.has(key):
				_line(list, HELP[key], 14)
	_button(column, "Back", func() -> void: open(_back_to))
	var found := column.find_child(focus if focus != "" else "tab_" + _tab, true, false)
	if found is Control:
		_focus.call_deferred(found)


func _build_controls(column: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	for action: String in InputActions.NAMES:
		var label := Label.new()
		label.text = InputActions.NAMES[action]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(label)
		var button := Button.new()
		button.name = action
		button.text = InputActions.key_name(action)
		button.custom_minimum_size.x = 120
		button.accessibility_name = "%s: %s" % [InputActions.NAMES[action], button.text]
		button.pressed.connect(func() -> void:
			_waiting = action
			button.text = "Press a key")
		_listen(button)
		grid.add_child(button)
	_line(column, "Escape keeps the key as it was. The mouse also fires and throws, and gamepad\nbuttons stay as they are.", 14)
	_button(column, "Use the usual keys", func() -> void:
		keys_reset.emit()
		open("settings"))


func _setting(column: VBoxContainer, key: String) -> void:
	var row := HBoxContainer.new()
	column.add_child(row)
	var label := Label.new()
	label.text = Settings.NAMES[key]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var options := OptionButton.new()
	options.name = key
	options.custom_minimum_size.x = 280
	options.accessibility_name = Settings.NAMES[key]
	for place in Settings.CHOICES[key].size():
		var choice: Array = Settings.CHOICES[key][place]
		var reason := Settings.missing(key, choice[0])
		options.add_item(choice[1] if reason == "" else "%s (%s)" % [choice[1], reason])
		options.set_item_disabled(place, reason != "" or (key == "preset" and choice[0] == "custom"))
	options.select(Settings.place_of(key, settings.values[key]))
	options.disabled = key == "resolution" and settings.values.window_mode != "windowed"
	options.item_selected.connect(func(place: int) -> void: setting_changed.emit(key, Settings.CHOICES[key][place][0]))
	_listen(options)
	row.add_child(options)


## The first thing on a page has focus without a sound; moving on from it makes one.
func _listen(button: BaseButton) -> void:
	button.focus_entered.connect(func() -> void:
		if not _quiet:
			moved.emit())
	button.pressed.connect(chosen.emit)


func _focus_first(node: Node) -> void:
	for child in node.find_children("*", "BaseButton", true, false):
		if not child.disabled:
			_focus.call_deferred(child)
			return


## A page can be replaced before a deferred call reaches it.
func _focus(control: Control) -> void:
	if is_instance_valid(control) and control.is_inside_tree():
		_quiet = true
		control.grab_focus()
		_quiet = false


func _title(column: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Palette.ACCENT)
	column.add_child(label)


func _line(column: VBoxContainer, text: String, points := 16) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", Palette.MUTED)
	column.add_child(label)
	return label


func _tally(column: VBoxContainer, rows: Array[Array]) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 2)
	column.add_child(grid)
	var all: Array[Array] = [["", "Us", "Them"]]
	all.append_array(rows)
	for row in all:
		for place in 3:
			var label := Label.new()
			label.text = str(row[place])
			label.add_theme_font_size_override("font_size", 16)
			label.add_theme_color_override("font_color", [Palette.MUTED, Palette.squad_text(0), Palette.squad_text(1)][place])
			if place > 0:
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				label.custom_minimum_size.x = 60
			grid.add_child(label)


func _gap(column: VBoxContainer, height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	column.add_child(gap)


func _button(column: VBoxContainer, text: String, pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(pressed)
	_listen(button)
	column.add_child(button)


func _build_theme() -> Theme:
	var made := Theme.new()
	made.default_font = Hud.FONT
	made.default_font_size = 17
	for kind: String in ["Button", "OptionButton"]:
		made.set_stylebox("normal", kind, _box(Palette.CONTROL, Palette.CONTROL_EDGE, 1))
		made.set_stylebox("hover", kind, _box(Palette.CONTROL_LIT, Palette.LIGHT, 1))
		made.set_stylebox("pressed", kind, _box(Palette.ACCENT, Palette.ACCENT, 1))
		made.set_stylebox("hover_pressed", kind, _box(Palette.ACCENT, Palette.LIGHT, 1))
		made.set_stylebox("disabled", kind, _box(Palette.CONTROL_OFF, Palette.CONTROL_LIT, 1))
		# A gap between the control and its outline, so it shows on a pink tab too.
		var focus := _box(Color.TRANSPARENT, Palette.LIGHT, 2)
		focus.set_expand_margin_all(4)
		made.set_stylebox("focus", kind, focus)
		for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
			made.set_color(state, kind, Palette.LIGHT)
		made.set_color("font_pressed_color", kind, Palette.DARK)
		made.set_color("font_hover_pressed_color", kind, Palette.DARK)
		made.set_color("font_disabled_color", kind, Palette.DIM)
	made.set_color("font_color", "Label", Palette.LIGHT)
	made.set_stylebox("panel", "PopupMenu", _box(Palette.DARK, Palette.CONTROL_EDGE, 1))
	made.set_stylebox("hover", "PopupMenu", _box(Palette.ACCENT, Palette.ACCENT, 1))
	made.set_color("font_color", "PopupMenu", Palette.LIGHT)
	made.set_color("font_hover_color", "PopupMenu", Palette.DARK)
	made.set_color("font_disabled_color", "PopupMenu", Palette.DIM)
	var panel := _box(Palette.PANEL, Palette.CONTROL_EDGE, 1)
	panel.set_content_margin_all(24)
	made.set_stylebox("panel", "PanelContainer", panel)
	return made


func _box(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(5)
	style.content_margin_left = 14
	style.content_margin_right = 14
	return style
