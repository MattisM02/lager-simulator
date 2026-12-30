class_name PartPicture
extends TextureRect
## Bild eines Teils aus der Fundkiste (tools/part_pictures.gd). Was man noch nicht hat, ist nur ein Umriss.

const HIDDEN := Color(0.36, 0.39, 0.45)

static var _outline: ShaderMaterial


static func of(id: StringName) -> Texture2D:
	var path := "res://assets/parts/%s.png" % id
	return load(path) if ResourceLoader.exists(path) else null


func _init(id: StringName, side: float, found := true) -> void:
	texture = of(id)
	custom_minimum_size = Vector2(side, side)
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	if not found:
		material = outline()


## Nur die Form, in einem Ton, der sich vom dunklen Fenster abhebt.
static func outline() -> ShaderMaterial:
	if _outline == null:
		_outline = ShaderMaterial.new()
		_outline.shader = load("res://assets/shaders/outline.gdshader")
		_outline.set_shader_parameter("tint", HIDDEN)
	return _outline
