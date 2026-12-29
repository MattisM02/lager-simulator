extends Node
## Läuft als Autoload vor allen Skripten: Klänge, Modelle und Texturen laden nebenher, während die Engine noch
## Skripte übersetzt. Nennt deshalb keine anderen Klassen, sonst müssten die zuerst übersetzt sein.

const FOLDERS: Array[String] = ["res://assets/sounds", "res://assets/textures", "res://assets/models"]
const KINDS: Array[String] = ["ogg", "wav", "jpg", "png", "hdr", "gltf"]

var _asked := PackedStringArray()


func _init() -> void:
	name = "HeadStart"
	for folder in FOLDERS:
		_ask(folder)


func _ask(folder: String) -> void:
	for file in ResourceLoader.list_directory(folder):
		if file.ends_with("/"):
			_ask(folder.path_join(file.trim_suffix("/")))
		elif file.get_extension() in KINDS and ResourceLoader.load_threaded_request(folder.path_join(file)) == OK:
			_asked.append(folder.path_join(file))


## Was fertig ist, gehört ab hier nur noch dem, der es benutzt.
func _process(_delta: float) -> void:
	for i in range(_asked.size() - 1, -1, -1):
		if ResourceLoader.load_threaded_get_status(_asked[i]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(_asked[i])
			_asked.remove_at(i)
	set_process(not _asked.is_empty())


func _exit_tree() -> void:
	for path in _asked:
		ResourceLoader.load_threaded_get(path)
