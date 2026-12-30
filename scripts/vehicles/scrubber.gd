class_name Scrubber
extends Vehicle
## Alte rote Aufsitz-Scheuersaugmaschine: schwerfällig, mit gelenktem Vorderrad. Eine Taste senkt Bürsten
## und Sauglippe; dann nimmt sie vorwärts Flüssigkeit und Schmutz in ihrer Breite auf.

## Stellplatz am Ladegerät, siehe CleaningStation.
const HOME := Vector3(21.67, 0, 29.9)
const HOME_YAW := PI / 2
const SALT := 71
## Weiter weg fallen Lenkrad, Bürstenscheiben und Lippe weg, zu sehen sind sie dort nicht mehr.
const DETAIL_RANGE := 26.0
const BREADTH: float = Balance.SCRUBBER.breadth
const TANK: float = Balance.SCRUBBER.tank
# --- Maße (m). Karosserie, Kollision und Schatten richten sich danach, die Wischbreite steht in Balance.SCRUBBER. ---

## So viel höher sitzen Aufbau und Fahrer über dem Fahrwerk.
const LIFT := 0.13
const WIDTH := 1.1
## Bug und Heck, von der Mitte aus.
const NOSE := -1.12
const TAIL := 1.08
## Halbmesser und Breite
const FRONT_TIRE := Vector2(0.17, 0.13)
const REAR_TIRE := Vector2(0.205, 0.16)
## Mitte der Hinterräder neben der Mittelachse
const REAR_TRACK := 0.475
## Lage von Bürsten und Sauglippe hinter der Mitte (m)
const BRUSH_Z := -0.12
const LIP_Z := 1.08
## So hoch heben sich beide in Ruhe, und so lange dauert das (s).
const LIFTED := 0.055
const LOWERING := 0.6
const BRUSH_SPIN := 9.0
const SOUNDS := {"key": &"scrub_key", "switch": &"wood", "lip": &"squeegee", "brushes": &"scrub_brush", "suction": &"scrub_vac", "slurp": &"scrub_vac_wet",
		"stop": &"scrub_stop", "drain": &"tank_drain"}
## So weit sitzt das Armaturenbrett hinter dem Bug zum Fahrer hin.
const DASH_BACK := 0.23
const RED := Color(0.68, 0.2, 0.09)
const DENTS := [[Vector3(-WIDTH / 2, 0.52, 0.8), 0.22, Vector3(0.028, 0, 0)], [Vector3(0.34, 0.4, NOSE), 0.2, Vector3(0, 0, 0.026)]]

static var _leather: StandardMaterial3D

## Bürsten und Saugen eingeschaltet
var working := false
## Schmutzwasser im Tank (l)
var dirty := 0.0
var _wheel: Node3D
var _front: Node3D
var _rear: Array[Node3D] = []
var _brushes: Array[Node3D] = []
## Alles, was höher sitzt: Karosserie, Pult, Lenkrad.
var _upper := Node3D.new()
var _deck := Node3D.new()
var _lip := Node3D.new()
var _lowered := 0.0
var _digits: Label3D
var _lamps: Array[MeshInstance3D] = []
var _glow := Geo.material(Color(0.25, 1.0, 0.45), 0.4, 0.0, 2.0)
var _dull := Geo.material(Color(0.03, 0.12, 0.05), 0.4)
var _alarm := Geo.material(Color(1.0, 0.1, 0.04), 0.4, 0.0, 2.4)
var _suction: AudioStreamPlayer3D
var _slurp: AudioStreamPlayer3D
var _drain: AudioStreamPlayer3D
var _scrub: AudioStreamPlayer3D
var _wiped := Vector3.INF
var _draining := false
## Wie nass es im Saugrohr ist: 0 = nur Luft, 1 = es schlürft.
var _wet := 0.0
var _flow := 0.0
## Drehzahl des Saugers. Hoch geht es in gut einer Sekunde; das Auslaufen spielt SOUNDS.stop.
var _spin := 0.0
var _had_driver := false
## Auf dem Gamepad liegen Bürsten und die Hälfte der Hupe auf RB: Es zählt erst das Loslassen ohne LB.
var _pad_asks := false
var _by_pad := false


## Ein altes Ding: immer mittel abgenutzt, egal wo sie steht.
func _init() -> void:
	worn = 1


