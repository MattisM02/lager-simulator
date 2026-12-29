class_name ShippingCrate
extends Node3D
## Holzkiste, in der ein gekauftes Fahrzeug ankommt: setzt auf, klappt auf, verschwindet.

const DROP := 3.5
const FALL := 0.34
const OPEN_AT := 0.72
const THICK := 0.05

var _content: Node3D
var _size: Vector3
var _lid: Node3D
## Je Wand das Scharnier am Boden und die Achse mit Richtung, um die sie nach außen kippt.
var _walls: Array[Array] = []


func _init(content: Node3D, size: Vector3) -> void:
	name = "ShippingCrate"
	_content = content
	_size = size + Vector3(0.3, 0.3, 0.3)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	for side: float in [-1.0, 1.0]:
		_walls.append([_board(Vector2(_size.z, _size.y), Vector3(side * _size.x / 2, 0, 0), PI / 2, true), side])
		_walls.append([_board(Vector2(_size.x, _size.y), Vector3(0, 0, side * _size.z / 2), 0.0, true), side])
	_lid = _board(Vector2(_size.x + 0.1, _size.z + 0.1), Vector3(0, _size.y, 0), 0.0, false)
	_content.hide()
	var floor_y := position.y
	position.y += DROP
	var tween := create_tween()
	tween.tween_property(self, "position:y", floor_y, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_land)
	tween.tween_interval(OPEN_AT - FALL)
	tween.tween_callback(_open)


func _land() -> void:
	_content.show()
	Noises.play(get_parent(), &"wood", global_position, 4.0, 0.7)
	Dust.puff(get_parent(), position, Vector2(_size.x, _size.z) * 1.15, rotation.y)


func _open() -> void:
	Noises.play(get_parent(), &"wood", global_position, 0.0, 1.0)
	var tween := create_tween().set_parallel()
	tween.tween_property(_lid, "position:y", _size.y + 1.6, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_lid, "rotation:y", 0.5, 0.5)
	tween.tween_property(_lid, "scale", Vector3.ONE * 0.001, 0.25).set_delay(0.28)
	for wall in _walls:
		var hinge: Node3D = wall[0]
		var angle: float = PI / 2 * float(wall[1])
		tween.tween_property(hinge.get_child(0), "rotation:x", angle, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.tween_property(hinge, "scale", Vector3.ONE * 0.001, 0.25).set_delay(0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)


## Bretterwand mit Rahmen und Aufdruck. Aufrecht steht sie auf ihrem Scharnier, sonst liegt sie.
func _board(size: Vector2, at: Vector3, turn: float, upright: bool) -> Node3D:
	var planks := Geo.textured("wood", Color(1.0, 0.86, 0.66), 1.3)
	var frame := Geo.textured("wood", Color(0.8, 0.64, 0.46), 1.9)
	var geo := Geo.new()
	var middle := size.y / 2 if upright else 0.0
	var count := maxi(roundi(size.y / 0.2), 1)
	var plank := size.y / count
	for i in count:
		geo.box(planks, Vector3(size.x, plank, THICK * 0.5), Vector3(0, middle - size.y / 2 + (i + 0.5) * plank, 0), Vector3.ZERO, 0.008)
	for face: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			geo.box(frame, Vector3(0.1, size.y, THICK * 0.5), Vector3(side * (size.x / 2 - 0.05), middle, face * THICK * 0.5), Vector3.ZERO, 0.004)
			geo.box(frame, Vector3(size.x - 0.2, 0.1, THICK * 0.5), Vector3(0, middle + side * (size.y / 2 - 0.05), face * THICK * 0.5), Vector3.ZERO, 0.004)
	var hinge := Node3D.new()
	hinge.position = at
	hinge.rotation.y = turn
	add_child(hinge)
	var mesh := geo.instance(hinge)
	mesh.layers = Layers.INDOOR
	if upright:
		for face: float in [-1.0, 1.0]:
			Geo.sign_text(mesh, "NORDHUB", Vector3(0, middle, face * THICK * 1.05), Lettering.RACK, Color(0.12, 0.1, 0.09), 0.0 if face > 0 else 180.0)
	else:
		mesh.rotation.x = PI / 2
	return hinge
