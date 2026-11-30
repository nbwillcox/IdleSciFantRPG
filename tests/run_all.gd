extends SceneTree
## Headless test runner. Runs every test_* method in res://tests/test_*.gd, or only the files
## named in the user args: `-s res://tests/run_all.gd -- test_save test_trust` (".gd" may be
## left off). No names runs everything; a name that matches no test file counts as a failure.
## A test fails on a failed check, or on any engine or script error logged while it runs.
## A test that waits for frames (a coroutine) is awaited.
## Exit code 0 when everything passes, 1 otherwise.

const TEST_DIR: String = "res://tests/"
const FILE_PREFIX: String = "test_"
const FILE_SUFFIX: String = ".gd"
const METHOD_PREFIX: String = "test_"
const BASE_SCRIPT: String = "test_case.gd"


class ErrorCounter extends Logger:
	var count: int = 0
	var last: String = ""

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		count += 1
		last = "%s (%s:%d in %s)" % [rationale if not rationale.is_empty() else code, file, line, function]

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _initialize() -> void:
	# The root (and the autoloads) enter the tree after _initialize; run once they have.
	_run.call_deferred()


func _run() -> void:
	root.get_node("SaveService").set("enabled", false)
	var settings := root.get_node("Settings")
	settings.set("persist", false)
	settings.call("reset_to_defaults")
	root.get_node("UiTheme").call("apply")
	root.get_node("Audio").set("playback_enabled", false)
	root.get_node("ActivePlay").call("reset")
	var counter := ErrorCounter.new()
	OS.add_logger(counter)
	var passed: int = 0
	var failed: int = 0
	var files := _test_files()
	var names := OS.get_cmdline_user_args()
	for wanted: String in unknown(files, names):
		print("FAIL %s: no such test file" % wanted)
		failed += 1
	for file: String in select(files, names):
		var script: GDScript = load(TEST_DIR + file)
		if script == null or not script.can_instantiate():
			print("FAIL %s: script did not load" % file)
			failed += 1
			continue
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with(METHOD_PREFIX):
				continue
			var suite: RefCounted = script.new()
			var errors_before: int = counter.count
			await suite.call(method_name)
			var failures: PackedStringArray = suite.get("failures")
			var checks: int = suite.get("checks")
			var label := "%s::%s" % [file.get_basename(), method_name]
			if counter.count > errors_before:
				failures.append("error logged: " + counter.last)
			if checks == 0 and failures.is_empty():
				failures.append("no checks ran")
			if failures.is_empty():
				passed += 1
				print("ok   %s (%d checks)" % [label, checks])
			else:
				failed += 1
				print("FAIL %s" % label)
				for line: String in failures:
					print("     - " + line)
	OS.remove_logger(counter)
	root.get_node("Audio").call("stop_all")
	print("")
	print("%d passed, %d failed" % [passed, failed])
	# Let the audio server release stopped playbacks before exiting.
	for _i: int in 3:
		await process_frame
	quit(0 if failed == 0 else 1)


## The test files to run: all of `files`, or only those `names` names (with or without ".gd").
static func select(files: PackedStringArray, names: PackedStringArray) -> PackedStringArray:
	if names.is_empty():
		return files
	var out := PackedStringArray()
	for file: String in files:
		if names.has(file) or names.has(file.get_basename()):
			out.append(file)
	return out


## The `names` that match no test file: each is reported, so a mistyped name never passes as
## a run of nothing.
static func unknown(files: PackedStringArray, names: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for wanted: String in names:
		if not files.has(wanted) and not files.has(wanted + FILE_SUFFIX):
			out.append(wanted)
	return out


func _test_files() -> PackedStringArray:
	var out := PackedStringArray()
	for file: String in DirAccess.get_files_at(TEST_DIR):
		if file.begins_with(FILE_PREFIX) and file.ends_with(FILE_SUFFIX) and file != BASE_SCRIPT:
			out.append(file)
	out.sort()
	return out