func _build() -> void:
	title = "Scheuersaugmaschine"
	max_forward = Balance.SCRUBBER.forward
	max_reverse = Balance.SCRUBBER.reverse
	acceleration = Balance.SCRUBBER.acceleration
	braking = Balance.SCRUBBER.braking
	coasting = 0.9
	wheelbase = 1.2
	axle_z = 0.5
	max_steer = deg_to_rad(Balance.SCRUBBER.steer)
	steer_speed = deg_to_rad(42.0)
	tracks = [Vector3(-REAR_TRACK, axle_z, REAR_TIRE.y), Vector3(REAR_TRACK, axle_z, REAR_TIRE.y)]
	shades = [Rect2(-WIDTH / 2 - 0.27, NOSE - 0.2, WIDTH + 0.54, TAIL - NOSE + 0.45), Rect2(-WIDTH / 2 - 0.05, -0.5, WIDTH + 0.1, 0.8),
			Rect2(-0.6, 0.22, 0.32, 0.56), Rect2(0.28, 0.22, 0.32, 0.56)]
	seat = Vector3(0, 0.3 + LIFT, 0.1)
	eye_height = 1.29
	eye_reach = -0.13
	hip = Vector3(0, 0.88 + LIFT, 0.17)
	lean = 0.15
	hum_pitch = 1.15
	_add_beam(self, Vector3(0, 0.41 + LIFT, NOSE - 0.04), -14.0)
	_add_tail(Vector3(0, 0.72 + LIFT, TAIL + 0.02))
	_upper.position.y = LIFT
	body.add_child(_upper)

	var red := Wear.lacquer(RED, 0.0, {"reach": 0.95, "salt": SALT, "tender": 1.35, "rough": 0.62, "coat": 0.25})
	var dark := Wear.plastic(Color(0.075, 0.08, 0.085), 0.62, {"reach": 0.6, "salt": SALT})
	var grey := Wear.plastic(Color(0.36, 0.36, 0.345), 0.68, {"reach": 0.8, "salt": SALT + 1, "soil": 0.7})
	var steel := Wear.lacquer(Color(0.52, 0.53, 0.53), 0.85, {"reach": 0.6, "coat": 0.0})
	var rubber := Geo.material(Color(0.032, 0.032, 0.035), 0.82)
	var hose := Geo.material(Color(0.13, 0.135, 0.14), 0.5)
	var hull := Geo.new()
	_shell(hull, red, dark, rubber, steel)
	_cab(hull, grey, dark, rubber, steel)
	_dash(hull, grey, dark, steel)
	_hoses(hull, hose, dark, steel)
	Wear.dent(hull, DENTS)
	hull.instance(_upper)
	_steering(dark)
	_underside(red, dark, rubber, steel)
	Geo.collider(self, Vector3(WIDTH, 0.8 + LIFT, TAIL - NOSE), Vector3(0, 0.12 + (0.8 + LIFT) / 2, (NOSE + TAIL) / 2))
	Geo.collider(self, Vector3(WIDTH - 0.1, 0.4, 0.6), Vector3(0, 1.05 + LIFT, TAIL - 0.35), "TankShape")
	_suction = Noises.loop(self, SOUNDS.suction)
	_slurp = Noises.loop(self, SOUNDS.slurp)
	_scrub = Noises.loop(self, SOUNDS.brushes)
	_drain = Noises.loop(self, SOUNDS.drain)
	_show_tank()


