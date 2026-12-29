class_name Wing
extends Node3D
## Zweite Halle im Nordwesten: wächst mit dem Ausbau &"fluegel" abschnittsweise nach Norden, eine
## Förderbrücke verbindet sie über die Ringstraße mit der Haupthalle. Die Rampen liegen außen,
## im Hof rangieren die Lkw.

const EAST := -38.4
const WIDTH := 24.0
const SOUTH := -8.0
## Länge und Zahl der Abschnitte.
const SECTION := 10.4
const SECTIONS := 5
const HEIGHT := 8.4
## Wandleuchten zum Hof, je Abschnitt.
const LAMPS: Array[float] = [-3.1, 2.1]
const BRIDGE_Z := -13.2
const BRIDGE_LOW := 4.75
## Hier bleibt alles frei: Bauplatz, Halle, Rampen und Auflieger.
const PLOT := Rect2(EAST - WIDTH - 17.0, SOUTH - SECTION * SECTIONS - 1.0, WIDTH + 18.0, SECTION * SECTIONS + 2.0)

## Zufahrt vom Parkplatz zu den Rampen.
const APPROACH := Rect2(EAST - WIDTH - 3.6, SOUTH, 4.6, 4.0)

var built := 0

var _end: Node3D
var _sign: Node3D
var _trailer_mesh: ArrayMesh


func _ready() -> void:
	var geo := Geo.new()
	var area := Rect2(EAST - WIDTH - 0.5, SOUTH - SECTION * SECTIONS - 0.5, WIDTH + 1.0, SECTION * SECTIONS + 1.0)
	geo.sheet(Grounds.earth(area, Color(0.5, 0.42, 0.32), 0.0, 0.0), area.size,
			Vector3(area.get_center().x, -0.003, area.get_center().y), Vector3(-90, 0, 0))
	var plot := geo.instance(self, "Plot")
	plot.layers = Layers.OUTDOOR
	plot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sign = Node3D.new()
	_sign.position = Vector3(EAST + 0.7, 0, SOUTH - 5.0)
	add_child(_sign)
	var board := Geo.new()
	board.box(Geo.paint(Site.color("sign")), Vector3(0.08, 1.7, 4.2), Vector3(0, 1.9, 0), Vector3.ZERO, 0.02)
	for side: float in [-1.6, 1.6]:
		board.box(Geo.material(Color(0.5, 0.52, 0.54), 0.45, 0.6), Vector3(0.08, 2.7, 0.08), Vector3(-0.08, 1.35, side))
	board.instance(_sign, "Board").layers = Layers.OUTDOOR
	Geo.sign_text(_sign, "HIER ENTSTEHT", Vector3(0.05, 2.25, 0), Lettering.GATE, Color.WHITE, 90.0).shaded = true
	Geo.sign_text(_sign, "HALLE 2", Vector3(0.05, 1.65, 0), Lettering.HALL, Color.WHITE, 90.0).shaded = true
	_finish()


