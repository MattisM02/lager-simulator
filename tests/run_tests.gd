extends SceneTree
## Headless Test-Runner:
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tests/run_tests.gd
##
## Nur ein Teil: hinten "-- <Text>" anhängen, dann laufen Tests, deren Name ihn enthält.
## In Teilen, z. B. gleichzeitig: "-- teil=1/4" bis "-- teil=4/4", zusammen genau alle Tests.
##
## Führt in jeder Datei tests/*_test.gd alle Methoden test_* aus. Ein Test ist rot,
## wenn ein check() fehlschlägt, die Engine einen Fehler oder eine Warnung meldet
## oder er länger als TIMEOUT_SECONDS braucht. Wer viel Spielzeit braucht, bekommt in seiner Datei eine eigene Frist:
## const TEST_SECONDS := {&"test_name": 60.0}

const TEST_DIR := "res://tests"
const TIMEOUT_SECONDS := 30.0


## Sammelt Fehler und Warnungen der Engine, damit sie Tests rot machen.
class ErrorCollector extends Logger:
	var _mutex := Mutex.new()
	var _messages: PackedStringArray = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		_mutex.lock()
		_messages.append("%s (%s:%d)" % [rationale if rationale else code, file, line])
		_mutex.unlock()

	func take() -> PackedStringArray:
		_mutex.lock()
		var result := _messages.duplicate()
		_messages.clear()
		_mutex.unlock()
		return result


var _errors := ErrorCollector.new()
var _current := "Start"
var _deadline_ms := 0
var _allowed := TIMEOUT_SECONDS


func _initialize() -> void:
	OS.add_logger(_errors)
	_restart_timeout()
	_run()


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > _deadline_ms:
		print("ROT   %s\n        Zeitüberschreitung nach %d s" % [_current, _allowed])
		quit(1)
	return false


func _run() -> void:
	# Ein Frame warten, damit root im Baum ist und Tests Szenen einhängen können.
	await process_frame

	var filters := Array(OS.get_cmdline_user_args())
	var part := 0
	var parts := 1
	for text: String in filters.duplicate():
		if text.begins_with("teil="):
			filters.erase(text)
			part = text.get_slice("=", 1).get_slice("/", 0).to_int() - 1
			parts = text.get_slice("/", 1).to_int()
			if parts < 1 or part < 0 or part >= parts:
				print("Ungültig: %s" % text)
				quit(1)
				return

	var found := 0
	var passed := 0
	var failed := 0
	for file in DirAccess.get_files_at(TEST_DIR):
		if not file.ends_with("_test.gd"):
			continue
		_current = file
		var script: GDScript = load(TEST_DIR.path_join(file))
		var suite: TestCase = null
		if script and script.can_instantiate():
			suite = script.new() as TestCase
		if not suite:
			failed += 1
			_report(file, ["Datei lädt nicht oder erweitert nicht TestCase"] + Array(_errors.take()))
			continue
		root.add_child(suite)
		for method in script.get_script_method_list():
			if not method.name.begins_with("test_"):
				continue
			_current = "%s :: %s" % [file, method.name]
			if not filters.is_empty() and not filters.any(func(text: String) -> bool: return _current.contains(text)):
				continue
			found += 1
			if (found - 1) % parts != part:
				continue
			_restart_timeout(script.get_script_constant_map().get("TEST_SECONDS", {}).get(StringName(method.name), TIMEOUT_SECONDS))
			await suite.call(method.name)
			await suite.clean_up()
			var problems := suite.take_failures() + _errors.take()
			_report(_current, problems)
			if problems.is_empty():
				passed += 1
			else:
				failed += 1
		suite.queue_free()

	print("\n%d bestanden, %d fehlgeschlagen (Teil %d von %d, insgesamt %d Tests)" % [passed, failed, part + 1, parts, found])
	if passed + failed == 0:
		print("Keine Tests gefunden.")
	quit(0 if failed == 0 and passed > 0 else 1)


func _restart_timeout(seconds := TIMEOUT_SECONDS) -> void:
	_allowed = seconds
	_deadline_ms = Time.get_ticks_msec() + int(seconds * 1000.0)


func _report(test_name: String, problems: Array) -> void:
	print("%s %s" % ["ok   " if problems.is_empty() else "ROT  ", test_name])
	for problem in problems:
		print("        " + problem)