## Bug, Sitzkasten mit den Tanks und Heck. Höhen wie bei allen Teilen darüber ab LIFT.
func _shell(hull: Geo, red: Material, dark: Material, rubber: Material, steel: Material) -> void:
	var half := WIDTH / 2
	# Kantiger, fast senkrechter Bug hinter einer dicken Stoßstange. Oben flach, damit man über ihn hinweg auf den Boden sieht.
	hull.hull(red, [Vector2(NOSE + 0.05, 0.1), Vector2(NOSE, 0.2), Vector2(NOSE, 0.48), Vector2(NOSE + 0.1, 0.57), Vector2(-0.7, 0.63), Vector2(-0.7, 0.1)], WIDTH, Vector3.ZERO, 0.028, 0.035)
	hull.hull(rubber, [Vector2(NOSE + 0.02, 0.03), Vector2(NOSE - 0.06, 0.07), Vector2(NOSE - 0.06, 0.2), Vector2(NOSE + 0.02, 0.24), Vector2(-0.68, 0.24), Vector2(-0.68, 0.03)], WIDTH + 0.05, Vector3.ZERO, 0.018, 0.04)
	hull.box(dark, Vector3(WIDTH - 0.3, 0.012, 0.01), Vector3(0, 0.527, NOSE + 0.049), Vector3(-42, 0, 0))
	# Sitzkasten: unten Frischwasser, hinten hoch und breit der Schmutzwassertank
	hull.hull(red, [Vector2(0.02, 0.2), Vector2(-0.015, 0.58), Vector2(0.03, 0.66), Vector2(0.62, 0.68), Vector2(0.62, 0.2)], WIDTH, Vector3.ZERO, 0.025, 0.035)
	hull.hull(red, [Vector2(0.48, 0.2), Vector2(0.48, 1.04), Vector2(0.52, 1.1), Vector2(TAIL - 0.1, 1.08), Vector2(TAIL - 0.01, 0.98), Vector2(TAIL, 0.2)], WIDTH, Vector3.ZERO, 0.03, 0.045)
	# Hohe Flanken neben dem Sitz
	for side: float in [-1.0, 1.0]:
		hull.hull(red, [Vector2(0.03, 0.62), Vector2(0.06, 0.76), Vector2(0.34, 0.86), Vector2(0.52, 0.98), Vector2(0.52, 0.62)], 0.13, Vector3(side * (half - 0.066), 0, 0), 0.03, 0.03)
	# Dunkle Kante, über die man beim Aufsteigen rutscht
	hull.box(rubber, Vector3(0.84, 0.014, 0.03), Vector3(0, 0.652, 0.008), Vector3(38, 0, 0), 0.006)
	# Rahmen zwischen den Rädern, darüber eine umlaufende Gummileiste
	hull.box(dark, Vector3(0.74, 0.2, 1.0), Vector3(0, 0.13, 0.5), Vector3.ZERO, 0.02)
	hull.box(rubber, Vector3(WIDTH + 0.05, 0.075, TAIL + 0.03), Vector3(0, 0.235, TAIL / 2 + 0.01), Vector3.ZERO, 0.02)
	# Zweiteiliger dunkler Deckel über die ganze Breite, mit Scharnier und Verschluss
	for side: float in [-1.0, 1.0]:
		hull.hull(dark, [Vector2(0.53, 1.08), Vector2(0.56, 1.145), Vector2(TAIL - 0.14, 1.125), Vector2(TAIL - 0.1, 1.06)], half - 0.045, Vector3(side * (half - 0.03) / 2, 0, 0), 0.016, 0.03)
		hull.box(steel, Vector3(0.09, 0.022, 0.05), Vector3(side * 0.26, 1.13, 0.575), Vector3.ZERO, 0.004)
	hull.cylinder(rubber, 0.085, 0.04, Vector3(-0.27, 1.145, 0.8), Vector3(-3, 0, 0), 0.076, 24)
	# Fugen, Schrauben und Griffmulde an den Seiten
	for side: float in [-1.0, 1.0]:
		var turn := Vector3(0, side * 90, 0)
		hull.box(dark, Vector3(0.003, 0.36, 0.006), Vector3(side * (half + 0.0005), 0.47, 0.4))
		hull.box(dark, Vector3(0.004, 0.075, 0.2), Vector3(side * (half + 0.0005), 0.57, 0.2), Vector3.ZERO, 0.002)
		for z: float in [0.08, 0.52, 0.95]:
			hull.cylinder(steel, 0.011, 0.007, Vector3(side * (half + 0.001), 0.33, z), Vector3(0, 0, 90), -1.0, 8)
		VehiclePrint.put(hull, "reinigung", 0.065, Vector3(side * (half + 0.0025), 0.43, 0.2), turn)
		VehiclePrint.put(hull, "nordhub_hell", 0.07, Vector3(side * (half + 0.0025), 0.86, 0.78), turn)
		VehiclePrint.put(hull, "schmutzwasser", 0.05, Vector3(side * (half + 0.0025), 0.71, 0.78), turn)
		# Prallrollen vorn an den Ecken
		hull.cylinder(rubber, 0.07, 0.075, Vector3(side * (half + 0.015), 0.135, NOSE + 0.08), Vector3.ZERO, -1.0, 18)
		# Trittstufe zum Aufsteigen
		hull.box(steel, Vector3(0.1, 0.02, 0.42), Vector3(side * (half - 0.03), 0.165, -0.34), Vector3.ZERO, 0.004)
		for z: float in [-0.5, -0.18]:
			hull.box(dark, Vector3(0.04, 0.12, 0.03), Vector3(side * (half - 0.05), 0.22, z), Vector3.ZERO, 0.004)
	VehiclePrint.put(hull, "nordhub_hell", 0.09, Vector3(0, 0.36, NOSE - 0.0015), Vector3(0, 180, 0))
	VehiclePrint.put(hull, "rutschgefahr", 0.06, Vector3(0.12, 0.84, TAIL - 0.0005), Vector3(-1, 0, 0))
	VehiclePrint.put(hull, "typenschild", 0.09, Vector3(-0.33, 0.62, TAIL + 0.0005), Vector3.ZERO)
	VehiclePrint.number(hull, "7", 0.1, Vector3(0.36, 0.62, TAIL + 0.0005), Vector3.ZERO)
	# Scheinwerfer im Bug, Rückleuchten
	var lens := Geo.material(Color(0.9, 0.93, 0.95), 0.1, 0.3, 0.35)
	for side: float in [-1.0, 1.0]:
		hull.cylinder(dark, 0.07, 0.03, Vector3(side * 0.38, 0.41, NOSE), Vector3(90, 0, 0), -1.0, 24)
		hull.cylinder(lens, 0.056, 0.036, Vector3(side * 0.38, 0.41, NOSE - 0.001), Vector3(90, 0, 0), -1.0, 24)
		hull.box(_tail_look, Vector3(0.11, 0.055, 0.014), Vector3(side * 0.42, 0.9, TAIL - 0.004), Vector3(-6, 0, 0), 0.004)


