extends SceneTree
## Headless Test-Runner:
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tests/run_tests.gd
##
## Nur ein Teil: hinten "-- <Text>" anhängen, dann laufen Tests, deren Name ihn enthält.
## In Teilen, z. B. gleichzeitig: "-- teil=1/4" bis "-- teil=4/4", zusammen genau alle Tests.
## Verteilt wird nach den Dauern in tests/durations.json, damit alle Teile etwa gleich lang laufen. Neu messen:
##   python tools/test_durations.py <Nummer eines grünen CI-Laufs>
##
## Führt in jeder Datei tests/*_test.gd alle Methoden test_* aus. Ein Test ist rot,
## wenn ein check() fehlschlägt, die Engine einen Fehler oder eine Warnung meldet
## oder er länger als TIMEOUT_SECONDS braucht. Wer viel Spielzeit braucht, bekommt in seiner Datei eine eigene Frist:
## const TEST_SECONDS := {&"test_name": 60.0}

const TEST_DIR := "res://tests"
const TIMEOUT_SECONDS := 30.0
const DURATIONS := "res://tests/durations.json"
## Tests, die nicht in der Liste stehen, sind kurz oder neu.
const USUAL_SECONDS := 0.5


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

	var scripts := {}
	var broken := {}
	var wanted: Array[String] = []
	for file in DirAccess.get_files_at(TEST_DIR):
		if not file.ends_with("_test.gd"):
			continue
		_current = file
		var script: GDScript = load(TEST_DIR.path_join(file))
		scripts[file] = script
		broken[file] = Array(_errors.take())
		if script:
			for method in script.get_script_method_list():
				var title := "%s :: %s" % [file, method.name]
				if method.name.begins_with("test_") and (filters.is_empty() or filters.any(func(text: String) -> bool: return title.contains(text))):
					wanted.append(title)
	var part_of := _share_out(wanted, parts)

	var passed := 0
	var failed := 0
	for file: String in scripts:
		_current = file
		_restart_timeout()
		var script: GDScript = scripts[file]
		var suite: TestCase = null
		if script and script.can_instantiate():
			suite = script.new() as TestCase
		if not suite:
			failed += 1
			_report(file, ["Datei lädt nicht oder erweitert nicht TestCase"] + broken[file] + Array(_errors.take()))
			continue
		if broken[file]:
			failed += 1
			_report(file, broken[file])
		root.add_child(suite)
		for method in script.get_script_method_list():
			_current = "%s :: %s" % [file, method.name]
			if part_of.get(_current, -1) != part:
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

	print("\n%d bestanden, %d fehlgeschlagen (Teil %d von %d, insgesamt %d Tests)" % [passed, failed, part + 1, parts, wanted.size()])
	if passed + failed == 0:
		print("Keine Tests gefunden.")
	quit(0 if failed == 0 and passed > 0 else 1)


## Test -> Teil: der längste zuerst, jeder in den bis dahin kürzesten Teil. Gleich in jedem Lauf, sonst fiele ein Test weg.
func _share_out(titles: Array[String], parts: int) -> Dictionary:
	var known: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DURATIONS)) if FileAccess.file_exists(DURATIONS) else {}
	var ordered := titles.duplicate()
	ordered.sort_custom(func(a: String, b: String) -> bool:
		var long_a: float = known.get(a, USUAL_SECONDS)
		var long_b: float = known.get(b, USUAL_SECONDS)
		return long_a > long_b if long_a != long_b else a < b)
	var full: Array[float] = []
	full.resize(parts)
	full.fill(0.0)
	var result := {}
	for title in ordered:
		var least := full.find(full.min())
		full[least] += known.get(title, USUAL_SECONDS)
		result[title] = least
	return result


func _restart_timeout(seconds := TIMEOUT_SECONDS) -> void:
	_allowed = seconds
	_deadline_ms = Time.get_ticks_msec() + int(seconds * 1000.0)


func _report(test_name: String, problems: Array) -> void:
	print("%s %s" % ["ok   " if problems.is_empty() else "ROT  ", test_name])
	for problem in problems:
		print("        " + problem)
