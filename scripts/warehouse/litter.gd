class_name Litter
extends Node3D
## Was auf dem Hallenboden liegen bleibt: Folie, Holzsplitter, Etiketten, Pappe, Umreifungsband.
## Reine Zierde ohne Kollision. Jedes Feld würfelt für sich, darum bleibt beim Ausbau und nach dem Laden alles liegen.

const FIELD := 1.5
## Höchstens so viele Teile je Feld, wenn Wear.litter 1 ist und dort viel liegen bleibt.
const MOST := 5.0
## Ab dieser Entfernung sieht man die Teile nicht mehr.
const FAR := 32.0
## Wie viel auf freier Fläche liegt, verglichen mit Ecken, Toren und Stützen. Fahrweg und Fußweg werden gekehrt.
const OPEN := 0.16
const SWEPT := 0.03
## Häufigkeit und Größe je Sorte.
const KINDS := {
	"splinter": {"share": 0.34, "size": Vector2(0.6, 1.3), "colors": [Color(0.75, 0.58, 0.36), Color(0.6, 0.45, 0.28)]},
	"film": {"share": 0.2, "size": Vector2(0.5, 1.3), "colors": [Color(0.75, 0.8, 0.84), Color(0.55, 0.6, 0.64)]},
	"label": {"share": 0.18, "size": Vector2(0.8, 1.2), "colors": [Color(0.9, 0.89, 0.85), Color(0.68, 0.66, 0.6)]},
	"card": {"share": 0.18, "size": Vector2(0.5, 1.4), "colors": [Color(0.5, 0.36, 0.21), Color(0.38, 0.27, 0.16)]},
	"strap": {"share": 0.1, "size": Vector2(0.7, 1.2), "colors": [Color(0.05, 0.05, 0.06), Color(0.08, 0.2, 0.5)]},
}

static var _meshes := {}

## Sorte -> Lagen der Teile
var places := {}


## area: Hallenboden. busy: Flächen, auf denen gepackt und verladen wird.
func _init(area: Rect2, busy: Array[Rect2]) -> void:
	name = "Litter"
	add_to_group("litter")
	if Wear.litter <= 0.0:
		return
	var colors := {}
	for kind: String in KINDS:
		places[kind] = []
		colors[kind] = []
	var rng := RandomNumberGenerator.new()
	var z := area.position.y
	while z < area.end.y - 0.1:
		var x := area.position.x
		while x < area.end.x - 0.1:
			rng.seed = hash(Vector2i(roundi(x * 10.0), roundi(z * 10.0)))
			# Alle Würfe hängen nur am Feld, nie am Nachbarn.
			var count := _amount(Vector2(x, z) + Vector2.ONE * FIELD / 2, area, busy) * MOST * Wear.litter * rng.randf_range(0.0, 2.0)
			for i in int(count + rng.randf()):
				var at := Vector2(x + rng.randf() * FIELD, z + rng.randf() * FIELD)
				var kind := _pick(rng.randf())
				var size: Vector2 = KINDS[kind].size
				var pose := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(size.x, size.y))
				var tones: Array = KINDS[kind].colors
				var tone: Color = (tones[0] as Color).lerp(tones[1], rng.randf())
				if area.grow(-0.12).has_point(at) and FloorCare.cleanness(Vector3(at.x, 0, at.y)) < 0.5:
					places[kind].append(Transform3D(pose, Vector3(at.x, 0.006, at.y)))
					colors[kind].append(tone)
			x += FIELD
		z += FIELD
	for kind: String in KINDS:
		_scatter(kind, places[kind], colors[kind])


## Wie viel an einem Ort liegen bleibt, 0 bis 1.
static func _amount(at: Vector2, area: Rect2, busy: Array[Rect2]) -> float:
	# Die Südwand wandert beim Ausbau, an ihr darf sich darum nichts ändern.
	var wall := minf(minf(at.x - area.position.x, area.end.x - at.x), at.y - area.position.y)
	var result := maxf(OPEN, 1.0 - wall / 2.2)
	for field in busy:
		if field.grow(1.2).has_point(at):
			result = maxf(result, 0.5)
	if absf(at.x) < 4.0:
		result = SWEPT
	return result


## Nimmt weg, was auf gewischtem Boden läge, etwa nach dem Laden.
func tidy() -> void:
	for node in get_children():
		var lying: Array = places[String(node.name).to_lower()]
		for i in lying.size():
			if FloorCare.cleanness(lying[i].origin) >= 0.5:
				_take(node, lying, i)


