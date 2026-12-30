class_name Forklift
extends Vehicle
## Gegengewichtsstapler: starre Vorderachse, Hinterradlenkung, Hubmast vorn.

## Lage der Schrammen
const SALT := 14.0
## Dellen am Heckgewicht und am Kotflügel.
const DENTS := [
	[Vector3(0.45, 0.5, 1.15), 0.24, Vector3(-0.07, 0.0, -0.1)],
	[Vector3(-0.52, 0.72, 0.95), 0.2, Vector3(0.05, 0.0, 0.0)],
	[Vector3(-0.5, 0.5, -0.76), 0.18, Vector3(0.05, -0.03, 0.08)],
]

## Mast: fahrbare Rahmen, Unterkante und Länge. Eingefahren bleibt er unter 3,1 m und passt durch jedes Tor.
const MOVING := 3
const MAST_FOOT := 0.09
const MAST_LONG := 2.95

var _wheel: Node3D
var _display := VehicleScreen.create(Vector2(0.176, 0.126), 0.034)
var _mirrors: Array[MeshInstance3D] = []
## Blick nach hinten für die Spiegel; es gibt ihn nur, solange jemand aus der Ich-Ansicht fährt.
var _rear_view: SubViewport
var _mirror_pictures: Array[StandardMaterial3D] = []
var _mirrors_on := false
## Spiegel auch ohne Fahrer zeichnen, für das Startbild.
var warm_up := false
var _rear: Array[Node3D] = []
## Der Mast stößt an die Holme im Regal, er wächst mit der Gabel.
var _mast_shape: CollisionShape3D
## Fahrbare Rahmen des Masts, von außen nach innen
var _frames: Array[Node3D] = []
var laser := ForkLaser.new(self)


## Hinter dem Heck auf Höhe der Spiegel, Blick nach hinten und leicht nach unten.
const MIRROR_EYE := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0.985, 0.174), Vector3(0, 0.174, -0.985)), Vector3(0, 1.75, 0.95))