## Fußraum, Pedale und Sitz.
func _cab(hull: Geo, grey: Material, dark: Material, rubber: Material, steel: Material) -> void:
	hull.box(rubber, Vector3(WIDTH - 0.04, 0.07, 0.76), Vector3(0, 0.265, -0.36), Vector3.ZERO, 0.01)
	# Gummi mit runden Noppen links und rechts der blanken, abgewetzten Platte
	for side: float in [-1.0, 1.0]:
		for row in 11:
			for column in 5:
				hull.cylinder(rubber, 0.017, 0.006, Vector3(side * (0.2 + column * 0.05), 0.302, -0.07 - row * 0.056), Vector3.ZERO, 0.014, 8)
	var scuffed := Wear.lacquer(Color(0.25, 0.28, 0.31), 0.35, {"reach": 0.4, "tender": 1.5, "coat": 0.0, "soil": 1.2, "bare": Color(0.4, 0.34, 0.26), "salt": SALT})
	hull.box(scuffed, Vector3(0.3, 0.014, 0.42), Vector3(0, 0.307, -0.24), Vector3.ZERO, 0.003)
	# Gelochte Pedale: links Bremse, rechts Gas
	var hole := Geo.material(Color(0.02, 0.02, 0.02), 0.9)
	for side: float in [-1.0, 1.0]:
		var tilt := Vector3(48, 0, 0)
		var at := Vector3(side * 0.27, 0.385, -0.56)
		var face := Basis.from_euler(Vector3(deg_to_rad(48), 0, 0))
		hull.box(steel, Vector3(0.085, 0.012, 0.15), at, tilt, 0.005)
		hull.rod(dark, 0.011, at + face * Vector3(0, -0.01, -0.02), Vector3(side * 0.27, 0.3, -0.65))
		for row in 4:
			for column in 2:
				hull.cylinder(hole, 0.0095, 0.0135, at + face * Vector3(-0.019 + column * 0.038, 0, -0.051 + row * 0.034), tilt, -1.0, 10)
	# Lenksäule zwischen zwei Wangen, unten im dunklen U-Profil
	for side: float in [-1.0, 1.0]:
		hull.hull(grey, [Vector2(-0.72, 0.3), Vector2(-0.72, 0.84), Vector2(-0.52, 0.86), Vector2(-0.6, 0.3)], 0.045, Vector3(side * 0.105, 0, DASH_BACK), 0.01, 0.008)
	hull.box(dark, Vector3(0.15, 0.56, 0.03), Vector3(0, 0.57, -0.68 + DASH_BACK), Vector3(6, 0, 0), 0.004)
	hull.rod(steel, 0.017, Vector3(0, 0.32, -0.66 + DASH_BACK), Vector3(0, 0.86, -0.56 + DASH_BACK))
	hull.box(dark, Vector3(0.1, 0.1, 0.06), Vector3(0, 0.72, -0.585 + DASH_BACK), Vector3(-10, 0, 0), 0.006)
	Wear.sticker(hull, Geo.paper(true), Vector2(0.06, 0.035), Vector3(0, 0.735, -0.553 + DASH_BACK), Vector3(-10, 0, 0), 0.3)
	# Rückseite des Bugs
	hull.box(dark, Vector3(WIDTH - 0.06, 0.36, 0.02), Vector3(0, 0.45, -0.692))
	# Rissiger Ledersitz: Kissen, Lehne, Keder und ein Flicken aus Klebeband
	var skin := _skin()
	hull.hull(skin, [Vector2(0.03, 0.68), Vector2(0.02, 0.755), Vector2(0.08, 0.8), Vector2(0.4, 0.775), Vector2(0.44, 0.7), Vector2(0.44, 0.68)], 0.52, Vector3.ZERO, 0.035, 0.05)
	hull.hull(skin, [Vector2(0.33, 0.76), Vector2(0.37, 1.02), Vector2(0.415, 1.18), Vector2(0.47, 1.18), Vector2(0.455, 0.98), Vector2(0.43, 0.76)], 0.48, Vector3.ZERO, 0.03, 0.05)
	hull.box(Geo.material(Color(0.2, 0.21, 0.22), 0.42), Vector3(0.12, 0.003, 0.09), Vector3(0.12, 0.7985, 0.15), Vector3(-3, 14, 0), 0.001)
	hull.box(dark, Vector3(0.4, 0.03, 0.36), Vector3(0, 0.675, 0.24))
	for side: float in [-1.0, 1.0]:
		hull.rod(dark, 0.014, Vector3(side * 0.29, 0.68, 0.42), Vector3(side * 0.29, 0.96, 0.4))
		hull.box(rubber, Vector3(0.05, 0.035, 0.26), Vector3(side * 0.29, 0.965, 0.3), Vector3.ZERO, 0.014)


