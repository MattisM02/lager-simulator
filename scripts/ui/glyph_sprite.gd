class_name GlyphSprite
extends Sprite3D
## Ein Zeichen aus Glyph im Raum, etwa auf einem Bildschirm oder Schild. Wird nur gezeichnet, wenn es wechselt.

const PIXELS := 96
## Luft ringsum, damit nichts abgeschnitten wird, was für seine Mitte über das Quadrat ragt.
const AIR := 6

var id := &"":
	set(value):
		if value == id:
			return
		id = value
		visible = id != &""
		_glyph.id = id
		_studio.render_target_update_mode = SubViewport.UPDATE_ONCE
var _studio := SubViewport.new()
var _glyph := Glyph.new(&"", PIXELS, Color.WHITE)


## high: Kantenlänge in Metern. Die Farbe kommt über modulate.
func _init(high := 0.1) -> void:
	pixel_size = high / PIXELS
	visible = false
	_studio.size = Vector2i(PIXELS + AIR * 2, PIXELS + AIR * 2)
	_studio.transparent_bg = true
	_studio.disable_3d = true
	_studio.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_studio)
	_studio.add_child(_glyph)
	_glyph.position = Vector2(AIR, AIR)
	_glyph.size = Vector2(PIXELS, PIXELS)
	texture = _studio.get_texture()


## Was das Motiv vom Quadrat füllt, 0 bis 1.
func seen() -> Rect2:
	return _glyph.seen()


func side() -> float:
	return pixel_size * PIXELS