func _build() -> void:
	add_child(laser)
	title = "Gabelstapler"
	_set_drive(Balance.FORKLIFT)
	wheelbase = 1.3
	axle_z = -0.45
	tracks = [Vector3(-0.47, -0.45, 0.15), Vector3(0.47, -0.45, 0.15), Vector3(-0.45, 0.85, 0.11), Vector3(0.45, 0.85, 0.11)]
	shades = [Rect2(-1.0, -1.25, 2.0, 3.2), Rect2(-0.76, -0.88, 0.58, 0.86), Rect2(0.18, -0.88, 0.58, 0.86), Rect2(-0.73, 0.47, 0.56, 0.76), Rect2(0.17, 0.47, 0.56, 0.76)]
	seat = Vector3(0, 0.42, 0.3)
	# Zurückgelehnt, damit das Lenkrad im Bild liegt.
	eye_height = 1.32
	eye_reach = -0.12
	hip = Vector3(0, 0.99, 0.36)
	lean = 0.1
	has_fork = true
	# Über der höchsten Gabel muss noch eine volle Palette unter das Dach passen.
	fork_max = minf(Balance.FORK_TOP, Hall.HEIGHT - Balance.FORK_AIR)
	load_z = -1.5
	fork_tip = -1.995
	track_on_floor = false
	_add_beam(self, Vector3(0, 2.17, -0.85), -16.0)
	_add_tail(Vector3(0, 0.66, 1.2))
	hum_pitch = 0.85

	var yellow := Wear.lacquer(Color(1.0, 0.64, 0.02), 0.0, {"reach": 1.1, "salt": SALT})
	var dark := Wear.plastic(Color(0.12, 0.13, 0.15), 0.6, {"reach": 0.6, "salt": SALT})
	var grey := Wear.lacquer(Color(0.36, 0.37, 0.39), 0.0, {"reach": 0.7, "tender": 1.2, "soil": 0.8, "rubber": 0.45, "bare": PalletJack.SCRAPED, "salt": SALT})
	var steel := Wear.lacquer(Color(0.5, 0.52, 0.54), 0.85, {"reach": 0.6, "coat": 0.0})
	# Die Gabeln schleifen am Boden und in den Paletten, zur Spitze hin sind sie blank.
	var blade := Wear.lacquer(Color(0.3, 0.31, 0.33), 0.6, {"reach": 0.5, "tender": 1.3, "coat": 0.0, "rubbed": Vector2(-1.1, -1.95)})
	var screen := Geo.material(Color(0.02, 0.09, 0.14), 0.25, 0.0, 0.6)
	var red := Geo.material(Color(1.0, 0.36, 0.02), 0.25, 0.0, 0.5)
	var hull := Geo.new()
	# Heckgewicht, Sitzkasten, Frontverkleidung
	hull.hull(yellow, [Vector2(0.5, 0.48), Vector2(0.5, 0.96), Vector2(0.98, 0.98), Vector2(1.13, 0.89), Vector2(1.17, 0.78),
			Vector2(1.17, 0.48)], 1.04, Vector3.ZERO, 0.07, 0.09)
	# Graue Schürze wie bei den Ameisen
	hull.hull(grey, [Vector2(0.44, 0.29), Vector2(0.44, 0.5), Vector2(1.17, 0.5), Vector2(1.215, 0.45), Vector2(1.2, 0.35), Vector2(1.1, 0.28)],
			1.07, Vector3.ZERO, 0.03, 0.09)
	hull.box(grey, Vector3(1.0, 0.26, 1.5), Vector3(0, 0.3, 0.2), Vector3.ZERO, 0.04)
	hull.hull(yellow, [Vector2(0.17, 0.4), Vector2(0.13, 0.72), Vector2(0.2, 0.78), Vector2(0.62, 0.8), Vector2(0.62, 0.4)],
			0.8, Vector3.ZERO, 0.04, 0.05)
	hull.hull(yellow, [Vector2(-0.57, 0.38), Vector2(-0.57, 0.72), Vector2(-0.51, 0.85), Vector2(-0.42, 0.85), Vector2(-0.38, 0.38)],
			1.04, Vector3.ZERO, 0.04, 0.07)
	hull.box(dark, Vector3(0.94, 0.12, 0.2), Vector3(0, 0.86, -0.47), Vector3(-20, 0, 0), 0.03)
	# Terminal am rechten Holm, zum Fahrer gedreht
	hull.rod(dark, 0.012, Vector3(0.47, 1.36, -0.41), Vector3(0.38, 1.36, -0.4))
	hull.box(dark, Vector3(0.2, 0.15, 0.025), Vector3(0.36, 1.36, -0.385), Vector3(-22, -18, 0), 0.01)
	var face := Basis.from_euler(Vector3(deg_to_rad(-22), deg_to_rad(-18), 0))
	hull.box(screen, Vector3(0.176, 0.126, 0.004), Vector3(0.36, 1.36, -0.385) + face.z * 0.0125, Vector3(-22, -18, 0))
	_display.transform = Transform3D(face, Vector3(0.36, 1.36, -0.385) + face.z * 0.0145)
	body.add_child(_display)
	panels = {_display: _display.size}
	self.screen = _display
	# Sitz
	hull.hull(dark, [Vector2(0.11, 0.77), Vector2(0.11, 0.87), Vector2(0.2, 0.9), Vector2(0.58, 0.87), Vector2(0.6, 0.77)],
			0.5, Vector3.ZERO, 0.035, 0.05)
	hull.hull(dark, [Vector2(0.51, 0.85), Vector2(0.58, 1.25), Vector2(0.64, 1.47), Vector2(0.73, 1.46), Vector2(0.7, 1.2),
			Vector2(0.64, 0.84)], 0.48, Vector3.ZERO, 0.04, 0.05)
	hull.box(dark, Vector3(0.27, 0.17, 0.09), Vector3(0, 1.56, 0.71), Vector3(8, 0, 0), 0.035)
	for side: float in [-1.0, 1.0]:
		hull.hull(dark, [Vector2(0.13, 0.84), Vector2(0.2, 0.94), Vector2(0.56, 0.92), Vector2(0.56, 0.84)], 0.07, Vector3(side * 0.225, 0, 0), 0.025, 0.02)
		hull.hull(dark, [Vector2(0.49, 0.95), Vector2(0.54, 1.3), Vector2(0.66, 1.32), Vector2(0.62, 0.95)], 0.07, Vector3(side * 0.215, 0, 0), 0.025, 0.02)
	hull.rod(dark, 0.03, Vector3(0, 0.6, -0.42), Vector3(0, 1.11, -0.1))
	# Schutzdach
	for x: float in [-0.47, 0.47]:
		hull.rod(grey, 0.028, Vector3(x, 0.75, -0.5), Vector3(x, 2.08, -0.28))
		hull.rod(grey, 0.034, Vector3(x, 0.85, 0.95), Vector3(x, 2.08, 0.72))
		hull.box(grey, Vector3(0.06, 0.06, 1.06), Vector3(x, 2.1, 0.22), Vector3.ZERO, 0.015)
	for i in 7:
		hull.box(dark, Vector3(0.94, 0.03, 0.05), Vector3(0, 2.11, -0.28 + i * 0.165))
	# Rundumleuchte: Sockel und Haube
	hull.cylinder(dark, 0.055, 0.04, Vector3(0.3, 2.145, 0.6))
	hull.cylinder(red, 0.045, 0.07, Vector3(0.3, 2.195, 0.6), Vector3.ZERO, 0.04, 20)
	hull.sphere(red, 0.04, Vector3(0.3, 2.23, 0.6), Vector3(1, 0.6, 1))
	_details(hull, dark, steel)
	Wear.sticker(hull, Geo.paper(true), Vector2(0.14, 0.09), Vector3(-0.523, 0.86, 0.8), Vector3(0, -90, 0), 0.45)
	Wear.sticker(hull, Geo.material(Color(0.95, 0.75, 0.05), 0.6), Vector2(0.1, 0.1), Vector3(0.3, 0.87, 1.152), Vector3(-20, 0, -8), 0.35)
	Wear.dent(hull, DENTS)
	hull.instance(body)

	_wheel = Node3D.new()
	_wheel.position = Vector3(0, 1.17, -0.11)
	_wheel.rotation_degrees.x = 32
	body.add_child(_wheel)
	var ring := Geo.new()
	ring.ring(dark, 0.165, 0.017, Vector3.ZERO)
	ring.box(dark, Vector3(0.32, 0.02, 0.05), Vector3.ZERO, Vector3.ZERO, 0.006)
	ring.cylinder(dark, 0.022, 0.07, Vector3(-0.13, 0.05, 0.09))
	ring.instance(_wheel)
	hands = [_grip(_wheel, Vector3(-0.13, 0.09, 0.09)), _grip(body, Vector3(0.375, 1.035, 0.085))]
	feet = [_grip(body, Vector3(-0.17, 0.44, -0.22)), _grip(body, Vector3(0.17, 0.44, -0.24))]

	for x: float in [-0.47, 0.47]:
		wheels.append(_tire(Vector3(x, 0.26, axle_z), 0.26))
		_rear.append(_tire(Vector3(x * 0.95, 0.21, axle_z + wheelbase), 0.21))
		wheels.append(_rear[-1])

	# Freisichtmast: Schienen weit außen, Zylinder und Ketten dahinter.
	# Der äußere Rahmen steht fest, drei weitere fahren ineinander aus, jeder um ein Viertel des Hubs weiter als der davor.
	var outer := Geo.new()
	var moving: Array[Geo] = []
	for i in MOVING:
		_frames.append(Node3D.new())
		add_child(_frames[-1])
		moving.append(Geo.new())
	var middle := MAST_FOOT + MAST_LONG / 2.0
	var top := MAST_FOOT + MAST_LONG
	var rod := Geo.material(Color(0.8, 0.82, 0.85), 0.12, 1.0)
	var rubber := Geo.material(Color(0.03, 0.03, 0.03), 0.9)
	var inner := moving[-1]
	for x: float in [-0.415, 0.415]:
		var side := signf(x)
		outer.box(steel, Vector3(0.06, MAST_LONG, 0.13), Vector3(x, middle, -0.7), Vector3.ZERO, 0.01)
		for i in MOVING:
			moving[i].box(steel, Vector3(0.032, MAST_LONG, 0.1 - i * 0.012), Vector3(side * (0.365 - i * 0.036), middle, -0.71 - i * 0.008), Vector3.ZERO, 0.008)
		# Hubzylinder mit blanker Stange hinter der Schiene
		outer.cylinder(dark, 0.03, MAST_LONG - 0.35, Vector3(side * 0.4, middle - 0.1, -0.61))
		moving[0].cylinder(rod, 0.016, MAST_LONG - 0.2, Vector3(side * 0.4, middle + 0.05, -0.61))
		outer.box(dark, Vector3(0.075, 0.05, 0.14), Vector3(x, 1.9, -0.7), Vector3.ZERO, 0.006)
		VehiclePrint.put(outer, "warnung_hand", 0.05, Vector3(side * 0.4465, 1.6, -0.7), Vector3(0, side * 90, 0))
		# Kette aus einzelnen Laschen über der Umlenkrolle
		var chain := side * 0.24
		for i in 58:
			inner.box(steel, Vector3(0.026 if i % 2 else 0.017, 0.046, 0.013 if i % 2 else 0.009), Vector3(chain, 0.68 + i * 0.039, -0.76), Vector3.ZERO, 0.003)
		inner.cylinder(dark, 0.045, 0.03, Vector3(chain, top - 0.1, -0.72), Vector3(0, 0, 90), -1.0, 20)
		inner.cylinder(steel, 0.016, 0.044, Vector3(chain, top - 0.1, -0.72), Vector3(0, 0, 90), -1.0, 12)
		# Schläuche zum Seitenschieber laufen vorn und hinten am inneren Rahmen
		var row := side * 0.09
		inner.hose(rubber, 0.011, [Vector3(row, 0.5, -0.66), Vector3(row, 1.6, -0.665), Vector3(row, top - 0.16, -0.67), Vector3(row, top - 0.005, -0.72),
				Vector3(row, top - 0.16, -0.77), Vector3(row, 1.5, -0.775), Vector3(row, 0.72, -0.775)], 6, 10)
	outer.box(steel, Vector3(0.88, 0.08, 0.08), Vector3(0, 0.2, -0.68))
	for i in MOVING:
		moving[i].box(steel, Vector3(0.75 - i * 0.072, 0.05, 0.05), Vector3(0, top - 0.03, -0.7 - i * 0.01))
		moving[i].instance(_frames[i])
	outer.instance(self, "MastOuter")
	var forks := Geo.new()
	for x: float in [-0.21, 0.21]:
		forks.box(blade, Vector3(0.11, 0.045, 1.15), Vector3(x, 0.06, -1.42), Vector3.ZERO, 0.012)
		forks.box(blade, Vector3(0.11, 0.55, 0.05), Vector3(x, 0.3, -0.85), Vector3.ZERO, 0.012)
		# Kehle zwischen Zinke und Schenkel, Haken und Raste oben
		forks.hull(blade, [Vector2(-0.872, 0.078), Vector2(-0.872, 0.13), Vector2(-0.94, 0.078)], 0.108, Vector3(x, 0, 0), 0.004, 0.004)
		forks.box(blade, Vector3(0.11, 0.05, 0.075), Vector3(x, 0.565, -0.835), Vector3.ZERO, 0.01)
		forks.cylinder(steel, 0.014, 0.05, Vector3(x, 0.61, -0.83), Vector3.ZERO, -1.0, 12)
		forks.sphere(steel, 0.018, Vector3(x, 0.64, -0.83))
	for y: float in [0.16, 0.5]:
		forks.box(dark, Vector3(0.86, 0.08, 0.05), Vector3(0, y, -0.81), Vector3.ZERO, 0.01)
	for x: float in [-0.4, -0.2, 0.2, 0.4]:
		forks.box(dark, Vector3(0.03, 0.6, 0.03), Vector3(x, 0.8, -0.81))
	forks.box(dark, Vector3(0.83, 0.03, 0.03), Vector3(0, 1.1, -0.81))
	# Seitenschieber: Zylinder mit blanker Stange zwischen den Trägern
	forks.cylinder(dark, 0.027, 0.34, Vector3(0.05, 0.33, -0.79), Vector3(0, 0, 90), -1.0, 16)
	forks.cylinder(Geo.material(Color(0.8, 0.82, 0.85), 0.12, 1.0), 0.014, 0.76, Vector3(0, 0.33, -0.79), Vector3(0, 0, 90), -1.0, 12)
	for side: float in [-1.0, 1.0]:
		forks.box(steel, Vector3(0.03, 0.07, 0.05), Vector3(side * 0.385, 0.33, -0.79), Vector3.ZERO, 0.006)
	for i in 9:
		forks.box(steel, Vector3(0.012, 0.012, 0.052), Vector3(-0.32 + i * 0.08, 0.535, -0.81))
	forks.instance(fork)
	Geo.collider(self, Vector3(1.06, 1.9, 1.96), Vector3(0, 1.05, 0.2))
	_mast_shape = Geo.collider(self, Vector3(0.86, 1.0, 0.26), Vector3(0, 0, -0.67), "MastShape")
	_fit_mast()


