class_name Meter
extends Control
## Schmaler Fortschrittsbalken. Gleitet zum neuen Wert, statt zu springen.

const GLIDE := 0.35

var color := Ui.ACCENT:
	set(value):
		color = value
		_fill.bg_color = value
		queue_redraw()
## Der gerade gezeichnete Anteil, 0 bis 1.
var shown := 0.0:
	set(value):
		shown = value
		queue_redraw()

var _target := -1.0
var _tween: Tween
var _track := Ui.box(Color(1, 1, 1, 0.12), 8)
var _fill := Ui.box(Ui.ACCENT, 8)


func _init(height := 6.0, tint := Ui.ACCENT) -> void:
	custom_minimum_size.y = height
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	color = tint


func show_value(value: float, glide := true) -> void:
	value = clampf(value, 0.0, 1.0)
	if is_equal_approx(value, _target):
		return
	_target = value
	_glide([value] if glide and is_visible_in_tree() else [])


## Nach einem Stufenaufstieg: erst voll laufen, dann von vorn bis zum neuen Wert.
func wrap_to(value: float) -> void:
	_target = clampf(value, 0.0, 1.0)
	_glide([1.0, _target] if is_visible_in_tree() else [])


func _glide(stops: Array) -> void:
	if _tween:
		_tween.kill()
	if stops.is_empty():
		shown = _target
		return
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in stops.size():
		if i > 0:
			_tween.tween_property(self, "shown", 0.0, 0.0)
		_tween.tween_property(self, "shown", stops[i], GLIDE)


func _draw() -> void:
	draw_style_box(_track, Rect2(Vector2.ZERO, size))
	if shown > 0.004:
		draw_style_box(_fill, Rect2(0, 0, maxf(size.x * shown, size.y), size.y))
