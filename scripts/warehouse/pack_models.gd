class_name PackModels
extends RefCounted
## Baut die Handelsverpackungen aus Packs: wenige Bauformen, ein Shader, je Ware ein Bild mit ihren Aufdrucken und Ansichten.
## Eintrag „look“ einer Ware, danach tools/pack_prints.gd laufen lassen:
##   form   karton, regalkarton (vorn ausgeschnitten), tablett, folie, sechser (bedruckte Folie um Runde),
##          weinkarton, kasten, sack, lose (ohne Umkarton, jedes Stück ein Körper)
##   item   was darin steckt: dose, glas, flasche, rolle, block, beutel, flakon, eier, becher, kanister,
##          eimer, fass, kanne, kaktus, zwerg, styropor, kiste, giesskanne (mit form lose: ohne Umkarton)
##   grid   Stück nebeneinander, übereinander, hintereinander
##   board  Farbe von Pappe oder Kasten; paper, accent Farben des Aufdrucks; tint Inhalt; cap Deckel
##   low    Höhe des Ausschnitts bzw. des Randes als Anteil der Höhe
##   motif  Bild auf dem Aufdruck, siehe tools/pack_motifs.gd
##   brand, note  erfundene Marke und Inhalt; layout Aufteilung des Kartondrucks, siehe tools/pack_sheet.gd

const KRAFT := Color(0.74, 0.56, 0.37)
const WHITE := Color(0.93, 0.93, 0.91)
## Stoffe, stehen in der Deckkraft der Punktfarbe (siehe pack.gdshader).
const BOARD := 1.0
const PAPER := 0.8
const FILM := 0.6
const GLASS := 0.4
const METAL := 0.2

## Aussehen für Packungen ohne Eintrag.
const PLAIN := {"form": "karton", "board": KRAFT, "accent": Color(0.2, 0.2, 0.2), "motif": "", "brand": "", "note": ""}

## Das Bild einer Ware: ihr voller Umkarton von vorn, von der Seite und von oben. Geladen wird es erst, wenn ihr erstes Netz entsteht.
## Es liegt fertig für die Grafikkarte da (S3TC mit Verkleinerungen), nur noch gepackt: kein Import, halb so groß im Export.
const PRINT := "res://assets/goods/%s.res"
const SHEET := Vector2(512, 512)
## Beim Malen ist das Bild doppelt so breit. Rechts steht, was nur dafür gebraucht wird: Vorderseite und Schmalseite der
## einzelnen Packung, Etikett und Oberseite des einzelnen Produkts. Daraus entstehen die Fotos der Umkartons.
const DRAFT := Vector2(1024, 512)
const REGIONS := {
	"vorn": Rect2(0, 0, 512, 256),
	"seite": Rect2(0, 256, 256, 256),
	"oben": Rect2(256, 256, 256, 256),
	"front": Rect2(512, 0, 512, 288),
	"side": Rect2(512, 288, 200, 224),
	"label": Rect2(712, 288, 216, 224),
	"top": Rect2(928, 288, 96, 224),
}
## Ohne Aufdruck: Der Shader nimmt dort nur die Punktfarbe.
const BLANK := Vector2(-1, -1)
## Rand, den die Grobstufen der Textur nicht zeigen sollen.
const INSET := 3.0
## Rundung an den Kanten von Pappe
const SOFT := 0.004
const TAPE := Color(0.7, 0.58, 0.38)

## Schadensstufen nach einem Sturz oder Wurf.
enum Damage { WHOLE, DENTED, TORN, BURST }
## Wie ein Stoff nachgibt: dent = Tiefe der Beule, fold = Knicke, sag = wie weit er geplatzt zusammensackt,
## gap = Breite des Risses, fill = was darin zu sehen ist (0 dunkles Inneres, 1 heller Inhalt wie Streu).
const GIVE := {
	"karton": {"dent": 1.0, "fold": 1.0, "sag": 0.2, "gap": 1.0, "fill": 0.0},
	"regalkarton": {"dent": 0.9, "fold": 1.0, "sag": 0.18, "gap": 1.0, "fill": 0.0},
	"tablett": {"dent": 0.8, "fold": 0.6, "sag": 0.14, "gap": 0.9, "fill": 0.0},
	"weinkarton": {"dent": 0.8, "fold": 1.0, "sag": 0.16, "gap": 1.1, "fill": 0.0},
	"folie": {"dent": 0.9, "fold": 0.2, "sag": 0.16, "gap": 0.8, "fill": 0.3},
	"sechser": {"dent": 1.0, "fold": 0.2, "sag": 0.16, "gap": 0.8, "fill": 0.3},
	"kasten": {"dent": 0.45, "fold": 0.0, "sag": 0.06, "gap": 0.14, "fill": 0.0},
	"sack": {"dent": 1.0, "fold": 0.0, "sag": 0.3, "gap": 1.3, "fill": 1.0},
}

static var _meshes := {}
## Ware -> Material
static var _materials := {}
## Bilder, die gerade erst entstehen, für tools/pack_prints.gd: Ware -> Texture2D.
static var painting := {}

## Breite und Höhe je Bereich in Metern, damit der Aufdruck unverzerrt gemalt werden kann.
var panels := {}
var _geo := Geo.new()
var _look: Dictionary
var _good := &""
var _printed := false
var _crushed := false
var _stage := Damage.WHOLE
## Streckt lose Ware auf ihr Feld
var _stretch := Transform3D.IDENTITY


static func mesh(id: StringName, size: Vector3, crushed := false) -> ArrayMesh:
	var key := [id, size, crushed]
	if not _meshes.has(key):
		_meshes[key] = PackModels.new().build(id, size, crushed)
	return _meshes[key]


## Nach einem Sturz: derselbe Körper mit Schaden, siehe Damage. Jede Stufe wird nur einmal gebaut, das Material ist dasselbe.
static func damaged(id: StringName, size: Vector3, stage: Damage) -> ArrayMesh:
	if stage == Damage.WHOLE:
		return mesh(id, size)
	var key := [id, size, "s%d" % stage]
	if not _meshes.has(key):
		_meshes[key] = break_up(id, size, stage).call()
	return _meshes[key]


static func knows(id: StringName, size: Vector3, stage: Damage) -> bool:
	return _meshes.has([id, size, "s%d" % stage])


static func keep(id: StringName, size: Vector3, stage: Damage, made: ArrayMesh) -> void:
	_meshes[[id, size, "s%d" % stage]] = made


## Die Arbeit am beschädigten Modell. Sie geht vom fertigen heilen aus, greift auf nichts Gemeinsames zu und darf
## deshalb auch in einem anderen Faden laufen: Sie dauert bis zu 50 ms.
static func break_up(id: StringName, size: Vector3, stage: Damage) -> Callable:
	var models := PackModels.new()
	models._stage = stage
	models._pick(id)
	var part := models._part()
	# Ganz kopieren: Sonst verbeult es die gemerkten Punkte des heilen Modells mit.
	var whole: Array = (Geo.parts(mesh(id, size))[0] as Array).duplicate(true)
	part.points = whole[Mesh.ARRAY_VERTEX]
	part.normals = whole[Mesh.ARRAY_NORMAL]
	part.uvs = whole[Mesh.ARRAY_TEX_UV]
	if whole[Mesh.ARRAY_COLOR] != null:
		part.colors = whole[Mesh.ARRAY_COLOR]
	if whole[Mesh.ARRAY_TEX_UV2] != null:
		part.marks = whole[Mesh.ARRAY_TEX_UV2]
	part.indices = whole[Mesh.ARRAY_INDEX]
	return func() -> ArrayMesh:
		models._break(size)
		return models._geo.mesh_with_lods()


static func look_of(good: StringName) -> Dictionary:
	return Packs.CATALOG[good].look if Packs.CATALOG.has(good) else PLAIN


static func good_of(id: StringName) -> StringName:
	return StringName(String(id).get_slice(CASE, 0))


static func has_print(good: StringName) -> bool:
	return painting.has(good) or ResourceLoader.exists(PRINT % good)


## Alle Netze einer Ware teilen sich dieses Material; id darf auch ihr Umkarton sein.
static func material(id := &"") -> ShaderMaterial:
	var good := good_of(id)
	if not _materials.has(good):
		var result := ShaderMaterial.new()
		result.shader = load("res://assets/shaders/pack.gdshader")
		result.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
		var look := look_of(good)
		# Lose Ware ist kein Karton: Ohne eigene Angabe zeigt ein Riss ihre dunklere Farbe.
		if look.has("inside") or look.form == "lose":
			result.set_shader_parameter("inside", look.get("inside", look.tint * 0.65))
		if has_print(good):
			result.set_shader_parameter("prints", painting[good] if painting.has(good) else _picture(good))
		_materials[good] = result
	return _materials[good]


## Was ask() schon im Hintergrund holt.
static var _asked := {}


## Holt das Bild einer Ware im Hintergrund von der Platte.
static func ask(good: StringName) -> void:
	if not _asked.has(good) and not _materials.has(good) and has_print(good):
		_asked[good] = true
		ResourceLoader.load_threaded_request(PRINT % good)


## Ist alles da, was material() braucht, ohne zu warten?
static func is_here(good: StringName) -> bool:
	return not _asked.has(good) or ResourceLoader.load_threaded_get_status(PRINT % good) != ResourceLoader.THREAD_LOAD_IN_PROGRESS


static func _picture(good: StringName) -> Texture2D:
	var path := PRINT % good
	var image: Image = ResourceLoader.load_threaded_get(path) if _asked.erase(good) else load(path)
	return ImageTexture.create_from_image(image)


## Waren, deren Bild gerade im Speicher liegt.
static func loaded() -> Array:
	return _materials.keys()


## Ändert sich das, muss tools/pack_prints.gd das Bild dieser Ware neu malen. EDITION: die Malweise selbst.
const EDITION := 3
static func print_key(good: StringName) -> String:
	var pack: Dictionary = Packs.CATALOG[good]
	return var_to_str([EDITION, pack.title, pack.size, pack.look, pack.get("spill"), Packs.case_of(good), Stack.cells(good)]).md5_text().left(12)


func build(id: StringName, size: Vector3, crushed := false) -> ArrayMesh:
	_pick(id)
	_crushed = crushed
	match _look.form:
		"karton": _carton(size)
		"regalkarton": _open_box(size, 1.0)
		"tablett": _open_box(size, _look.low)
		"folie": _items(size, Vector3.ZERO, FILM)
		"sechser": _wrapped(size)
		"weinkarton": _wine_box(size)
		"kasten": _bottle_crate(size)
		"sack": _sack(size)
		"lose": _items(size, Vector3.ZERO, PAPER)
		"umkarton": _case(size, BOARD, SOFT)
		"umtray": _case(size, FILM, SOFT * 1.5)
		"umfolie": _case(size, FILM, SOFT * 3.0)
		"umkasten": _case(size, PAPER, SOFT * 1.5)
		"umsack": _case(size, FILM, 0.045)
		"umlose":
			if _look.plain:
				_case(size, PAPER, 0.0)
			else:
				_loose(size)
	_fit(size)
	if crushed:
		_geo.bend(_crush.bind(size))
	return _geo.mesh_with_lods()