func _fit_mast() -> void:
	var tall := MAST_LONG + fork_height * MOVING / (MOVING + 1)
	var box := _mast_shape.shape as BoxShape3D
	if is_equal_approx(box.size.y, tall):
		return
	box.size.y = tall
	_mast_shape.position.y = MAST_FOOT + tall / 2.0


func _details(hull: Geo, dark: Material, steel: Material) -> void:
	var grey := Wear.lacquer(Color(0.36, 0.37, 0.39), 0.0, {"reach": 0.7, "tender": 1.2, "soil": 0.8, "rubber": 0.45, "bare": PalletJack.SCRAPED, "salt": SALT})
	var teal := Geo.material(Color(0.0, 0.4, 0.42), 0.4)
	var seam := Geo.material(Color(0.03, 0.03, 0.03), 0.9)
	var light := Geo.material(Color(1.0, 0.95, 0.85), 0.2, 0.0, 2.5)
	var mirror := Geo.material(Color(0.85, 0.88, 0.9), 0.03, 1.0)
	for side: float in [-1.0, 1.0]:
		# Scheinwerfer auf dem Schutzdach, aus dem Blick des Fahrers; Rücklichter, Kotflügel, Trittstufe, Spiegel
		hull.box(dark, Vector3(0.24, 0.08, 0.07), Vector3(side * 0.33, 2.17, -0.26), Vector3.ZERO, 0.02)
		hull.box(light, Vector3(0.2, 0.036, 0.01), Vector3(side * 0.33, 2.17, -0.297), Vector3.ZERO, 0.004)
		hull.box(dark, Vector3(0.05, 0.25, 0.012), Vector3(side * 0.41, 0.655, 1.168), Vector3.ZERO, 0.004)
		hull.box(_tail_look, Vector3(0.022, 0.22, 0.012), Vector3(side * 0.41, 0.655, 1.173), Vector3.ZERO, 0.004)
		# Plakette für den Akku unter dem Sitz
		hull.cylinder(Geo.material(Color(0.86, 0.87, 0.88), 0.5), 0.07, 0.006, Vector3(side * 0.401, 0.62, 0.4), Vector3(0, 0, 90), -1.0, 32)
		VehiclePrint.put(hull, "liion", 0.135, Vector3(side * 0.405, 0.62, 0.4), Vector3(0, side * 90, 0))
		hull.hull(grey, [Vector2(-0.8, 0.46), Vector2(-0.68, 0.61), Vector2(-0.22, 0.61), Vector2(-0.1, 0.46), Vector2(-0.24, 0.55),
				Vector2(-0.66, 0.55)], 0.23, Vector3(side * 0.47, 0, 0), 0.012, 0.012)
		hull.box(steel, Vector3(0.16, 0.03, 0.34), Vector3(side * 0.48, 0.3, 0.1), Vector3.ZERO, 0.008)
		hull.box(seam, Vector3(0.004, 0.42, 0.006), Vector3(side * 0.521, 0.6, 0.7))
		hull.rod(dark, 0.009, Vector3(side * 0.47, 1.72, -0.43), Vector3(side * 0.65, 1.72, -0.45))
		var turned := Basis(Vector3.UP, deg_to_rad(side * -25.0))
		var spot := Vector3(side * 0.65, 1.72, -0.43)
		hull.box(dark, Vector3(0.17, 0.115, 0.022), spot, Vector3(0, side * -25, 0), 0.01)
		var glass := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.152, 0.097)
		glass.mesh = quad
		glass.transform = Transform3D(turned, spot + turned.z * 0.0125)
		glass.material_override = mirror
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(glass)
		_mirrors.append(glass)
		VehiclePrint.put(hull, "max_1600", 0.05, Vector3(side * 0.524, 0.565, 0.9), Vector3(0, side * 90, 0))
	# Fußraum: Gummimatte mit Rippen, Bremse und Fahrpedal
	hull.box(seam, Vector3(0.84, 0.01, 0.44), Vector3(0, 0.433, -0.13), Vector3.ZERO, 0.004)
	for i in 13:
		hull.box(seam, Vector3(0.8, 0.008, 0.014), Vector3(0, 0.441, -0.32 + i * 0.032))
	for pedal: Array in [[-0.17, 0.09], [0.17, 0.07]]:
		var at := Vector3(pedal[0], 0.5, -0.31)
		hull.box(steel, Vector3(pedal[1], 0.012, 0.15), at, Vector3(42, 0, 0), 0.004)
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(42))
		for i in 5:
			hull.box(seam, Vector3(pedal[1] - 0.01, 0.008, 0.014), at + tilt * Vector3(0, 0.009, -0.056 + i * 0.028), Vector3(42, 0, 0))
		hull.rod(dark, 0.009, at + tilt * Vector3(0, -0.005, -0.05), at + Vector3(0, 0.05, -0.12))
	for i in 5:
		hull.box(seam, Vector3(0.5, 0.011, 0.006), Vector3(0, 0.535 + i * 0.026, 1.171))
	# Hebel, Gurt, Lehnenpolster
	for i in 3:
		hull.rod(steel, 0.008, Vector3(0.36 + i * 0.05, 0.75, 0.15), Vector3(0.36 + i * 0.05, 1.0, 0.1))
		hull.sphere(teal, 0.022, Vector3(0.36 + i * 0.05, 1.01, 0.1))
	hull.box(Geo.material(Color(0.85, 0.12, 0.04), 0.7), Vector3(0.05, 0.42, 0.01), Vector3(-0.15, 1.14, 0.545), Vector3(10, 0, 18))
	for i in 5:
		hull.box(seam, Vector3(0.4, 0.008, 0.01), Vector3(0, 0.95 + i * 0.09, 0.592 - i * -0.0159 - 0.045), Vector3(10, 0, 0))
	for side: float in [-1.0, 1.0]:
		VehiclePrint.number(hull, "14", 0.15, Vector3(side * 0.524, 0.69, 0.9), Vector3(0, side * 90, 0))
	VehiclePrint.put(hull, "nordhub_dunkel", 0.1, Vector3(0, 0.71, 1.174))
	_fittings(hull, dark, steel, seam)


