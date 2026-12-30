class_name PartPicture
extends TextureRect
## Bild eines Teils aus der Fundkiste (tools/part_pictures.gd). Was man noch nicht hat, ist nur ein Umriss.

const HIDDEN := Color(0.36, 0.39, 0.45)

## Umriss der seltensten Stufe
const GOLDEN := Color(0.86, 0.66, 0.2)

static var _outlines := {}


static func of(id: StringName) -> Texture2D:
	var path := "res://assets/parts/%s.png" % id
	return load(path) if ResourceLoader.exists(path) else null


func _init(id: StringName, side: float, found := true, golden := false) -> void:
	texture = of(id)
	custom_minimum_size = Vector2(side, side)
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	if not found:
		material = outline(GOLDEN if golden else HIDDEN)


## Nur die Form, in einem Ton, der sich vom dunklen Fenster abhebt.
static func outline(tint := HIDDEN) -> ShaderMaterial:
	if not _outlines.has(tint):
		var made := ShaderMaterial.new()
		made.shader = load("res://assets/shaders/outline.gdshader")
		made.set_shader_parameter("tint", tint)
		_outlines[tint] = made
	return _outlines[tint]
