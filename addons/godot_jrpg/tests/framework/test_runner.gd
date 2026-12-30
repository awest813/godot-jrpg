## Runs all tests in tests/unit and tests/integration, prints a report and quits.
## The exit code is 0 when everything passed and 1 otherwise. Usage:
## [codeblock]
## godot --headless --path . --scene res://addons/godot_jrpg/tests/run_tests.tscn
## godot --headless --path . --scene res://addons/godot_jrpg/tests/run_tests.tscn -- --filter=save
## [/codeblock]
class_name TestRunner extends Node

const TEST_DIRS: PackedStringArray = [
	"res://addons/godot_jrpg/tests/unit",
	"res://addons/godot_jrpg/tests/integration",
]
## A test that takes longer than this (in real seconds) is reported as hung.
const TIMEOUT := 60.0

var logger := TestErrorLogger.new()

func _ready() -> void:
	OS.add_logger(logger)
	# Nobody presses anything after a victory.
	BattleVictory.auto_time = 0.5
	run_all.call_deferred()

func run_all() -> void:
	var filter := get_filter()
	var passed: int = 0
	var failed: PackedStringArray = []

	for path in find_test_files():
		var script := load(path) as GDScript
		if script == null or not script.can_instantiate():
			failed.append(path)
			print("FAIL %s: the script does not compile" % path)
			continue
		for method in script.get_script_method_list():
			var method_name: String = method.name
			var test_name := "%s.%s" % [path.get_file().get_basename(), method_name]
			if not method_name.begins_with("test_") or not (filter.is_empty() or test_name.contains(filter)):
				continue
			var start := Time.get_ticks_msec()
			var problems := await run_test(script, method_name)
			var seconds := (Time.get_ticks_msec() - start) / 1000.0
			if problems.is_empty():
				passed += 1
				print("PASS %s (%.1f s)" % [test_name, seconds])
			else:
				failed.append(test_name)
				print("FAIL %s\n    %s" % [test_name, "\n    ".join(problems)])

	print("\n%d passed, %d failed" % [passed, failed.size()])
	for test_name in failed:
		print("  failed: %s" % test_name)
	OS.remove_logger(logger)
	# Running nothing is a failure too, otherwise a wrong path would look like a success.
	get_tree().quit(0 if failed.is_empty() and passed > 0 else 1)

func run_test(script: GDScript, method_name: String) -> PackedStringArray:
	var test_case := script.new() as TestCase
	add_child(test_case)
	logger.take_errors()

	execute(test_case, method_name)
	var is_finished := await test_case.wait_until(func(): return test_case.is_finished, TIMEOUT)

	var problems := test_case.failures.duplicate()
	if not is_finished:
		problems.append("the test did not finish in %d seconds" % int(TIMEOUT))
	await test_case.after_each()
	Engine.time_scale = 1.0
	problems.append_array(get_unexpected_errors(test_case))
	test_case.queue_free()
	return problems

func execute(test_case: TestCase, method_name: String) -> void:
	await test_case.before_each()
	await test_case.call(method_name)
	test_case.is_finished = true

func get_unexpected_errors(test_case: TestCase) -> PackedStringArray:
	var problems := logger.take_errors()
	for expected in test_case.expected_errors:
		var count := problems.size()
		for i in range(count - 1, -1, -1):
			if problems[i].contains(expected):
				problems.remove_at(i)
		if problems.size() == count:
			problems.append("expected an error that contains \"%s\"" % expected)
	return problems

func find_test_files() -> PackedStringArray:
	var result: PackedStringArray = []
	for dir in TEST_DIRS:
		for file in DirAccess.get_files_at(dir):
			if file.begins_with("test_") and file.ends_with(".gd"):
				result.append(dir.path_join(file))
	return result

func get_filter() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--filter="):
			return argument.trim_prefix("--filter=")
	return ""
