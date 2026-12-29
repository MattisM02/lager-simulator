class_name Gauge
extends Control
## Tempo mit der Einheit darunter, beim Stapler darüber eine Säule mit den Regalebenen. Die Höhe in Metern zeigt der Bordcomputer.

const SIZE := Vector2(100, 158)
## Höhe der Zeile mit dem Tempo; ohne hohe Gabel ist sie alles.
const SPEED := 54.0
## So nah an einer Regalebene zählt die Gabel als angekommen.
const NEAR := 0.15
const TRACK := Color(1, 1, 1, 0.14)

var _vehicle: Vehicle
var _shown := Vector2(-1, -1)
## Fahrpraxis: Stufe und Weg zur nächsten. Stufe 0 = zählt für dieses Fahrzeug nicht.
var _practice := Vector2(-1, -1)
var _awake := Rest.AFTER


func show_vehicle(vehicle: Vehicle, progress: Progress = null) -> void:
	visible = vehicle != null
	if vehicle == null:
		return
	# Nur neu zeichnen, wenn sich sichtbar etwas ändert.
	var now := Vector2(roundf(absf(vehicle.speed) * 3.6), snappedf(vehicle.fork_height, 0.02))
	var practice := Vector2.ZERO
	if progress and vehicle.has_fork:
		practice = Vector2(progress.practice_level(vehicle.title), snappedf(progress.practice_part(vehicle.title), 0.01))
	if vehicle != _vehicle or now != _shown or practice != _practice:
		_practice = practice
		_vehicle = vehicle
		_shown = now
		_awake = Rest.AFTER
		queue_redraw()


## Wer eingearbeitet ist, braucht im Stehen kein Tempo.
func rest(allowed: bool, delta: float) -> void:
	_awake = maxf(_awake - delta, 0.0) if allowed and _vehicle and _vehicle.fork_max <= 1.0 else Rest.AFTER
	modulate.a = Rest.step(modulate.a, _awake > 0.0, Rest.SPEED, delta)


func _draw() -> void:
	if _vehicle == null:
		return
	var fork := _vehicle.fork_max > 1.0
	var box := Rect2(0, 0 if fork else size.y - SPEED, size.x, size.y if fork else SPEED)
	draw_style_box(Ui.box(Ui.GLASS, Ui.RADIUS, 0, Ui.EDGE), box)
	# Zahl über Einheit: So steht beides immer in der Mitte, ob ein- oder zweistellig, und nichts rutscht hin und her.
	var middle := size.y - SPEED / 2 - (4.0 if _practice.x > 0.0 else 0.0)
	Ui.write(self, "%.0f" % _shown.x, Rect2(0, middle - 16, size.x, 20), HORIZONTAL_ALIGNMENT_CENTER, Ui.HEADLINE, Ui.TEXT)
	Ui.write(self, "km/h", Rect2(0, middle + 3, size.x, 15), HORIZONTAL_ALIGNMENT_CENTER, Ui.TINY, Ui.MUTED)
	if _practice.x > 0.0:
		# Fahrpraxis: Die Linie füllt sich bis zur nächsten Stufe. Welche das ist, sagen Meldung und Boni-Seite.
		var way := Rect2(12, size.y - 9, size.x - 24, 3)
		draw_rect(way, TRACK)
		draw_rect(Rect2(way.position, Vector2(way.size.x * _practice.y, 3)), Ui.MONEY)
	if not fork:
		return
	# Säule der Gabel: Die Zahl der Ebene leuchtet, wenn die Gabel auf ihrer Höhe steht.
	# Säule, Striche und Zahlen zusammen sind 23 breiter als die halbe Säule und stehen als Gruppe in der Mitte.
	var foot := Vector2(size.x / 2 - 12, size.y - SPEED - 9)
	var tall := foot.y - 18.0
	draw_rect(Rect2(foot - Vector2(3, tall), Vector2(6, tall)), TRACK)
	var filled := tall * _shown.y / _vehicle.fork_max
	draw_rect(Rect2(foot - Vector2(3, filled), Vector2(6, filled)), Ui.ACCENT)
	for i in Rack.LEVELS.size():
		if Rack.LEVELS[i] > _vehicle.fork_max:
			break
		var y := foot.y - tall * Rack.LEVELS[i] / _vehicle.fork_max
		var color := Ui.ACCENT if absf(_shown.y - Rack.LEVELS[i]) < NEAR else Ui.MUTED
		draw_line(Vector2(foot.x + 7, y), Vector2(foot.x + 13, y), color, 2)
		Ui.write_sign(self, str(i + 1), Rect2(foot.x + 14, y - 10, 16, 20), Ui.SMALL, color)
