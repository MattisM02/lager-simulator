class_name Landmarks
extends Node3D
## Was man vom Hof aus hinter den Nachbarhallen sieht: am Hafen Kräne und ein Schiff, am
## Güterbahnhof ein Viadukt mit Zug, am Flughafen Turm und Landebahn, am Autobahnkreuz eine Brücke.

const SHORE := -140.0
const REACH := 420.0
## So weit trägt der Schall von Zug, Flugzeug und Schiffshorn.
const EARSHOT := 380.0
## Pause zwischen zwei Signalen des Schiffs in Sekunden.
const HORN_PAUSE := Vector2(70.0, 140.0)
const BOXES: Array[Color] = [
	Color(0.55, 0.09, 0.05), Color(0.04, 0.2, 0.42), Color(0.7, 0.36, 0.04), Color(0.05, 0.32, 0.22),
	Color(0.5, 0.52, 0.54), Color(0.35, 0.05, 0.14),
]

var _geo := Geo.new()
var _rng := RandomNumberGenerator.new()
## Was sich bewegt: {node, speed, pause, wait}. Fährt nach +X und fängt nach der Pause links wieder an.
var _movers: Array[Dictionary] = []
var _noise: AudioStreamPlayer3D
var _horn: AudioStreamPlayer3D
var _horn_wait := 25.0


func _ready() -> void:
	_rng.seed = 5
	match Site.value("name"):
		"Hafen":
			_build_harbour()
		"Güterbahnhof":
			_build_railway()
		"Flughafen":
			_build_airport()
		"Autobahnkreuz":
			_build_bridge()
		_:
			return
	_show(_geo, self)


func _process(delta: float) -> void:
	for mover in _movers:
		if mover.wait > 0.0:
			mover.wait -= delta
			continue
		var node: Node3D = mover.node
		node.position.x += mover.speed * delta
		if node.position.x > REACH:
			node.position.x = -REACH
			mover.wait = mover.pause
		if mover.has("lands"):
			node.position.y = _glide(node.position.x)
	var camera := get_viewport().get_camera_3d()
	if camera:
		_sound(camera.global_position, delta)


func _sound(ear: Vector3, delta: float) -> void:
	# Durch die Hallenwand kommt nur ein leises Rauschen.
	var muffle := 0.25 if ear.x > Hall.WEST and ear.x < Hall.EAST and ear.z > Hall.NORTH and ear.y < Hall.HEIGHT else 1.0
	if _noise:
		var mover := _movers[0]
		var front: Vector3 = mover.node.position
		# Bei langen Zügen und auf der Brücke zählt die Stelle, die dem Ohr am nächsten ist.
		_noise.global_position = Vector3(ear.x if mover.length == INF else clampf(ear.x, front.x - mover.length, front.x), front.y, front.z)
		_noise.pitch_scale = 0.8 if mover.has("lands") and front.y < 3.0 else 1.0
		Noises.set_level(_noise, mover.loud * muffle if mover.wait <= 0.0 else 0.0)
	if _horn:
		_horn_wait -= delta
		if _horn_wait <= 0.0:
			_horn_wait = _rng.randf_range(HORN_PAUSE.x, HORN_PAUSE.y)
			Noises.set_level(_horn, 0.55 * muffle)


## Sinkflug bis zum Aufsetzen, danach rollt die Maschine aus.
static func _glide(x: float) -> float:
	return 2.6 + maxf(110.0 - x, 0.0) * 0.15


func _show(geo: Geo, parent: Node3D) -> void:
	var shown := geo.instance(parent)
	shown.layers = Layers.OUTDOOR
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_mover(geo: Geo, at: Vector3, speed: float, pause: float) -> Dictionary:
	var node := Node3D.new()
	node.position = at
	add_child(node)
	_show(geo, node)
	var mover := {"node": node, "speed": speed, "pause": pause, "wait": 0.0}
	_movers.append(mover)
	return mover


## Dauergeräusch des ersten Fahrzeugs. length: so weit reicht es hinter dessen Spitze zurück.
func _add_noise(id: StringName, mover: Dictionary, length: float, loud: float) -> void:
	mover.length = length
	mover.loud = loud
	_noise = Noises.loop(self, id, EARSHOT)


