extends SceneTree
## Runs every test_* function in this folder's test files, and fails if any check does, or if the
## engine complains. --part=1/3 after -- runs a third of the files, so three can run at once.

func _init() -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	InputActions.register()
	var failed := 0
	var count := 0
	var part := [1, 1]
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = Array(argument.trim_prefix("--part=").split("/")).map(func(number: String) -> int: return int(number))
	var place := 0
	for file in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or not file.ends_with(".gd") or file == "test_case.gd":
			continue
		place += 1
		if place % part[1] != part[0] % part[1]:
			continue
		var suite: TestCase = load("res://tests/" + file).new()
		for method in suite.get_method_list():
			if not method.name.begins_with("test_"):
				continue
			suite.checks = 0
			suite.failures.clear()
			var before := errors.count()
			suite.call(method.name)
			if errors.count() > before:
				suite.failures.append("%d engine errors, printed above" % (errors.count() - before))
			count += 1
			if suite.checks == 0:
				suite.failures.append("checked nothing")
			for failure in suite.failures:
				print("FAILED  %s %s: %s" % [file, method.name, failure])
			failed += 0 if suite.failures.is_empty() else 1
	print("%d tests, %d failed" % [count, failed])
	quit(1 if failed > 0 or count == 0 else 0)