## Breites graues Armaturenbrett mit zwei Bedienfeldern, Hebel und Zündschlüssel.
func _dash(hull: Geo, grey: Material, dark: Material, steel: Material) -> void:
	# In drei Stücken leicht um den Fahrer gebogen
	hull.hull(grey, [Vector2(-0.86, 0.8), Vector2(-0.885, 0.87), Vector2(-0.84, 0.935), Vector2(-0.6, 0.86), Vector2(-0.5, 0.8), Vector2(-0.52, 0.765)], 0.4, Vector3(0, 0, DASH_BACK), 0.02, 0.012)
	for side: float in [-1.0, 1.0]:
		var wing := Geo.new()
		wing.hull(grey, [Vector2(-0.17, 0.79), Vector2(-0.195, 0.86), Vector2(-0.16, 0.925), Vector2(0.06, 0.862), Vector2(0.14, 0.81), Vector2(0.12, 0.765)], 0.42, Vector3.ZERO, 0.025, 0.045)
		_graft(hull, grey, wing, Transform3D(Basis(Vector3.UP, side * -0.2), Vector3(side * 0.335, 0, -0.66 + DASH_BACK)))
		var face := Basis(Vector3.UP, side * -0.2) * Basis(Vector3.RIGHT, deg_to_rad(-74))
		var turn := face.get_euler() * (180.0 / PI)
		var at := Vector3(side * 0.328, 0.9, -0.682 + DASH_BACK) + face.y * -0.012
		VehiclePrint.put(hull, "pult_links" if side < 0 else "pult_rechts", 0.155, at + face.z * 0.0085, turn)
		if side < 0:
			_digits = Geo.sign_text(_upper, "0", Vector3.ZERO, 0.02, Color(1.0, 0.1, 0.06))
			_digits.transform = Transform3D(face, at + face * Vector3(0.0428, 0.0195, 0.0105))
			_digits.visibility_range_end = 6.0
			# Das Bedienfeld dahinter ist auch durchsichtig gezeichnet und käme sonst zuletzt.
			_digits.render_priority = 2
			for i in 3:
				var lamp := Geo.new()
				lamp.sphere(_dull, 0.0045, Vector3.ZERO, Vector3(1, 1, 0.5), 8)
				var node := lamp.instance(_upper)
				node.position = at + face * Vector3(0.0868 + i * 0.0109, 0.0194, 0.009)
				_lamps.append(node)
		else:
			# Zündschlüssel mit Ring und zwei Anhängern
			var lock := at + face * Vector3(0.056, 0.0295, 0.01)
			hull.cylinder(steel, 0.008, 0.012, lock, turn + Vector3(90, 0, 0), -1.0, 14)
			hull.box(steel, Vector3(0.018, 0.022, 0.003), lock + face.z * 0.018, turn + Vector3(0, 90, 0), 0.001)
			hull.ring(steel, 0.013, 0.0012, lock + face.z * 0.03 - Vector3(0, 0.006, 0), Vector3(70, 0, 20))
			hull.box(Geo.material(Color(0.7, 0.04, 0.03), 0.5), Vector3(0.02, 0.042, 0.005), lock + face.z * 0.034 + face * Vector3(0.008, -0.036, 0), turn + Vector3(0, 0, 14), 0.002)
			hull.box(Geo.material(Color(0.04, 0.16, 0.6), 0.5), Vector3(0.017, 0.036, 0.005), lock + face.z * 0.03 + face * Vector3(-0.012, -0.034, 0), turn + Vector3(0, 0, -18), 0.002)
	# Hebel rechts neben der Nabe mit Faltenbalg
	var foot := Vector3(0.1, 0.885, -0.64 + DASH_BACK)
	var way := Vector3(0.42, 0.75, 0.05).normalized()
	for i in 5:
		var at := foot + way * (0.006 + i * 0.011)
		hull.sphere(dark, 0.0185 - i * 0.002, at, Vector3(1, 0.45, 1), 12)
	hull.rod(steel, 0.0045, foot, foot + way * 0.09)
	hull.rod(dark, 0.011, foot + way * 0.07, foot + way * 0.135)
	# Bügel unter der Nabe mit zwei Sechskantschrauben
	hull.box(dark, Vector3(0.15, 0.05, 0.05), Vector3(0, 0.895, -0.555 + DASH_BACK), Vector3(28, 0, 0), 0.012)
	for side: float in [-1.0, 1.0]:
		hull.cylinder(steel, 0.0085, 0.006, Vector3(side * 0.045, 0.886, -0.5315 + DASH_BACK), Vector3(118, 0, 0), -1.0, 6)


## Übernimmt ein gedrehtes Teil in ein anderes Netz.
static func _graft(into: Geo, mat: Material, part: Geo, where: Transform3D) -> void:
	into.append(mat, part.mesh().surface_get_arrays(0), where, where.basis)


func _hoses(hull: Geo, hose: Material, dark: Material, steel: Material) -> void:
	# Dicker Saugschlauch vom Heck in den Tank, Ablassschlauch am Haken
	var low := Vector3(-0.13, 0.42, TAIL + 0.13)
	var high := Vector3(-0.25, 0.78, TAIL + 0.12)
	hull.hose(hose, 0.04, [Vector3(-0.05, 0.08, TAIL + 0.05), low, high, Vector3(-0.3, 1.04, TAIL + 0.03), Vector3(-0.29, 1.18, TAIL - 0.13), Vector3(-0.27, 1.15, 0.81)], 7)
	for i in 9:
		# Wendel des Schlauchs
		hull.ring(dark, 0.0405, 0.003, low.lerp(high, i / 8.0), Vector3(0, 0, 17))
	hull.hose(hose, 0.025, [Vector3(0.42, 0.34, TAIL - 0.02), Vector3(0.44, 0.32, TAIL + 0.06), Vector3(0.45, 0.55, TAIL + 0.08), Vector3(0.43, 0.76, TAIL + 0.06), Vector3(0.39, 0.8, TAIL + 0.03)], 6)
	hull.cylinder(Geo.material(Color(0.7, 0.5, 0.03), 0.5), 0.03, 0.055, Vector3(0.385, 0.805, TAIL + 0.02), Vector3(60, 0, 50), -1.0, 16)
	hull.box(steel, Vector3(0.03, 0.02, 0.09), Vector3(0.44, 0.6, TAIL + 0.03), Vector3.ZERO, 0.004)