## Schilder, Schläuche, Bedienfeld und was der Fahrer sonst um sich hat.
func _fittings(hull: Geo, dark: Material, steel: Material, rubber: Material) -> void:
	var chrome := Geo.material(Color(0.8, 0.82, 0.85), 0.12, 1.0)
	var red := Geo.material(Color(0.75, 0.05, 0.04), 0.45)
	# Neigezylinder vom Rahmen zum Mast
	for side: float in [-1.0, 1.0]:
		hull.rod(dark, 0.034, Vector3(side * 0.3, 0.46, -0.2), Vector3(side * 0.3, 0.52, -0.5), 14)
		hull.rod(chrome, 0.018, Vector3(side * 0.3, 0.52, -0.5), Vector3(side * 0.3, 0.55, -0.66), 12)
		VehiclePrint.put(hull, "warnung_hand", 0.07, Vector3(side * 0.521, 0.64, -0.475), Vector3(0, side * 90, 0))
		VehiclePrint.put(hull, "pruefung", 0.06, Vector3(side * 0.524, 0.86, 0.62), Vector3(0, side * 90, 0))
		# Kabel der Scheinwerfer an den Dachholmen
		hull.hose(rubber, 0.005, [Vector3(side * 0.33, 2.15, -0.24), Vector3(side * 0.4, 2.1, -0.25), Vector3(side * 0.448, 2.02, -0.268), Vector3(side * 0.448, 1.45, -0.36), Vector3(side * 0.448, 0.84, -0.465)], 4)
		for y: float in [1.05, 1.5, 1.95]:
			hull.cylinder(dark, 0.033, 0.014, Vector3(side * 0.47, y, -0.5 + 0.22 * (y - 0.75) / 1.33))
	# Armaturenbrett: Tasten, Zündschloss, Not-Halt
	VehiclePrint.put(hull, "tasten", 0.07, Vector3(0.24, 0.894, -0.374), Vector3(-20, 0, 0))
	VehiclePrint.put(hull, "typenschild", 0.07, Vector3(-0.08, 0.894, -0.374), Vector3(-20, 0, 0))
	hull.cylinder(steel, 0.016, 0.012, Vector3(0.4, 0.896, -0.372), Vector3(70, 0, 0), -1.0, 12)
	hull.box(steel, Vector3(0.005, 0.02, 0.035), Vector3(0.4, 0.904, -0.352), Vector3(-20, 0, 0))
	hull.cylinder(red, 0.028, 0.024, Vector3(-0.38, 0.896, -0.368), Vector3(70, 0, 0), 0.022, 20)
	# Traglastschild am linken Holm
	hull.box(steel, Vector3(0.2, 0.14, 0.006), Vector3(-0.36, 1.3, -0.42), Vector3(-10, 12, 0), 0.002)
	var tilt := Basis.from_euler(Vector3(deg_to_rad(-10), deg_to_rad(12), 0))
	VehiclePrint.put(hull, "traglast", 0.13, Vector3(-0.36, 1.3, -0.42) + tilt.z * 0.0045, Vector3(-10, 12, 0))
	# Feuerlöscher am hinteren Holm
	hull.cylinder(red, 0.05, 0.3, Vector3(-0.4, 1.17, 0.83), Vector3.ZERO, -1.0, 20)
	hull.sphere(red, 0.05, Vector3(-0.4, 1.32, 0.83), Vector3(1, 0.6, 1))
	hull.box(dark, Vector3(0.03, 0.05, 0.07), Vector3(-0.4, 1.37, 0.82), Vector3.ZERO, 0.008)
	hull.hose(rubber, 0.008, [Vector3(-0.4, 1.36, 0.79), Vector3(-0.38, 1.33, 0.75), Vector3(-0.36, 1.2, 0.77), Vector3(-0.37, 1.08, 0.78)])
	for y: float in [1.09, 1.25]:
		hull.cylinder(steel, 0.0525, 0.014, Vector3(-0.4, y, 0.83), Vector3.ZERO, -1.0, 20)
	# Heck: Anhängebolzen, Warnstreifen, Verbotsschild
	hull.box(dark, Vector3(0.16, 0.09, 0.03), Vector3(0, 0.42, 1.21), Vector3.ZERO, 0.01)
	hull.cylinder(steel, 0.014, 0.14, Vector3(0, 0.44, 1.235), Vector3.ZERO, -1.0, 12)
	hull.sphere(steel, 0.02, Vector3(0, 0.52, 1.235))
	VehiclePrint.put(hull, "verbot_mitfahren", 0.075, Vector3(-0.32, 0.71, 1.174))
	VehiclePrint.put(hull, "inventar", 0.04, Vector3(0.318, 0.71, 1.174))


