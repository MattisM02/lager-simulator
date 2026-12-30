class_name TierMark
extends Control
## Ein bis fünf Striche in der Farbe der Stufe, wie auf den Walzen und Paketen.

var tier := 0:
	set(value):
		tier = value
		queue_redraw()


func _init(which := 0) -> void:
	tier = which
	custom_minimum_size = Vector2(32, 14)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	strokes(self, Rect2(Vector2.ZERO, size), tier, Wearables.TIERS[tier].color, 4.0, 7.0)


## Mittig in into.
static func strokes(on: CanvasItem, into: Rect2, count_from: int, color: Color, wide: float, step: float) -> void:
	var start := into.get_center().x - count_from * step / 2.0 - wide / 2.0
	for i in count_from + 1:
		on.draw_rect(Rect2(start + i * step, into.position.y, wide, into.size.y), color)