## Großes, dünnes Lenkrad mit drei Speichen und runder Nabe.
func _steering(dark: Material) -> void:
	_wheel = Node3D.new()
	_wheel.position = Vector3(0, 0.985, -0.5 + DASH_BACK)
	_wheel.rotation_degrees.x = 32
	_upper.add_child(_wheel)
	var worn_rim := Wear.plastic(Color(0.05, 0.05, 0.055), 0.4, {"reach": 0.3, "tender": 1.6, "salt": SALT})
	var ring := Geo.new()
	ring.ring(worn_rim, 0.205, 0.0125, Vector3.ZERO)
	for i in 3:
		var turn := TAU * i / 3.0
		var way := Vector3(sin(turn), 0, -cos(turn))
		ring.box(dark, Vector3(0.022, 0.009, 0.18), way * 0.112 + Vector3(0, -0.006, 0), Vector3(0, -rad_to_deg(turn), 0), 0.004)
	ring.cylinder(dark, 0.041, 0.035, Vector3(0, -0.006, 0), Vector3.ZERO, 0.036, 28)
	ring.cylinder(worn_rim, 0.029, 0.01, Vector3(0, 0.016, 0), Vector3.ZERO, 0.024, 24)
	ring.cylinder(dark, 0.022, 0.1, Vector3(0, -0.06, 0), Vector3.ZERO, 0.026, 16)
	ring.instance(_wheel).visibility_range_end = DETAIL_RANGE
	hands = [_grip(_upper, Vector3.ZERO), _grip(_upper, Vector3.ZERO)]
	feet = [_grip(_upper, Vector3(-0.22, 0.38, -0.38)), _grip(_upper, Vector3(0.25, 0.42, -0.44))]


## Räder, Bürstenkopf und Sauglippe.
func _underside(red: Material, dark: Material, rubber: Material, steel: Material) -> void:
	var tread := Geo.material(Color(0.16, 0.16, 0.165), 0.85)
	_front = Node3D.new()
	_front.position = Vector3(0, FRONT_TIRE.x, axle_z - wheelbase)
	body.add_child(_front)
	for x: float in [-REAR_TRACK, REAR_TRACK]:
		var axle := Node3D.new()
		axle.position = Vector3(x, REAR_TIRE.x, axle_z)
		body.add_child(axle)
		_rear.append(axle)
	for mount: Node3D in [_front] + _rear:
		var radius := mount.position.y
		var broad := FRONT_TIRE.y if mount == _front else REAR_TIRE.y
		var tire := Geo.new()
		tire.cylinder(tread, radius, broad, Vector3.ZERO, Vector3(0, 0, 90), -1.0, 28)
		tire.cylinder(steel, radius * 0.58, broad + 0.006, Vector3.ZERO, Vector3(0, 0, 90), -1.0, 20)
		tire.cylinder(dark, radius * 0.2, broad + 0.02, Vector3.ZERO, Vector3(0, 0, 90), -1.0, 12)
		for i in 5:
			var turn := TAU * i / 5
			tire.cylinder(dark, radius * 0.09, broad + 0.012, Vector3(0, cos(turn), sin(turn)) * radius * 0.4, Vector3(0, 0, 90), -1.0, 8)
		var roll := Node3D.new()
		mount.add_child(roll)
		tire.instance(roll)
	# Bürstenkopf: rotes Gehäuse, Gummischürze, zwei Tellerbürsten, die seitlich herausschauen
	body.add_child(_deck)
	_deck.position.z = BRUSH_Z
	var deck := Geo.new()
	deck.hull(red, [Vector2(-0.31, 0.12), Vector2(-0.28, 0.225), Vector2(0.28, 0.225), Vector2(0.31, 0.12)], BREADTH * 1.2, Vector3.ZERO, 0.02, 0.05)
	deck.box(rubber, Vector3(BREADTH * 1.21, 0.07, 0.63), Vector3(0, 0.095, 0), Vector3.ZERO, 0.02)
	for side: float in [-1.0, 1.0]:
		deck.cylinder(rubber, 0.05, 0.06, Vector3(side * BREADTH * 0.61, 0.16, -0.22), Vector3.ZERO, -1.0, 16)
	deck.instance(_deck)
	var bristle := Geo.material(Color(0.05, 0.13, 0.3), 0.95)
	for side: float in [-1.0, 1.0]:
		var brush := Node3D.new()
		brush.position = Vector3(side * BREADTH * 0.3, 0, 0)
		_deck.add_child(brush)
		var disc := Geo.new()
		disc.cylinder(dark, 0.28, 0.026, Vector3(0, 0.068, 0), Vector3.ZERO, 0.265, 28)
		for i in 36:
			var turn := TAU * i / 36
			var out := Vector3(cos(turn), 0, sin(turn))
			disc.box(bristle, Vector3(0.03, 0.058, 0.03), out * 0.268 + Vector3(0, 0.03, 0), Vector3(0, -rad_to_deg(turn), 8), 0.004)
		disc.instance(brush).visibility_range_end = DETAIL_RANGE
		_brushes.append(brush)
	# Gebogene Sauglippe hinten an zwei Armen
	body.add_child(_lip)
	_lip.position.z = LIP_Z
	var lip := Geo.new()
	const PARTS := 14
	for i in PARTS:
		var across := (i + 0.5) / PARTS * 2.0 - 1.0
		var at := Vector3(across * BREADTH * 0.58, 0, 0.1 * (1.0 - across * across))
		var turn := Vector3(0, rad_to_deg(atan(0.2 * across / (BREADTH * 0.58))), 0)
		lip.box(steel, Vector3(BREADTH * 1.2 / PARTS, 0.055, 0.085), at + Vector3(0, 0.085, 0), turn, 0.004)
		lip.box(rubber, Vector3(BREADTH * 1.2 / PARTS, 0.06, 0.012), at + Vector3(0, 0.031, 0.034), turn)
		lip.box(rubber, Vector3(BREADTH * 1.2 / PARTS, 0.055, 0.012), at + Vector3(0, 0.034, -0.034), turn)
	for side: float in [-1.0, 1.0]:
		lip.rod(steel, 0.02, Vector3(side * 0.24, 0.11, 0.08), Vector3(side * 0.2, 0.3, -0.12))
		lip.cylinder(rubber, 0.045, 0.05, Vector3(side * BREADTH * 0.6, 0.07, 0.0), Vector3.ZERO, -1.0, 14)
		lip.cylinder(Geo.material(Color(0.7, 0.5, 0.03), 0.5), 0.026, 0.045, Vector3(side * 0.24, 0.135, 0.08), Vector3.ZERO, -1.0, 8)
	lip.cylinder(dark, 0.05, 0.09, Vector3(-0.05, 0.14, 0.08), Vector3.ZERO, -1.0, 16)
	lip.instance(_lip).visibility_range_end = DETAIL_RANGE