func _box_color() -> Material:
	return Geo.material(BOXES[_rng.randi() % BOXES.size()], 0.7)


func _build_harbour() -> void:
	var water := Geo.material(Color(0.025, 0.075, 0.09), 0.12, 0.25)
	var quay := Geo.material(Color(0.36, 0.36, 0.35), 0.95)
	_geo.sheet(water, Vector2(REACH * 2, 260), Vector3(0, 0.05, SHORE - 162), Vector3(-90, 0, 0))
	_geo.box(quay, Vector3(REACH * 2, 0.5, 32), Vector3(0, 0.1, SHORE - 16))
	for x: float in [-150.0, -62.0, 4.0, 72.0, 160.0]:
		_crane(Vector3(x, 0.3, SHORE - 21))
	# Containerstapel auf dem Kai
	for i in 34:
		var x := -200.0 + i * 12.6
		for level in _rng.randi_range(1, 4):
			_geo.box(_box_color(), Vector3(12.1, 2.55, 2.4), Vector3(x, 1.65 + level * 2.6, SHORE - 6))
	var ship := Geo.new()
	_ship(ship)
	var mover := _add_mover(ship, Vector3(-30, 0, SHORE - 64), 1.6, 0.0)
	_horn = Noises.loop(mover.node, &"horn", EARSHOT)


## Containerbrücke: Portal, Ausleger übers Wasser und Abspannung.
func _crane(at: Vector3) -> void:
	var steel := Geo.paint(Site.color("sign").lightened(0.1))
	var light := Geo.material(Color(0.85, 0.86, 0.85), 0.6)
	for x: float in [-9.0, 9.0]:
		for z: float in [-9.0, 9.0]:
			_geo.box(steel, Vector3(1.5, 36, 1.5), at + Vector3(x, 18, z))
		_geo.box(steel, Vector3(1.3, 1.6, 18), at + Vector3(x, 13, 0))
		_geo.rod(steel, 0.45, at + Vector3(x, 14, 9), at + Vector3(x, 35, -9), 6)
		_geo.rod(steel, 0.7, at + Vector3(x, 36, -9), at + Vector3(0, 56, -6), 6)
	_geo.box(steel, Vector3(19.5, 1.8, 1.5), at + Vector3(0, 35, 9))
	_geo.box(steel, Vector3(19.5, 1.8, 1.5), at + Vector3(0, 35, -9))
	for x: float in [-2.2, 2.2]:
		_geo.box(steel, Vector3(0.9, 2.0, 76), at + Vector3(x, 37, -19))
		_geo.rod(light, 0.22, at + Vector3(0, 56, -6), at + Vector3(x, 38, -54), 6)
		_geo.rod(light, 0.22, at + Vector3(0, 56, -6), at + Vector3(x, 38, -30), 6)
		_geo.rod(light, 0.22, at + Vector3(0, 56, -6), at + Vector3(x, 38, 17), 6)
	_geo.box(light, Vector3(7, 4.5, 9), at + Vector3(0, 40, 12))
	_geo.box(light, Vector3(3, 2.6, 3.4), at + Vector3(0, 34, -26))


func _ship(geo: Geo) -> void:
	var side := Geo.material(Color(0.05, 0.12, 0.2), 0.6)
	var red := Geo.material(Color(0.4, 0.06, 0.04), 0.8)
	var white := Geo.material(Color(0.88, 0.89, 0.88), 0.6)
	geo.box(red, Vector3(168, 2.4, 25), Vector3(0, 0.6, 0))
	geo.box(side, Vector3(170, 9, 26), Vector3(0, 6, 0))
	# Bug
	for i in 5:
		geo.box(side, Vector3(6, 9.0 + i * 0.6, 26.0 - (i + 1) * 4.6), Vector3(87.0 + i * 4.0, 6.0 + i * 0.3, 0))
	geo.box(white, Vector3(12, 24, 24), Vector3(-66, 22, 0))
	geo.box(Geo.material(Color(0.06, 0.08, 0.1), 0.2), Vector3(12.3, 1.8, 24.3), Vector3(-66, 31.5, 0))
	geo.box(Geo.paint(Site.color("sign")), Vector3(6, 9, 8), Vector3(-78, 24, 0))
	for i in 10:
		var levels := _rng.randi_range(3, 7)
		for row in 3:
			for level in levels:
				geo.box(_box_color(), Vector3(12.1, 2.55, 7.6), Vector3(-50.0 + i * 12.8, 12.0 + level * 2.6, (row - 1) * 8.0))


