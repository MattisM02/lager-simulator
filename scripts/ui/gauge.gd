class_name Gauge
extends Control
## Tacho mit Gabelhöhe: Bogen für das Tempo, Säule mit Strichen für die Regalebenen.

const START := deg_to_rad(140.0)
const SWEEP := deg_to_rad(260.0)
const TRACK := Color(1, 1, 1, 0.14)

var _vehicle: Vehicle
var _shown := Vector2(-1, -1)
## Fahrpraxis: Stufe und Weg zur nächsten. Stufe 0 = zählt für dieses Fahrzeug nicht.
var _practice := Vector2(-1, -1)


func show_vehicle(vehicle: Vehicle, progress: Progress = null) -> void:
	visible = vehicle != null
	if vehicle == null:
		return
	# Nur neu zeichnen, wenn sich sichtbar etwas ändert.
	var now := Vector2(snappedf(absf(vehicle.speed) * 3.6, 0.1), snappedf(vehicle.fork_height, 0.02))
	var practice := Vector2.ZERO
	if progress and vehicle.has_fork:
		practice = Vector2(progress.practice_level(vehicle.title), snappedf(progress.practice_part(vehicle.title), 0.01))
	if vehicle != _vehicle or now != _shown or practice != _practice:
		_practice = practice
		_vehicle = vehicle
		_shown = now
		queue_redraw()


func _draw() -> void:
	if _vehicle == null:
		return
	var font := get_theme_default_font()
	var middle := Vector2(size.x - 72, size.y / 2 + 6)
	draw_circle(middle, 66, Ui.GLASS)
	draw_arc(middle, 55, START, START + SWEEP, 48, TRACK, 7, true)
	var part := clampf(_shown.x / (_vehicle.max_forward * 3.6), 0.0, 1.0)
	if part > 0.01:
		draw_arc(middle, 55, START, START + SWEEP * part, 48, Ui.ACCENT, 7, true)
	draw_string(font, middle + Vector2(-50, 10), "%.0f" % _shown.x, HORIZONTAL_ALIGNMENT_CENTER, 100, 36)
	draw_string(font, middle + Vector2(-50, 32), "km/h", HORIZONTAL_ALIGNMENT_CENTER, 100, 13, Ui.MUTED)
	if _practice.x > 0.0:
		# Ein dünner Ring außen füllt sich bis zur nächsten Stufe.
		draw_arc(middle, 63, -PI / 2, PI * 1.5, 64, TRACK, 3, true)
		if _practice.y > 0.0:
			draw_arc(middle, 63, -PI / 2, -PI / 2 + TAU * _practice.y, 64, Ui.MONEY, 3, true)
		draw_string(font, middle + Vector2(-35, 50), "Stufe %d" % _practice.x, HORIZONTAL_ALIGNMENT_CENTER, 70, 12, Ui.MONEY)
	if _vehicle.fork_max <= 1.0:
		return
	var box := Rect2(size.x - 232, middle.y - 66, 84, 132)
	draw_style_box(Ui.box(Ui.GLASS, Ui.RADIUS, 0, Ui.EDGE), box)
	draw_string(font, box.position + Vector2(0, 19), "Gabel", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 13, Ui.MUTED)
	draw_string(font, box.position + Vector2(0, 123), "%.1f m" % _shown.y, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 16)
	var foot := box.position + Vector2(40, 102)
	var tall := 74.0
	draw_rect(Rect2(foot - Vector2(4, tall), Vector2(8, tall)), TRACK)
	var filled := tall * _shown.y / _vehicle.fork_max
	draw_rect(Rect2(foot - Vector2(4, filled), Vector2(8, filled)), Ui.ACCENT)
	for i in Rack.LEVELS.size():
		var y := foot.y - tall * Rack.LEVELS[i] / _vehicle.fork_max
		draw_line(Vector2(foot.x + 7, y), Vector2(foot.x + 14, y), Color(1, 1, 1, 0.8), 2)
		draw_string(font, Vector2(foot.x + 18, y + 4), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))