## Altes Kunstleder: speckig mit feinen Rissen.
static func _skin() -> StandardMaterial3D:
	if _leather == null:
		_leather = StandardMaterial3D.new()
		_leather.albedo_color = Color(0.035, 0.034, 0.034)
		_leather.roughness = 0.4
		_leather.uv1_triplanar = true
		# Dieselben Schalter wie Geo.textured
		_leather.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		_leather.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_leather.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		_leather.uv1_scale = Vector3.ONE * 5.0
		var cracks := FastNoiseLite.new()
		cracks.noise_type = FastNoiseLite.TYPE_CELLULAR
		cracks.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		cracks.cellular_jitter = 1.0
		cracks.frequency = 0.055
		cracks.fractal_type = FastNoiseLite.FRACTAL_FBM
		cracks.fractal_octaves = 2
		cracks.domain_warp_enabled = true
		cracks.domain_warp_amplitude = 22.0
		cracks.domain_warp_frequency = 0.012
		var bumps := NoiseTexture2D.new()
		bumps.noise = cracks
		bumps.width = 256
		bumps.height = 256
		bumps.seamless = true
		bumps.as_normal_map = true
		bumps.bump_strength = 5.0
		_leather.normal_enabled = true
		_leather.normal_texture = bumps
		_leather.normal_scale = 0.9
	return _leather


func hint() -> String:
	if _draining:
		return tr("Tank läuft leer")
	if is_full():
		return tr("Tank voll   ·   Zum Ablauf am Ladegerät fahren")
	return tr("scrub  Bürsten heben" if working else "scrub  Bürsten senken")


func is_full() -> bool:
	return dirty >= TANK - 0.001


## Wischt und saugt gerade wirklich, also unten und in Vorwärtsfahrt.
func wipes() -> bool:
	return working and _lowered >= 1.0 and speed > 0.02 and not is_full()


func set_working(on: bool) -> void:
	if on == working or (on and is_full()):
		return
	working = on
	_wiped = Vector3.INF
	Noises.play(self, SOUNDS.switch, global_position, -8.0, 1.3)
	if not on:
		Noises.play(self, SOUNDS.stop, global_position)
	_show_tank()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventJoypadButton or not driver or not driver.has_control():
		return
	if event.is_action_pressed("scrub"):
		_by_pad = true
		_pad_asks = not Input.is_action_pressed("fork_down")
	elif event.is_action_pressed("fork_down"):
		_pad_asks = false
	elif event.is_action_released("scrub"):
		if _pad_asks:
			set_working(not working)
		_pad_asks = false