## Die Kennung eines Umkartons: Die Ware mit CASE dahinter ist die geschlossene Umverpackung, mit CASE_FAR ihr Kasten für die Ferne.
const CASE := "#"
const CASE_FAR := "#~"


func _pick(id: StringName) -> void:
	_good = good_of(id)
	_look = look_of(_good)
	_printed = has_print(_good)
	if String(id).contains(CASE):
		_look = _look.duplicate()
		_look.merge({"form": "um" + String(Packs.case_of(_good).hull), "plain": id.ends_with(CASE_FAR)}, true)


## Geschlossene Umverpackung: ein Kasten mit drei Bildern. Was darauf zu sehen ist, malt tools/pack_prints.gd: bei Kartons den
## Druck, bei Trays, Folienpacks, Kästen und Säcken die Ware selbst. Ohne Bild bleibt er einfarbig.
func _case(size: Vector3, stuff: float, soft: float) -> void:
	var color: Color = _look.get("board", _look.get("paper", KRAFT))
	if _look.form in ["umfolie", "umsack"]:
		color = _look.get("paper", color)
	_body(size, Vector3(0, size.y / 2, 0), {"v": "vorn", "h": "vorn", "l": "seite", "r": "seite", "o": "oben"}, color, stuff, 0.0 if _look.plain else soft, "", 5 if _crushed else 0)


## Ware ohne Umkarton: Eimer, Fässer, Kannen stehen so da, wie sie sind. Die drei Fotos liegen von vorn, von der Seite und von oben
## auf den echten Körpern, deshalb brauchen sie kein eigenes Bild.
func _loose(size: Vector3) -> void:
	var pack: Vector3 = Packs.CATALOG[_good].size
	_look.grid = Vector3i((size / pack).round())
	var part := _part()
	_item(pack, Vector3.ZERO, "", 0.0, PAPER)
	var box := AABB(part.points[0], Vector3.ZERO)
	for point in part.points:
		box = box.expand(point)
	# In der Steige bleibt Platz für Boden und Rand, sonst flimmert beides ineinander.
	var gap := Vector3(0.014, 0.007, 0.014) if _look.item in POINTED else Vector3.ZERO
	var room := pack - gap
	var scale := room / box.size
	_stretch = Transform3D(Basis.from_scale(scale), Vector3(-room.x / 2, gap.y, -room.z / 2) - box.position * scale)
	part.points.clear()
	part.normals.clear()
	part.uvs.clear()
	part.colors.clear()
	part.indices.clear()
	_items(size, Vector3.ZERO, PAPER)
	if not _shows("vorn"):
		return
	var points := part.points.duplicate()
	var normals := part.normals.duplicate()
	var colors := part.colors.duplicate()
	var order := part.indices.duplicate()
	part.points.clear()
	part.normals.clear()
	part.uvs.clear()
	part.colors.clear()
	part.indices.clear()
	# Ecke im selben Foto -> neue Nummer. Gemeinsame Ecken bleiben es, sonst verzieht sich die vereinfachte Fassung.
	var known := {}
	for i in range(0, order.size(), 3):
		# Jedes Dreieck gehört ganz zu einem Foto, sonst zöge es Streifen quer durch das Bild.
		var out := normals[order[i]] + normals[order[i + 1]] + normals[order[i + 2]]
		for k in 3:
			var at := points[order[i + k]]
			var region := "oben" if out.y > maxf(absf(out.x), absf(out.z)) else "seite" if absf(out.x) > absf(out.z) else "vorn"
			var key := [order[i + k], region, signf(out.x) if region == "seite" else signf(out.z)]
			if known.has(key):
				part.indices.append(known[key])
				continue
			var spot := Vector2(0.5 + at.x / size.x, 1.0 - at.y / size.y)
			if region == "oben":
				spot.y = 0.5 + at.z / size.z
			elif region == "seite":
				spot.x = 0.5 - signf(out.x) * at.z / size.z
			elif out.z < 0.0:
				spot.x = 0.5 - at.x / size.x
			known[key] = part.points.size()
			part.indices.append(part.points.size())
			_point(at, normals[order[i + k]], _uv(region, spot), Color(1, 1, 1, colors[order[i + k]].a))
	if _look.item in POINTED:
		for layer: int in _look.grid.y:
			_steige(size, layer * pack.y, pack.y)


## Was oben spitz ist, trägt nichts: Jede Lage steht in einer Pappsteige, deren Eckpfosten die nächste halten.
const POINTED: Array[String] = ["kaktus", "zwerg", "giesskanne", "torte", "kuerbis", "strauss", "haus", "hase", "baguette", "kratzbaum", "badeente", "poempel", "tanne", "teekanne", "globus", "gugelhupf", "knochen", "waffel"]
func _steige(size: Vector3, low: float, high: float) -> void:
	var board := Color(0.62, 0.46, 0.3)
	var rim := minf(high * 0.16, 0.04)
	for side: float in [-1.0, 1.0]:
		_body(Vector3(size.x, rim, 0.006), Vector3(0, low + rim / 2, side * (size.z / 2 - 0.003)), {}, board, BOARD, 0.0)
		_body(Vector3(0.006, rim, size.z), Vector3(side * (size.x / 2 - 0.003), low + rim / 2, 0), {}, board, BOARD, 0.0)
		for deep: float in [-1.0, 1.0]:
			_body(Vector3(0.022, high, 0.022), Vector3(side * (size.x / 2 - 0.011), low + high / 2, deep * (size.z / 2 - 0.011)), {}, board * 0.92, BOARD, 0.0)
	_body(Vector3(size.x - 0.012, 0.006, size.z - 0.012), Vector3(0, low + 0.003, 0), {}, board, BOARD, 0.0)


## Schaden an der vorderen oberen Ecke, je nach Stoff: Pappe knickt und reißt faserig auf, Folie dehnt sich weiter
## und reißt an der Kante entlang, ein Sack sackt zusammen und wird am Bauch aufgeschlitzt.
func _break(size: Vector3) -> void:
	var part := _part()
	var soft: Dictionary = GIVE.get(_look.form.trim_prefix("um"), GIVE.karton)
	var least := minf(size.x, minf(size.y, size.z))
	var side := 1.0 if _good.hash() % 2 == 0 else -1.0
	var corner := Vector3(side * size.x / 2, size.y, size.z / 2)
	if _look.form in ["lose", "umlose"]:
		# An der Ecke ist oft nur Luft, etwa neben einer Zipfelmütze: Es trifft die nächste Stelle am Körper.
		var near := part.points[0]
		for at in part.points:
			if at.distance_squared_to(corner) < near.distance_squared_to(corner):
				near = at
		corner = near
	var radius: float = least * [0.0, 0.75, 0.95, 1.1][_stage]
	var push: Vector3 = Vector3(-side * 0.55, -0.75, -0.6) * least * float(soft.dent) * [0.0, 0.3, 0.42, 0.5][_stage]
	var zone := AABB(corner - Vector3.ONE * radius, Vector3.ONE * radius * 2.0)
	Geo._split(part, maxf(radius / 5.5, 0.022), zone)
	if _stage == Damage.BURST:
		_geo.bend(_burst.bind(size, float(soft.sag)))
	# Der Riss läuft von der Ecke die Kante hinunter und quer über die Vorderseite.
	var from := corner
	var to := Vector3(corner.x, size.y * 0.35, corner.z)
	var over := Vector3(corner.x - side * size.x * (0.55 if _stage == Damage.TORN else 0.82), size.y * 0.92, corner.z)
	var sack: bool = _look.form in ["sack", "umsack"]
	if sack:
		Geo._split(part, 0.045, AABB(Vector3(-size.x * 0.25, size.y * 0.5, -size.z * 0.3), Vector3(size.x * 0.65, size.y, size.z * 0.6)))
		from = Vector3(side * size.x * 0.3, size.y, size.z * 0.12)
		to = Vector3(-side * size.x * 0.1, size.y, -size.z * 0.1)
		over = from
	var width := least * float(soft.gap) * (0.16 if _stage == Damage.TORN else 0.3)
	part.marks.resize(part.points.size())
	var rest := part.points.duplicate()
	for i in part.points.size():
		var at := rest[i]
		var give := pow(maxf(1.0 - at.distance_squared_to(corner) / (radius * radius), 0.0), 1.5)
		# Kein glatter Trichter: Pappe faltet sich in Stufen.
		give *= 1.0 + 0.22 * sin(at.x * 90.0 + at.y * 60.0) * float(soft.fold)
		part.points[i] = at + push * give
		# Flache Ware wird nicht unter ihren Boden gedrückt.
		part.points[i].y = maxf(part.points[i].y, minf(at.y, 0.0))
		if give > 0.0:
			part.normals[i] = (part.normals[i] + push.normalized() * give * 0.9).normalized()
		if _stage >= Damage.TORN:
			if sack and at.y > size.y * 0.4:
				at.y = size.y
			var away := minf(_off_line(at, from, to), _off_line(at, from, over))
			part.marks[i] = Vector2(clampf(1.0 - away / (width * 3.0), 0.0, 1.0), float(soft.fill))


static func _off_line(at: Vector3, from: Vector3, to: Vector3) -> float:
	return at.distance_to(Geometry3D.get_closest_point_to_segment(at, from, to))


## Geplatzt: sackt zusammen, die Seiten quellen, der Deckel steht schief.
static func _burst(at: Vector3, size: Vector3, sag: float) -> Vector3:
	var t := at.y / size.y
	var u := at.x / size.x * 2.0
	var v := at.z / size.z * 2.0
	var bulge := 1.0 + 0.09 * sin(t * PI) + 0.015 * sin(t * 17.0 + u * 4.0)
	return Vector3(at.x * bulge, at.y * (1.0 - t * sag * (0.7 + 0.2 * u + 0.25 * maxf(1.0 - v * v, 0.0))), at.z * bulge)


## Zieht das Modell auf den letzten halben Millimeter genau auf das Maß aus dem Katalog.
func _fit(size: Vector3) -> void:
	var part := _part()
	var box := AABB(part.points[0], Vector3.ZERO)
	for point in part.points:
		box = box.expand(point)
	var scale := size / box.size
	part.points = Transform3D(Basis.from_scale(scale), Vector3(-size.x / 2, 0, -size.z / 2) - box.position * scale) * part.points