func _build_railway() -> void:
	var stone := Geo.textured("concrete", Color(0.5, 0.36, 0.3), 0.2)
	var edge := Geo.material(Color(0.4, 0.32, 0.28), 0.95)
	var steel := Geo.material(Color(0.22, 0.23, 0.25), 0.6, 0.4)
	var at := SHORE - 10.0
	const HEIGHT := 19.0
	const SPAN := 21.0
	var half := int(REACH / SPAN)
	_geo.box(stone, Vector3(REACH * 2, 3.0, 11), Vector3(0, HEIGHT - 1.5, at))
	for side: float in [-1.0, 1.0]:
		_geo.box(edge, Vector3(REACH * 2, 1.0, 0.5), Vector3(0, HEIGHT + 0.5, at + side * 5.4))
	for i in range(-half, half + 1):
		var x := i * SPAN
		_geo.box(stone, Vector3(4.2, HEIGHT - 2, 10), Vector3(x, (HEIGHT - 2) / 2, at))
		# Bögen aus schrägen Blöcken
		for side: float in [-1.0, 1.0]:
			_geo.box(stone, Vector3(5.6, 3.0, 9.8), Vector3(x + side * 3.4, HEIGHT - 4.6, at), Vector3(0, 0, side * 48))
			_geo.box(stone, Vector3(5.0, 2.0, 9.8), Vector3(x + side * 6.6, HEIGHT - 3.0, at), Vector3(0, 0, side * 22))
		if i % 2 == 0:
			_geo.box(steel, Vector3(0.35, 8.5, 0.35), Vector3(x, HEIGHT + 4.2, at - 4.8))
			_geo.rod(steel, 0.12, Vector3(x, HEIGHT + 7.6, at - 4.8), Vector3(x, HEIGHT + 7.6, at + 1.0), 6)
	_geo.rod(steel, 0.05, Vector3(-REACH, HEIGHT + 7.0, at), Vector3(REACH, HEIGHT + 7.0, at), 4)
	var train := Geo.new()
	var engine := Geo.paint(Site.color("sign"))
	var glass := Geo.material(Color(0.05, 0.07, 0.09), 0.15)
	train.box(engine, Vector3(18, 3.6, 3.0), Vector3(0, 2.6, 0))
	train.box(glass, Vector3(18.1, 1.0, 2.6), Vector3(0, 3.5, 0))
	train.box(steel, Vector3(17, 0.9, 2.7), Vector3(0, 0.6, 0))
	for side: float in [-0.9, 0.9]:
		train.sphere(Geo.material(Color(1.0, 0.95, 0.8), 0.3, 0.0, 6.0), 0.28, Vector3(9.1, 1.6, side))
	for i in 16:
		var x := -17.0 - i * 14.6
		train.box(steel, Vector3(14.0, 0.5, 2.7), Vector3(x, 1.1, 0))
		train.box(steel, Vector3(10.0, 0.8, 2.2), Vector3(x, 0.5, 0))
		if _rng.randf() < 0.85:
			train.box(_box_color(), Vector3(12.2, 2.7, 2.5), Vector3(x, 2.7, 0))
	_add_noise(&"train", _add_mover(train, Vector3(60, HEIGHT, at), 15.0, 12.0), 240.0, 0.8)


