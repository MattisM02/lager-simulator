class_name Glyph
extends Control
## Kleine gezeichnete Zeichen: je Ausbau eines, dazu Münze, Stufe, Stern, Ziel, Serie und Schloss.
## Punkte stehen als x, y im Einheitsquadrat. Wo das Motiv darin liegt, ist gleich: Vor dem Zeichnen rückt es von selbst in die
## optische Mitte. Die liegt auf halbem Weg zwischen der Mitte des Umrisses und dem Schwerpunkt der Fläche: Nach dem Umriss allein
## säße ein Hubwagen zu weit rechts, nach dem Schwerpunkt allein ragte seine Gabel heraus.

## Zeichen einer Reihe, die sich nur in einem Teil unterscheiden, bleiben liegen, sonst springt das Gleiche an ihnen.
const STILL: Array[StringName] = [&"ebene1", &"ebene2", &"ebene3", &"ebene4", &"ebene5"]
const LINE := 0.075
## So weit darf ein Zeichen für seine Mitte über das Quadrat hinaus.
const SPILL := 0.05

## Zeichen -> Weg in die optische Mitte, im Einheitsquadrat.
static var _shifts: Dictionary[StringName, Vector2] = {}
static var _outlines: Dictionary[StringName, Rect2] = {}

var id: StringName:
	set(value):
		if value == id:
			return
		id = value
		queue_redraw()
var color := Ui.ACCENT:
	set(value):
		if value == color:
			return
		color = value
		queue_redraw()
## Zahl im Stufenabzeichen.
var text := "":
	set(value):
		if value == text:
			return
		text = value
		queue_redraw()

## Drehung gestrichelter Zeichen um ihre Mitte, für den Pfeil.
var turn := 0.0:
	set(value):
		turn = value
		queue_redraw()

var _side := 1.0
var _origin := Vector2.ZERO
var _width := 2.0
var _shift := Vector2.ZERO
## Beim Messen wird nichts gezeichnet, sondern Fläche und Umriss gesammelt.
var _measuring := false
var _mass := Vector3.ZERO
var _outline := Rect2()


## Knoten im Ausbaubaum, die ein vorhandenes Zeichen tragen.
const SAME := {&"ameise_tempo": &"antrieb", &"stapler_tempo": &"antrieb", &"bt_tempo": &"antrieb", &"rad_tempo": &"antrieb",
		&"ameise_hub": &"hydraulik", &"stapler_hub": &"hydraulik", &"bt_hub": &"hydraulik", &"sprint": &"schuhe", &"ausdauer": &"uhr",
		&"griff": &"hand", &"rutschen": &"rechts", &"ansporn": &"worte", &"ameise_antritt": &"pfeil", &"ameise_kurve": &"drehen", &"stapler_kurve": &"drehen",
		&"stapler_last": &"palette", &"bt_zug": &"palette", &"bt_bremse": &"bremse"}


func _init(what: StringName, side := 24.0, tint := Ui.ACCENT) -> void:
	id = what
	color = tint
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	_side = minf(size.x, size.y)
	_origin = (size - Vector2(_side, _side)) / 2
	_width = maxf(_side * LINE, 1.5)
	_find_middle()
	_shape()


## Was vom Quadrat mit dem Motiv gefüllt ist, 0 bis 1.
func seen() -> Rect2:
	_find_middle()
	return Rect2(_outlines[id].position + _shift, _outlines[id].size)


func _find_middle() -> void:
	if not _shifts.has(id):
		var way := _to_middle()
		_shifts[id] = Vector2.ZERO if id in STILL else way
		_outlines[id] = _outline
	_shift = _shifts[id]


func _to_middle() -> Vector2:
	_outline = Rect2()
	_shift = Vector2.ZERO
	_mass = Vector3.ZERO
	_measuring = true
	_shape()
	_measuring = false
	if _mass.z == 0.0:
		return Vector2.ZERO
	var middle := (Vector2(_mass.x, _mass.y) / _mass.z + _outline.get_center()) / 2
	var least := -_outline.position - Vector2(SPILL, SPILL)
	var most := Vector2.ONE - _outline.end + Vector2(SPILL, SPILL)
	return (Vector2(0.5, 0.5) - middle).clamp(least.min(most), least.max(most))


