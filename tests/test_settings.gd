extends TestCase


func test_every_setting_has_a_name_and_a_default_that_is_a_choice() -> void:
	var settings := Settings.new()
	for key: String in Settings.CHOICES:
		check(Settings.NAMES.has(key), "%s has no name" % key)
		check(Settings.place_of(key, settings.values[key]) >= 0, "%s starts as %s" % [key, settings.values[key]])
	for preset: String in Settings.PRESETS:
		for key: String in Settings.PRESETS[preset]:
			check(Settings.place_of(key, Settings.PRESETS[preset][key]) >= 0, "%s in %s" % [key, preset])


func test_presets_and_custom_follow_each_other() -> void:
	var settings := Settings.new()
	settings.change("preset", "low")
	check(settings.values.shadows == "off", "low keeps shadows")
	settings.change("shadows", "high")
	check(settings.values.preset == "custom", "still %s" % settings.values.preset)
	settings.change("shadows", "off")
	check(settings.values.preset == "low", "back to %s" % settings.values.preset)


func test_settings_are_kept_and_nonsense_is_ignored() -> void:
	var path := "user://test_settings.cfg"
	var settings := Settings.new()
	settings.change("frame_limit", 120)
	settings.values.shadows = "enormous"
	settings.write(path)
	var again := Settings.new()
	again.read(path)
	DirAccess.remove_absolute(path)
	check(again.values.frame_limit == 120, "limit is %s" % again.values.frame_limit)
	check(again.values.shadows == "low", "shadows are %s" % again.values.shadows)


func test_text_can_be_read_on_its_panels() -> void:
	for pair: Array in [
		[Palette.LIGHT, Palette.PANEL], [Palette.MUTED, Palette.PANEL], [Palette.CATS, Palette.PANEL],
		[Palette.RATS_BRIGHT, Palette.PANEL], [Palette.BAD, Palette.PANEL], [Palette.DARK, Palette.ACCENT], [Palette.ACCENT, Palette.PANEL], [Palette.DIM, Palette.PANEL], [Palette.LIGHT, Palette.CONTROL_LIT],
		[Palette.DIM, Palette.PANEL], [Palette.LIGHT, Palette.CONTROL],
	]:
		# Panels let a little of the arena through; the brightest thing behind them is the worst case.
		var under: Color = Palette.WALL.lerp(Color(pair[1], 1.0), pair[1].a)
		var ratio := _contrast(pair[0], under)
		check(ratio >= 4.5, "%s on %s is %.2f" % [pair[0].to_html(false), under.to_html(false), ratio])


func _contrast(one: Color, other: Color) -> float:
	var first := _brightness(one)
	var second := _brightness(other)
	return (maxf(first, second) + 0.05) / (minf(first, second) + 0.05)


func _brightness(color: Color) -> float:
	var straight := color.srgb_to_linear()
	return 0.2126 * straight.r + 0.7152 * straight.g + 0.0722 * straight.b


func test_a_slower_computer_starts_on_low() -> void:
	check(Settings.first_preset(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "Intel") == "low", "integrated graphics")
	check(Settings.first_preset(RenderingDevice.DEVICE_TYPE_OTHER, "") == "low", "unknown graphics")
	check(Settings.first_preset(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "Apple") == "medium", "a Mac")
	check(Settings.first_preset(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "NVIDIA") == "medium", "a separate card")
	var settings := Settings.new()
	settings.read("user://there_is_no_such_file.cfg")
	check(settings.values.preset in ["low", "medium"], "started on %s" % settings.values.preset)
