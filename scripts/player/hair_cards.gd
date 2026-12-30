class_name HairCards
## Sammelt Strähnenkarten und die dunkle Grundform einer Frisur und gibt sie als eine Fläche an Geo.
## Von weitem fallen erst die oberen Karten weg, dann alle: Die Grundform hält den Umriss.

## Karten im Bild, von dicht bis zu einzelnen Härchen
enum Kind { DENSE, LOOSE, THIN, WISP }
## Ab welcher Größe eines Bildpunkts (m) die einfachere Fassung reicht.
const HALF := 0.004
const FAR := 0.012

static var _looks := {}

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _uvs := PackedVector2Array()
var _marks := PackedVector2Array()
var _colors := PackedColorArray()
var _base := PackedInt32Array()
var _cards: Array[PackedInt32Array] = []
var _dice: RandomNumberGenerator


func _init(dice: RandomNumberGenerator) -> void:
	_dice = dice


## soft: für die feinen Härchen am Ansatz, gemischt statt mit Schwellwert.
static func look(tint: Color, gray := 0.0, soft := false) -> ShaderMaterial:
	var key := [tint, gray, soft]
	if not _looks.has(key):
		var made := ShaderMaterial.new()
		made.shader = load("res://assets/shaders/hair_soft.gdshader" if soft else "res://assets/shaders/hair.gdshader")
		made.set_shader_parameter("strands", load("res://assets/textures/hair_strands.png"))
		made.set_shader_parameter("tint", Color(tint, 1.0))
		made.set_shader_parameter("gray", gray)
		_looks[key] = made
	return _looks[key]


## Eine Strähne entlang line. outs: je Punkt die Richtung vom Kopf weg. slim: so viel schmaler ist sie an der Spitze.
## Mit cut entsteht nur das Stück davor (low = false) oder dahinter: Beide Hälften passen am Schnitt genau aneinander.
## tip: bis dahin reicht das Bild. Darunter 1 wird die Kante stumpfer, wie geschnitten.
## reach: von wo bis wo auf dem Weg von der Wurzel zur Spitze: Kurze Härchen am Ansatz haben keine hellen Spitzen.
func card(line: Array[Vector3], outs: Array[Vector3], width: float, kind: Kind, roll := 0.0, slim := 0.75, cut := -1, low := false, tip := 0.995, reach := Vector2(0.0, 1.0)) -> void:
	var order := PackedInt32Array()
	var tone := _dice.randf()
	var flip := _dice.randf() < 0.5
	var from := _points.size()
	var first := cut if low else 0
	for i in range(first, line.size() if low or cut < 0 else cut + 1):
		var at := float(i) / (line.size() - 1)
		var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var side := way.cross(outs[i]).normalized().rotated(way, roll)
		var half := width * 0.5 * lerpf(1.0, slim, at)
		for k in 3:
			# Leicht gewölbt, damit die Ränder am Haar darunter anliegen
			var u := k * 0.5
			var out := (outs[i] + side * (u - 0.5) * 0.7).normalized()
			_add(line[i] + side * half * (u * 2.0 - 1.0) + outs[i] * (width * 0.09 if k == 1 else 0.0), out, way,
					Vector2((kind + (1.0 - u if flip else u) * 0.98 + 0.01) / 4.0, at * tip), Vector2(lerpf(reach.x, reach.y, at), tone), 1.0)
		if i > first:
			for k in 2:
				var corner := from + (i - first - 1) * 3 + k
				order.append_array([corner, corner + 1, corner + 4, corner, corner + 4, corner + 3])
	_cards.append(order)


## Die Grundform: benachbarte Linien gleicher Länge werden zu einer geschlossenen Fläche.
func sheet(lines: Array, outs: Array, cut := -1, low := false) -> void:
	var from := _points.size()
	var many: int = lines[0].size()
	var first := cut if low else 0
	var last := many - 1 if low or cut < 0 else cut
	for j in lines.size():
		for i in range(first, last + 1):
			var way: Vector3 = (lines[j][mini(i + 1, many - 1)] - lines[j][maxi(i - 1, 0)]).normalized()
			var at := float(i) / (many - 1)
			_add(lines[j][i], outs[j][i], way, Vector2((pingpong(j * 0.35, 1.0) * 0.8 + 0.1) / 4.0, 0.05 + at * 0.6), Vector2(at, 0.5), 0.0)
	for j in lines.size() - 1:
		var row := last - first + 1
		for i in row - 1:
			var corner := from + j * row + i
			_base.append_array([corner, corner + row, corner + row + 1, corner, corner + row + 1, corner + 1])


func finish(geo: Geo, mat: Material) -> void:
	var full := _base.duplicate()
	var half := _base.duplicate()
	for i in _cards.size():
		full.append_array(_cards[i])
		if i % 2 == 0:
			half.append_array(_cards[i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _marks
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = full
	var lods := {HALF: half}
	# Ohne Grundform bleibt von weitem eine einzige Karte übrig.
	lods[FAR] = _cards[0] if _base.is_empty() else _base
	geo.append(mat, arrays, Transform3D.IDENTITY, Basis.IDENTITY, lods)


func _add(at: Vector3, normal: Vector3, way: Vector3, uv: Vector2, mark: Vector2, card_here: float) -> void:
	_points.append(at)
	_normals.append(normal)
	_uvs.append(uv)
	_marks.append(mark)
	_colors.append(Color(way.x * 0.5 + 0.5, way.y * 0.5 + 0.5, way.z * 0.5 + 0.5, card_here))