func _tire(at: Vector3, radius: float) -> Node3D:
	var node := Node3D.new()
	node.position = at
	add_child(node)
	var geo := Geo.new()
	var rubber := Wear.plastic(Color(0.04, 0.04, 0.045), 0.9, {"reach": 0.6, "soil": 1.6})
	var rim := Wear.lacquer(Color(0.82, 0.8, 0.74), 0.0, {"reach": 0.6, "soil": 2.0})
	var dark := Geo.material(Color(0.1, 0.1, 0.11), 0.6)
	var steel := Geo.material(Color(0.6, 0.6, 0.62), 0.35, 0.9)
	var across := Vector3(0, 0, 90)
	geo.cylinder(rubber, radius, 0.17, Vector3.ZERO, across, -1.0, 32)
	geo.cylinder(rubber, radius * 0.94, 0.205, Vector3.ZERO, across, -1.0, 32)
	# Profilstollen
	for i in 20:
		var angle := TAU * i / 20
		geo.box(rubber, Vector3(0.18, 0.014, 0.03), Vector3(0, cos(angle), sin(angle)) * radius, Vector3(rad_to_deg(angle), 0, 0))
	# Tiefe Felge mit Rand, Nabe und Radmuttern
	geo.cylinder(dark, radius * 0.6, 0.207, Vector3.ZERO, across, -1.0, 24)
	for side: float in [-1.0, 1.0]:
		geo.ring(rim, radius * 0.6, 0.016, Vector3(side * 0.103, 0, 0), across)
		geo.cylinder(rim, radius * 0.5, 0.006, Vector3(side * 0.105, 0, 0), across, -1.0, 24)
		geo.cylinder(rim, radius * 0.22, 0.03, Vector3(side * 0.115, 0, 0), across, -1.0, 16)
		for i in 6:
			var angle := TAU * i / 6
			geo.cylinder(steel, 0.013, 0.018, Vector3(side * 0.112, cos(angle) * radius * 0.36, sin(angle) * radius * 0.36), across, -1.0, 6)
	geo.instance(node)
	return node