## Zusammengesackt: oben eingedrückt, eine Ecke tiefer, die Seiten beulen aus.
static func _crush(at: Vector3, size: Vector3) -> Vector3:
	var u := at.x / size.x * 2.0
	var v := at.z / size.z * 2.0
	var t := at.y / size.y
	var sag := 0.2 + 0.09 * u + 0.05 * v + 0.09 * maxf(1.0 - u * u, 0.0) * maxf(1.0 - v * v, 0.0)
	var bulge := 1.0 + 0.05 * sin(t * PI) + 0.014 * sin(t * 19.0 + u * 3.0)
	return Vector3(at.x * bulge + 0.05 * size.y * t * t, at.y * (1.0 - sag * t), at.z * bulge)


func _part() -> Geo.Part:
	var look := material(_good)
	if not _geo._surfaces.has(look):
		_geo._surfaces[look] = Geo.Part.new()
	return _geo._surfaces[look]


## Ort im Bild: at läuft im Bereich von links oben (0, 0) nach rechts unten (1, 1).
func _uv(region: String, at := Vector2(0.5, 0.5)) -> Vector2:
	if not _shows(region):
		return BLANK
	var area := (REGIONS[region] as Rect2).grow(-INSET)
	return (area.position + at * area.size) / (DRAFT if painting.has(_good) else SHEET)


## Eine einzelne Packung ist im Spiel nie zu sehen, ihr Aufdruck steht deshalb nur beim Malen bereit.
func _shows(region: String) -> bool:
	return region != "" and _printed and (painting.has(_good) or REGIONS[region].end.x <= SHEET.x)


func _ink(region: String, tint: Color, stuff: float) -> Color:
	var color := Color.WHITE if _shows(region) else tint.srgb_to_linear()
	color.a = stuff
	return color


func _point(at: Vector3, normal: Vector3, uv: Vector2, color: Color) -> void:
	var part := _part()
	part.points.append(at)
	part.normals.append(normal)
	part.uvs.append(uv)
	part.colors.append(color)