## Merkt sich ein Stück Fläche: seine Mitte, seine Größe und was es umschließt.
func _weigh(middle: Vector2, area: float, around: Rect2) -> void:
	_outline = around if _mass.z == 0.0 else _outline.merge(around)
	_mass += Vector3(middle.x, middle.y, 1.0) * area


func _weigh_line(line: PackedVector2Array) -> void:
	for i in line.size() - 1:
		_weigh((line[i] + line[i + 1]) / 2, line[i].distance_to(line[i + 1]) * LINE, Rect2(line[i], Vector2.ZERO).expand(line[i + 1]).grow(LINE / 2))


func _shape() -> void:
	match SAME.get(id, id):
		&"muenze":
			_dot(0.5, 0.5, 0.48, color.darkened(0.35))
			_dot(0.5, 0.5, 0.4, color)
			_write("€", 0.6, Ui.INK)
		&"sternmuenze":
			# Die Münze für die Fundkiste: ein Stern statt des Eurozeichens, damit man sie nicht mit Geld verwechselt
			_dot(0.5, 0.5, 0.48, color.darkened(0.35))
			_dot(0.5, 0.5, 0.4, color)
			if not _measuring:
				var corners := PackedVector2Array()
				for i in 10:
					corners.append(_origin + (Vector2(0.5, 0.515) + _shift + Vector2.UP.rotated(i * TAU / 10) * (0.29 if i % 2 == 0 else 0.125)) * _side)
				draw_colored_polygon(corners, Ui.INK)
		&"stufe":
			var hexagon := []
			for i in 6:
				var corner := Vector2(0.5, 0.5) + Vector2.UP.rotated(i * TAU / 6) * 0.5
				hexagon.append_array([corner.x, corner.y])
			_fill(hexagon)
			_write(text, 0.5 if text.length() < 3 else 0.38, Ui.INK)
		&"ziel":
			_ring(0.5, 0.5, 0.4)
			_ring(0.5, 0.5, 0.21)
			_dot(0.5, 0.5, 0.07, color)
		&"serie":
			_fill([0.52, 0.04, 0.7, 0.3, 0.82, 0.56, 0.72, 0.82, 0.5, 0.96, 0.28, 0.82, 0.18, 0.58, 0.3, 0.36, 0.42, 0.5])
		&"unterwegs":
			# Lkw von der Seite.
			_fill([0.02, 0.24, 0.6, 0.24, 0.6, 0.7, 0.02, 0.7])
			_fill([0.65, 0.36, 0.82, 0.36, 0.98, 0.54, 0.98, 0.7, 0.65, 0.7])
			_dot(0.22, 0.76, 0.1, color)
			_dot(0.78, 0.76, 0.1, color)
		&"schwer":
			_fill([0.24, 0.4, 0.76, 0.4, 0.94, 0.92, 0.06, 0.92])
			_ring(0.5, 0.25, 0.14)
		&"empfindlich":
			# Karton, auf den nichts darf.
			_stroke([0.14, 0.52, 0.86, 0.52, 0.86, 0.93, 0.14, 0.93], true)
			_stroke([0.34, 0.07, 0.66, 0.37])
			_stroke([0.66, 0.07, 0.34, 0.37])
		&"sperrig":
			# Breites Stück mit Maß darüber.
			_fill([0.02, 0.5, 0.98, 0.5, 0.98, 0.88, 0.02, 0.88])
			_stroke([0.1, 0.24, 0.9, 0.24])
			_stroke([0.22, 0.12, 0.08, 0.24, 0.22, 0.36])
			_stroke([0.78, 0.12, 0.92, 0.24, 0.78, 0.36])
		&"aufrecht":
			_fill([0.27, 0.08, 0.46, 0.36, 0.34, 0.36, 0.34, 0.74, 0.2, 0.74, 0.2, 0.36, 0.08, 0.36])
			_fill([0.73, 0.08, 0.92, 0.36, 0.8, 0.36, 0.8, 0.74, 0.66, 0.74, 0.66, 0.36, 0.54, 0.36])
			_stroke([0.08, 0.92, 0.92, 0.92])
		&"schloss":
			_ring(0.5, 0.46, 0.17, PI, TAU)
			_fill([0.26, 0.46, 0.74, 0.46, 0.74, 0.86, 0.26, 0.86])
		&"tropfen":
			_fill([0.5, 0.06, 0.66, 0.34, 0.78, 0.56, 0.8, 0.7, 0.72, 0.85, 0.6, 0.93, 0.5, 0.95, 0.4, 0.93, 0.28, 0.85, 0.2, 0.7, 0.22, 0.56, 0.34, 0.34])
		&"stern":
			var star := []
			for i in 10:
				var corner := Vector2(0.5, 0.52) + Vector2.UP.rotated(i * TAU / 10) * (0.5 if i % 2 == 0 else 0.21)
				star.append_array([corner.x, corner.y])
			_fill(star)
		&"haken":
			_stroke([0.2, 0.52, 0.42, 0.74, 0.8, 0.28])
		&"nichts":
			_ring(0.5, 0.5, 0.36)
			_stroke([0.25, 0.75, 0.75, 0.25])
		&"vertraege":
			_stroke([0.26, 0.1, 0.6, 0.1, 0.76, 0.26, 0.76, 0.9, 0.26, 0.9], true)
			_stroke([0.36, 0.36, 0.64, 0.36])
			_stroke([0.36, 0.5, 0.64, 0.5])
			_stroke([0.36, 0.7, 0.45, 0.79, 0.64, 0.62])
		&"schuhe":
			_stroke([0.12, 0.34, 0.34, 0.34, 0.46, 0.52, 0.74, 0.58, 0.88, 0.68, 0.88, 0.8, 0.12, 0.8], true)
			_stroke([0.12, 0.68, 0.88, 0.68])
		&"tragen":
			_ring(0.5, 0.42, 0.19, PI, TAU)
			_stroke([0.2, 0.42, 0.8, 0.42, 0.8, 0.86, 0.2, 0.86], true)
			_stroke([0.2, 0.64, 0.8, 0.64])
		&"auftraege":
			_dot(0.36, 0.34, 0.13, color)
			_ring(0.36, 0.86, 0.24, PI, TAU)
			_dot(0.72, 0.42, 0.1, color)
			_ring(0.72, 0.86, 0.17, PI, TAU)
		&"personal":
			_ring(0.5, 0.4, 0.2, PI, TAU)
			_stroke([0.22, 0.4, 0.78, 0.4])
			_ring(0.5, 0.42, 0.13, 0, PI)
			_ring(0.5, 0.94, 0.3, PI * 1.1, PI * 1.9)
		&"einkauf":
			_ring(0.3, 0.3, 0.11)
			_ring(0.7, 0.7, 0.11)
			_stroke([0.74, 0.2, 0.26, 0.8])
		&"antrieb":
			_fill([0.58, 0.06, 0.24, 0.54, 0.46, 0.54, 0.4, 0.94, 0.76, 0.44, 0.54, 0.44])
		&"schulung":
			_stroke([0.5, 0.2, 0.9, 0.4, 0.5, 0.6, 0.1, 0.4], true)
			_stroke([0.28, 0.52, 0.28, 0.72, 0.5, 0.82, 0.72, 0.72, 0.72, 0.52])
			_stroke([0.9, 0.4, 0.9, 0.66])
		&"hydraulik":
			_stroke([0.26, 0.48, 0.5, 0.24, 0.74, 0.48])
			_stroke([0.26, 0.72, 0.5, 0.48, 0.74, 0.72])
			_stroke([0.22, 0.88, 0.78, 0.88])
		&"tor":
			_stroke([0.12, 0.88, 0.12, 0.3, 0.5, 0.1, 0.88, 0.3, 0.88, 0.88])
			_stroke([0.56, 0.32, 0.38, 0.6, 0.62, 0.6, 0.44, 0.88])
		&"solar":
			_stroke([0.24, 0.42, 0.94, 0.42, 0.76, 0.88, 0.06, 0.88], true)
			_stroke([0.15, 0.65, 0.85, 0.65])
			_stroke([0.59, 0.42, 0.41, 0.88])
			_dot(0.5, 0.18, 0.1, color)
		&"fluegel":
			_stroke([0.1, 0.88, 0.1, 0.12, 0.42, 0.12, 0.42, 0.52, 0.9, 0.52, 0.9, 0.88], true)
			_stroke([0.26, 0.28, 0.26, 0.7, 0.74, 0.7])
		&"bahn":
			_stroke([0.06, 0.66, 0.94, 0.66])
			_ring(0.2, 0.8, 0.1)
			_ring(0.5, 0.8, 0.1)
			_ring(0.8, 0.8, 0.1)
			_stroke([0.32, 0.6, 0.32, 0.2, 0.7, 0.2, 0.7, 0.6], true)
			_stroke([0.32, 0.36, 0.7, 0.36])
		&"bt":
			_stroke([0.06, 0.8, 0.52, 0.8])
			_fill([0.52, 0.84, 0.52, 0.5, 0.92, 0.5, 0.92, 0.84])
			_stroke([0.66, 0.5, 0.58, 0.2, 0.76, 0.2])
			_dot(0.66, 0.86, 0.09, color)
			_dot(0.84, 0.86, 0.07, color)
		&"ruf":
			_fill([0.06, 0.56, 0.34, 0.56, 0.34, 0.8, 0.94, 0.8, 0.94, 0.9, 0.06, 0.9])
			_ring(0.34, 0.5, 0.2, -PI / 2, 0.0)
			_ring(0.34, 0.5, 0.38, -PI / 2, 0.0)
		&"stapler":
			_stroke([0.04, 0.8, 0.3, 0.8, 0.3, 0.08])
			_fill([0.38, 0.84, 0.38, 0.54, 0.94, 0.5, 0.94, 0.84])
			_stroke([0.42, 0.54, 0.48, 0.18, 0.78, 0.18, 0.84, 0.5])
			_dot(0.5, 0.86, 0.1, color)
			_dot(0.82, 0.86, 0.1, color)
		&"hoch":
			_arrow(0.0)
		&"rechts":
			_arrow(PI / 2)
		&"runter":
			_arrow(PI)
		&"links":
			_arrow(-PI / 2)
		&"senken":
			_stroke([0.2, 0.16, 0.5, 0.46, 0.8, 0.16])
			_stroke([0.2, 0.54, 0.5, 0.84, 0.8, 0.54])
		&"ebene1", &"ebene2", &"ebene3", &"ebene4", &"ebene5":
			# Regal mit fünf Böden, der gemeinte ist dick.
			_stroke([0.16, 0.04, 0.16, 0.96])
			_stroke([0.84, 0.04, 0.84, 0.96])
			for i in 5:
				var floor_at := 0.86 - i * 0.18
				if id == STILL[i]:
					_fill([0.16, floor_at - 0.075, 0.84, floor_at - 0.075, 0.84, floor_at + 0.075, 0.16, floor_at + 0.075])
				else:
					_stroke([0.16, floor_at, 0.84, floor_at])
		&"drehen", &"rechtsrum", &"linksrum":
			var way := -1.0 if id == &"linksrum" else 1.0
			var from := -PI * 0.25 if way > 0.0 else -PI * 0.75
			_ring(0.5, 0.5, 0.34, from, from + way * TAU * 0.76)
			var tip := Vector2(0.5, 0.5) + Vector2.from_angle(from) * 0.34
			var ahead := Vector2.from_angle(from - way * PI / 2) * 0.24
			var across := Vector2.from_angle(from) * 0.2
			var head := []
			for corner: Vector2 in [tip + ahead, tip - across - ahead * 0.2, tip + across - ahead * 0.2]:
				head.append_array([corner.x, corner.y])
			_fill(head)
			if id == &"drehen":
				_fill([0.38, 0.38, 0.62, 0.38, 0.62, 0.62, 0.38, 0.62])
		&"bremse":
			_ring(0.5, 0.5, 0.3)
			_fill([0.45, 0.33, 0.55, 0.33, 0.55, 0.55, 0.45, 0.55])
			_dot(0.5, 0.64, 0.055, color)
			_ring(0.5, 0.5, 0.45, -PI * 0.22, PI * 0.22)
			_ring(0.5, 0.5, 0.45, PI * 0.78, PI * 1.22)
		&"buersten":
			_stroke([0.15, 0.5, 0.85, 0.5])
			for x: float in [0.2, 0.35, 0.5, 0.65, 0.8]:
				_stroke([x, 0.5, x, 0.78])
			_stroke([0.5, 0.5, 0.5, 0.2])
		&"hupe":
			_fill([0.1, 0.4, 0.3, 0.4, 0.6, 0.18, 0.6, 0.82, 0.3, 0.6, 0.1, 0.6])
			_stroke([0.72, 0.5, 0.92, 0.5])
			_stroke([0.7, 0.32, 0.88, 0.2])
			_stroke([0.7, 0.68, 0.88, 0.8])
		&"ton":
			_fill([0.1, 0.38, 0.27, 0.38, 0.5, 0.18, 0.5, 0.82, 0.27, 0.62, 0.1, 0.62])
			_ring(0.5, 0.5, 0.18, -PI / 3, PI / 3)
			_ring(0.5, 0.5, 0.36, -PI / 3, PI / 3)
		&"hand":
			_fill([0.24, 0.5, 0.76, 0.5, 0.76, 0.72, 0.64, 0.92, 0.36, 0.92, 0.24, 0.72])
			for i in 4:
				var high: float = [0.2, 0.1, 0.12, 0.22][i]
				_stroke([0.28 + i * 0.147, high, 0.28 + i * 0.147, 0.55])
			_stroke([0.1, 0.46, 0.28, 0.68])
		&"auge":
			_stroke([0.06, 0.5, 0.2, 0.34, 0.38, 0.25, 0.62, 0.25, 0.8, 0.34, 0.94, 0.5, 0.8, 0.66, 0.62, 0.75, 0.38, 0.75, 0.2, 0.66], true)
			_dot(0.5, 0.5, 0.14, color)
		&"worte":
			_stroke([0.14, 0.26, 0.86, 0.26])
			_stroke([0.14, 0.5, 0.86, 0.5])
			_stroke([0.14, 0.74, 0.6, 0.74])
		&"pfeil":
			_stroke([0.5, 0.92, 0.5, 0.14])
			_stroke([0.2, 0.44, 0.5, 0.12, 0.8, 0.44])
		&"palette":
			_fill([0.02, 0.28, 0.98, 0.28, 0.98, 0.42, 0.02, 0.42])
			for left: float in [0.02, 0.42, 0.82]:
				_fill([left, 0.42, left + 0.16, 0.42, left + 0.16, 0.74, left, 0.74])
			_fill([0.02, 0.72, 0.98, 0.72, 0.98, 0.82, 0.02, 0.82])
		&"kiste":
			_stroke([0.1, 0.24, 0.9, 0.24, 0.82, 0.84, 0.18, 0.84], true)
			_stroke([0.36, 0.44, 0.64, 0.44])
		&"karton":
			_stroke([0.12, 0.2, 0.88, 0.2, 0.88, 0.84, 0.12, 0.84], true)
			_stroke([0.12, 0.42, 0.88, 0.42])
			_fill([0.42, 0.2, 0.58, 0.2, 0.58, 0.6, 0.42, 0.6])
		&"tonne":
			_stroke([0.12, 0.24, 0.88, 0.24])
			_stroke([0.38, 0.22, 0.38, 0.1, 0.62, 0.1, 0.62, 0.22])
			_fill([0.2, 0.34, 0.8, 0.34, 0.72, 0.94, 0.28, 0.94])
		&"wurf":
			_fill([0.06, 0.6, 0.4, 0.6, 0.4, 0.94, 0.06, 0.94])
			_stroke([0.3, 0.44, 0.42, 0.24, 0.6, 0.16, 0.76, 0.24, 0.86, 0.46])
			_stroke([0.68, 0.36, 0.87, 0.5, 0.96, 0.28])
		&"abstellen":
			_stroke([0.5, 0.06, 0.5, 0.5])
			_stroke([0.3, 0.32, 0.5, 0.52, 0.7, 0.32])
			_fill([0.06, 0.68, 0.94, 0.68, 0.94, 0.8, 0.06, 0.8])
			_fill([0.12, 0.8, 0.26, 0.8, 0.26, 0.94, 0.12, 0.94])
			_fill([0.74, 0.8, 0.88, 0.8, 0.88, 0.94, 0.74, 0.94])
		&"verladen":
			_stroke([0.06, 0.24, 0.62, 0.24, 0.62, 0.76, 0.06, 0.76], true)
			_fill([0.68, 0.4, 0.84, 0.4, 0.96, 0.58, 0.96, 0.8, 0.68, 0.8])
			_dot(0.24, 0.82, 0.1, color)
			_dot(0.8, 0.82, 0.1, color)
		&"fach":
			_stroke([0.12, 0.06, 0.12, 0.94])
			_stroke([0.88, 0.06, 0.88, 0.94])
			_stroke([0.12, 0.42, 0.88, 0.42])
			_stroke([0.12, 0.86, 0.88, 0.86])
			_fill([0.3, 0.56, 0.7, 0.56, 0.7, 0.82, 0.3, 0.82])
		&"reserve":
			# Regal, die obere Ebene voll.
			_stroke([0.12, 0.06, 0.12, 0.94])
			_stroke([0.88, 0.06, 0.88, 0.94])
			_stroke([0.12, 0.46, 0.88, 0.46])
			_stroke([0.12, 0.88, 0.88, 0.88])
			_fill([0.28, 0.1, 0.72, 0.1, 0.72, 0.41, 0.28, 0.41])
		&"greifplatz":
			# Dasselbe Regal, unten voll und mit Pfeil heraus.
			_stroke([0.06, 0.06, 0.06, 0.94])
			_stroke([0.7, 0.06, 0.7, 0.46])
			_stroke([0.06, 0.46, 0.7, 0.46])
			_stroke([0.06, 0.88, 0.5, 0.88])
			_fill([0.18, 0.56, 0.46, 0.56, 0.46, 0.82, 0.18, 0.82])
			_stroke([0.54, 0.69, 0.94, 0.69])
			_stroke([0.8, 0.54, 0.95, 0.69, 0.8, 0.84])
		&"kuehle":
			for i in 3:
				var way := Vector2.UP.rotated(i * TAU / 6) * 0.44
				_stroke([0.5 - way.x, 0.5 - way.y, 0.5 + way.x, 0.5 + way.y])
			for i in 6:
				var tip := Vector2(0.5, 0.5) + Vector2.UP.rotated(i * TAU / 6) * 0.26
				var out := Vector2.UP.rotated(i * TAU / 6 + 0.75) * 0.17
				var other := Vector2.UP.rotated(i * TAU / 6 - 0.75) * 0.17
				_stroke([tip.x + out.x, tip.y + out.y, tip.x, tip.y, tip.x + other.x, tip.y + other.y])
		&"laden":
			_fill([0.62, 0.04, 0.2, 0.56, 0.47, 0.56, 0.38, 0.96, 0.8, 0.42, 0.53, 0.42])
		&"bereit":
			# Schraffierte Fläche.
			_stroke([0.08, 0.14, 0.92, 0.14, 0.92, 0.86, 0.08, 0.86], true)
			_stroke([0.08, 0.6, 0.54, 0.14])
			_stroke([0.32, 0.86, 0.92, 0.28])
		&"tuer":
			_stroke([0.24, 0.94, 0.24, 0.08, 0.76, 0.08, 0.76, 0.94])
			_stroke([0.1, 0.94, 0.9, 0.94])
			_dot(0.63, 0.54, 0.06, color)
		&"spind":
			_stroke([0.24, 0.08, 0.76, 0.08, 0.76, 0.92, 0.24, 0.92], true)
			_stroke([0.38, 0.24, 0.62, 0.24])
			_stroke([0.38, 0.36, 0.62, 0.36])
			_stroke([0.64, 0.54, 0.64, 0.66])
		&"uhr":
			_ring(0.5, 0.5, 0.42)
			_stroke([0.5, 0.24, 0.5, 0.52, 0.68, 0.62])
		&"auto":
			_stroke([0.06, 0.7, 0.06, 0.52, 0.22, 0.48, 0.34, 0.28, 0.68, 0.28, 0.8, 0.48, 0.94, 0.54, 0.94, 0.7], true)
			_dot(0.27, 0.72, 0.1, color)
			_dot(0.74, 0.72, 0.1, color)
		&"stabil":
			_fill([0.06, 0.84, 0.94, 0.84, 0.94, 0.94, 0.06, 0.94])
			for at: Vector2 in [Vector2(0.16, 0.5), Vector2(0.53, 0.5), Vector2(0.16, 0.16), Vector2(0.53, 0.16)]:
				_fill([at.x, at.y, at.x + 0.31, at.y, at.x + 0.31, at.y + 0.28, at.x, at.y + 0.28])
		&"wackelig":
			_fill([0.06, 0.84, 0.94, 0.84, 0.94, 0.94, 0.06, 0.94])
			_fill([0.26, 0.56, 0.74, 0.56, 0.74, 0.78, 0.26, 0.78])
			_fill([0.36, 0.3, 0.84, 0.3, 0.84, 0.5, 0.36, 0.5])
			_fill([0.18, 0.04, 0.66, 0.04, 0.66, 0.24, 0.18, 0.24])
			_stroke([0.12, 0.34, 0.04, 0.44, 0.12, 0.54])
			_stroke([0.9, 0.58, 0.98, 0.67, 0.9, 0.76])
		&"kippt":
			_fill([0.04, 0.84, 0.96, 0.84, 0.96, 0.94, 0.04, 0.94])
			_fill(_tipped([0.0, 0.0, 0.42, 0.0, 0.42, -0.3, 0.0, -0.3]))
			_fill(_tipped([0.0, -0.36, 0.42, -0.36, 0.42, -0.66, 0.0, -0.66]))
			_stroke([0.86, 0.36, 0.86, 0.72])
			_stroke([0.74, 0.6, 0.86, 0.73, 0.98, 0.6])
		&"zerbrechlich":
			# Weinglas wie auf dem Karton: hoher Kelch mit Sprung, dünner Stiel.
			_fill([0.27, 0.03, 0.46, 0.03, 0.55, 0.17, 0.45, 0.26, 0.55, 0.42, 0.6, 0.41, 0.54, 0.27, 0.64, 0.17, 0.57, 0.03, 0.73, 0.03, 0.76, 0.24, 0.73, 0.4, 0.64, 0.52, 0.5, 0.57, 0.36, 0.52, 0.27, 0.4, 0.24, 0.24])
			_stroke([0.5, 0.55, 0.5, 0.92])
			_stroke([0.3, 0.94, 0.7, 0.94])
		&"obst":
			_fill([0.5, 0.36, 0.62, 0.3, 0.76, 0.32, 0.87, 0.44, 0.88, 0.6, 0.8, 0.8, 0.68, 0.93, 0.58, 0.95, 0.5, 0.92, 0.42, 0.95, 0.32, 0.93, 0.2, 0.8, 0.12, 0.6, 0.13, 0.44, 0.24, 0.32, 0.38, 0.3])
			_stroke([0.5, 0.36, 0.52, 0.2, 0.58, 0.08])
			_fill([0.58, 0.22, 0.68, 0.1, 0.84, 0.08, 0.8, 0.2, 0.7, 0.25])
		&"regalware":
			# Karton mit Klebeband
			_stroke([0.12, 0.3, 0.88, 0.3, 0.88, 0.9, 0.12, 0.9], true)
			_stroke([0.12, 0.3, 0.26, 0.1, 0.74, 0.1, 0.88, 0.3])
			_fill([0.42, 0.1, 0.58, 0.1, 0.6, 0.54, 0.4, 0.54])
		&"einlagerer":
			# Palette vor einem Regalfach
			_stroke([0.1, 0.92, 0.1, 0.1, 0.9, 0.1, 0.9, 0.92])
			_stroke([0.1, 0.5, 0.9, 0.5])
			_fill([0.3, 0.56, 0.7, 0.56, 0.7, 0.8, 0.3, 0.8])
			_stroke([0.24, 0.9, 0.76, 0.9])
		&"einkaeufer":
			_stroke([0.08, 0.2, 0.24, 0.2, 0.36, 0.64, 0.78, 0.64, 0.88, 0.32, 0.28, 0.32])
			_dot(0.42, 0.8, 0.065, color)
			_dot(0.72, 0.8, 0.065, color)
		# Besonderheiten der Aufträge, siehe Variety.QUIRKS
		&"folge":
			_fill([0.06, 0.74, 0.56, 0.74, 0.56, 0.92, 0.06, 0.92])
			_stroke([0.1, 0.44, 0.52, 0.44, 0.52, 0.62, 0.1, 0.62], true)
			_stroke([0.1, 0.12, 0.52, 0.12, 0.52, 0.3, 0.1, 0.3], true)
			_stroke([0.81, 0.92, 0.81, 0.14])
			_stroke([0.67, 0.3, 0.81, 0.12, 0.95, 0.3])
		&"ruhig":
			_stroke([0.26, 0.08, 0.74, 0.08, 0.72, 0.36, 0.62, 0.52, 0.5, 0.56, 0.38, 0.52, 0.28, 0.36], true)
			_stroke([0.5, 0.56, 0.5, 0.9])
			_stroke([0.3, 0.9, 0.7, 0.9])
		&"paar":
			_stroke([0.06, 0.3, 0.44, 0.3, 0.44, 0.7, 0.06, 0.7], true)
			_stroke([0.56, 0.3, 0.94, 0.3, 0.94, 0.7, 0.56, 0.7], true)
			_stroke([0.06, 0.84, 0.94, 0.84])
		&"fenster":
			_ring(0.5, 0.5, 0.42)
			_stroke([0.5, 0.24, 0.5, 0.5, 0.68, 0.62])