## Baut bis zu dieser Zahl von Abschnitten. Mit `rise` wächst der neue aus dem Boden.
func grow(sections: int, rise := false) -> void:
	while built < mini(sections, SECTIONS):
		var part := _section(built)
		add_child(part)
		built += 1
		if rise:
			part.scale.y = 0.02
			part.create_tween().tween_property(part, "scale:y", 1.0, 1.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			for x: float in [EAST - 2.0, EAST - WIDTH + 2.0]:
				Dust.puff(self, Vector3(x, 0, _middle(built - 1)), Vector2(2.0, SECTION))
	# Beim Laden steht die Halle schon, bevor das Schild gebaut ist: Dann holt _ready das nach.
	if _sign:
		_finish()


func _finish() -> void:
	_sign.visible = built == 0
	if built > 0:
		_close_end()


static func _middle(index: int) -> float:
	return SOUTH - SECTION * (index + 0.5)


func _section(index: int) -> Node3D:
	var part := Node3D.new()
	part.name = "Section%d" % index
	part.position = Vector3(EAST - WIDTH / 2, 0, _middle(index))
	var wall := Geo.textured("panel", Color(0.86, 0.87, 0.88), 0.25)
	var plinth := Geo.textured("concrete", Color(0.45, 0.46, 0.47), 0.3)
	var blue := Geo.paint(Site.color("wall"))
	var roof := Geo.material(Color(0.8, 0.81, 0.82), 0.95)
	var pane := Site.lit_pane(HEIGHT - 0.4)
	var steel := Geo.material(Color(0.55, 0.57, 0.59), 0.5, 0.5)
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.9)
	var door := Geo.textured("shutter", Color(0.8, 0.82, 0.84), 0.5)
	var line := Geo.material(Color(0.8, 0.8, 0.77), 0.8)
	var half := WIDTH / 2
	var geo := Geo.new()
	geo.box(wall, Vector3(WIDTH, HEIGHT - 0.3, SECTION), Vector3(0, (HEIGHT - 0.3) / 2, 0))
	geo.box(roof, Vector3(WIDTH - 0.5, 0.1, SECTION), Vector3(0, HEIGHT - 0.26, 0))
	for side: float in [-1.0, 1.0]:
		geo.box(plinth, Vector3(0.1, 0.9, SECTION), Vector3(side * half, 0.45, 0))
		geo.box(blue, Vector3(0.3, 0.5, SECTION), Vector3(side * half, HEIGHT - 0.2, 0))
	# Hofseite: Fensterband mit Pfosten, blauer Streifen
	geo.box(pane, Vector3(0.08, 1.5, SECTION - 1.6), Vector3(half + 0.01, 5.4, 0))
	for i in 5:
		geo.box(steel, Vector3(0.14, 1.5, 0.08), Vector3(half + 0.02, 5.4, (i - 2) * 2.2))
	geo.box(blue, Vector3(0.05, 0.35, SECTION), Vector3(half + 0.02, 1.4, 0))
	_dress_front(geo, half, index)
	if Site.value("night"):
		_light_up(part, geo, half)
	# Solar und eine Lichtkuppel
	var shade := Geo.material(Color(0.5, 0.52, 0.55), 0.9)
	for row in 5:
		for i in 3:
			if row == 2 and i == index % 3:
				geo.box(steel, Vector3(2.6, 0.8, 1.5), Vector3((i - 1) * 7.6, HEIGHT + 0.1, 0), Vector3.ZERO, 0.05)
				continue
			var at := Vector3((i - 1) * 7.6, HEIGHT + 0.15, (row - 2) * 1.95)
			geo.sheet(shade, Vector2(6.6, 0.5), at + Vector3(0, -0.15, -0.75), Vector3(-90, 0, 0))
			geo.sheet(Hall.solar(), Vector2(6.6, 1.15), at, Vector3(-78, 0, 0))
	# Außenseite: zwei Rampen, davor Asphalt mit Stellplätzen
	geo.box(Geo.asphalt(), Vector3(16.0, 0.02, SECTION), Vector3(-half - 8.0, -0.012, 0))
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	part.add_child(body)
	Geo.collider(body, Vector3(WIDTH, HEIGHT, SECTION), Vector3(0, HEIGHT / 2, 0))
	if _trailer_mesh == null:
		_trailer_mesh = Grounds.trailer()
	for i in 2:
		var z := (i - 0.5) * SECTION / 2
		geo.box(dark, Vector3(0.5, 3.9, 3.3), Vector3(-half - 0.1, 2.2, z))
		geo.box(door, Vector3(0.1, 2.9, 2.7), Vector3(-half - 0.34, 2.35, z))
		geo.box(blue, Vector3(0.08, 0.8, 0.8), Vector3(-half - 0.03, 4.9, z))
		geo.box(line, Vector3(14.0, 0.004, 0.12), Vector3(-half - 7.5, 0.0, z + SECTION / 4))
		# Hier und da ist eine Rampe gerade leer.
		if (index * 2 + i) % 5 == 3:
			continue
		var trailer := MeshInstance3D.new()
		trailer.mesh = _trailer_mesh
		trailer.position = Vector3(-half - 0.4 - Grounds.TRAILER.z / 2, 0, z)
		trailer.rotation.y = PI / 2
		trailer.layers = Layers.OUTDOOR
		part.add_child(trailer)
		Geo.collider(body, Vector3(Grounds.TRAILER.z, 4.0, Grounds.TRAILER.x), trailer.position + Vector3(0, 2.0, 0), "Trailer")
	if index == 0:
		# Zufahrt über den Parkplatz, mit abgesenktem Bordstein
		var gap := Grounds.PARKING.position.y - SOUTH
		geo.box(Geo.asphalt(), Vector3(4.6, 0.02, gap), Vector3(-half - 1.3, -0.012, SECTION / 2 + gap / 2))
		geo.box(plinth, Vector3(4.6, 0.15, 0.5), Vector3(-half - 1.3, 0.045, SECTION / 2 + gap))
		_bridge(geo, half, wall, blue, Site.lit_pane(Hall.HEIGHT - 0.3, BRIDGE_LOW, 2.5, false), steel)
		geo.box(blue, Vector3(WIDTH + 0.3, 0.5, 0.3), Vector3(0, HEIGHT - 0.2, SECTION / 2))
		geo.box(plinth, Vector3(WIDTH, 0.9, 0.1), Vector3(0, 0.45, SECTION / 2))
		Geo.sign_text(part, "HALLE 2", Vector3(0, 5.2, SECTION / 2 + 0.04), Lettering.FACADE, Site.color("wall")).shaded = true
	geo.instance(part, "Mesh", true).layers = Layers.OUTDOOR
	# Ein Schatten je Abschnitt statt einem je Material
	for node: Node in part.get_children():
		if node is MeshInstance3D:
			Geo.join_shadow(node, false)
	return part