## Gabelhöhe und Ladung; passt die Palette zu einem Auftrag, auch das Tor.
func show_orders(orders: Array[Order], _pay := Callable()) -> void:
	var next := {"head": "GABEL", "big": Words.decimal(fork_height) + " m", "gauge": snappedf(fork_height, 0.02),
			"top": fork_max, "rows": [["leer", &""]]}
	if load_pallet:
		var contents := load_pallet.contents()
		next.rows = contents.keys().map(func(good: StringName) -> Array: return ["%d× %s" % [contents[good], Goods.title(good)], good])
		if contents.is_empty():
			next.rows = [["leere Palette", &""]]
		var order := Order.best_for(orders, load_pallet)
		if order and order.matches(load_pallet):
			next.head = tr("AB ZU WA %d") % (order.lane + 1)
			next.done = true
	page = next


func _animate(delta: float) -> void:
	_update_mirrors()
	laser.update(delta)
	_wheel.rotation.y = steer * 3.0
	for wheel in _rear:
		wheel.rotation.y = -steer
	for i in MOVING:
		_frames[i].position.y = fork_height * (i + 1) / (MOVING + 1)
	_fit_mast()


func _update_mirrors() -> void:
	var wanted := warm_up or (driver != null and driver.rig.is_first_person())
	if wanted:
		prepare_mirrors()
		# 30 Bilder pro Sekunde genügen für die kleinen Spiegel.
		if Engine.get_physics_frames() % 2 == 0 or not _mirrors_on:
			rear_eye().global_transform = body.global_transform * MIRROR_EYE
			_rear_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if wanted != _mirrors_on:
		_mirrors_on = wanted
		for i in _mirrors.size():
			_mirrors[i].material_override = _mirror_pictures[i] if wanted else Geo.material(Color(0.85, 0.88, 0.9), 0.03, 1.0)