## Ecken eines Stapels, der über seine rechte untere Kante kippt.
func _tipped(flat: Array) -> Array:
	var result := []
	for i in range(0, flat.size(), 2):
		var at := Vector2(0.54, 0.8) + (Vector2(flat[i], flat[i + 1]) - Vector2(0.42, 0.0)).rotated(0.36)
		result.append_array([at.x, at.y])
	return result


func _arrow(way: float) -> void:
	for line: Array in [[Vector2(0, 0.37), Vector2(0, -0.35)], [Vector2(-0.3, -0.07), Vector2(0, -0.37), Vector2(0.3, -0.07)]]:
		var flat := []
		for at: Vector2 in line:
			var there := at.rotated(way) + Vector2(0.5, 0.5)
			flat.append_array([there.x, there.y])
		_stroke(flat)


func _points(flat: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		var at := Vector2(flat[i], flat[i + 1]) + _shift
		if _measuring:
			result.append(at)
			continue
		if turn != 0.0:
			at = (at - Vector2(0.5, 0.5)).rotated(turn) + Vector2(0.5, 0.5)
		result.append(_origin + at * _side)
	return result


func _stroke(flat: Array, closed := false) -> void:
	var line := _points(flat)
	if closed:
		line.append(line[0])
	if _measuring:
		_weigh_line(line)
		return
	draw_polyline(line, color, _width, true)


func _fill(flat: Array) -> void:
	var corners := _points(flat)
	if not _measuring:
		draw_colored_polygon(corners, color)
		# Ein feiner Rand glättet die Kanten, das tut die Fläche allein nicht.
		corners.append(corners[0])
		draw_polyline(corners, color, 0.8, true)
		return
	var triangles := Geometry2D.triangulate_polygon(corners)
	for i in range(0, triangles.size(), 3):
		var a := corners[triangles[i]]
		var b := corners[triangles[i + 1]]
		var c := corners[triangles[i + 2]]
		_weigh((a + b + c) / 3, absf((b - a).cross(c - a)) / 2, Rect2(a, Vector2.ZERO).expand(b).expand(c))


func _ring(x: float, y: float, radius: float, from := 0.0, to := TAU) -> void:
	if _measuring:
		var line := PackedVector2Array()
		for i in 29:
			line.append(Vector2(x, y) + Vector2.from_angle(lerpf(from, to, i / 28.0)) * radius)
		_weigh_line(line)
		return
	draw_arc(_origin + (Vector2(x, y) + _shift) * _side, radius * _side, from, to, 28, color, _width, true)


func _dot(x: float, y: float, radius: float, tint: Color) -> void:
	if _measuring:
		_weigh(Vector2(x, y), PI * radius * radius, Rect2(x - radius, y - radius, radius * 2, radius * 2))
		return
	draw_circle(_origin + (Vector2(x, y) + _shift) * _side, radius * _side, tint, true, -1.0, true)


func _write(what: String, height: float, tint: Color) -> void:
	if not _measuring:
		Ui.write_sign(self, what, Rect2(_origin, Vector2(_side, _side)), roundi(_side * height), tint)
