class_name InputActions
extends RefCounted
## Every control, for keyboard, mouse and gamepad, registered in code so they live in one place.

const KEYS := {
	"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
	"use": [KEY_E], "unpack": [KEY_F], "throw": [KEY_Q], "swap": [KEY_TAB], "next_plan": [KEY_R],
	"order_follow": [KEY_1], "order_guard": [KEY_2], "order_gather": [KEY_3], "order_attack": [KEY_4],
	"pause": [KEY_ESCAPE], "fire": [KEY_SPACE], "toggle_overlay": [KEY_F3], "toggle_fullscreen": [KEY_F11],
}
const MOUSE := {"fire": MOUSE_BUTTON_LEFT, "throw": MOUSE_BUTTON_RIGHT}
const BUTTONS := {
	"use": JOY_BUTTON_A, "unpack": JOY_BUTTON_X, "throw": JOY_BUTTON_B, "swap": JOY_BUTTON_Y,
	"next_plan": JOY_BUTTON_LEFT_SHOULDER, "pause": JOY_BUTTON_START,
	"order_follow": JOY_BUTTON_DPAD_UP, "order_guard": JOY_BUTTON_DPAD_LEFT,
	"order_gather": JOY_BUTTON_DPAD_DOWN, "order_attack": JOY_BUTTON_DPAD_RIGHT,
}
const STICKS := {
	"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0],
	"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
	"aim_up": [JOY_AXIS_RIGHT_Y, -1.0], "aim_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"aim_left": [JOY_AXIS_RIGHT_X, -1.0], "aim_right": [JOY_AXIS_RIGHT_X, 1.0],
	"fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
}
## Godot moves through menus with a gamepad, but has no buttons for choosing or going back.
const MENU_BUTTONS := {"ui_accept": JOY_BUTTON_A, "ui_cancel": JOY_BUTTON_B}
## Whichever gamepad it is, not only the first one connected.
const ANY_GAMEPAD := -1
## What each control is called on screen: with a keyboard, then with a gamepad.
const GAMEPAD_PROMPTS := {
	"use": "A", "unpack": "X", "throw": "B", "swap": "Y", "next_plan": "LB", "fire": "RT", "pause": "Start",
	"order_follow": "D-pad up", "order_guard": "D-pad left", "order_gather": "D-pad down", "order_attack": "D-pad right",
}
## The controls a player can move to another key, and what each is called.
const NAMES := {
	"move_up": "Move up", "move_down": "Move down", "move_left": "Move left", "move_right": "Move right",
	"fire": "Fire", "use": "Pick up, stack, drive", "unpack": "Unpack the stack", "throw": "Throw the box",
	"swap": "Play another cat", "next_plan": "Choose what to stack", "order_follow": "Order: follow",
	"order_guard": "Order: guard", "order_gather": "Order: gather", "order_attack": "Order: attack",
}

## The first key of each control, as the player has it now.
static var chosen := {}


## Puts the player's own keys into effect; what they haven't changed keeps its usual key.
static func use_keys(keys: Dictionary) -> void:
	for action: String in KEYS:
		var usual: Array = KEYS[action]
		var key: int = keys.get(action, usual[0] if not usual.is_empty() else KEY_NONE)
		chosen[action] = key
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)
		var all: Array = [key] + usual.slice(1)
		for each: int in all:
			# A spare key gives way when the player has put something else on it.
			if each == KEY_NONE or (each != key and keys.values().has(each)):
				continue
			var event := InputEventKey.new()
			event.physical_keycode = each as Key
			InputMap.action_add_event(action, event)


static func key_name(action: String) -> String:
	var key: int = chosen.get(action, KEY_NONE)
	if key == KEY_NONE:
		return "none"
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(key as Key) if DisplayServer.get_name() != "headless" else key as Key)


static func prompt(action: String, on_gamepad: bool) -> String:
	return GAMEPAD_PROMPTS[action] if on_gamepad else key_name(action)


static func register() -> void:
	for action: String in KEYS:
		_add(action)
	for action: String in MOUSE:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE[action]
		InputMap.action_add_event(action, event)
	var buttons := BUTTONS.merged(MENU_BUTTONS)
	for action: String in buttons:
		var event := InputEventJoypadButton.new()
		event.device = ANY_GAMEPAD
		event.button_index = buttons[action]
		InputMap.action_add_event(action, event)
	for action: String in STICKS:
		_add(action)
		var event := InputEventJoypadMotion.new()
		event.device = ANY_GAMEPAD
		event.axis = STICKS[action][0]
		event.axis_value = STICKS[action][1]
		InputMap.action_add_event(action, event)
	use_keys({})


static func _add(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)