## Ebenes Viereck: corners von links unten im Uhrzeigersinn, von außen gesehen. spots: Orte im Bereich.
func _quad(corners: Array[Vector3], region: String, tint: Color, stuff: float, spots: Array[Vector2] = [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]) -> void:
	var normal := (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	var part := _part()
	var base := part.points.size()
	for i in 4:
		_point(corners[i], normal, _uv(region, spots[i]), _ink(region, tint, stuff))
	part.indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


func _note_panel(region: String, size: Vector2) -> void:
	if region != "" and not panels.has(region):
		panels[region] = size


## Quader mit gerundeten Kanten. regions und hide nennen Seiten: v vorn, h hinten, l, r, o, u.
## cuts teilt große Flächen, damit sie sich verformen lassen.
func _body(size: Vector3, at: Vector3, regions: Dictionary, tint: Color, stuff: float, soft := 0.0, hide := "", cuts := 0, warp := Callable()) -> void:
	const SIDES := {
		"v": [Vector3.BACK, Vector3.RIGHT, Vector3.UP], "h": [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
		"r": [Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], "l": [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		"o": [Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], "u": [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
	}
	var half := size / 2.0
	var inner := (half - Vector3.ONE * soft).max(Vector3.ZERO)
	var part := _part()
	for side: String in SIDES:
		if hide.contains(side):
			continue
		var out: Vector3 = SIDES[side][0]
		var right: Vector3 = SIDES[side][1]
		var up: Vector3 = SIDES[side][2]
		var wide := absf(right.dot(half))
		var high := absf(up.dot(half))
		var columns := _steps(wide, soft, cuts)
		var lines := _steps(high, soft, cuts)
		var region: String = regions.get(side, "")
		_note_panel(region, Vector2(wide, high) * 2.0)
		var base := part.points.size()
		var color := _ink(region, tint, stuff)
		for b in lines:
			for a in columns:
				var spot := out * out.abs().dot(half) + right * a + up * b
				var core := spot.clamp(-inner, inner)
				var normal := (spot - core).normalized() if soft > 0.0 else out
				var place := core + normal * soft if soft > 0.0 else spot
				if warp.is_valid():
					place = warp.call(place, half)
				_point(at + place, normal, _uv(region, Vector2((a / wide + 1.0) / 2.0, (1.0 - b / high) / 2.0)), color)
		var row := columns.size()
		for j in lines.size() - 1:
			for i in row - 1:
				var corner := base + j * row + i
				part.indices.append_array([corner, corner + row, corner + row + 1, corner, corner + row + 1, corner + 1])


static func _steps(half: float, soft: float, cuts: int) -> PackedFloat32Array:
	var inner := half - soft
	var result := PackedFloat32Array([-half]) if soft > 0.0 else PackedFloat32Array()
	for i in cuts + 2:
		result.append(lerpf(-inner, inner, i / (cuts + 1.0)))
	if soft > 0.0:
		result.append(half)
	return result


## Drehkörper aus Ringen: [Radius unten, Höhe unten, Radius oben, Höhe oben, Farbe, Stoff, Bereich].
## Der Aufdruck läuft zweimal herum. lobe: so tief liegt jede zweite Kante, wie bei einem Kürbis.
func _lathe(at: Vector3, rings: Array, segments := 12, lobe := 0.0, twist := 0.0) -> void:
	var part := _part()
	# Rillen: Jede zweite Ecke liegt tiefer. Fürs Foto wird daraus eine weiche Welle.
	var dense := 1 if not _fine() else 2 if lobe == 0.0 else 6
	segments *= dense
	var half := segments / 2
	for ring: Array in rings:
		var region: String = ring[6] if ring.size() > 6 else ""
		_note_panel(region, Vector2(PI * ring[0], ring[3] - ring[1]))
		var color := _ink(region, ring[4], ring[5])
		var slope := Vector2(ring[3] - ring[1], ring[0] - ring[2]).normalized()
		for turn in 2:
			var base := part.points.size()
			for i in half + 1:
				var angle := (float(i) / half - 0.5 + turn) * PI
				var wave := PI * i / dense
				var dip := 0.5 - 0.5 * cos(wave)
				for end in 2:
					var turned: float = angle + twist * ring[end * 2 + 1]
					var out := Vector3(sin(turned), 0, cos(turned))
					var side := Vector3(cos(turned), 0, -sin(turned)) * lobe * segments / dense * 0.25 * sin(wave)
					var normal := (out * (1.0 - lobe * dip) + side) * slope.x + Vector3.UP * slope.y
					_point(at + out * (1.0 - lobe * dip) * ring[end * 2] + Vector3.UP * ring[end * 2 + 1], normal, _uv(region, Vector2(float(i) / half, 1.0 - end)),
						color if lobe == 0.0 else Color(color * (1.0 - 0.35 * dip * float(dense > 1)), color.a))
			for i in half:
				var corner := base + i * 2
				if ring[2] == 0.0:
					part.indices.append_array([corner, corner + 1, corner + 2])
				else:
					part.indices.append_array([corner, corner + 1, corner + 3, corner, corner + 3, corner + 2])


## Fürs Foto (tools/pack_prints.gd) wird unverpackte Ware feiner gebaut als im Spiel: Rundungen, Bänder und Augen kommen aus dem Bild,
## das Modell darunter braucht nur den Umriss.
func _fine() -> bool:
	return _look.form in ["lose", "umlose"] and painting.has(_good)


## Kugel oder Ei mit glatter Rundung. paint färbt je Stelle ein (Richtung -> Farbe), square zieht sie zu vier Zipfeln aus
## und drückt sie oben und unten flach wie ein Kissen im Stapel.
func _ball(at: Vector3, half: Vector3, tint: Color, stuff: float, segments := 12, lines := 6, paint := Callable(), square := 0.0) -> void:
	var part := _part()
	if _fine():
		segments *= 3
		lines *= 3
	var base := part.points.size()
	for b in lines + 1:
		var rise := PI * (float(b) / lines - 0.5)
		for a in segments + 1:
			var turn := TAU * a / segments
			var out := Vector3(sin(turn) * cos(rise), sin(rise), cos(turn) * cos(rise))
			var wide := lerpf(1.0, 1.0 / maxf(absf(sin(turn)), absf(cos(turn))), square)
			var full := 1.0 if square == 0.0 else pow(maxf(cos(rise), 0.001), -0.4)
			var flat := out.y if square == 0.0 else clampf(out.y * 1.4, -1.0, 1.0)
			_point(at + Vector3(out.x * wide * full, flat, out.z * wide * full) * half, (out / half).normalized(), _uv(""), _ink("", paint.call(out) if paint.is_valid() else tint, stuff))
	var row := segments + 1
	for b in lines:
		for a in segments:
			var corner := base + b * row + a
			if b < lines - 1:
				part.indices.append_array([corner, corner + row, corner + row + 1])
			if b > 0:
				part.indices.append_array([corner, corner + row + 1, corner + 1])


## Liegende Walze entlang x. ends: Ringe der Stirnseite von außen nach innen als [Anteil am Halbmesser, Farbe], der erste färbt auch den Mantel.
func _log(at: Vector3, length: float, radius: float, ends: Array, segments: int, stuff: float, flat := 1.0) -> void:
	var part := _part()
	if _fine():
		segments *= 2
	elif ends.size() > 1:
		# Die Ringe zeigt das Foto
		ends = ends.slice(0, 1) + [[1.0, ends[0][1]]]
	for i in segments:
		var one := Vector3(0, cos(TAU * i / segments) * flat, sin(TAU * i / segments)) * radius
		var two := Vector3(0, cos(TAU * (i + 1) / segments) * flat, sin(TAU * (i + 1) / segments)) * radius
		var side := Vector3(length / 2.0, 0, 0)
		var base := part.points.size()
		for spot: Vector3 in [one, two]:
			for way: float in [-1.0, 1.0]:
				_point(at + spot + side * way, Vector3(0, spot.y / flat, spot.z).normalized(), _uv(""), _ink("", ends[0][1], stuff))
		part.indices.append_array([base, base + 1, base + 3, base, base + 3, base + 2])
		if ends.size() < 2:
			continue
		for way: float in [-1.0, 1.0]:
			for k in range(1 if ends[1][0] == 1.0 else 0, ends.size()):
				var inner: float = ends[k + 1][0] if k + 1 < ends.size() else 0.0
				var from := part.points.size()
				for spot: Vector3 in [one * ends[k][0], two * ends[k][0], one * inner, two * inner]:
					_point(at + spot + side * way, Vector3.RIGHT * way, _uv(""), _ink("", ends[k][1], stuff))
				var order := [from, from + 1, from + 2, from + 1, from + 3, from + 2] if way < 0.0 else [from, from + 2, from + 1, from + 1, from + 2, from + 3]
				part.indices.append_array(order.slice(0, 3) if inner == 0.0 else order)


## Verformung für _body: um z gedreht.
static func _tilt(at: Vector3, _half: Vector3, angle: float) -> Vector3:
	return at.rotated(Vector3.BACK, angle)


## Erfundene Kontinente für den Globus.
static func _land(out: Vector3, sea: Color, land: Color) -> Color:
	return land if sin(out.x * 5.0 + 1.0) + sin(out.y * 4.0 + out.z * 3.0) + cos(out.z * 6.0 - out.x * 2.0) > 0.7 else sea


## Stellt die Produkte in ihr Raster. Was niemand sieht, wird weggelassen.
func _items(room: Vector3, at: Vector3, stuff: float, from := 0.0) -> void:
	if not _look.has("item"):
		return
	var grid: Vector3i = _look.grid
	var cell := room / Vector3(grid)
	for y in grid.y:
		for z in grid.z:
			for x in grid.x:
				var hide := ""
				hide += "" if x == 0 else "l"
				hide += "" if x == grid.x - 1 else "r"
				hide += "" if z == 0 else "h"
				hide += "" if z == grid.z - 1 else "v"
				hide += "" if y == grid.y - 1 else "o"
				hide += "u" if y > 0 or at.y > 0.0 else ""
				var inside := hide.contains("lrhv")
				if inside and y < grid.y - 1:
					continue
				var foot := at + Vector3((x + 0.5) * cell.x - room.x / 2, y * cell.y, (z + 0.5) * cell.z - room.z / 2)
				var first := _part().points.size() if _look.form == "umlose" else 0
				_item(cell, foot, hide, maxf(from, 0.55 if inside else 0.0), stuff)
				if _look.form == "umlose":
					# Jedes Stück füllt sein Feld genau wie die einzelne Packung auf dem Foto.
					var part := _part()
					for i in range(first, part.points.size()):
						part.points[i] = foot + _stretch * (part.points[i] - foot)


func _item(cell: Vector3, foot: Vector3, hide: String, from: float, stuff: float) -> void:
	var h := cell.y
	var r := minf(cell.x, cell.z) / 2.0
	var paper: Color = _look.get("paper", WHITE)
	var tint: Color = _look.get("tint", paper)
	var cap: Color = _look.get("cap", WHITE)
	var accent: Color = _look.get("accent", cap)
	var middle := foot + Vector3(0, h / 2, 0)
	var rings := []
	# Zwischen Beuteln und Flakons sieht man hindurch, nur der Boden fehlt.
	var below := "u" if hide.contains("u") else ""
	match _look.item:
		"dose":
			var tin := Color(0.78, 0.79, 0.8)
			rings = [[r * 0.99, 0.0, r * 0.99, h * 0.96, tint, stuff, "label"], [r * 0.99, h * 0.96, r * 0.93, h, tin, METAL], [r * 0.93, h, r * 0.9, h - 0.003, tin * 0.6, METAL], [r * 0.9, h - 0.003, 0.0, h - 0.003, tin, METAL]]
		"glas":
			rings = [[r * 0.98, 0.0, r * 0.98, h * 0.16, tint, GLASS], [r * 0.985, h * 0.16, r * 0.985, h * 0.68, tint, PAPER, "label"], [r * 0.98, h * 0.68, r * 0.78, h * 0.82, tint, GLASS], [r * 0.84, h * 0.82, r * 0.84, h, cap, METAL], [r * 0.84, h, 0.0, h, cap, METAL]]
		"flasche":
			rings = [[r * 0.97, 0.0, r * 0.97, h * 0.2, tint, GLASS], [r * 0.98, h * 0.2, r * 0.98, h * 0.5, tint, PAPER, "label"], [r * 0.97, h * 0.5, r * 0.9, h * 0.62, tint, GLASS], [r * 0.9, h * 0.62, r * 0.34, h * 0.8, tint, GLASS], [r * 0.34, h * 0.8, r * 0.32, h * 0.91, tint, GLASS], [r * 0.38, h * 0.91, r * 0.38, h, cap, PAPER], [r * 0.38, h, 0.0, h, cap, PAPER]]
		"becher":
			rings = [[r * 0.76, 0.0, r * 0.94, h * 0.86, tint, PAPER, "label"], [r * 0.99, h * 0.86, r * 0.99, h * 0.97, cap, PAPER], [r * 0.99, h * 0.97, 0.0, h * 0.985, cap, PAPER]]
		"rolle":
			var layer: float = h / _look.layers
			for i: int in _look.layers:
				rings.append([r, layer * i, r, layer * (i + 0.97), tint, PAPER])
			rings.append_array([[r, h, r * 0.4, h, tint, PAPER], [r * 0.4, h, r * 0.38, h - 0.03, KRAFT * 0.7, BOARD], [r * 0.38, h - 0.03, 0.0, h - 0.03, Color(0.1, 0.09, 0.08), BOARD]])
		"block":
			_body(cell, middle, {"v": "label", "h": "label", "l": "label", "r": "label", "o": "top"}, paper, stuff, 0.0, hide)
		"beutel":
			_body(cell * Vector3(0.99, 1, 0.99), middle, {"v": "label", "h": "label"}, paper, FILM, minf(cell.x, cell.z) * 0.24, below, 0, _bag)
		"flakon":
			_body(Vector3(cell.x * 0.92, h * 0.8, cell.z * 0.8), foot + Vector3(0, h * 0.4, 0), {"v": "label", "h": "label"}, tint, FILM, minf(cell.x, cell.z) * 0.22, below)
			rings = [[r * 0.42, h * 0.78, r * 0.36, h, cap, PAPER], [r * 0.36, h, 0.0, h, cap, PAPER]]
			from = 0.0
		"kanister":
			var body := Vector3(cell.x * 0.985, h * 0.86, cell.z * 0.985)
			_body(body, foot + Vector3(0, body.y / 2, 0), {"v": "label", "h": "label", "l": "label", "r": "label"}, tint, PAPER, minf(cell.x, cell.z) * 0.06, hide.replace("o", ""))
			_body(Vector3(cell.x * 0.12, h * 0.1, cell.z * 0.5), foot + Vector3(-cell.x * 0.18, h * 0.92, 0), {}, cap, PAPER, 0.0, "u")
			_lathe(foot + Vector3(cell.x * 0.26, h * 0.85, 0), [[r * 0.24, 0.0, r * 0.24, h * 0.13, cap, PAPER], [r * 0.24, h * 0.13, 0.0, h * 0.13, cap, PAPER]], 10)
			from = 0.0
		"eimer":
			rings = [[r * 0.8, 0.0, r * 0.93, h * 0.84, tint, PAPER, "label"], [r * 0.99, h * 0.84, r * 0.99, h * 0.92, cap, PAPER], [r * 0.99, h * 0.92, r * 0.9, h * 0.96, cap, PAPER], [r * 0.9, h * 0.96, 0.0, h * 0.94, cap, PAPER], [r * 0.12, h * 0.94, r * 0.1, h, cap, PAPER], [r * 0.1, h, 0.0, h, cap, PAPER]]
		"fass":
			rings = [[r * 0.86, 0.0, r * 0.9, h * 0.1, tint, PAPER], [r * 0.99, h * 0.1, r * 0.99, h * 0.18, tint, PAPER], [r * 0.93, h * 0.18, r * 0.93, h * 0.76, tint, PAPER, "label"], [r * 0.99, h * 0.76, r * 0.99, h * 0.84, tint, PAPER], [r * 0.9, h * 0.84, r * 0.86, h, tint, PAPER], [r * 0.86, h, r * 0.8, h * 0.93, tint * 0.7, PAPER], [r * 0.8, h * 0.93, 0.0, h * 0.95, tint * 0.85, PAPER]]
		"kanne":
			rings = [[r * 0.9, 0.0, r * 0.98, h * 0.06, tint, PAPER], [r * 0.98, h * 0.06, r * 0.98, h * 0.58, tint, PAPER, "label"], [r * 0.98, h * 0.58, r * 0.56, h * 0.76, tint, PAPER], [r * 0.56, h * 0.76, r * 0.6, h * 0.86, tint, PAPER], [r * 0.72, h * 0.86, r * 0.72, h * 0.94, cap, PAPER], [r * 0.72, h * 0.94, r * 0.3, h, cap, PAPER], [r * 0.3, h, 0.0, h, cap, PAPER]]
		"kaktus":
			rings = [[r * 0.6, 0.0, r * 0.76, h * 0.3, tint, PAPER, "label"], [r * 0.86, h * 0.3, r * 0.86, h * 0.38, tint, PAPER], [r * 0.86, h * 0.38, r * 0.4, h * 0.38, Color(0.16, 0.1, 0.06), PAPER], [r * 0.4, h * 0.38, r * 0.66, h * 0.52, paper, PAPER], [r * 0.66, h * 0.52, r * 0.62, h * 0.74, paper, PAPER], [r * 0.62, h * 0.74, r * 0.3, h * 0.88, paper, PAPER], [r * 0.24, h * 0.86, r * 0.3, h * 0.94, cap, PAPER], [r * 0.3, h * 0.94, 0.0, h, cap, PAPER]]
		"zwerg":
			var skin := Color(0.86, 0.6, 0.45)
			rings = [[r * 0.8, 0.0, r * 0.84, h * 0.1, Color(0.2, 0.12, 0.07), PAPER], [r * 0.8, h * 0.1, r * 0.62, h * 0.4, tint, PAPER, "label"], [r * 0.7, h * 0.4, r * 0.66, h * 0.5, WHITE, PAPER], [r * 0.56, h * 0.5, r * 0.5, h * 0.6, skin, PAPER], [r * 0.66, h * 0.6, r * 0.5, h * 0.7, cap, PAPER], [r * 0.5, h * 0.7, r * 0.16, h * 0.92, cap, PAPER], [r * 0.16, h * 0.92, 0.0, h, cap, PAPER]]
			_body(Vector3.ONE * r * 0.24, foot + Vector3(0, h * 0.54, r * 0.56), {}, skin * 0.92, PAPER, 0.0)
			# Der Bart läuft nach unten spitz zu.
			_body(Vector3(r * 0.8, h * 0.24, r * 0.3), foot + Vector3(0, h * 0.4, r * 0.56), {}, WHITE, PAPER, 0.0, "", 0, func(at: Vector3, half: Vector3) -> Vector3: return Vector3(at.x * (0.6 + 0.4 * at.y / half.y), at.y, at.z))
		"laib":
			rings = [[r * 0.94, 0.0, r * 0.99, h * 0.14, tint, PAPER], [r * 0.99, h * 0.14, r * 0.99, h * 0.86, tint, PAPER, "label"], [r * 0.99, h * 0.86, r * 0.94, h, tint, PAPER],
					[r * 0.94, h, r * 0.56, h, tint, PAPER], [r * 0.56, h, r * 0.5, h, cap, PAPER], [r * 0.5, h, 0.0, h, paper, PAPER]]
		"torte":
			# Boden, Creme, Boden, Creme und Kirschen auf einer Pappscheibe
			rings = [[r * 0.99, 0.0, r * 0.99, h * 0.06, WHITE, BOARD], [r * 0.99, h * 0.06, r * 0.86, h * 0.06, WHITE, BOARD], [r * 0.86, h * 0.06, r * 0.86, h * 0.26, tint, PAPER], [r * 0.88, h * 0.26, r * 0.88, h * 0.4, paper, PAPER],
					[r * 0.86, h * 0.4, r * 0.86, h * 0.58, tint, PAPER], [r * 0.89, h * 0.58, r * 0.87, h * 0.8, paper, PAPER], [r * 0.87, h * 0.8, 0.0, h * 0.8, paper, PAPER]]
			for i in 0 if hide.contains("o") else 7:
				var spot := Vector3.ZERO if i == 6 else Vector3(sin(TAU * i / 6.0), 0, cos(TAU * i / 6.0)) * r * 0.66
				_lathe(foot + spot, [[r * 0.07, h * 0.79, r * 0.13, h * 0.89, cap, FILM], [r * 0.13, h * 0.89, 0.0, h, cap, FILM]], 6)
		"kuerbis":
			rings = [[r * 0.4, 0.0, r * 0.86, h * 0.16, tint * 0.85, PAPER], [r * 0.86, h * 0.16, r * 0.99, h * 0.4, tint, PAPER], [r * 0.99, h * 0.4, r * 0.88, h * 0.64, tint, PAPER], [r * 0.88, h * 0.64, r * 0.5, h * 0.78, tint, PAPER],
					[r * 0.5, h * 0.78, 0.0, h * 0.72, tint * 0.8, PAPER]]
			_body(Vector3(r * 0.2, h * 0.28, r * 0.2), foot + Vector3(0, h * 0.86, 0), {}, cap, PAPER, 0.0, "u", 0, func(at: Vector3, half: Vector3) -> Vector3: return at + Vector3(r * 0.09 * (at.y / half.y + 1.0), 0, 0))
		"strauss":
			# Schnittblumen im Eimer
			rings = [[r * 0.6, 0.0, r * 0.78, h * 0.44, tint, PAPER, "label"], [r * 0.84, h * 0.44, r * 0.84, h * 0.48, tint, PAPER], [r * 0.7, h * 0.46, r * 0.92, h * 0.68, Color(0.2, 0.42, 0.14), PAPER],
					[r * 0.92, h * 0.68, r * 0.6, h * 0.8, Color(0.26, 0.5, 0.18), PAPER], [r * 0.6, h * 0.8, 0.0, h * 0.82, Color(0.2, 0.42, 0.14), PAPER]]
			for i in 7:
				var ring := 0.0 if i == 6 else 0.7
				var head := h * (0.8 - ring * 0.16)
				var bloom: Color = [cap, accent, cap.lerp(WHITE, 0.6)][i % 3]
				_lathe(foot + Vector3(sin(TAU * i / 6.0), 0, cos(TAU * i / 6.0)) * r * ring, [[r * 0.08, head, r * 0.21, head + h * 0.08, bloom, PAPER], [r * 0.21, head + h * 0.08, r * 0.1, head + h * 0.19, bloom, PAPER], [r * 0.1, head + h * 0.19, 0.0, head + h * 0.15, bloom * 0.6, PAPER]], 6)
		"haus":
			# Vogelhaus mit Satteldach, Einflugloch und Stange
			_body(Vector3(cell.x * 0.98, h * 0.05, cell.z * 0.98), foot + Vector3(0, h * 0.025, 0), {}, tint * 0.7, BOARD)
			_body(Vector3(cell.x * 0.56, h * 0.62, cell.z * 0.6), foot + Vector3(0, h * 0.36, 0), {}, tint, BOARD, 0.0, "u")
			_body(Vector3(cell.x * 0.92, h * 0.4, cell.z * 0.8), foot + Vector3(0, h * 0.8, 0), {}, cap, BOARD, 0.0, "", 0, func(at: Vector3, half: Vector3) -> Vector3: return Vector3(at.x * (0.55 - 0.45 * at.y / half.y), at.y, at.z))
			for wide: Vector2 in [Vector2(0.24, 0.12), Vector2(0.12, 0.24), Vector2(0.19, 0.19)]:
				_body(Vector3(cell.x * wide.x, cell.x * wide.y, 0.004), foot + Vector3(0, h * 0.44, cell.z * 0.301), {}, Color(0.06, 0.04, 0.03), BOARD, 0.0, "lrouh")
			_body(Vector3(cell.x * 0.05, cell.x * 0.05, cell.z * 0.14), foot + Vector3(0, h * 0.24, cell.z * 0.36), {}, cap, BOARD)
		"topf":
			# Drei Tontöpfe ineinander
			rings = [[r * 0.6, 0.0, r * 0.84, h * 0.44, tint, PAPER]]
			for i in 3:
				var low := h * (0.44 + 0.2 * i)
				rings.append_array([[r * 0.98, low, r * 0.98, low + h * 0.155, tint, PAPER], [r * 0.98, low + h * 0.155, r * 0.84, low + h * 0.2, tint * 0.6, PAPER]])
			rings.pop_back()
			rings.append([r * 0.98, h * 0.995, r * 0.84, h, tint * 0.9, PAPER])
			rings.append([r * 0.84, h, 0.0, h * 0.6, tint * 0.45, PAPER])
		"hase":
			# Steht aufrecht, ein Ohr geknickt, Möhre vor dem Bauch, gepunktete Folie. Bewusst kein sitzender
			# Goldhase mit Halsband, der gehört einer echten Marke.
			rings = [[r * 0.5, h * 0.05, r * 0.64, h * 0.22, tint, FILM], [r * 0.64, h * 0.22, r * 0.4, h * 0.44, tint, FILM], [r * 0.4, h * 0.44, r * 0.58, h * 0.56, tint, FILM],
					[r * 0.58, h * 0.56, r * 0.42, h * 0.69, tint, FILM], [r * 0.42, h * 0.69, 0.0, h * 0.73, tint, FILM]]
			for side: float in [-1.0, 1.0]:
				_body(Vector3(r * 0.42, h * 0.09, r * 0.8), foot + Vector3(side * r * 0.34, h * 0.045, r * 0.2), {}, cap, FILM, 0.0, "u")
				_body(Vector3(r * 0.09, r * 0.12, 0.003), foot + Vector3(side * r * 0.2, h * 0.59, r * 0.57), {}, Color(0.12, 0.06, 0.03), FILM, 0.0, "lrouh")
			_body(Vector3(r * 0.26, h * 0.3, r * 0.16), foot + Vector3(-r * 0.24, h * 0.85, 0), {}, tint, FILM, 0.0, "u")
			_body(Vector3(r * 0.26, h * 0.14, r * 0.16), foot + Vector3(r * 0.24, h * 0.77, 0), {}, tint, FILM, 0.0, "u")
			_body(Vector3(r * 0.5, h * 0.07, r * 0.18), foot + Vector3(r * 0.42, h * 0.84, 0), {}, tint, FILM)
			_lathe(foot + Vector3(0, 0, r * 0.62), [[0.0, h * 0.12, r * 0.15, h * 0.34, Color(0.95, 0.45, 0.08), PAPER], [r * 0.15, h * 0.34, 0.0, h * 0.42, Color(0.25, 0.55, 0.15), PAPER]], 5)
			for spot: Vector3 in [Vector3(-0.38, 0.3, 0.5), Vector3(0.38, 0.24, 0.55), Vector3(-0.36, 0.17, 0.52), Vector3(0.3, 0.38, 0.42), Vector3(0.0, 0.66, 0.5), Vector3(-0.24, 0.9, 0.085)]:
				_body(Vector3(r * 0.13, r * 0.13, 0.003), foot + Vector3(spot.x * r, spot.y * h, spot.z * r), {}, cap, FILM, 0.0, "lrouh")
		"ballon":
			# Große Wasserflasche für den Spender, mit Griffmulden
			rings = [[r * 0.86, 0.0, r * 0.97, h * 0.05, tint, FILM], [r * 0.97, h * 0.05, r * 0.97, h * 0.3, tint, FILM], [r * 0.88, h * 0.3, r * 0.88, h * 0.36, tint * 0.9, FILM], [r * 0.97, h * 0.36, r * 0.97, h * 0.68, tint, FILM, "label"],
					[r * 0.97, h * 0.68, r * 0.3, h * 0.86, tint, FILM], [r * 0.3, h * 0.86, r * 0.26, h * 0.93, tint, FILM], [r * 0.33, h * 0.93, r * 0.33, h, cap, PAPER], [r * 0.33, h, 0.0, h, cap, PAPER]]
		"baguette":
			# Fünf Stangen in der Papiertüte
			_body(Vector3(cell.x * 0.84, h * 0.6, cell.z * 0.72), foot + Vector3(0, h * 0.3, 0), {"v": "label", "h": "label"}, tint, PAPER, 0.0, "u")
			for i in 5:
				var tall := h * (0.96 if i % 2 == 0 else 0.86)
				_lathe(foot + Vector3((i - 2) * cell.x * 0.155, 0, (0.13 if i % 2 == 0 else -0.13) * cell.z), [[cell.x * 0.115, h * 0.55, cell.x * 0.11, tall * 0.94, cap, PAPER], [cell.x * 0.11, tall * 0.94, 0.0, tall, cap.lerp(WHITE, 0.25), PAPER]], 6)
		"kratzbaum":
			# Bretter und Mulde rund gepolstert
			_lathe(foot, [[r * 0.94, 0.0, r, h * 0.03, tint, PAPER], [r, h * 0.03, r * 0.94, h * 0.06, tint, PAPER], [r * 0.94, h * 0.06, 0.0, h * 0.065, tint, PAPER]], 16)
			_lathe(foot, [[r * 0.2, h * 0.06, r * 0.2, h * 0.5, cap, BOARD]], 10)
			_ball(foot + Vector3(0, h * 0.53, 0), Vector3(r * 0.86, h * 0.045, r * 0.86), tint, PAPER, 16, 4)
			_lathe(foot + Vector3(-r * 0.4, 0, -r * 0.3), [[r * 0.17, h * 0.55, r * 0.17, h * 0.82, cap, BOARD]], 10)
			_lathe(foot + Vector3(-r * 0.2, 0, -r * 0.1), [[r * 0.3, h * 0.8, r * 0.62, h * 0.83, tint, PAPER], [r * 0.62, h * 0.83, r * 0.77, h * 0.89, tint, PAPER], [r * 0.77, h * 0.89, r * 0.76, h * 0.95, tint, PAPER],
				[r * 0.76, h * 0.95, r * 0.66, h * 0.98, tint, PAPER], [r * 0.66, h * 0.98, r * 0.54, h * 0.95, tint, PAPER], [r * 0.54, h * 0.95, 0.0, h * 0.86, tint * 0.7, PAPER]], 16)
			_ball(foot + Vector3(r * 0.5, h * 0.34, r * 0.5), Vector3.ONE * r * 0.13, accent, PAPER, 10, 5)
			_body(Vector3(r * 0.03, h * 0.12, r * 0.03), foot + Vector3(r * 0.5, h * 0.44, r * 0.5), {}, WHITE, PAPER, 0.0, "uo")
		"badeente":
			_ball(foot + Vector3(0, h * 0.26, -r * 0.05), Vector3(r * 0.8, h * 0.26, r * 0.88), tint, FILM, 8, 5)
			_ball(foot + Vector3(0, h * 0.68, r * 0.2), Vector3(r * 0.52, h * 0.32, r * 0.52), tint, FILM, 8, 4)
			_ball(foot + Vector3(0, h * 0.63, r * 0.72), Vector3(r * 0.26, h * 0.05, r * 0.28), cap, FILM, 4, 3)
			_ball(foot + Vector3(0, h * 0.42, -r * 0.8), Vector3(r * 0.3, h * 0.14, r * 0.2), tint, FILM, 4, 3)
			if _fine():
				for side: float in [-1.0, 1.0]:
					_ball(foot + Vector3(side * r * 0.72, h * 0.3, -r * 0.1), Vector3(r * 0.12, h * 0.13, r * 0.42), tint * 0.93, FILM, 8, 4)
					_ball(foot + Vector3(side * r * 0.24, h * 0.76, r * 0.62), Vector3(r * 0.07, h * 0.045, r * 0.07), Color(0.06, 0.05, 0.05), FILM, 8, 4)
		"rollen":
			# Geschenkpapier: sieben Rollen im Bündel, jede in einer der drei Farben
			for i in 7:
				var spot := Vector3.ZERO if i == 6 else Vector3(sin(TAU * i / 6.0), 0, cos(TAU * i / 6.0)) * r * 0.64
				var tone: Color = [tint, cap, accent][i % 3]
				var tall := h * (1.0 - 0.02 * (i % 3))
				_lathe(foot + spot, [[r * 0.32, 0.0, r * 0.32, tall, tone, FILM], [r * 0.32, tall, r * 0.13, tall, WHITE, PAPER], [r * 0.13, tall, 0.0, tall - 0.01, Color(0.3, 0.2, 0.12), BOARD]], 7)
			_lathe(foot, [[r * 0.97, h * 0.4, r * 0.97, h * 0.58, paper, PAPER, "label"]], 12)
		"poempel":
			rings = [[r * 0.9, 0.0, r * 0.92, h * 0.06, tint, FILM], [r * 0.92, h * 0.06, r * 0.7, h * 0.26, tint, FILM], [r * 0.7, h * 0.26, r * 0.2, h * 0.36, tint, FILM], [r * 0.2, h * 0.36, r * 0.17, h * 0.42, tint, FILM],
					[r * 0.11, h * 0.42, r * 0.11, h * 0.95, cap, BOARD], [r * 0.11, h * 0.95, 0.0, h, cap, BOARD]]
		"tanne":
			# Weihnachtsbaum im Topf, drei Astkränze, Stern und Kugeln
			rings = [[r * 0.36, 0.0, r * 0.46, h * 0.16, accent, PAPER], [r * 0.46, h * 0.16, r * 0.1, h * 0.15, Color(0.2, 0.12, 0.07), PAPER], [r * 0.1, h * 0.15, r * 0.1, h * 0.24, Color(0.36, 0.22, 0.12), BOARD],
					[r * 0.1, h * 0.26, r * 0.95, h * 0.22, tint * 0.7, PAPER], [r * 0.95, h * 0.22, r * 0.34, h * 0.5, tint, PAPER], [r * 0.34, h * 0.5, r * 0.72, h * 0.47, tint * 0.7, PAPER], [r * 0.72, h * 0.47, r * 0.24, h * 0.71, tint, PAPER],
					[r * 0.24, h * 0.71, r * 0.5, h * 0.68, tint * 0.7, PAPER], [r * 0.5, h * 0.68, 0.0, h * 0.94, tint * 1.1, PAPER]]
			_body(Vector3(r * 0.26, r * 0.26, r * 0.08), foot + Vector3(0, h * 0.95, 0), {}, cap, FILM, 0.0, "u")
			for i in 5:
				var turn := TAU * i / 5.0
				var up: float = [0.3, 0.54, 0.34, 0.74, 0.5][i]
				_body(Vector3.ONE * r * 0.17, foot + Vector3(sin(turn), 0, cos(turn)) * r * (0.83 if up < 0.4 else 0.6 if up < 0.6 else 0.36) + Vector3(0, h * up, 0), {}, [cap, accent][i % 2], FILM, 0.0, "u")
		"reifen":
			# Vier Reifen übereinander, oben und unten rund, in der Mitte offen
			for i in 4:
				var low := h * i / 4.0
				var tall := h / 4.0
				rings.append_array([[r * 0.84, low, r, low + tall * 0.2, tint, FILM], [r, low + tall * 0.2, r, low + tall * 0.8, tint * 1.25, FILM], [r, low + tall * 0.8, r * 0.84, low + tall, tint, FILM],
					[r * 0.84, low + tall, r * 0.58, low + tall * 0.96, tint * 1.5, FILM], [r * 0.58, low + tall * 0.96, r * 0.54, low, cap, METAL]])
			_lathe(foot, [[r * 0.54, 0.004, 0.0, 0.004, tint * 0.6, FILM]], 16)
		"kissen":
			# Zwei pralle Kissen, vom Folienband zusammengehalten
			for i in 2:
				_ball(foot + Vector3(0, h * (0.25 + 0.5 * i), 0), Vector3(cell.x, h * 0.51, cell.z) / 2.0, tint, PAPER, 16, 6, Callable(), 0.85)
			if _fine():
				_body(Vector3(cell.x * 0.26, h * 0.99, cell.z * 0.96), middle, {}, accent, FILM, 0.0, "lr")
		"platten":
			# Drei Trittsteine mit gebrochener Kante, zwei Bänder darum
			for i in 3:
				_body(Vector3(cell.x, h * 0.31, cell.z), foot + Vector3(0, h * (0.155 + 0.335 * i), 0), {}, tint * (1.0 - 0.07 * (i % 2)), PAPER, h * 0.05 if _fine() else 0.0)
			if _fine():
				for side: float in [-0.27, 0.27]:
					_body(Vector3(cell.x * 0.05, h * 1.005, cell.z * 1.005), middle + Vector3(cell.x * side, 0, 0), {}, accent, FILM, 0.0, "lr")
		"teppich":
			# Aufgerollt, an den Enden sieht man die Wicklung
			_log(middle, cell.x, r, [[1.0, tint], [0.84, cap], [0.72, tint], [0.56, cap], [0.44, tint], [0.28, cap], [0.16, tint * 0.4]], 16, PAPER)
			if _fine():
				# Eine Banderole aus Papier mit schmalem Rand
				_log(middle, cell.x * 0.26, r * 1.01, [[1.0, accent]], 16, PAPER)
				_log(middle, cell.x * 0.22, r * 1.02, [[1.0, paper]], 16, PAPER)
		"holz":
			# Scheite im Bündel: Rinde außen, helles Holz an den Enden
			for y in 3:
				for x in 3:
					var thick: float = cell.z / 6.0 * [1.0, 0.92, 0.97, 0.9, 1.0][(x + y * 2) % 5]
					var bark: Color = tint * [1.0, 0.86, 1.12][(x * 2 + y) % 3]
					_log(foot + Vector3(0, h * (y + 0.5) / 3.0, cell.z * ((x + 0.5) / 3.0 - 0.5)), cell.x * [1.0, 0.96, 0.98][(x + y) % 3], thick, [[1.0, bark], [0.86, cap], [0.4, cap * 0.86]], 9, BOARD, h / 6.0 / (cell.z / 6.0))
			if _fine():
				for side: float in [-0.26, 0.26]:
					_body(Vector3(cell.x * 0.045, h, cell.z), middle + Vector3(cell.x * side, 0, 0), {}, accent, FILM, 0.0, "lr")
		"globus":
			_lathe(foot, [[r * 0.6, 0.0, r * 0.1, h * 0.34, accent, BOARD]], 8)
			_ball(foot + Vector3(0, h * 0.64, 0), Vector3(r * 0.9, h * 0.3, r * 0.9), tint, FILM, 10, 5, _land.bind(tint, cap))
			# Der Bügel läuft an der Seite von unten nach oben
			var steps := 6
			for i in steps:
				var one := PI * i / steps
				var two := PI * (i + 1) / steps
				var low := Vector2(sin(one) * r * 0.96, -cos(one) * h * 0.335)
				var high := Vector2(sin(two) * r * 0.96, -cos(two) * h * 0.335)
				_body(Vector3(r * 0.035, low.distance_to(high) * 1.04, r * 0.06), foot + Vector3((low.x + high.x) / 2.0, h * 0.64 + (low.y + high.y) / 2.0, 0), {}, Color(0.8, 0.68, 0.4), METAL, 0.0, "ou", 0, _tilt.bind((high - low).angle() - PI / 2.0))
		"gugelhupf":
			# Breit und niedrig mit gedrehten Rillen, Loch in der Mitte, etwas Zuckerguss obenauf
			rings = [[r * 0.98, 0.0, r * 0.94, h * 0.5, tint, PAPER], [r * 0.94, h * 0.5, r * 0.72, h * 0.88, tint, PAPER], [r * 0.72, h * 0.88, r * 0.54, h, cap, FILM],
				[r * 0.54, h, r * 0.36, h * 0.86, cap, FILM], [r * 0.36, h * 0.86, r * 0.26, h * 0.3, tint * 0.55, PAPER], [r * 0.26, h * 0.3, 0.0, h * 0.3, tint * 0.3, PAPER]]
		"knochen":
			_log(middle, cell.x * 0.72, cell.z * 0.2, [[1.0, tint]], 8, PAPER, h * 0.62 / (cell.z * 0.4))
			for side: float in [-1.0, 1.0]:
				for flank: float in [-1.0, 1.0]:
					_ball(middle + Vector3(side * cell.x * 0.39, 0, flank * cell.z * 0.24), Vector3(cell.x * 0.11, h * 0.5, cell.z * 0.26), tint, PAPER, 6, 3)
			if _fine():
				_log(middle, cell.x * 0.3, cell.z * 0.23, [[1.0, accent]], 10, FILM, h * 0.68 / (cell.z * 0.46))
		"waffel":
			# Ein Stapel Eiswaffeln, Spitze nach unten, jede steckt in der nächsten
			rings = [[r * 0.1, 0.0, r * 0.56, h * 0.5, tint, PAPER]]
			for i in 3:
				var low := h * (0.5 + 0.1667 * i)
				rings.append_array([[r * (0.56 + 0.06 * i), low, r * (0.76 + 0.12 * i), low + h * 0.12, tint * (0.88 if i % 2 else 1.06), PAPER], [r * (0.76 + 0.12 * i), low + h * 0.12, r * (0.66 + 0.06 * i), low + h * 0.1667, cap, PAPER]])
			rings.append([r * 0.78, h, 0.0, h * 0.72, cap * 0.8, PAPER])
			_lathe(foot, [[r * 0.36, h * 0.2, r * 0.56, h * 0.42, accent, PAPER]], 8)
		"teekanne":
			# Teekanne mit Tülle, Henkel und Knauf
			rings = [[r * 0.4, 0.0, r * 0.68, h * 0.22, tint, FILM], [r * 0.68, h * 0.22, r * 0.68, h * 0.44, tint, FILM], [r * 0.68, h * 0.44, r * 0.38, h * 0.7, tint, FILM], [r * 0.42, h * 0.7, r * 0.3, h * 0.78, cap, FILM], [r * 0.3, h * 0.78, 0.0, h * 0.82, cap, FILM]]
			_body(Vector3(r * 0.2, h * 0.16, r * 0.2), foot + Vector3(0, h * 0.88, 0), {}, cap, FILM, 0.0, "u")
			_body(Vector3(r * 0.34, h * 0.36, r * 0.2), foot + Vector3(r * 0.76, h * 0.46, 0), {}, tint, FILM, 0.0, "u", 0, func(at: Vector3, half: Vector3) -> Vector3: return Vector3(at.x * 0.7 + half.x * 0.5 * at.y / half.y, at.y, at.z * (0.7 if at.y > 0.0 else 1.0)))
			_body(Vector3(r * 0.3, h * 0.07, r * 0.13), foot + Vector3(-r * 0.76, h * 0.55, 0), {}, tint, FILM)
			_body(Vector3(r * 0.1, h * 0.3, r * 0.13), foot + Vector3(-r * 0.9, h * 0.4, 0), {}, tint, FILM)
			_body(Vector3(r * 0.3, h * 0.07, r * 0.13), foot + Vector3(-r * 0.76, h * 0.25, 0), {}, tint, FILM)
		"styropor":
			_body(Vector3(cell.x * 0.95, h * 0.78, cell.z * 0.94), foot + Vector3(0, h * 0.39, 0), {"v": "label", "h": "label", "l": "side", "r": "side"}, tint, PAPER, 0.0, hide)
			_body(Vector3(cell.x * 0.995, h * 0.24, cell.z * 0.995), foot + Vector3(0, h * 0.88, 0), {"o": "top"}, tint, PAPER, h * 0.06, "u" + hide)
		"kiste":
			var dark := tint * 0.55
			for side: float in [-1.0, 1.0]:
				# Aufkleber an den Längsseiten
				var wide := cell.x * 0.24
				var out := side * (cell.z * 0.46 + 0.001)
				_quad([foot + Vector3(-wide * side, h * 0.12, out), foot + Vector3(-wide * side, h * 0.66, out), foot + Vector3(wide * side, h * 0.66, out), foot + Vector3(wide * side, h * 0.12, out)] as Array[Vector3], "label", tint, PAPER)
			_note_panel("label", Vector2(cell.x * 0.48, h * 0.54))
			_body(Vector3(cell.x * 0.94, h * 0.9, cell.z * 0.92), foot + Vector3(0, h * 0.45, 0), {}, tint, PAPER, 0.004, below + "o")
			for side: float in [-1.0, 1.0]:
				_body(Vector3(cell.x, h * 0.1, cell.z * 0.07), foot + Vector3(0, h * 0.95, side * cell.z * 0.465), {}, tint, PAPER, 0.0)
				_body(Vector3(cell.x * 0.05, h * 0.1, cell.z * 0.86), foot + Vector3(side * cell.x * 0.475, h * 0.95, 0), {}, tint, PAPER, 0.0)
				_body(Vector3(cell.x * 0.3, h * 0.08, 0.004), foot + Vector3(0, h * 0.78, side * cell.z * 0.462), {}, dark, PAPER, 0.0, "ulro")
				for rib: float in [-0.4, 0.4]:
					_body(Vector3(cell.x * 0.03, h * 0.9, cell.z * 0.02), foot + Vector3(rib * cell.x, h * 0.45, side * cell.z * 0.468), {}, tint, PAPER, 0.0)
			# Die Ware unter Folie, knapp unter dem Rand
			_quad([foot + Vector3(-cell.x * 0.45, h * 0.88, cell.z * 0.43), foot + Vector3(-cell.x * 0.45, h * 0.88, -cell.z * 0.43), foot + Vector3(cell.x * 0.45, h * 0.88, -cell.z * 0.43), foot + Vector3(cell.x * 0.45, h * 0.88, cell.z * 0.43)] as Array[Vector3], "", dark, FILM)
			for i in 0 if hide.contains("o") else 8:
				# Verpackte Stücke in zwei Reihen
				_body(Vector3(cell.x * 0.2, h * 0.2, cell.z * 0.38), foot + Vector3((i % 4 - 1.5) * cell.x * 0.22, h * 0.86, (i / 4 - 0.5) * cell.z * 0.42), {}, paper, FILM, 0.0, "u")
		"giesskanne":
			_lathe(foot + Vector3(-cell.x * 0.08, 0, 0), [[r * 0.72, 0.0, r * 0.62, h * 0.62, tint, PAPER], [r * 0.62, h * 0.62, r * 0.4, h * 0.7, tint, PAPER], [r * 0.4, h * 0.7, 0.0, h * 0.66, tint * 0.4, PAPER]])
			for side: float in [-1.0, 1.0]:
				# Aufkleber vorn und hinten
				var axis := foot + Vector3(-cell.x * 0.08, 0, 0)
				var wide := r * 0.34 * side
				_quad([axis + Vector3(-wide, h * 0.14, side * r * 0.73), axis + Vector3(-wide, h * 0.5, side * r * 0.67), axis + Vector3(wide, h * 0.5, side * r * 0.67), axis + Vector3(wide, h * 0.14, side * r * 0.73)] as Array[Vector3], "label", tint, PAPER)
			_note_panel("label", Vector2(r * 0.68, h * 0.36))
			# Tülle und Henkel
			_body(Vector3(r * 0.16, h * 0.62, r * 0.16), foot + Vector3(cell.x * 0.285, h * 0.45, 0), {}, tint, PAPER, 0.0, "", 0, func(at: Vector3, half: Vector3) -> Vector3: return at + Vector3(at.y * 0.7, 0, 0))
			_body(Vector3(r * 0.36, h * 0.1, r * 0.36), foot + Vector3(cell.x * 0.44, h * 0.78, 0), {}, cap, PAPER, r * 0.05)
			_body(Vector3(r * 0.9, h * 0.07, r * 0.14), foot + Vector3(-cell.x * 0.1, h * 0.965, 0), {}, tint, PAPER, 0.0)
			for side: float in [-1.0, 1.0]:
				_body(Vector3(r * 0.1, h * 0.34, r * 0.14), foot + Vector3(-cell.x * 0.1 + side * r * 0.4, h * 0.79, 0), {}, tint, PAPER, 0.0)
		"eier":
			var top := not hide.contains("o")
			var tall := h * (0.8 if top else 0.99)
			_body(Vector3(cell.x * 0.98, tall, cell.z * 0.96), foot + Vector3(0, tall / 2, 0), {"v": "label", "h": "label"}, tint, BOARD, 0.006, "u" if top else "uo")
			if top:
				for i in 10:
					var dome := foot + Vector3((i % 5 - 2) * cell.x * 0.185, h * 0.78, (i / 5 - 0.5) * cell.z * 0.44)
					_lathe(dome, [[cell.x * 0.085, 0.0, cell.x * 0.06, h * 0.17, tint, BOARD], [cell.x * 0.06, h * 0.17, 0.0, h * 0.22, tint, BOARD]], 8)
	rings = rings.filter(func(ring: Array) -> bool: return maxf(ring[1], ring[3]) > from * h)
	if hide.contains("o") and _look.item != "rolle":
		# Unter der nächsten Lage sieht man nur den Mantel.
		rings = rings.filter(func(ring: Array) -> bool: return ring[2] > 0.0)
	_lathe(foot, rings, 10 if _look.item in ["flasche", "rolle"] else 18 if _look.item in ["fass", "laib", "ballon"] else 16 if _look.item == "reifen" else 8 if _look.item in ["hase", "tanne", "teekanne", "waffel"] else 10 if _look.item in ["kaktus", "strauss", "topf"] else 12, 0.12 if _look.item == "kuerbis" else 0.16 if _look.item == "gugelhupf" else 0.0, 0.7 / h if _look.item == "gugelhupf" else 0.0)


## Oben zusammengedrückt und unten voll.
static func _bag(at: Vector3, half: Vector3) -> Vector3:
	var t := (at.y / half.y + 1.0) / 2.0
	return Vector3(at.x * (1.0 - 0.1 * t), at.y, at.z * (1.0 - 0.45 * t * t))


func _carton(size: Vector3) -> void:
	const LIFT := 0.0006
	var high := size.y - LIFT
	_body(Vector3(size.x, high, size.z), Vector3(0, high / 2, 0), {"v": "front", "h": "front", "l": "side", "r": "side"}, _look.board, BOARD, SOFT, "", 5 if _crushed else 0)
	# Klebeband über dem Stoß, ein Stück um die Kante herum
	var x := size.x / 2 - SOFT
	var tape := minf(0.024, size.z * 0.12)
	_quad([Vector3(-x, size.y, tape), Vector3(-x, size.y, -tape), Vector3(x, size.y, -tape), Vector3(x, size.y, tape)], "", TAPE, FILM)


## Offener Karton mit Ware darin. back: Höhe der Rückwand als Anteil; vorn gilt look.low.
func _open_box(size: Vector3, back: float) -> void:
	const FLOOR := 0.003
	var w := size.x / 2
	var d := size.z / 2
	var low: float = size.y * _look.low
	var high := size.y * back
	var board: Color = _look.board
	var dark := board * 0.55
	_note_panel("front", Vector2(size.x, low))
	_note_panel("side", Vector2(size.z, high))
	_quad([Vector3(-w, 0, d), Vector3(-w, low, d), Vector3(w, low, d), Vector3(w, 0, d)], "front", board, BOARD)
	_quad([Vector3(w, 0, d - 0.003), Vector3(w, low, d - 0.003), Vector3(-w, low, d - 0.003), Vector3(-w, 0, d - 0.003)], "", dark, BOARD)
	_quad([Vector3(w, 0, -d), Vector3(w, high, -d), Vector3(-w, high, -d), Vector3(-w, 0, -d)], "front" if back < 1.0 else "", board, BOARD)
	_quad([Vector3(-w, 0, -d + 0.003), Vector3(-w, high, -d + 0.003), Vector3(w, high, -d + 0.003), Vector3(w, 0, -d + 0.003)], "", dark, BOARD)
	_quad([Vector3(-w, 0, -d), Vector3(-w, 0, d), Vector3(w, 0, d), Vector3(w, 0, -d)], "", board, BOARD)
	# Seiten: vorn niedrig, dann schräg hoch zur Rückwand
	var knee := d * 0.35
	for side: float in [-1.0, 1.0]:
		var ways: Array = [[d, low, knee, high], [knee, high, -d, high]]
		for way: Array in ways:
			for skin in 2:
				var x := side * (w - skin * 0.003)
				var corners: Array[Vector3] = [Vector3(x, 0, way[0]), Vector3(x, way[1], way[0]), Vector3(x, way[3], way[2]), Vector3(x, 0, way[2])]
				var spots: Array[Vector2] = []
				for corner in corners:
					spots.append(Vector2(0.5 - side * corner.z / size.z, 1.0 - corner.y / high))
				if (side < 0.0) != (skin == 1):
					corners = [corners[3], corners[2], corners[1], corners[0]]
					spots = [spots[3], spots[2], spots[1], spots[0]]
				_quad(corners, "side" if skin == 0 else "", board if skin == 0 else dark, BOARD, spots)
	var room := Vector3(size.x - 0.008, size.y * (1.0 if back < 1.0 else 0.965) - FLOOR, size.z - 0.008)
	_items(room, Vector3(0, FLOOR, 0), FILM if _look.form == "tablett" else PAPER)


## Runde Ware, von bedruckter Schrumpffolie zusammengehalten.
func _wrapped(size: Vector3) -> void:
	# Etwas schmaler, sonst flimmern Folie und Ware ineinander.
	_items(size * Vector3(0.985, 1, 0.985), Vector3.ZERO, PAPER)
	var grid: Vector3i = _look.grid
	var r := minf(size.x / grid.x, size.z / grid.z) / 2.0
	var band: Vector2 = _look.get("band", Vector2(0.06, 0.56)) * size.y
	var w := size.x / 2 - r
	var d := size.z / 2 - r
	_note_panel("front", Vector2(w * 2 + r, band.y - band.x))
	_note_panel("side", Vector2(d * 2 + r, band.y - band.x))
	# Umriss mit runden Ecken; jede Seite reicht bis zur Mitte der Ecke.
	const TURNS := 3
	for side in 4:
		var region := "front" if side % 2 == 0 else "side"
		var out := Basis(Vector3.UP, side * PI / 2)
		var wide := w if side % 2 == 0 else d
		var deep := d if side % 2 == 0 else w
		var spots: Array[Vector3] = []
		for end: float in [-1.0, 1.0]:
			for i in TURNS + 1:
				var angle := end * PI / 4 * (1.0 - float(i) / TURNS if end < 0.0 else float(i) / TURNS)
				spots.append(Vector3(end * wide, 0, deep) + Vector3(sin(angle), 0, cos(angle)) * r)
		var part := _part()
		var base := part.points.size()
		var reach := spots[-1].x
		for i in spots.size():
			var middle := Vector3(-wide if i <= TURNS else wide, 0, deep)
			for end in 2:
				# Oben und unten legt sich die Folie an.
				_point(out * (spots[i] + Vector3.UP * band[end]), out * (spots[i] - middle).normalized(), _uv(region, Vector2((spots[i].x / reach + 1.0) / 2.0, 1.0 - end)), _ink(region, _look.paper, FILM))
		for i in spots.size() - 1:
			var corner := base + i * 2
			part.indices.append_array([corner, corner + 1, corner + 3, corner, corner + 3, corner + 2])
	# Zwischen den Rundungen spannt sich die Folie oben zu.
	var y := band.y - 0.004
	_quad([Vector3(-w - r * 0.6, y, d + r * 0.6), Vector3(-w - r * 0.6, y, -d - r * 0.6), Vector3(w + r * 0.6, y, -d - r * 0.6), Vector3(w + r * 0.6, y, d + r * 0.6)], "", _look.paper * 0.7, FILM)


## Weißer Karton für sechs Flaschen: vorn und hinten oben in der Mitte ein halbrunder Ausschnitt.
func _wine_box(size: Vector3) -> void:
	const STEPS := 12
	const DEEP := 0.014
	var w := size.x / 2
	var d := size.z / 2
	var h := size.y
	var r := size.x * 0.36
	var board: Color = _look.board
	_note_panel("front", Vector2(size.x, h))
	_body(size, Vector3(0, h / 2, 0), {"l": "side", "r": "side"}, board, BOARD, 0.0, "vh", 3 if _crushed else 0)
	for side: float in [1.0, -1.0]:
		var spots := PackedVector2Array([Vector2(-w, h)])
		for i in STEPS + 1:
			var angle := PI * (1.0 - float(i) / STEPS)
			spots.append(Vector2(cos(angle) * r, h - sin(angle) * r))
		spots.append(Vector2(w, h))
		for i in spots.size() - 1:
			var a := spots[i]
			var b := spots[i + 1]
			if a.x == b.x:
				continue
			var corners: Array[Vector3] = [Vector3(a.x, 0, d), Vector3(a.x, a.y, d), Vector3(b.x, b.y, d), Vector3(b.x, 0, d)]
			var uvs: Array[Vector2] = []
			for corner in corners:
				uvs.append(Vector2(corner.x / size.x + 0.5, 1.0 - corner.y / h))
			for j in 4:
				corners[j] *= Vector3(side, 1, side)
			_quad(corners, "front", board, BOARD, uvs)
			# Schnittkante der Pappe
			if i > 0 and i < spots.size() - 2:
				_quad([corners[1], corners[1] - Vector3(0, 0, side * DEEP * 0.3), corners[2] - Vector3(0, 0, side * DEEP * 0.3), corners[2]], "", KRAFT, BOARD)
	# Trennwand, damit man nicht hindurchsieht
	var dark := KRAFT * 0.45
	var top := h * (0.8 if _crushed else 1.0)
	for side: float in [1.0, -1.0]:
		_quad([Vector3(-w * side, h - r * 1.2, 0), Vector3(-w * side, top, 0), Vector3(w * side, top, 0), Vector3(w * side, h - r * 1.2, 0)], "", dark, BOARD)
	_items(Vector3(size.x, h * 0.985, size.z) - Vector3(DEEP, 0, DEEP), Vector3.ZERO, PAPER, 0.62)


## Kunststoffkasten: geschlossener Sockel, vier Eckpfosten, Griffrand.
func _bottle_crate(size: Vector3) -> void:
	const WALL := 0.012
	var low: float = size.y * _look.low
	var rim := size.y * 0.13
	var board: Color = _look.board
	var w := size.x / 2 - WALL / 2
	var d := size.z / 2 - WALL / 2
	for side: float in [-1.0, 1.0]:
		_body(Vector3(size.x, low, WALL), Vector3(0, low / 2, side * d), {"v": "front"} if side > 0.0 else {"h": "front"}, board, PAPER)
		_body(Vector3(WALL, low, size.z - WALL * 2), Vector3(side * w, low / 2, 0), {"r": "side"} if side > 0.0 else {"l": "side"}, board, PAPER)
		_body(Vector3(size.x, rim, WALL), Vector3(0, size.y - rim / 2, side * d), {}, board, PAPER, 0.003)
		_body(Vector3(WALL, rim, size.z - WALL * 2), Vector3(side * w, size.y - rim / 2, 0), {}, board, PAPER)
		for end: float in [-1.0, 1.0]:
			_body(Vector3(0.045, size.y - low - rim, WALL), Vector3(side * (size.x / 2 - 0.0225), (size.y + low - rim) / 2, end * d), {}, board, PAPER, 0.0, "ou")
			_body(Vector3(WALL, size.y - low - rim, 0.045), Vector3(side * w, (size.y + low - rim) / 2, end * (size.z / 2 - 0.0225)), {}, board, PAPER, 0.0, "ou")
	_quad([Vector3(-w, 0.006, d), Vector3(-w, 0.006, -d), Vector3(w, 0.006, -d), Vector3(w, 0.006, d)], "", board * 0.6, PAPER)
	_quad([Vector3(-w, 0, -d), Vector3(-w, 0, d), Vector3(w, 0, d), Vector3(w, 0, -d)], "", board, PAPER)
	_items(Vector3(size.x - WALL * 2, size.y * 0.93, size.z - WALL * 2), Vector3(0, 0.007, 0), PAPER, 0.45)


## Liegender Sack mit Naht an beiden Enden, der Aufdruck liegt oben.
func _sack(size: Vector3) -> void:
	var fin := 0.022
	var body := Vector3(size.x, size.y, size.z - fin * 2)
	_body(body, Vector3(0, size.y / 2, 0), {"o": "front", "u": "front"}, _look.paper, FILM, 0.02, "", 5, func(at: Vector3, half: Vector3) -> Vector3:
		var u := absf(at.x / half.x)
		var v := absf(at.z / half.z)
		var full := lerpf(0.16, 1.0, sqrt(maxf(1.0 - pow(v, 5.0), 0.0))) * lerpf(0.5, 1.0, sqrt(maxf(1.0 - pow(u, 6.0), 0.0)))
		# Unten liegt er platt auf, die Füllung zeichnet sich in flachen Beulen ab.
		var lump := 1.0 - 0.05 * absf(sin(at.x * 31.0) * sin(at.z * 23.0 + 1.0))
		return Vector3(at.x * (1.0 - 0.07 * pow(v, 4.0)), (at.y + half.y) * full * lump - half.y, at.z))
	for side: float in [-1.0, 1.0]:
		_body(Vector3(size.x * 0.92, 0.004, fin * 1.6), Vector3(0, size.y * 0.08, side * (size.z / 2 - fin * 0.8)), {}, _look.accent, PAPER)
