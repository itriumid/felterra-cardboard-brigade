class_name Settings
extends RefCounted
## The player's settings: what they can be, how they're kept, and putting them into effect. None of
## them reach the simulation.

const FILE := "user://settings.cfg"
## Each setting's choices, as value and name, in the order they're shown.
const CHOICES := {
	"arena": [["garage", "The garage floor"], ["kitchen", "The kitchen floor"], ["living_room", "The living room rug"], ["random", "A new one every fight"]],
	"aiming": [["mouse", "Mouse"], ["trackpad", "Trackpad, with more help"], ["automatic", "Automatic, keyboard only"]],
	"window_mode": [["windowed", "Window"], ["borderless", "Borderless full screen"], ["fullscreen", "Full screen"]],
	"resolution": [["1280x720", "1280 × 720"], ["1600x900", "1600 × 900"], ["1920x1080", "1920 × 1080"], ["2560x1440", "2560 × 1440"], ["3840x2160", "3840 × 2160"]],
	"vertical_sync": [[true, "On"], [false, "Off"]],
	"frame_limit": [[0, "None"], [30, "30"], [60, "60"], [90, "90"], [120, "120"], [144, "144"], [165, "165"], [240, "240"]],
	"preset": [["low", "Low"], ["medium", "Medium"], ["high", "High"], ["custom", "Custom"]],
	"render_scale": [[0.5, "50%"], [0.59, "59%"], [0.67, "67%"], [0.77, "77%"], [0.9, "90%"], [1.0, "100%"]],
	"upscaler": [["plain", "Plain"], ["fsr1", "FSR 1"], ["fsr2", "FSR 2"], ["metalfx", "MetalFX"]],
	"antialiasing": [[0, "Off"], [1, "2×"], [2, "4×"]],
	"shadows": [["off", "Off"], ["low", "Low"], ["high", "High"]],
	"ambient_occlusion": [[false, "Off"], [true, "On"]],
	"debris": [[false, "Off"], [true, "On"]],
	"volume": [[0.0, "Off"], [0.25, "25%"], [0.5, "50%"], [0.75, "75%"], [1.0, "100%"]],
	"first_steps": [[false, "Off"], [true, "On"]],
	"music": [[0.0, "Off"], [0.25, "25%"], [0.5, "50%"], [0.75, "75%"], [1.0, "100%"]],
	"text_size": [[1.0, "Normal"], [1.15, "Large"], [1.3, "Larger"]],
	"camera_shake": [[false, "Off"], [true, "On"]],
	"hit_flashes": [[false, "Off"], [true, "On"]],
	"show_performance": [[false, "Off"], [true, "On"]],
}
const NAMES := {
	"arena": "Arena", "aiming": "Aiming", "volume": "Sound volume", "music": "Music volume", "text_size": "Text size", "window_mode": "Window mode", "resolution": "Window resolution", "vertical_sync": "Vertical sync",
	"frame_limit": "Frame rate limit", "preset": "Graphics preset", "render_scale": "Render scale",
	"upscaler": "Upscaler", "antialiasing": "Anti-aliasing", "shadows": "Shadows",
	"ambient_occlusion": "Ambient occlusion", "debris": "Debris", "camera_shake": "Camera shake", "hit_flashes": "Hit flashes", "first_steps": "Show first steps",
	"show_performance": "Show frame rate",
}
const PRESETS := {
	"low": {"render_scale": 0.67, "upscaler": "plain", "antialiasing": 0, "shadows": "off", "ambient_occlusion": false, "debris": false},
	"medium": {"render_scale": 1.0, "upscaler": "plain", "antialiasing": 1, "shadows": "low", "ambient_occlusion": false, "debris": true},
	"high": {"render_scale": 1.0, "upscaler": "plain", "antialiasing": 2, "shadows": "high", "ambient_occlusion": true, "debris": true},
}
## These can leave someone with a screen they can't read, so they undo themselves unless kept.
const RISKY := ["window_mode", "resolution"]

## Which settings are on which page.
const PAGES := {
	"play": ["arena", "aiming", "volume", "music", "text_size", "camera_shake", "hit_flashes", "first_steps", "show_performance"],
	"display": ["window_mode", "resolution", "vertical_sync", "frame_limit"],
	"graphics": ["preset", "render_scale", "upscaler", "antialiasing", "shadows", "ambient_occlusion", "debris"],
}

## The keys the player has moved, by action.
var keys := {}
var values := {
	"arena": "garage", "aiming": "mouse", "volume": 0.75, "music": 0.5, "text_size": 1.0,
	"window_mode": "windowed", "resolution": "1280x720", "vertical_sync": true, "frame_limit": 0,
	"preset": "medium", "render_scale": 1.0, "upscaler": "plain", "antialiasing": 1, "shadows": "low",
	"ambient_occlusion": false, "debris": true, "camera_shake": true, "hit_flashes": true, "first_steps": true, "show_performance": false,
}


