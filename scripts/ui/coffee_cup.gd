class_name CoffeeCup
extends Control
## Der Becher auf der Heimfahrt: Bei jedem Ruck schwappt er, bei einem harten läuft etwas über. Was am Ende drin ist,
## ist die ruhige Fahrt. Bis zum Strich gibt es die Münze daneben dazu.

const SIZE := Vector2(34, 36)
const SCALE := 1.25
## Oberkante, Unterkante und halbe Breiten des Bechers.
const TOP := 5.0
const BOTTOM := 34.0
const WIDE := 12.5
const SLIM := 9.5
const COFFEE := Color(0.72, 0.42, 0.2)
const DROP := 0.7

## Wie voll, 0 bis 1.
var level := 1.0
## Wo der Strich sitzt, 0 bis 1.
var mark := Balance.DRIVE_CALM
var _tilt := 0.0
var _swing := 0.0
var _drops: Array[Vector3] = []


func _init() -> void:
	custom_minimum_size = SIZE * SCALE
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_SHRINK_CENTER


## push: Beschleunigung in m/s², vorwärts ist positiv.
func tick(delta: float, full: float, push: float) -> void:
	if full < level - 0.002 and (_drops.is_empty() or _drops[-1].z > 0.12):
		_drops.append(Vector3(1.0 if push < 0.0 else -1.0, randf_range(0.6, 1.0), 0.0))
	level = full
	# Schwappt nach wie eine Feder.
	_swing += (-push * 1.1 - _tilt) * 60.0 * delta
	_swing *= exp(-5.0 * delta)
	_tilt = clampf(_tilt + _swing * delta, -7.0, 7.0)
	for i in _drops.size():
		_drops[i].z += delta
	_drops = _drops.filter(func(drop: Vector3) -> bool: return drop.z < DROP)
	queue_redraw()


func _half(y: float) -> float:
	return lerpf(WIDE, SLIM, (y - TOP) / (BOTTOM - TOP))


func _draw() -> void:
	var middle := size.x / 2.0 - 2.5 * SCALE
	# Mitte des sichtbaren Bechers, nicht der Fläche: Oben ist Platz für Tropfen.
	var shift := size.y / 2.0 - (TOP + BOTTOM) / 2.0 * SCALE
	draw_set_transform(Vector2(middle, shift), 0.0, Vector2.ONE * SCALE)
	var good := level >= mark
	var brim := lerpf(BOTTOM - 2.0, TOP + 4.0, level)
	var left := clampf(brim - _tilt, TOP + 1.0, BOTTOM - 2.0)
	var right := clampf(brim + _tilt, TOP + 1.0, BOTTOM - 2.0)
	if level > 0.02:
		draw_colored_polygon(PackedVector2Array([Vector2(-_half(left) + 1.0, left), Vector2(_half(right) - 1.0, right),
				Vector2(SLIM - 1.0, BOTTOM - 1.0), Vector2(-SLIM + 1.0, BOTTOM - 1.0)]), COFFEE)
	draw_arc(Vector2(_half(17.0) + 0.5, 17.5), 5.5, -PI / 2, PI / 2, 14, Ui.TEXT, 2.0, true)
	draw_polyline(PackedVector2Array([Vector2(-WIDE, TOP), Vector2(-SLIM, BOTTOM), Vector2(SLIM, BOTTOM), Vector2(WIDE, TOP)]), Ui.TEXT, 2.0, true)
	var line := lerpf(BOTTOM - 2.0, TOP + 4.0, mark)
	draw_line(Vector2(-_half(line) + 1.5, line), Vector2(-_half(line) + 8.0, line), Ui.MONEY if good else Ui.MUTED, 2.0, true)
	for drop in _drops:
		var along := drop.z / DROP
		draw_circle(Vector2(drop.x * (WIDE + 1.0 + 7.0 * along * drop.y), TOP - 3.0 * sin(along * PI) + 24.0 * along * along), 2.1, Color(COFFEE, 1.0 - along * 0.6))