func _build_airport() -> void:
	var wall := Geo.material(Color(0.62, 0.64, 0.68), 0.8)
	var cab := Geo.material(Color(0.75, 0.9, 1.0), 0.3, 0.0, 1.6)
	var warm := Geo.material(Color(1.0, 0.82, 0.55), 0.4, 0.0, 1.4)
	var red := Geo.material(Color(1.0, 0.08, 0.04), 0.4, 0.0, 7.0)
	var tarmac := Geo.material(Color(0.07, 0.075, 0.085), 0.95)
	var white := Geo.material(Color(1.0, 0.95, 0.85), 0.4, 0.0, 6.0)
	var green := Geo.material(Color(0.1, 1.0, 0.4), 0.4, 0.0, 6.0)
	# Kontrollturm
	var tower := Vector3(4, 0, SHORE - 14)
	_geo.cylinder(wall, 3.4, 40, tower + Vector3(0, 20, 0))
	_geo.cylinder(wall, 7.0, 2.2, tower + Vector3(0, 40.5, 0))
	_geo.cylinder(cab, 6.6, 3.6, tower + Vector3(0, 43.4, 0))
	_geo.cylinder(wall, 7.6, 1.0, tower + Vector3(0, 45.7, 0))
	for i in 8:
		var way := Vector3(cos(i * TAU / 8), 0, sin(i * TAU / 8)) * 6.7
		_geo.box(wall, Vector3(0.3, 3.6, 0.3), tower + way + Vector3(0, 43.4, 0))
	_geo.rod(wall, 0.15, tower + Vector3(0, 46, 0), tower + Vector3(0, 55, 0), 6)
	_geo.sphere(red, 0.5, tower + Vector3(0, 55, 0))
	# Abfertigung mit langem Lichtband
	_geo.box(wall, Vector3(150, 15, 22), Vector3(-92, 7.5, SHORE - 12))
	_geo.box(warm, Vector3(146, 3.2, 0.2), Vector3(-92, 11.0, SHORE - 0.9))
	for i in 24:
		_geo.box(wall, Vector3(0.4, 3.4, 0.3), Vector3(-163.0 + i * 6.2, 11.0, SHORE - 0.8))
	# Landebahn
	var runway := SHORE - 62.0
	_geo.sheet(tarmac, Vector2(REACH * 2, 44), Vector3(0, 0.06, runway), Vector3(-90, 0, 0))
	for i in 68:
		var x := -REACH + i * 12.5
		for side: float in [-1.0, 1.0]:
			_geo.sphere(green if i == 40 else white, 0.32, Vector3(x, 0.5, runway + side * 20), Vector3.ONE, 6)
	_plane(_geo, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-60, 2.6, SHORE - 40)))
	var plane := Geo.new()
	_plane(plane, Transform3D.IDENTITY)
	var mover := _add_mover(plane, Vector3(-REACH, _glide(-REACH), runway), 52.0, 14.0)
	mover.lands = true
	_add_noise(&"jet", mover, 0.0, 0.9)
	(mover.node as Node3D).rotation_degrees.z = 3.0


func _plane(geo: Geo, where: Transform3D) -> void:
	var own := Geo.new()
	var skin := Geo.material(Color(0.86, 0.88, 0.9), 0.4)
	var tail := Geo.paint(Site.color("sign").lightened(0.15))
	var dark := Geo.material(Color(0.1, 0.11, 0.12), 0.5)
	var rows := Geo.material(Color(1.0, 0.86, 0.6), 0.4, 0.0, 2.0)
	own.cylinder(skin, 2.0, 32, Vector3.ZERO, Vector3(0, 0, 90))
	own.sphere(skin, 2.0, Vector3(16, 0, 0), Vector3(1.8, 1, 1))
	own.sphere(skin, 2.0, Vector3(-16, 0.3, 0), Vector3(3.2, 0.85, 0.85))
	for side: float in [-1.0, 1.0]:
		own.box(rows, Vector3(25, 0.4, 0.06), Vector3(0, 0.5, side * 1.96))
		own.box(skin, Vector3(4.6, 0.4, 17), Vector3(-2.5, -0.8, side * 9.5), Vector3(side * -5, side * 24, 0))
		own.box(skin, Vector3(2.6, 0.3, 6.5), Vector3(-18.5, 0.9, side * 3.6), Vector3(0, side * 24, 0))
		own.cylinder(dark, 1.05, 4.2, Vector3(0.8, -2.0, side * 6.2), Vector3(0, 0, 90))
	own.box(tail, Vector3(4.2, 7.5, 0.4), Vector3(-18.6, 4.6, 0), Vector3(0, 0, 24))
	own.sphere(Geo.material(Color(1, 0.05, 0.03), 0.4, 0.0, 9.0), 0.35, Vector3(-6.4, 0, -17.4))
	own.sphere(Geo.material(Color(0.05, 1, 0.3), 0.4, 0.0, 9.0), 0.35, Vector3(-6.4, 0, 17.4))
	own.sphere(Geo.material(Color(1, 0.98, 0.9), 0.4, 0.0, 14.0), 0.5, Vector3(13, -2.1, 0))
	var made := own.mesh()
	for i in made.get_surface_count():
		geo.append(made.surface_get_material(i), made.surface_get_arrays(i), where, where.basis)


