class_name LodStore
## Die gröberen Fassungen aller Netze auf der Platte: Sie zu errechnen kostet bei jedem Start rund eine Sekunde.
## Der Schlüssel ist der Inhalt des Netzes, geänderte Netze finden also nie veraltete Fassungen.

const PATH := "user://lods.cache"
## Hochzählen, wenn generate_lods() anders aufgerufen wird.
const EDITION := 1

## Schlüssel -> je Fläche {Kantenlänge: Punktnummern}
static var _known := {}
static var _used := {}
static var _read := false
static var _grown := false


static func key(steps: ImporterMesh) -> int:
	var all := []
	for i in steps.get_surface_count():
		all.append(steps.get_surface_arrays(i))
	return hash([EDITION, Engine.get_version_info().hex, all])


static func find(id: int) -> Array:
	if not _read:
		_read = true
		_known = _load(PATH)
	if _known.has(id):
		_used[id] = _known[id]
	return _known.get(id, [])


static func keep(id: int, lods: Array) -> void:
	_known[id] = lods
	_used[id] = lods
	_grown = true


## Nach dem Start: schreibt, was dazugekommen ist, und lässt weg, was dieser Start nicht brauchte.
static func save() -> void:
	if not _grown:
		return
	_grown = false
	var file := FileAccess.open_compressed(PATH, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file:
		file.store_var(_used)


static func _load(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null or file.get_length() < 8:
		return {}
	var found: Variant = file.get_var()
	return found if found is Dictionary else {}