## Where to start on a computer nobody has chosen settings on yet. Apple's own graphics count as
## integrated, but keep up with separate cards.
static func first_preset(kind: RenderingDevice.DeviceType, maker: String) -> String:
	if kind == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU or maker.contains("Apple"):
		return "medium"
	return "low"


func read(path := FILE) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		change("preset", first_preset(RenderingServer.get_video_adapter_type(), RenderingServer.get_video_adapter_vendor()))
		return
	for key: String in values:
		var value: Variant = file.get_value("settings", key, values[key])
		# A file edited by hand, or from another version, can hold anything.
		if place_of(key, value) >= 0:
			values[key] = value
	for action: String in InputActions.NAMES:
		var key: Variant = file.get_value("keys", action, 0)
		if key is int and key > 0:
			keys[action] = key


func write(path := FILE) -> void:
	var file := ConfigFile.new()
	for key: String in values:
		file.set_value("settings", key, values[key])
	for action: String in keys:
		file.set_value("keys", action, keys[action])
	file.save(path)


## Moves a control to a key. Whatever had that key takes the one given up, so none is ever lost.
func move_key(action: String, key: int) -> void:
	var before := key_of(action)
	for other: String in InputActions.KEYS:
		if other != action and key_of(other) == key:
			if not InputActions.NAMES.has(other):
				return
			keys[other] = before
	keys[action] = key


func key_of(action: String) -> int:
	var usual: Array = InputActions.KEYS[action]
	return keys.get(action, usual[0])


func change(key: String, value: Variant) -> void:
	values[key] = value
	if key == "preset" and PRESETS.has(value):
		values.merge(PRESETS[value], true)
	elif PRESETS.low.has(key):
		values.preset = "custom"
		for preset: String in PRESETS:
			var same := true
			for part: String in PRESETS[preset]:
				same = same and values[part] == PRESETS[preset][part]
			if same:
				values.preset = preset


static func place_of(key: String, value: Variant) -> int:
	for place in CHOICES[key].size():
		var choice: Variant = CHOICES[key][place][0]
		if typeof(choice) == typeof(value) and choice == value:
			return place
	return -1


## Why a choice can't be picked on this computer, or empty when it can.
static func missing(key: String, value: Variant) -> String:
	if key == "upscaler":
		var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
		if value in ["fsr1", "fsr2"] and not forward:
			return "needs Forward+"
		if value == "metalfx":
			var device := RenderingServer.get_rendering_device()
			if not forward or device == null or not device.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL):
				return "needs a newer Mac"
	if key == "ambient_occlusion" and value and RenderingServer.get_current_rendering_method() != "forward_plus":
		return "needs Forward+"
	return ""


func put_window_into_effect(window: Window) -> void:
	match values.window_mode:
		"fullscreen":
			window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		"borderless":
			window.mode = Window.MODE_FULLSCREEN
		_:
			window.mode = Window.MODE_WINDOWED
			var parts: PackedStringArray = values.resolution.split("x")
			var screen := DisplayServer.screen_get_usable_rect(window.current_screen)
			window.size = Vector2i(int(parts[0]), int(parts[1])).min(screen.size)
			window.position = screen.position + (screen.size - window.size) / 2


func put_graphics_into_effect(viewport: Viewport, light: DirectionalLight3D, environment: Environment) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vertical_sync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = values.frame_limit
	var modes := {
		"plain": Viewport.SCALING_3D_MODE_BILINEAR, "fsr1": Viewport.SCALING_3D_MODE_FSR,
		"fsr2": Viewport.SCALING_3D_MODE_FSR2, "metalfx": Viewport.SCALING_3D_MODE_METALFX_TEMPORAL,
	}
	var upscaler: String = values.upscaler if missing("upscaler", values.upscaler) == "" else "plain"
	viewport.scaling_3d_mode = modes[upscaler]
	viewport.scaling_3d_scale = values.render_scale
	# FSR 2 and MetalFX smooth edges themselves.
	var smooths := upscaler in ["fsr2", "metalfx"]
	viewport.msaa_3d = Viewport.MSAA_DISABLED if smooths else values.antialiasing as Viewport.MSAA
	light.shadow_enabled = values.shadows != "off"
	RenderingServer.directional_shadow_atlas_set_size(4096 if values.shadows == "high" else 2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if values.shadows == "high" else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if values.shadows == "high" else DirectionalLight3D.SHADOW_ORTHOGONAL
	environment.ssao_enabled = values.ambient_occlusion and missing("ambient_occlusion", true) == ""