func _take(node: Node, lying: Array, i: int) -> void:
	lying[i].origin.y = -1.0
	(node as MultiMeshInstance3D).multimesh.set_instance_transform(i, lying[i])


## Die Bürsten kehren auf, was in diesem Streifen liegt.
func sweep(middle: Vector3, across: Vector3, breadth: float, length: float) -> void:
	var ahead := across.cross(Vector3.UP)
	for node in get_children():
		var kind := String(node.name).to_lower()
		var lying: Array = places[kind]
		for i in lying.size():
			var off: Vector3 = lying[i].origin - middle
			if off.length_squared() < 1.0 and absf(off.dot(across)) < breadth / 2 and absf(off.dot(ahead)) < length / 2:
				_take(node, lying, i)


static func _pick(luck: float) -> String:
	for kind: String in KINDS:
		luck -= KINDS[kind].share
		if luck <= 0.0:
			return kind
	return "splinter"


func _scatter(kind: String, places: Array, colors: Array) -> void:
	if places.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = _mesh(kind)
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
		many.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.name = kind.capitalize()
	node.multimesh = many
	node.layers = Layers.INDOOR
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


static func _mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var look := (Geo.paper(true).duplicate() if kind == "label" else StandardMaterial3D.new()) as StandardMaterial3D
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	# So klein, dass der bessere Filter nicht auffällt; er bräuchte einen eigenen Shader.
	look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 0.18 if kind == "film" else 0.35 if kind == "strap" else 0.9
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	look.distance_fade_min_distance = FAR
	look.distance_fade_max_distance = FAR * 0.7
	var geo := Geo.new()
	match kind:
		"splinter":
			for part: Array in [[Vector3(0.1, 0.006, 0.009), Vector3(0, 0, 0), 12.0], [Vector3(0.055, 0.005, 0.006), Vector3(0.05, 0, 0.05), 71.0],
					[Vector3(0.03, 0.004, 0.005), Vector3(-0.06, 0, 0.03), -34.0]]:
				geo.box(look, part[0], part[1], Vector3(0, part[2], 0))
		"label":
			Wear.sticker(geo, look, Vector2(0.12, 0.08), Vector3.ZERO, Vector3(-90, 0, 0), 0.4)
		"card":
			geo.box(look, Vector3(0.13, 0.005, 0.07), Vector3(0, 0, 0), Vector3(0, 0, 3))
			geo.box(look, Vector3(0.05, 0.005, 0.06), Vector3(0.085, 0.009, 0.004), Vector3(0, 9, 24))
		"strap":
			_strap(geo, look)
		"film":
			_film(geo, look)
	_meshes[kind] = geo.mesh()
	return _meshes[kind]


## Loses Band, das noch die Rundung der Rolle hat.
static func _strap(geo: Geo, look: Material) -> void:
	var last := Vector3.ZERO
	for i in range(1, 15):
		var angle := i * 0.36
		var next := Vector3(sin(angle) * 0.13 + i * 0.012, 0.004 + 0.02 * absf(sin(i * 0.5)), (1.0 - cos(angle)) * 0.13)
		var way := next - last
		geo.box(look, Vector3(way.length() + 0.004, 0.0015, 0.012), (last + next) / 2.0, Vector3(0, -rad_to_deg(atan2(way.z, way.x)), 0))
		last = next


## Zerknülltes Stück Stretchfolie.
static func _film(geo: Geo, look: Material) -> void:
	const SIDE := 7
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in SIDE:
		for column in SIDE:
			var spot := Vector2(column, row) / (SIDE - 1.0) - Vector2(0.5, 0.5)
			var rim := 1.0 - minf(spot.length() * 1.7, 1.0)
			spot += Vector2(rng.randf_range(-0.07, 0.07), rng.randf_range(-0.07, 0.07))
			tool.add_vertex(Vector3(spot.x * 0.24, rim * rng.randf_range(0.01, 0.06), spot.y * 0.17))
	for row in SIDE - 1:
		for column in SIDE - 1:
			var i := row * SIDE + column
			for corner: int in [i, i + 1, i + SIDE, i + 1, i + SIDE + 1, i + SIDE]:
				tool.add_index(corner)
	tool.generate_normals()
	geo.append(look, tool.commit_to_arrays(), Transform3D.IDENTITY, Basis.IDENTITY)