## Nachts: Lichtkegel unter den Wandleuchten und Strahler über den beiden Rampen.
func _light_up(part: Node3D, geo: Geo, face: float) -> void:
	for z: float in LAMPS:
		Grounds.flood(part, Vector3(face + 0.45, 3.65, z), Vector3(0.16, -1, 0), 62.0, 9.0, Color(1.0, 0.82, 0.56), 7.0)
	var steel := Geo.material(Color(0.42, 0.44, 0.46), 0.5, 0.6)
	var lens := Geo.material(Color(0.9, 0.95, 1.0), 0.3, 0.0, 9.0)
	geo.box(steel, Vector3(0.9, 0.08, 0.08), Vector3(-face - 0.45, 6.5, 0))
	geo.box(steel, Vector3(0.34, 0.12, 0.7), Vector3(-face - 0.95, 6.45, 0), Vector3(0, 0, 18), 0.02)
	geo.box(lens, Vector3(0.26, 0.02, 0.6), Vector3(-face - 0.97, 6.385, 0), Vector3(0, 0, 18))
	Grounds.flood(part, Vector3(-face - 1.0, 6.3, 0), Vector3(-0.75, -1, 0), 64.0, 24.0, Color(0.86, 0.92, 1.0), 12.0)


## Hofseite: Fallrohre, Lüftungsgitter, Wandleuchten, Nottür mit Vordach und ein Kiesstreifen.
func _dress_front(geo: Geo, face: float, index: int) -> void:
	var zinc := Geo.material(Color(0.5, 0.52, 0.54), 0.45, 0.55)
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.8)
	var pale := Geo.material(Color(0.72, 0.73, 0.73), 0.6)
	var night: bool = Site.value("night")
	var lamp := Geo.material(Color(1.0, 0.86, 0.62), 0.4, 0.0, 9.0) if night else Geo.material(Color(0.85, 0.87, 0.88), 0.2)
	var gravel := Geo.textured("concrete", Color(0.36, 0.35, 0.33), 1.4)
	geo.box(gravel, Vector3(0.6, 0.05, SECTION), Vector3(face + 0.35, 0.0, 0))
	geo.box(pale, Vector3(0.08, 0.12, SECTION), Vector3(face + 0.68, 0.02, 0))
	# Dachrinne mit Fallrohr am Rand des Abschnitts
	geo.box(zinc, Vector3(0.16, 0.14, SECTION), Vector3(face + 0.22, HEIGHT - 0.5, 0), Vector3.ZERO, 0.03)
	var pipe := SECTION / 2 - 0.35
	geo.rod(zinc, 0.07, Vector3(face + 0.17, 0.25, pipe), Vector3(face + 0.17, HEIGHT - 0.5, pipe), 12)
	geo.rod(zinc, 0.07, Vector3(face + 0.17, 0.27, pipe), Vector3(face + 0.42, 0.08, pipe), 12)
	for i in 4:
		geo.box(dark, Vector3(0.18, 0.05, 0.2), Vector3(face + 0.1, 1.2 + i * 1.9, pipe))
	for z: float in LAMPS:
		geo.box(dark, Vector3(0.12, 0.1, 0.36), Vector3(face + 0.1, 3.75, z), Vector3.ZERO, 0.02)
		geo.box(lamp, Vector3(0.09, 0.02, 0.3), Vector3(face + 0.1, 3.69, z))
	geo.box(zinc, Vector3(0.08, 0.95, 1.5), Vector3(face + 0.05, 2.75, 3.6), Vector3.ZERO, 0.015)
	geo.box(dark, Vector3(0.02, 0.8, 1.35), Vector3(face + 0.085, 2.75, 3.6))
	for i in 8:
		geo.box(zinc, Vector3(0.05, 0.02, 1.35), Vector3(face + 0.1, 2.42 + i * 0.095, 3.6), Vector3(0, 0, -30))
	if index % 2 == 0:
		# Nottür mit Vordach und Trittstufe
		geo.box(dark, Vector3(0.05, 2.2, 1.12), Vector3(face + 0.03, 1.15, -0.5))
		geo.box(pale, Vector3(0.07, 2.1, 1.0), Vector3(face + 0.05, 1.13, -0.5), Vector3.ZERO, 0.01)
		geo.box(dark, Vector3(0.05, 0.04, 0.2), Vector3(face + 0.11, 1.1, -0.15), Vector3.ZERO, 0.01)
		geo.box(Geo.material(Color(0.05, 0.75, 0.32), 0.4, 0.0, 2.2) if night else Geo.paint(Color(0.02, 0.45, 0.22)), Vector3(0.02, 0.2, 0.42), Vector3(face + 0.04, 2.42, -0.5))
		geo.box(zinc, Vector3(0.85, 0.05, 1.5), Vector3(face + 0.42, 2.72, -0.5), Vector3(0, 0, -6), 0.01)
		geo.box(gravel, Vector3(0.9, 0.12, 1.4), Vector3(face + 0.45, 0.05, -0.5))
	else:
		# Klimagerät auf Konsolen
		geo.box(pale, Vector3(0.42, 0.85, 1.05), Vector3(face + 0.36, 2.55, -0.5), Vector3.ZERO, 0.03)
		geo.cylinder(dark, 0.33, 0.02, Vector3(face + 0.575, 2.55, -0.5), Vector3(0, 0, 90), -1.0, 24)
		geo.ring(zinc, 0.33, 0.02, Vector3(face + 0.585, 2.55, -0.5), Vector3(0, 0, 90))
		for z: float in [-0.9, -0.1]:
			geo.box(zinc, Vector3(0.6, 0.05, 0.05), Vector3(face + 0.3, 2.1, z))
		geo.rod(zinc, 0.03, Vector3(face + 0.1, 2.9, -0.5), Vector3(face + 0.1, 4.6, -0.5), 8)


