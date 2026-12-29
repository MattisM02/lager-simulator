class_name FarShadow
extends RefCounted
## Nimmt Leuten weit weg von der Kamera den Schatten; der dunkle Fleck unter den Füßen bleibt.
## Jede Bewegung im Licht einer Hallenlampe lässt deren ganzen Schatten neu zeichnen, samt aller Regale:
## Acht Leute am anderen Ende der Halle kosteten so bis zu 500 Zeichenaufrufe je Bild.

## Ab so vielen Metern; zurück kommt der Schatten erst etwas näher, damit nichts flackert.
const FROM := 16.0
const BACK := 14.0

var _root: Node3D
## Was gerade seinen Schatten abgegeben hat.
var _without: Array[GeometryInstance3D] = []
var _far := false


func _init(root: Node3D) -> void:
	_root = root


func update() -> void:
	var camera := _root.get_viewport().get_camera_3d()
	if camera == null:
		return
	var far := camera.global_position.distance_to(_root.global_position) > (BACK if _far else FROM)
	if far == _far:
		return
	_far = far
	if far:
		for node: GeometryInstance3D in _root.find_children("*", "GeometryInstance3D", true, false):
			if node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_without.append(node)
	else:
		for node in _without:
			if is_instance_valid(node):
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_without.clear()
