class_name Speech
extends Node3D
## Ein kurzer Satz über dem Kopf, auf dunkler Platte: So ist er vor jedem Hintergrund zu lesen,
## auch vor den Schildern an den Säulen.

const LOOK := preload("res://assets/shaders/speech_plate.gdshader")
## Rand um die Schrift in Metern.
const MARGIN := Vector2(0.055, 0.03)

var _text: Label3D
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
	_text.outline_size = 0
	_text.render_priority = 6
	hide()


func show_text(text: String) -> void:
	_text.text = text
	# Nicht get_aabb(): Das kennt noch den Satz davor.
	var size := Crew.tag_font(_text).get_multiline_string_size(tr(text), HORIZONTAL_ALIGNMENT_CENTER, -1, _text.font_size) * _text.pixel_size
	var extent := Vector2(size.x, size.y) / 2 + MARGIN
	(_plate.mesh as QuadMesh).size = extent * 2 + Vector2(0.02, 0.12)
	_plate.set_instance_shader_parameter(&"extent", extent)
	fade(0.0)
	show()


func fade(strength: float) -> void:
	_text.modulate.a = strength
	_plate.set_instance_shader_parameter(&"strength", strength)
