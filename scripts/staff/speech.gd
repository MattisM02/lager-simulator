class_name Speech
extends Node3D
## Ein kurzer Satz über dem Kopf, auf dunkler Platte: So ist er vor jedem Hintergrund zu lesen,
## auch vor den Schildern an den Säulen.

const LOOK := preload("res://assets/shaders/speech_plate.gdshader")
## Rand um die Schrift in Metern.
const MARGIN := Vector2(0.055, 0.03)

## Falsch: Er steht hinter einer Wand. Der Satz läuft weiter, zu sehen ist er nicht.
var is_near := true:
	set(value):
		is_near = value
		_plate.visible = value
		_text.visible = value
var _text: Label3D
var _zoom := 1.0
var _fine := 0.0
var _plate := MeshInstance3D.new()


func _init() -> void:
	name = "Speech"
	var quad := QuadMesh.new()
	quad.material = ShaderMaterial.new()
	(quad.material as ShaderMaterial).shader = LOOK
	# Hinter der Schrift, vor den Namen anderer.
	quad.material.render_priority = 5
	_plate.mesh = quad
	_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_plate)
	_text = CrewMember.make_tag(self, Vector3.ZERO)
	_text.pixel_size *= 0.3
	_fine = _text.pixel_size
	_text.outline_size = 0
	_text.render_priority = 6
	hide()


func show_text(text: String) -> void:
	_text.text = text
	_fit()
	fade(0.0)
	show()


## Größer für alle, die weiter weg stehen.
func zoom(factor: float) -> void:
	if absf(factor - _zoom) > 0.02:
		_zoom = factor
		_text.pixel_size = _fine * factor
		_fit()


## Wo die Platte im Bild steht, leer, wenn man sie nicht sieht.
func rect(camera: Camera3D) -> Rect2:
	var middle := global_position + camera.global_basis.y * _plate.position.y
	if not visible or not is_near or camera.is_position_behind(middle):
		return Rect2()
	var half := (_plate.mesh as QuadMesh).size / 2
	var from := camera.unproject_position(middle - camera.global_basis.x * half.x + camera.global_basis.y * half.y)
	return Rect2(from, camera.unproject_position(middle + camera.global_basis.x * half.x - camera.global_basis.y * half.y) - from)


func _fit() -> void:
	# Nicht get_aabb(): Das kennt noch den Satz davor.
	var size := Crew.tag_font(_text).get_multiline_string_size(tr(_text.text), HORIZONTAL_ALIGNMENT_CENTER, -1, _text.font_size) * _text.pixel_size
	var extent := Vector2(size.x, size.y) / 2 + MARGIN * _zoom
	# Die Spitze bleibt über dem Kopf, die Platte wächst nach oben.
	_text.position.y = extent.y - MARGIN.y - _fine * _text.font_size / 2 if _zoom > 1.0 or _text.text.contains("\n") else 0.0
	_plate.position.y = _text.position.y
	(_plate.mesh as QuadMesh).size = extent * 2 + Vector2(0.02, 0.12)
	_plate.set_instance_shader_parameter(&"extent", extent)


func fade(strength: float) -> void:
	_text.modulate.a = strength
	_plate.set_instance_shader_parameter(&"strength", strength)
