class_name DrawBelt
extends Control
## Das Band der Fundkiste: Karten laufen unter dem Strich durch, werden langsamer, eine bleibt darunter stehen.
## Was gezogen ist, steht vorher fest. Alle anderen Karten kommen aus denselben Chancen, auch die Nachbarn.

signal stopped

const CARD := Vector2(150, 188)
const STEP := 160.0
const HIGH := 226.0
const TOP := 19.0
## So viele Karten liegen hinter der gezogenen, damit das Band nicht endet.
const BEHIND := 8
## Hell genug, dass auch eine schwarze Brille darauf zu sehen ist.
const GROUND := Color(0.25, 0.275, 0.32, 0.98)

## Was auf den Karten steht, in ihrer Reihenfolge; an der Stelle winner das Gezogene.
var ids: Array[StringName] = []
var winner := 0

var _pictures: Array[Texture2D] = []
var _at := 0.0
var _run: Tween
var _ticked := -1
var _sounds: Sounds
## 0 läuft noch, 1 steht: Die anderen Karten sind dunkel, die gezogene leuchtet.
var _shine := 0.0
var _plate := StyleBoxFlat.new()
var _sparks := CPUParticles2D.new()


func _init(sounds: Sounds) -> void:
	_sounds = sounds
	set_anchors_preset(PRESET_TOP_WIDE)
	custom_minimum_size.y = HIGH
	offset_bottom = HIGH
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	_plate.set_corner_radius_all(8)
	_plate.anti_aliasing_size = 0.8
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.explosiveness = 0.9
	_sparks.lifetime = 1.4
	_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_sparks.emission_rect_extents = CARD * 0.5
	_sparks.spread = 180.0
	_sparks.initial_velocity_min = 25.0
	_sparks.initial_velocity_max = 110.0
	_sparks.gravity = Vector2(0, 60)
	_sparks.scale_amount_min = 1.5
	_sparks.scale_amount_max = 4.0
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	_sparks.color_ramp = fade
	add_child(_sparks)


## Die Karten für einen Lauf. won: was herauskommt, could: was vor dem Zug noch fehlte.
static func mix(won: StringName, chances: Array[float], could: Array[StringName], place: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for i in place + 1 + BEHIND:
		if i == place:
			result.append(won)
			continue
		var tier := _roll(chances)
		var like := could.filter(func(id: StringName) -> bool: return Wearables.LIST[id].tier == tier)
		result.append(won if like.is_empty() else like.pick_random())
	return result


## at_once: ohne Lauf, die Karte liegt gleich unter dem Strich.
func run(won: StringName, chances: Array[float], could: Array[StringName], at_once := false) -> void:
	winner = Balance.DRAW_CARDS
	ids = mix(won, chances, could, winner)
	_pictures.clear()
	for id in ids:
		_pictures.append(PartPicture.of(id))
	_ticked = -1
	_run = create_tween()
	if at_once:
		_ticked = winner
		_move(winner)
		_run.tween_interval(Balance.DRAW_SHORT)
	else:
		# Irgendwo auf der Karte, nicht immer genau in der Mitte.
		var goal := winner + randf_range(-0.36, 0.36)
		_run.tween_method(func(part: float) -> void: _move(goal * way(part)), 0.0, 1.0, Balance.DRAW_TIME)
		_run.tween_interval(0.35)
	_run.tween_callback(_stop)


## Zurückgelegter Weg nach diesem Teil der Zeit: schnell los, zuletzt fast kriechend.
static func way(part: float) -> float:
	return 1.0 - pow(1.0 - part, Balance.DRAW_BRAKE)


func is_running() -> bool:
	return _run != null and _run.is_running()


func skip() -> void:
	if is_running():
		_run.kill()
		_ticked = winner
		_move(winner)
		_stop()


## Welches Teil gerade unter dem Strich liegt.
func under_line() -> StringName:
	return ids[clampi(roundi(_at), 0, ids.size() - 1)]


func _stop() -> void:
	var tier: int = Wearables.LIST[ids[winner]].tier
	_sparks.position = Vector2(size.x / 2.0 + (winner - _at) * STEP, TOP + CARD.y / 2.0)
	_sparks.amount = 14 + 16 * tier
	_sparks.color = (Wearables.TIERS[tier].color as Color).lightened(0.25)
	_sparks.restart()
	create_tween().tween_method(func(to: float) -> void:
		_shine = to
		queue_redraw(), 0.0, 1.0, 0.3)
	stopped.emit()


static func _roll(chances: Array[float]) -> int:
	var at := randf()
	for i in chances.size():
		at -= chances[i]
		if at < 0.0:
			return i
	return 0


func _move(to: float) -> void:
	_at = to
	if roundi(_at) != _ticked:
		_ticked = roundi(_at)
		_sounds.play(&"tick")
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, size.x, HIGH), Color(0.03, 0.04, 0.055, 0.8))
	var middle := size.x / 2.0
	for i in ids.size():
		var x := middle + (i - _at) * STEP
		if absf(x - middle) < middle + CARD.x:
			_card(i, Rect2(Vector2(x - CARD.x / 2.0, TOP), CARD))
	# Zu den Rändern hin dunkler
	var wide := minf(size.x * 0.22, 320.0)
	var dark := Color(0.02, 0.025, 0.035, 0.92)
	_slope(Rect2(0, 0, wide, HIGH), dark, Color(dark, 0.0), false)
	_slope(Rect2(size.x - wide, 0, wide, HIGH), Color(dark, 0.0), dark, false)
	# Der Strich, unter dem es zählt
	var line := Color(Ui.ACCENT, 1.0 - 0.75 * _shine)
	draw_rect(Rect2(middle - 1.5, 6, 3, HIGH - 12), line)
	for way_up: float in [0.0, 1.0]:
		var y := HIGH * way_up
		var tip := 14.0 if way_up == 0.0 else -14.0
		draw_colored_polygon(PackedVector2Array([Vector2(middle - 10, y), Vector2(middle + 10, y), Vector2(middle, y + tip)]), Color(Ui.ACCENT, 1.0))


