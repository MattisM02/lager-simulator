class_name Gauge
extends Control
## Tacho mit Gabelhöhe: Bogen für das Tempo, Säule mit Strichen für die Regalebenen.

const START := deg_to_rad(140.0)
const SWEEP := deg_to_rad(260.0)
const TRACK := Color(1, 1, 1, 0.14)

var _vehicle: Vehicle
var _shown := Vector2(-1, -1)


func show_vehicle(vehicle: Vehicle) -> void:
	visible = vehicle != null
	if vehicle == null:
		return
	# Nur neu zeichnen, wenn sich sichtbar etwas ändert.
	var now := Vector2(snappedf(absf(vehicle.speed) * 3.6, 0.1), snappedf(vehicle.fork_height, 0.02))
	if vehicle != _vehicle or now != _shown:
		_vehicle = vehicle
		_shown = now
		queue_redraw()


func _draw() -> void:
	if _vehicle == null:
		return
	var font := get_theme_default_font()
	var middle := Vector2(size.x - 72, size.y / 2 + 6)
	draw_circle(middle, 66, Hud.PANEL)
	draw_arc(middle, 55, START, START + SWEEP, 48, TRACK, 7, true)
	var part := clampf(_shown.x / (_vehicle.max_forward * 3.6), 0.0, 1.0)
	if part > 0.01:
		draw_arc(middle, 55, START, START + SWEEP * part, 48, Hud.ACCENT, 7, true)
	draw_string(font, middle + Vector2(-50, 10), "%.0f" % _shown.x, HORIZONTAL_ALIGNMENT_CENTER, 100, 36)
	draw_string(font, middle + Vector2(-50, 32), "km/h", HORIZONTAL_ALIGNMENT_CENTER, 100, 13, Color(1, 1, 1, 0.65))
	if _vehicle.fork_max <= 1.0:
		return
	var box := Rect2(size.x - 232, middle.y - 66, 84, 132)
	draw_style_box(Hud.style(Hud.PANEL, 0), box)
	draw_string(font, box.position + Vector2(0, 19), "Gabel", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 13, Color(1, 1, 1, 0.65))
	draw_string(font, box.position + Vector2(0, 123), "%.1f m" % _shown.y, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 16)
	var foot := box.position + Vector2(40, 102)
	var tall := 74.0
	draw_rect(Rect2(foot - Vector2(4, tall), Vector2(8, tall)), TRACK)
	var filled := tall * _shown.y / _vehicle.fork_max
	draw_rect(Rect2(foot - Vector2(4, filled), Vector2(8, filled)), Hud.ACCENT)
	for i in Rack.LEVELS.size():
		var y := foot.y - tall * Rack.LEVELS[i] / _vehicle.fork_max
		draw_line(Vector2(foot.x + 7, y), Vector2(foot.x + 14, y), Color(1, 1, 1, 0.8), 2)
		draw_string(font, Vector2(foot.x + 18, y + 4), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))
