class_name GlassDust
extends Node3D
## Feine Splitter um eine zerbrochene Flasche: nur ein Glitzern auf dem Boden, das niemand aufheben muss.
## Die Scheuersaugmaschine nimmt sie mit (Gruppe "litter").

const SIZE := 0.95
const FAR := 12.0

var glass := Color.WHITE
## Was noch liegt, 0 bis 1.
var left := 1.0

var _sheet := MeshInstance3D.new()

static var _plane: PlaneMesh


static func put(parent: Node3D, at: Vector3, glass_color: Color, rest := 1.0) -> void:
	var dust := GlassDust.new()
	dust.glass = glass_color
	dust.left = rest
	dust.position = Vector3(at.x, 0.0115, at.z)
	parent.add_child(dust)


func _ready() -> void:
	add_to_group("litter")
	add_to_group("glass_dust")
	if _plane == null:
		_plane = PlaneMesh.new()
		_plane.size = Vector2.ONE * SIZE
		var look := ShaderMaterial.new()
		look.shader = load("res://assets/shaders/glass_dust.gdshader")
		_plane.material = look
	_sheet.mesh = _plane
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.visibility_range_end = FAR
	_sheet.set_instance_shader_parameter("glass", glass)
	add_child(_sheet)
	_show()


func _show() -> void:
	_sheet.set_instance_shader_parameter("left", left)


static func to_save(spills: Node) -> Array:
	return spills.get_tree().get_nodes_in_group("glass_dust").map(func(dust: GlassDust) -> Array: return [dust.global_position, dust.glass, dust.left])


## Von der Bürste überfahren: middle, Richtung quer, Breite und Länge der Bürste.
func sweep(middle: Vector3, across: Vector3, breadth: float, length: float) -> void:
	var off := global_position - middle
	var side := Vector3(across.x, 0, across.z).normalized()
	if absf(off.dot(side)) > breadth / 2 + SIZE * 0.2 or absf(off.dot(side.cross(Vector3.UP))) > length / 2 + SIZE * 0.35:
		return
	left -= 0.12
	if left <= 0.0:
		queue_free()
	else:
		_show()