func _card(i: int, box: Rect2) -> void:
	var tier: int = Wearables.LIST[ids[i]].tier
	var tint: Color = Wearables.TIERS[tier].color
	var won := i == winner and _shine > 0.0
	_plate.set_border_width_all(0)
	_plate.shadow_size = 0
	if won:
		_plate.shadow_size = int(26.0 * _shine)
		_plate.shadow_color = Color(tint, 0.5 * _shine)
	_plate.bg_color = GROUND
	draw_style_box(_plate, box)
	_plate.shadow_size = 0
	var inner := box.grow_individual(-2, 0, -2, -3)
	# Gold bleibt verdeckt, bis es wirklich liegt.
	var hidden := tier == Wearables.TIERS.size() - 1 and not won
	var high := box.size.y * (0.92 if tier == Wearables.TIERS.size() - 1 else 0.6)
	_slope(Rect2(inner.position + Vector2(0, inner.size.y - high), Vector2(inner.size.x, high)), Color(tint, 0.0), Color(tint, 0.62), true)
	draw_rect(Rect2(inner.position + Vector2(0, inner.size.y - 5), Vector2(inner.size.x, 5)), tint)
	if hidden:
		_star(box.position + Vector2(CARD.x / 2.0, 78), 42.0, Color(tint.lightened(0.25), 1.0))
	elif _pictures[i]:
		draw_texture_rect(_pictures[i], Rect2(box.position + Vector2(15, 14), Vector2(120, 120)), false)
	TierMark.strokes(self, Rect2(box.position + Vector2(0, 150), Vector2(CARD.x, 15)), tier, Color.WHITE, 5.0, 10.0)
	if won:
		_plate.draw_center = false
		_plate.set_border_width_all(3)
		_plate.border_color = Color(tint, _shine)
		draw_style_box(_plate, box)
		_plate.draw_center = true
	elif _shine > 0.0:
		_plate.bg_color = Color(0.03, 0.035, 0.05, 0.74 * _shine)
		draw_style_box(_plate, box)


## Verlauf von from nach to, nach unten oder nach rechts.
func _slope(box: Rect2, from: Color, to: Color, down: bool) -> void:
	draw_polygon(PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]),
			PackedColorArray([from, from, to, to] if down else [from, to, to, from]))


func _star(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.UP.rotated(i * TAU / 10.0) * radius * (1.0 if i % 2 == 0 else 0.45))
	draw_colored_polygon(points, color)