func _build_bridge() -> void:
	var concrete := Geo.textured("concrete", Color(0.62, 0.63, 0.64), 0.2)
	var cable := Geo.material(Color(0.85, 0.86, 0.87), 0.5)
	var rail := Geo.material(Color(0.5, 0.52, 0.55), 0.5, 0.5)
	var road := Geo.material(Color(0.1, 0.1, 0.105), 0.95)
	var at := SHORE - 14.0
	const DECK := 20.0
	_geo.box(concrete, Vector3(REACH * 2, 2.0, 17), Vector3(0, DECK - 1.0, at))
	_geo.box(road, Vector3(REACH * 2, 0.1, 15.5), Vector3(0, DECK + 0.05, at))
	for side: float in [-1.0, 1.0]:
		_geo.box(rail, Vector3(REACH * 2, 0.4, 0.2), Vector3(0, DECK + 0.9, at + side * 8.2))
	for i in range(-12, 13):
		if absi(i) > 4:
			_geo.box(concrete, Vector3(2.4, DECK - 2, 9), Vector3(i * 34.0, (DECK - 2) / 2, at))
	for x: float in [-78.0, 78.0]:
		for side: float in [-1.0, 1.0]:
			_geo.box(concrete, Vector3(3.2, 66, 2.6), Vector3(x, 33, at + side * 9.6))
			for i in range(1, 8):
				for way: float in [-1.0, 1.0]:
					_geo.rod(cable, 0.16, Vector3(x, 64.0 - (7 - i) * 3.4, at + side * 9.2),
							Vector3(x + way * i * 10.5, DECK + 0.4, at + side * 8.4), 5)
		_geo.box(concrete, Vector3(2.4, 2.4, 19), Vector3(x, 52, at))
	# Wegweiser über der Fahrbahn
	for x: float in [-20.0, 150.0]:
		_geo.box(rail, Vector3(0.4, 7.5, 0.4), Vector3(x, DECK + 3.7, at + 8.0))
		_geo.box(Geo.paint(Color(0.02, 0.13, 0.5)), Vector3(12, 4.4, 0.2), Vector3(x, DECK + 7.6, at + 8.1))
		_geo.box(cable, Vector3(8, 0.5, 0.1), Vector3(x, DECK + 8.6, at + 8.25))
		_geo.box(cable, Vector3(5.5, 0.5, 0.1), Vector3(x - 1.2, DECK + 7.2, at + 8.25))
	for i in 9:
		var lorry := Geo.new()
		lorry.box(Geo.paint(BOXES[i % BOXES.size()]), Vector3(2.4, 2.9, 2.4), Vector3(6.8, 1.9, 0))
		lorry.box(Geo.material([Color(0.85, 0.86, 0.86), BOXES[(i + 2) % BOXES.size()]][i % 2], 0.6), Vector3(12.6, 2.9, 2.5), Vector3(-1.2, 2.4, 0))
		lorry.box(road, Vector3(14, 0.7, 2.1), Vector3(-0.5, 0.6, 0))
		_add_mover(lorry, Vector3(-REACH + i * 93.0, DECK + 0.1, at + 3.5), 21.0, 0.0)
	# Alle Lkw zusammen ergeben ein gleichmäßiges Rauschen auf ganzer Länge.
	_add_noise(&"road", _movers[0], INF, 0.35)