## Geschlossene Brücke bis an die Westwand der Haupthalle, hoch genug für die Lkw darunter.
func _bridge(geo: Geo, from: float, wall: Material, blue: Material, pane: Material, steel: Material) -> void:
	var length := Hall.WEST - 0.3 - EAST
	var z := BRIDGE_Z - _middle(0)
	var x := from + length / 2
	var tall := Hall.HEIGHT - 0.15 - BRIDGE_LOW
	geo.box(wall, Vector3(length, tall, 2.6), Vector3(x, BRIDGE_LOW + tall / 2, z))
	for side: float in [-1.0, 1.0]:
		geo.box(pane, Vector3(length - 0.8, 0.9, 0.06), Vector3(x, BRIDGE_LOW + 1.25, z + side * 1.31))
		geo.box(blue, Vector3(length, 0.28, 0.1), Vector3(x, BRIDGE_LOW + 0.14, z + side * 1.31))
		for i in 7:
			geo.box(steel, Vector3(0.08, 0.9, 0.12), Vector3(from + 0.4 + i * (length - 0.8) / 6.0, BRIDGE_LOW + 1.25, z + side * 1.31))
		# Stützen neben der Fahrbahn, nie darauf
		geo.box(steel, Vector3(0.3, BRIDGE_LOW, 0.3), Vector3(Hall.WEST - 1.6 - EAST + from, BRIDGE_LOW / 2, z + side * 1.0))


## Nordwand des letzten Abschnitts.
func _close_end() -> void:
	if _end:
		_end.queue_free()
	var at := SOUTH - SECTION * built
	var geo := Geo.new()
	var blue := Geo.paint(Site.color("wall"))
	geo.box(blue, Vector3(WIDTH + 0.3, 0.5, 0.3), Vector3(EAST - WIDTH / 2, HEIGHT - 0.2, at))
	geo.box(blue, Vector3(WIDTH, 0.35, 0.05), Vector3(EAST - WIDTH / 2, 1.4, at - 0.02))
	_end = geo.instance(self, "End")
	(_end as MeshInstance3D).layers = Layers.OUTDOOR