func _physics_process(delta: float) -> void:
	if driver and driver.has_control() and Input.is_action_just_pressed("scrub") and not _by_pad:
		set_working(not working)
	_by_pad = false
	if driver and not _had_driver:
		Noises.play(self, SOUNDS.key, global_position)
	_had_driver = driver != null
	super(delta)
	_drain_tank(delta)
	if wipes():
		_clean()
	else:
		_wiped = Vector3.INF
		_wet = move_toward(_wet, 0.0, 2.0 * delta)


## Ein Stück Boden, je Zentimeterweg höchstens einmal.
func _clean() -> void:
	const STEP := 0.09
	var across := global_basis.x
	var lip := to_global(Vector3(0, 0, LIP_Z))
	if _wiped.is_finite() and _wiped.distance_to(lip) < STEP:
		return
	var way := _wiped.distance_to(lip) if _wiped.is_finite() else STEP
	var length := way + 0.12
	var got := Spills.soak_up(lip, across, BREADTH, length, TANK - dirty)
	_wet = move_toward(_wet, 1.0 if got > 0.002 else 0.0, 0.25)
	dirty = minf(dirty + got + way * float(Balance.SCRUBBER.use), TANK)
	FloorCare.wipe(lip, across, BREADTH, length)
	var brush := to_global(Vector3(0, 0, BRUSH_Z))
	get_tree().call_group("litter", "sweep", brush, across, BREADTH, 0.4)
	var marks := get_tree().get_first_node_in_group("skid_marks") as SkidMarks
	if marks and _wiped.is_finite():
		marks.lay(_wiped, lip, BREADTH, 1.0, SkidMarks.Kind.WIPED)
	_wiped = lip
	_show_tank()
	if is_full():
		set_working(false)


## Am Stellplatz läuft das Schmutzwasser von selbst in den Ablauf.
func _drain_tank(delta: float) -> void:
	var flows := dirty > 0.0 and absf(speed) < 0.3 and CleaningStation.is_near(global_position)
	if flows != _draining:
		_draining = flows
		_show_tank()
	if flows:
		dirty = maxf(dirty - float(Balance.SCRUBBER.drain) * delta, 0.0)
		_show_tank()


func _show_tank() -> void:
	if _digits == null:
		return
	var text := str(roundi(dirty / TANK * 100.0))
	if _digits.text != text:
		_digits.text = text
	# Lämpchen: Bürsten unten, Saugen, Tank
	var on := working and not is_full()
	for i in 3:
		_lamps[i].material_override = (_alarm if is_full() else _glow if _draining else _dull) if i == 2 else (_glow if on else _dull)


func _animate(delta: float) -> void:
	var before := _lowered
	_lowered = move_toward(_lowered, float(working), delta / LOWERING)
	var lift := LIFTED * (1.0 - smoothstep(0.0, 1.0, _lowered))
	_deck.position.y = lift
	_lip.position.y = lift
	for i in _brushes.size():
		_brushes[i].rotate_y((1.0 if i else -1.0) * BRUSH_SPIN * _lowered * delta)
	_front.rotation.y = steer
	for mount: Node3D in [_front] + _rear:
		(mount.get_child(0) as Node3D).rotate_x(-speed * delta / mount.position.y)
	_wheel.rotation = Vector3(deg_to_rad(32), 0, 0)
	_wheel.rotate_object_local(Vector3.UP, steer * 4.0)
	_hold_wheel(_wheel, 32.0, steer * 4.0, 0.165, 0.035, 0.02)
	var runs := _lowered if working else 0.0
	if before < 1.0 and _lowered >= 1.0:
		Noises.play(self, SOUNDS.lip, to_global(Vector3(0, 0, LIP_Z)))
	_spin = move_toward(_spin, float(working), delta / (1.2 if working else 0.15))
	# Mit Wasser in der Lippe arbeitet er schwerer: etwas tiefer, dazu schlürft es.
	var turns := lerpf(0.45, 1.0, sin(_spin * PI / 2)) if working else 1.0
	_suction.pitch_scale = turns * lerpf(1.0, 0.95, _wet) * lerpf(1.0, 0.98, minf(absf(speed), 1.0))
	Noises.set_level(_suction, _spin * sqrt(1.0 - 0.7 * _wet))
	Noises.set_level(_slurp, _spin * sqrt(_wet))
	var pace := clampf(absf(speed) / max_forward, 0.0, 1.0)
	_scrub.pitch_scale = lerpf(0.9, 1.05, pace)
	Noises.set_level(_scrub, runs * lerpf(0.45, 1.0, pace))
	# Je leerer der Tank, desto heller gluckert es.
	_drain.pitch_scale = lerpf(1.15, 0.95, dirty / TANK)
	_flow = move_toward(_flow, float(_draining), 3.0 * delta)
	Noises.set_level(_drain, _flow)


func to_save() -> Dictionary:
	return {"dirty": dirty}


func from_save(data: Dictionary) -> void:
	dirty = clampf(data.get("dirty", 0.0), 0.0, TANK)
	_show_tank()
