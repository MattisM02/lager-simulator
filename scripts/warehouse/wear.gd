class_name Wear
extends RefCounted
## Gebrauchsspuren im ganzen Lager. Hier stellt man ein, wie alt und schmutzig alles aussieht;
## wo die Spuren sitzen, ergibt sich aus dem Ort und bleibt nach dem Laden gleich.

## Jedes Ding ist entweder leicht oder mittel abgenutzt, gewürfelt nach seinem Ort. Durchgehende Flächen wie
## Boden und Wände wechseln weich von Abschnitt zu Abschnitt. 0 = neu, 1 = stark.
## Schrammen, abgeplatzter Lack, Dellen
static var LIGHT := 0.05
static var MEDIUM := 0.6
## So viele Dinge sind mittel, der Rest leicht.
static var MEDIUM_SHARE := 1.0 / 3.0
## Staub, Schmutz und Gummiabrieb in denselben zwei Stufen
static var DIRT_LIGHT := 0.12
static var DIRT_MEDIUM := 0.45
## Kleinteile auf dem Boden: 0 = keine, 1 = viele.
static var litter := 0.25

const PRIMER := Color(0.62, 0.61, 0.6)
const RAW_CONCRETE := Color(0.72, 0.7, 0.66)

static var _looks := {}
## Was gerade gebaut wird: 0 leicht, 1 mittel, -1 je nach Ort (siehe used.gdshader).
static var _level := -1.0


## Gibt die Werte an alle Shader weiter. Dellen und Kleinteile zählen erst beim nächsten Bau.
static func apply() -> void:
	RenderingServer.global_shader_parameter_set("wear_stages", Vector2(LIGHT, MEDIUM))
	RenderingServer.global_shader_parameter_set("dirt_stages", Vector2(DIRT_LIGHT, DIRT_MEDIUM))
	RenderingServer.global_shader_parameter_set("medium_share", MEDIUM_SHARE)


## Ob das Ding an diesem Ort mittel abgenutzt ist. salt unterscheidet Arten von Dingen.
static func is_medium(at: Vector2, salt := 0) -> bool:
	return chance(at, 100 + salt) < MEDIUM_SHARE


## Baut etwas, das sich bewegt und seine Stufe mitnimmt.
static func build(medium: bool, make: Callable) -> void:
	_level = 1.0 if medium else 0.0
	make.call()
	_level = -1.0


static func _strength() -> float:
	return LIGHT if _level == 0.0 else MEDIUM


## Maschinenlack. extra: weitere Werte für used.gdshader, etwa reach oder rubbed.
static func lacquer(color: Color, metallic := 0.0, extra := {}) -> ShaderMaterial:
	var look := {"color": color, "metal": metallic, "rough": 0.6, "coat": 0.45, "bare": PRIMER}
	look.merge(extra, true)
	return _used("paint", look)


## Kunststoff und Gummi: Schrammen sind nur heller, darunter liegt kein Metall.
static func plastic(color: Color, rough := 0.6, extra := {}) -> ShaderMaterial:
	var look := {"color": color * 1.2, "rough": rough, "bare": color.lerp(Color(0.6, 0.6, 0.6), 0.35), "bare_metal": 0.0, "tender": 0.6}
	look.merge(extra, true)
	return _used("paint", look)


## Gestrichener Beton, an dem die Kanten abgeschlagen sind.
static func concrete(color: Color, grain: float, extra := {}) -> ShaderMaterial:
	var look := {"color": color, "grain": grain, "rough": 0.85, "bare": RAW_CONCRETE, "bare_metal": 0.0, "relief": 1.5, "tender": 0.8}
	look.merge(extra, true)
	return _used("concrete", look)


static func wood(color: Color, grain: float) -> ShaderMaterial:
	return _used("wood", {"color": color, "grain": grain, "rough": 0.85, "bare": Color(0.66, 0.52, 0.36), "bare_metal": 0.0, "tender": 0.5, "soil": 0.8, "relief": 2.5, "level": -2.0})


static func _used(skin: String, look: Dictionary) -> ShaderMaterial:
	if not look.has("level"):
		look.level = _level
	var key := [skin, look]
	if not _looks.has(key):
		var result := ShaderMaterial.new()
		result.shader = load("res://assets/shaders/used.gdshader")
		result.set_shader_parameter("skin", load("res://assets/textures/%s_diff.jpg" % skin))
		result.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
		for part: String in look:
			result.set_shader_parameter(part, look[part])
		_looks[key] = result
	return _looks[key]


## Fester Zufallswert von 0 bis 1 für einen Ort.
static func chance(at: Vector2, salt := 0) -> float:
	return float(posmod(hash([roundi(at.x * 4.0), roundi(at.y * 4.0), salt]), 1000)) / 999.0


## Dellen: [Ort, Umkreis, Stoß]. Muss nach allen Körpern kommen.
static func dent(geo: Geo, dents: Array) -> void:
	if _strength() > 0.0:
		for hit: Array in dents:
			geo.dent(hit[0], hit[1], hit[2] * _strength())


## Stufe für alles bisher Gebaute mit rack_paint: 0 fabrikneu, 0.5 leicht, 1 mittel. Muss nach den Dellen kommen.
static func grade(geo: Geo, value: float) -> void:
	for part: Geo.Part in geo._surfaces.values():
		if part.colors.is_empty():
			part.colors.resize(part.points.size())
			part.colors.fill(Color.WHITE)
		for i in part.colors.size():
			part.colors[i].g = value


## Aufkleber, zeigt ohne Drehung nach +Z. peeled: Anteil, der sich von rechts her gelöst hat.
static func sticker(geo: Geo, mat: Material, size: Vector2, at: Vector3, turn: Vector3, peeled := 0.0) -> void:
	const STEPS := 6
	peeled *= minf(_strength() * 1.6, 1.0)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var x := -0.5 * size.x
	var z := 0.0
	for i in STEPS + 1:
		var part := float(i) / STEPS
		# Der lose Teil rollt sich auf.
		var angle := maxf(part - (1.0 - peeled), 0.0) * 3.4
		if i > 0:
			x += cos(angle) * size.x / STEPS
			z += sin(angle) * size.x / STEPS
		for y: float in [-0.5, 0.5]:
			points.append(Vector3(x, y * size.y, z))
			normals.append(Vector3(-sin(angle), 0, cos(angle)))
			uvs.append(Vector2(part, 0.5 - y))
		if i > 0:
			var from := (i - 1) * 2
			indices.append_array([from, from + 1, from + 2, from + 1, from + 3, from + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var basis := Basis.from_euler(turn * PI / 180.0)
	geo.append(mat, arrays, Transform3D(basis, at), basis)
