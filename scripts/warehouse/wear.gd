class_name Wear
extends RefCounted
## Gebrauchsspuren im ganzen Lager. Hier stellt man ein, wie alt und schmutzig alles aussieht;
## wo die Spuren sitzen, ergibt sich aus dem Ort und bleibt nach dem Laden gleich.

## Schrammen, abgeplatzter Lack, Dellen: 0 = neu, 1 = stark.
static var wear := 0.6
## Staub, Schmutz und Gummiabrieb: 0 = sauber, 1 = stark.
static var dirt := 0.55
## Kleinteile auf dem Boden: 0 = keine, 1 = viele.
static var litter := 0.5

const PRIMER := Color(0.62, 0.61, 0.6)
const RAW_CONCRETE := Color(0.72, 0.7, 0.66)

static var _looks := {}


## Gibt die Werte an alle Shader weiter. Dellen und Kleinteile zählen erst beim nächsten Bau.
static func apply() -> void:
	RenderingServer.global_shader_parameter_set("wear_level", wear)
	RenderingServer.global_shader_parameter_set("dirt_level", dirt)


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
	var look := {"color": color, "grain": grain, "rough": 0.85, "bare": RAW_CONCRETE, "bare_metal": 0.0, "tender": 0.8}
	look.merge(extra, true)
	return _used("concrete", look)


static func wood(color: Color, grain: float) -> ShaderMaterial:
	return _used("wood", {"color": color, "grain": grain, "rough": 0.85, "bare": Color(0.66, 0.52, 0.36), "bare_metal": 0.0, "tender": 0.5, "soil": 0.8})


static func _used(skin: String, look: Dictionary) -> ShaderMaterial:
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
	if wear > 0.0:
		for hit: Array in dents:
			geo.dent(hit[0], hit[1], hit[2] * wear)


## Nimmt allem bisher Gebauten die Schrammen: Die Punktfarbe (Grün) sagt rack_paint, wie viel Abnutzung ankommt.
static func freshen(geo: Geo) -> void:
	for part: Geo.Part in geo._surfaces.values():
		part.colors.resize(part.points.size())
		part.colors.fill(Color(1, 0, 1))


## Aufkleber, zeigt ohne Drehung nach +Z. peeled: Anteil, der sich von rechts her gelöst hat.
static func sticker(geo: Geo, mat: Material, size: Vector2, at: Vector3, turn: Vector3, peeled := 0.0) -> void:
	const STEPS := 6
	peeled *= minf(wear * 1.6, 1.0)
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