## Kamera der Rückspiegel oder null. Was sie sieht, bestimmt das Spiel wie bei der Kamera des Spielers.
func rear_eye() -> Camera3D:
	return _rear_view.get_child(0) as Camera3D if _rear_view else null


## Legt die Rückspiegelkamera an. Sie bleibt danach bestehen: Sie jedes Mal neu zu bauen, hakt beim Einsteigen.
func prepare_mirrors() -> void:
	if _rear_view:
		return
	_rear_view = SubViewport.new()
	_rear_view.size = Vector2i(512, 164)
	_rear_view.positional_shadow_atlas_size = 0
	_rear_view.mesh_lod_threshold = 4.0
	_rear_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var eye := Camera3D.new()
	eye.fov = 42
	eye.far = 45
	var look := Environment.new()
	look.background_mode = Environment.BG_COLOR
	look.background_color = Color(0.75, 0.72, 0.66)
	look.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	look.ambient_light_color = Color(1.0, 0.98, 0.95)
	look.ambient_light_energy = 0.5
	eye.environment = look
	# Wird je Bild gesetzt, nicht im Physiktakt.
	eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rear_view.add_child(eye)
	add_child(_rear_view)
	eye.make_current()
	for i in 2:
		# Spiegelverkehrt: linker Spiegel links hinten, rechter Spiegel rechts hinten
		var picture := StandardMaterial3D.new()
		picture.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		picture.albedo_texture = _rear_view.get_texture()
		picture.uv1_scale = Vector3(-0.5, 1, 1)
		picture.uv1_offset = Vector3(1.0 - i * 0.5, 0, 0)
		_mirror_pictures.append(picture)
