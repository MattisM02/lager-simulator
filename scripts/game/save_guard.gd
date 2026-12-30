class_name SaveGuard
extends Logger
## Schützt den Spielstand beim Laden: Bricht es ab oder fehlt danach etwas, darf niemand über den alten Stand schreiben.
## Vor dem ersten Speichern mit einer neuen Fassung liegt außerdem eine Kopie des alten Stands daneben.

## Der Kopierschritt. Tests lassen ihn misslingen.
static var copy: Callable = DirAccess.copy_absolute

var _mutex := Mutex.new()
var _slips := 0


## Ein Fehler im Skript bricht nur die eine Funktion ab, das Spiel läuft weiter. Gemerkt wird er hier.
func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
		_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_SCRIPT:
		_mutex.lock()
		_slips += 1
		_mutex.unlock()


func has_slipped() -> bool:
	_mutex.lock()
	var result := _slips > 0
	_mutex.unlock()
	return result


## Diese Fassung des Spiels. Im fertigen Spiel gehört die Datei dazu: Jede neue Testversion ist eine eigene Fassung.
static func edition() -> String:
	var result: String = ProjectSettings.get_setting("application/config/version", "")
	if OS.has_feature("template"):
		result += " %d" % FileAccess.get_modified_time(OS.get_executable_path())
	return result


## Kopiert den Stand, wenn ihn eine andere Fassung geschrieben hat. Falsch, wenn die Kopie nicht gelang.
static func back_up(path: String, data: Dictionary) -> bool:
	return data.get("edition", "") == edition() or copy.call(path, spare(path, ".sicherung")) == OK


## Ein Name neben der Datei, den es noch nicht gibt: Ältere Kopien bleiben liegen.
static func spare(path: String, ending: String) -> String:
	var result := path + ending
	var count := 1
	while FileAccess.file_exists(result):
		count += 1
		result = path + ending + str(count)
	return result


## Was nach dem Laden weniger da ist als im Spielstand, sonst &"". given_back: erstattete Lagerplätze und Paletten.
static func missing(before: Dictionary, now: Dictionary, given_back := Vector2i.ZERO) -> StringName:
	if now.get("money", 0) < before.get("money", 0):
		return &"money"
	if _stores(now) + given_back.x < _stores(before):
		return &"stores"
	if _pallets(now) + given_back.y < _pallets(before):
		return &"pallets"
	return &""


static func _stores(data: Dictionary) -> int:
	return data.get("racks", []).size() + data.get("floors", []).size()


static func _pallets(data: Dictionary) -> int:
	var result: int = data.get("pallets", []).size()
	for store: Array in data.get("racks", []) + data.get("floors", []):
		result += store[1].filter(func(slot: Variant) -> bool: return slot != null).size()
	return result
