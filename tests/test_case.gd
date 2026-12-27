class_name TestCase
extends Node
## Basis aller Tests. Der Runner hängt sie in den Baum und ruft jede Methode test_* auf;
## Tests dürfen await benutzen.

var _failures: PackedStringArray = []


func check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


## Instanziiert eine Szene unter dem Test. Sie wird nach dem Test wieder entfernt.
func add_scene(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	add_child(node)
	return node


func physics_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func take_failures() -> PackedStringArray:
	var result := _failures.duplicate()
	_failures.clear()
	return result


func clean_up() -> void:
	# Was ein Test einstellt, gilt nicht für den nächsten.
	Settings.close()
	for child in get_children():
		child.queue_free()
	await get_tree().process_frame
