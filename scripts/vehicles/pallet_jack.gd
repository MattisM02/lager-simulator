class_name PalletJack
extends Vehicle
## Ameise: Niederhubwagen mit Standplattform. Gelbe Haube auf grauer Schürze vorn, dahinter der Stand
## mit Lehne und Schutzbügel, Gabel hinter dem Fahrer.

var fork_color := Color(0.36, 0.37, 0.39)
var number := "71"
## Blank gescheuertes Grau der Schürze.
const SCRAPED := Color(0.72, 0.73, 0.74)
## Bis zu dieser Höhe stößt die Haube an.
const HOOD_REACH := 1.0
## Dellen an den Ecken der Schürze, an der Haube und unten an der Rückwand.
const DENTS := [
	[Vector3(-0.38, 0.2, -1.08), 0.24, Vector3(0.06, 0.0, 0.06)],
	[Vector3(0.4, 0.22, -0.78), 0.2, Vector3(-0.05, 0.0, 0.0)],
	[Vector3(0.3, 0.62, -1.06), 0.16, Vector3(-0.015, 0.0, 0.045)],
	[Vector3(-0.3, 0.16, 0.19), 0.17, Vector3(0.0, 0.0, -0.035)],
]
var _wheel: Node3D
var _tiller: Tiller
## So steil steht der Lenkgriff (Grad, 0 = flach).
const TILLER_TILT := 42.0
var _list := PickList.new()
var _display := VehicleScreen.create(Vector2(0.105, 0.14))


func _build() -> void:
	title = "Ameise"
	key = "BT"
	_set_drive(Balance.PALLET_JACK)
	wheelbase = 1.75
	axle_z = 1.05
	tracks = [Vector3(0, -0.8, 0.09), Vector3(-0.33, -0.95, 0.045), Vector3(0.33, -0.95, 0.045)]
	shades = [Rect2(-0.72, -1.5, 1.44, 2.1), Rect2(-0.55, -1.2, 1.1, 1.0), Rect2(-0.4, 0.1, 0.34, 1.3), Rect2(0.06, 0.1, 0.34, 1.3)]
	seat = Vector3(0, 0.16, -0.24)
	lean = 0.12
	# Zurückgelehnt an das Polster: So liegt das Lenkrad im Bild und nicht darunter.
	eye_height = 1.57
	eye_reach = -0.14
	has_fork = true
	fork_max = 0.2
	load_z = 0.86
	fork_tip = 1.5
	leave_speed = INF
	_add_beam(self, Vector3(0, 0.62, -1.12), -5.0)
	_add_tail(Vector3(0, 0.75, 0.22))
	hum_pitch = 1.25

	var salt := number.to_float()
	var yellow := Wear.lacquer(Color(1.0, 0.64, 0.02), 0.0, {"reach": HOOD_REACH, "salt": salt})
	var dark := Wear.plastic(Color(0.13, 0.15, 0.18), 0.6, {"reach": 0.5, "salt": salt})
	# Die Schürze bekommt jeden Rempler ab.
	var grey := Wear.lacquer(Color(0.36, 0.37, 0.39), 0.0, {"reach": 0.7, "tender": 1.25, "soil": 0.8, "rubber": 0.45, "bare": SCRAPED, "salt": salt})
	var steel := Wear.lacquer(Color(0.7, 0.71, 0.73), 0.85, {"reach": 0.4, "coat": 0.0})
	var red := Geo.material(Color(0.75, 0.05, 0.04), 0.45)
	var rubber := Wear.plastic(Color(0.04, 0.04, 0.045), 0.9, {"reach": 0.4, "soil": 2.0})
	# Der Bug der Haube ist die Ladeklappe: dieselbe Form, an einer Fuge geteilt.
	var bonnet := Geo.new()
	bonnet.hull(yellow, [Vector2(-1.06, 0.35), Vector2(-1.09, 0.4), Vector2(-1.065, 0.7), Vector2(-0.97, 0.81), Vector2(-0.52, 0.81),
			Vector2(-0.48, 0.76), Vector2(-0.48, 0.35)], 0.76, Vector3.ZERO, 0.06, 0.09)
	var halves := ChargePort.split(bonnet, yellow, LID_Z, LID_GAP)
	var lid := halves[0]
	var hull := halves[1]
	# Werkstoffe, die beide Teile ohnehin haben: So kostet die Fuge keinen Zeichenaufruf mehr.
	var seal := Geo.material(Color(0.03, 0.03, 0.03), 0.9)
	ChargePort.tray(lid, halves[0], yellow, dark, dark, LID_Z - LID_GAP / 2.0, Rect2(-0.29, 0.43, 0.58, 0.3), LID_Z - 0.04)
	ChargePort.tray(hull, halves[1], yellow, seal, seal, LID_Z + LID_GAP / 2.0, Rect2(-0.31, 0.4, 0.62, 0.36), LID_Z + 0.135)
	hull.hull(grey, [Vector2(-1.07, 0.04), Vector2(-1.13, 0.1), Vector2(-1.13, 0.31), Vector2(-1.09, 0.37), Vector2(-0.44, 0.37),
			Vector2(-0.44, 0.04)], 0.8, Vector3.ZERO, 0.03, 0.1)
	hull.box(dark, Vector3(0.6, 0.03, 0.34), Vector3(0, 0.81, -0.8), Vector3.ZERO, 0.01)
	# Not-Halt, Schlüssel, Ladeanzeige, Rand der Ablage
	hull.box(yellow, Vector3(0.08, 0.025, 0.08), Vector3(0.24, 0.825, -0.6), Vector3.ZERO, 0.008)
	hull.cylinder(dark, 0.016, 0.03, Vector3(0.24, 0.85, -0.6))
	hull.cylinder(red, 0.029, 0.016, Vector3(0.24, 0.868, -0.6), Vector3.ZERO, 0.024, 20)
	hull.cylinder(steel, 0.013, 0.012, Vector3(-0.25, 0.816, -0.57), Vector3.ZERO, -1.0, 12)
	hull.box(steel, Vector3(0.004, 0.035, 0.016), Vector3(-0.25, 0.835, -0.57))
	hull.box(dark, Vector3(0.12, 0.02, 0.05), Vector3(-0.15, 0.815, -0.565), Vector3.ZERO, 0.006)
	for i in 5:
		hull.box(Geo.material(Color(0.2, 0.9, 0.35) if i > 0 else Color(1.0, 0.6, 0.1), 0.4, 0.0, 1.0), Vector3(0.014, 0.004, 0.022), Vector3(-0.19 + i * 0.02, 0.826, -0.565))
	for side: float in [-1.0, 1.0]:
		hull.box(dark, Vector3(0.015, 0.05, 0.34), Vector3(side * 0.3, 0.835, -0.8), Vector3.ZERO, 0.006)
	hull.box(dark, Vector3(0.6, 0.05, 0.015), Vector3(0, 0.835, -0.965), Vector3.ZERO, 0.006)
	hull.box(dark, Vector3(0.76, 0.1, 0.5), Vector3(0, 0.11, -0.22), Vector3.ZERO, 0.02)
	# Rückenlehne
	hull.box(grey, Vector3(0.78, 0.8, 0.07), Vector3(0, 0.46, 0.16), Vector3.ZERO, 0.03)
	for side: float in [-1.0, 1.0]:
		# Seitenwangen, die den Stand hinten einfassen
		hull.hull(grey, [Vector2(-0.02, 0.06), Vector2(-0.02, 0.42), Vector2(0.06, 0.84), Vector2(0.1, 0.88), Vector2(0.19, 0.88), Vector2(0.19, 0.06)],
				0.13, Vector3(side * 0.325, 0, 0), 0.02, 0.02)
		hull.rod(grey, 0.019, Vector3(side * 0.31, 0.84, 0.15), Vector3(side * 0.29, 1.4, 0.17))
		hull.rod(grey, 0.019, Vector3(side * 0.29, 1.4, 0.17), Vector3(side * 0.22, 1.48, 0.172))
	hull.rod(grey, 0.019, Vector3(-0.225, 1.48, 0.172), Vector3(0.225, 1.48, 0.172))
	# Lehne: unten breites Polster, oben schmaler, dahinter der Schild im Bügel
	hull.box(dark, Vector3(0.44, 0.34, 0.08), Vector3(0, 0.84, 0.1), Vector3(4, 0, 0), 0.035)
	hull.box(dark, Vector3(0.36, 0.2, 0.1), Vector3(0, 1.1, 0.12), Vector3(8, 0, 0), 0.04)
	hull.box(grey, Vector3(0.4, 0.42, 0.012), Vector3(0, 1.25, 0.168), Vector3(2, 0, 0), 0.004)
	# Klemmbrett mit Auftragszettel
	hull.rod(steel, 0.018, Vector3(0.27, 0.8, -0.95), Vector3(0.27, 1.12, -0.95))
	hull.box(dark, Vector3(0.26, 0.36, 0.02), Vector3(0.27, 1.2, -0.95), Vector3(-35, 0, 0), 0.005)
	hull.sheet(Geo.material(Color(0.93, 0.93, 0.9), 0.8), Vector2(0.23, 0.31), Vector3(0.27, 1.21, -0.936), Vector3(-35, 0, 0))
	_list.position = Vector3(0.27, 1.21, -0.936) + Vector3(0, 0, 0.0015).rotated(Vector3.RIGHT, deg_to_rad(-35.0))
	_list.rotation_degrees.x = -35
	body.add_child(_list)
	_display.position = Vector3(-0.3, 1.127, -0.953) + Vector3(0, 0, 0.002).rotated(Vector3.RIGHT, deg_to_rad(-25.0))
	_display.rotation_degrees.x = -25
	body.add_child(_display)
	panels = {_list: PickList.PAPER, _display: _display.size}
	screen = _display
	board = _list
	hull.box(steel, Vector3(0.14, 0.03, 0.03), Vector3(0.27, 1.335, -1.02), Vector3(-35, 0, 0), 0.006)
	_details(hull, lid, dark, steel, rubber)
	# Lenksäule lehnt sich zum Fahrer.
	hull.hull(dark, [Vector2(-0.96, 0.8), Vector2(-0.9, 0.9), Vector2(-0.7, 1.15), Vector2(-0.61, 1.13), Vector2(-0.68, 0.8)], 0.17, Vector3.ZERO, 0.03, 0.03)
	hull.cylinder(rubber, 0.13, 0.1, Vector3(0, 0.13, -0.8), Vector3(0, 0, 90))
	_stickers(hull)
	Wear.dent(hull, DENTS)
	hull.instance(body)
	_build_port(lid)

	_wheel = Node3D.new()
	_wheel.position = Vector3(0, 1.15, -0.6)
	_wheel.rotation_degrees.x = TILLER_TILT
	body.add_child(_wheel)
	_tiller = Tiller.new()
	_wheel.add_child(_tiller)
	hands.assign(_tiller.grips)

	var forks := Geo.new()
	var paint := Wear.lacquer(fork_color, 0.0, {"reach": 0.3, "tender": 1.2, "salt": salt, "rubbed": Vector2(0.75 + reach, 1.45 + reach)})
	for side: float in [-0.19, 0.19]:
		forks.box(paint, Vector3(0.16, 0.05, 1.2 + reach), Vector3(side, 0.07, 0.8 + reach / 2), Vector3.ZERO, 0.015)
		# Spitze läuft flach aus und ist blank gescheuert.
		forks.hull(steel, [Vector2(1.38, 0.047), Vector2(1.38, 0.094), Vector2(1.43, 0.09), Vector2(1.5, 0.066), Vector2(1.5, 0.05)],
				0.158, Vector3(side, 0, reach), 0.004, 0.004)
		forks.box(steel, Vector3(0.05, 0.003, 1.0 + reach), Vector3(side, 0.0955, 0.86 + reach / 2))
		# Stange des Hubzylinders, Schweißnaht und Verschraubung am Gabelrücken
		var out := signf(side)
		forks.cylinder(Geo.material(Color(0.8, 0.82, 0.85), 0.12, 1.0), 0.012, 0.16, Vector3(out * 0.33, 0.32, 0.215), Vector3.ZERO, -1.0, 12)
		forks.box(steel, Vector3(0.07, 0.05, 0.05), Vector3(out * 0.32, 0.235, 0.21), Vector3.ZERO, 0.01)
		forks.rod(paint, 0.008, Vector3(side - 0.075, 0.097, 0.234), Vector3(side + 0.075, 0.097, 0.234), 6)
		for x: float in [-0.05, 0.05]:
			forks.cylinder(steel, 0.011, 0.01, Vector3(side + x, 0.19, 0.233), Vector3(90, 0, 0), -1.0, 6)
	forks.box(paint, Vector3(0.6, 0.2, 0.06), Vector3(0, 0.15, 0.2), Vector3.ZERO, 0.015)
	VehiclePrint.put(forks, "quetschgefahr", 0.045, Vector3(0, 0.17, 0.2315))
	forks.instance(fork)
	Geo.collider(self, Vector3(0.78, 1.0, 1.24), Vector3(0, 0.56, -0.44))


## Halb abgerissene Aufkleber auf Haube und Schürze.
func _stickers(hull: Geo) -> void:
	Wear.sticker(hull, Geo.paper(true), Vector2(0.13, 0.08), Vector3(-0.382, 0.7, -0.86), Vector3(0, -90, 0), 0.4)
	Wear.sticker(hull, Geo.paper(false), Vector2(0.09, 0.12), Vector3(0.27, 0.72, 0.1975), Vector3.ZERO, 0.25)
	Wear.sticker(hull, Geo.material(Color(0.95, 0.75, 0.05), 0.6), Vector2(0.08, 0.08), Vector3(-0.29, 0.62, 0.1975), Vector3(0, 0, 12), 0.5)


func _details(hull: Geo, lid: Geo, dark: Material, steel: Material, rubber: Material) -> void:
	var seam := Geo.material(Color(0.03, 0.03, 0.03), 0.9)
	var light := Geo.material(Color(1.0, 0.95, 0.85), 0.2, 0.0, 2.0)
	var roller := Geo.material(Color(0.82, 0.74, 0.55), 0.5)
	var warning := Geo.material(Color(1.0, 0.75, 0.05), 0.5)
	# Haubenfugen, Lüftungsschlitze, Rammschutz, Scheinwerfer
	for side: float in [-1.0, 1.0]:
		hull.box(seam, Vector3(0.004, 0.34, 0.006), Vector3(side * 0.379, 0.57, -0.62))
		for i in 6:
			hull.box(seam, Vector3(0.006, 0.012, 0.2), Vector3(side * 0.379, 0.4 + i * 0.026, -0.82))
		hull.cylinder(rubber, 0.06, 0.05, Vector3(side * 0.33, 0.06, -0.95), Vector3(0, 0, 90))
		# Lastrollen unter den Gabeln: Sie bleiben am Boden, wenn die Gabel steigt.
		for z: float in [1.12 + reach, 1.2 + reach]:
			hull.cylinder(roller, 0.035, 0.1, Vector3(side * 0.19, 0.035, z), Vector3(0, 0, 90), -1.0, 20)
			hull.cylinder(steel, 0.012, 0.13, Vector3(side * 0.19, 0.035, z), Vector3(0, 0, 90))
		for x: float in [-0.058, 0.058]:
			hull.box(dark, Vector3(0.01, 0.03, 0.12), Vector3(side * 0.19 + x, 0.035, 1.16 + reach))
		# Warnstreifen an der Trittkante, Rücklichter
		for i in 6:
			hull.box(warning if i % 2 == 0 else seam, Vector3(0.006, 0.035, 0.077), Vector3(side * 0.381, 0.125, -0.41 + i * 0.077))
		hull.box(_tail_look, Vector3(0.05, 0.022, 0.008), Vector3(side * 0.32, 0.755, 0.196), Vector3.ZERO, 0.003)
		# Schmale Scheinwerfer, die sich an den Ecken nach oben ziehen
		lid.box(dark, Vector3(0.24, 0.07, 0.03), Vector3(side * 0.2, 0.715, -1.052), Vector3(-30, side * -6, side * 14), 0.012)
		lid.box(light, Vector3(0.2, 0.036, 0.012), Vector3(side * 0.2, 0.722, -1.066), Vector3(-30, side * -6, side * 14), 0.006)
	# Plakette für den Akku
	lid.cylinder(Geo.material(Color(0.86, 0.87, 0.88), 0.5), 0.075, 0.006, Vector3(0.2, 0.56, -1.079), Vector3(94.8, 0, 0), -1.0, 32)
	VehiclePrint.put(lid, "liion", 0.145, Vector3(0.2, 0.56, -1.0845), Vector3(4.8, 180, 0))
	VehiclePrint.put(lid, "nordhub_dunkel", 0.075, Vector3(-0.13, 0.47, -1.0895), Vector3(4.8, 180, 0))
	for i in 7:
		hull.box(rubber, Vector3(0.68, 0.012, 0.02), Vector3(0, 0.164, -0.42 + i * 0.065))
	hull.rod(steel, 0.014, Vector3(-0.3, 0.8, -0.98), Vector3(-0.3, 1.05, -0.98))
	hull.box(dark, Vector3(0.13, 0.19, 0.03), Vector3(-0.3, 1.12, -0.97), Vector3(-25, 0, 0), 0.01)
	hull.box(Geo.material(Color(0.02, 0.09, 0.14), 0.25, 0.0, 0.6), Vector3(0.105, 0.14, 0.004), Vector3(-0.3, 1.127, -0.953), Vector3(-25, 0, 0))
	for side: float in [-1.0, 1.0]:
		VehiclePrint.number(hull, number, 0.13, Vector3(side * 0.382, 0.63, -0.72), Vector3(0, side * 90, 0))
	VehiclePrint.put(hull, "nordhub_hell", 0.1, Vector3(0, 0.51, 0.197))
	VehiclePrint.put(hull, "max_2000", 0.05, Vector3(0, 0.42, 0.197))
	_signs(hull)
	_fittings(hull, dark, steel, rubber)


## Vorgeschriebene Schilder, dort wo sie an echten Geräten kleben.
func _signs(hull: Geo) -> void:
	VehiclePrint.put(hull, "typenschild", 0.07, Vector3(-0.155, 0.65, 0.197))
	VehiclePrint.put(hull, "warnung_fuss", 0.065, Vector3(0.12, 0.65, 0.197))
	VehiclePrint.put(hull, "verbot_mitfahren", 0.065, Vector3(0.2, 0.65, 0.197))
	VehiclePrint.put(hull, "pruefung", 0.055, Vector3(-0.382, 0.73, -0.6), Vector3(0, -90, 0))
	VehiclePrint.put(hull, "pruefung", 0.055, Vector3(0.382, 0.73, -0.6), Vector3(0, 90, 0))
	VehiclePrint.put(hull, "warnung_strom", 0.06, Vector3(0.382, 0.72, -0.9), Vector3(0, 90, 0))


## Was am Gerät hängt, klemmt und angeschraubt ist: Schläuche, Hubzylinder, Handscanner, Schrauben.
func _fittings(hull: Geo, dark: Material, steel: Material, rubber: Material) -> void:
	var chrome := Geo.material(Color(0.8, 0.82, 0.85), 0.12, 1.0)
	for side: float in [-1.0, 1.0]:
		# Hubzylinder neben der Gabel; die blanke Stange gehört zur Gabel und fährt hinein.
		hull.cylinder(dark, 0.024, 0.24, Vector3(side * 0.33, 0.46, 0.215))
		hull.cylinder(steel, 0.028, 0.02, Vector3(side * 0.33, 0.345, 0.215))
		hull.hose(rubber, 0.008, [Vector3(side * 0.33, 0.57, 0.215), Vector3(side * 0.31, 0.63, 0.225), Vector3(side * 0.25, 0.6, 0.212), Vector3(side * 0.24, 0.56, 0.18)])
		# Verschraubung der Rückwand und der Haube
		for y: float in [0.28, 0.735]:
			hull.cylinder(steel, 0.009, 0.008, Vector3(side * 0.355, y, 0.197), Vector3(90, 0, 0), -1.0, 6)
		for z: float in [-0.95, -0.53]:
			hull.cylinder(steel, 0.008, 0.008, Vector3(side * 0.381, 0.43, z), Vector3(0, 0, 90), -1.0, 6)
	# Kabel vom Display am Halter hinab in die Haube
	hull.hose(rubber, 0.005, [Vector3(-0.3, 1.04, -0.985), Vector3(-0.325, 0.99, -0.99), Vector3(-0.285, 0.92, -0.985), Vector3(-0.31, 0.84, -0.965), Vector3(-0.27, 0.8, -0.95)])
	# Bedienfeld auf der Haube vor dem Stand
	hull.box(dark, Vector3(0.15, 0.014, 0.068), Vector3(0.09, 0.812, -0.565), Vector3.ZERO, 0.004)
	VehiclePrint.put(hull, "tasten", 0.058, Vector3(0.09, 0.8198, -0.565), Vector3(-90, 0, 0))
	# Handscanner in der Halterung mit Wendelkabel, daneben Klebeband, Stift und Becher in der Ablage
	hull.box(dark, Vector3(0.07, 0.05, 0.05), Vector3(0.2, 0.85, -0.72), Vector3.ZERO, 0.01)
	hull.box(rubber, Vector3(0.036, 0.13, 0.042), Vector3(0.2, 0.92, -0.715), Vector3(14, 0, 0), 0.012)
	hull.box(Geo.material(Color(0.0, 0.4, 0.42), 0.4), Vector3(0.056, 0.045, 0.11), Vector3(0.2, 0.99, -0.72), Vector3(14, 0, 0), 0.014)
	hull.box(Geo.material(Color(0.03, 0.03, 0.03), 0.9), Vector3(0.042, 0.028, 0.004), Vector3(0.2, 1.004, -0.776), Vector3(14, 0, 0))
	var coil: Array[Vector3] = []
	for i in 45:
		var along := i / 44.0
		coil.append(Vector3(0.18, 0.88 - 0.05 * sin(along * PI), -0.75).lerp(Vector3(0.09, 0.86 - 0.05 * sin(along * PI), -0.86), along)
				+ Vector3(0, cos(i * 1.57), sin(i * 1.57)) * 0.009)
	hull.hose(rubber, 0.0028, coil, 1)
	hull.ring(Geo.material(Color(0.55, 0.36, 0.16), 0.35), 0.036, 0.022, Vector3(-0.2, 0.835, -0.72))
	hull.cylinder(Geo.material(Color(0.86, 0.87, 0.88), 0.5), 0.03, 0.09, Vector3(-0.22, 0.868, -0.86), Vector3.ZERO, 0.036, 20)
	hull.cylinder(rubber, 0.031, 0.002, Vector3(-0.22, 0.9135, -0.86), Vector3.ZERO, -1.0, 20)
	hull.rod(chrome, 0.004, Vector3(0.12, 0.83, -0.94), Vector3(0.25, 0.83, -0.9), 8)


## Hier teilt sich die Haube, davor klappt sie auf.
const LID_Z := -0.985
const LID_GAP := 0.004
const LID_HINGE := Vector3(0, 0.8, LID_Z)
const SOCKET := Vector3(0.17, 0.555, -0.905)


## Unter der Klappe: Batterie, Buchse mit ihren Leitungen und Ladeleuchte. Die Klappe hängt oben am Scharnier.
func _build_port(lid: Geo) -> void:
	port = ChargePort.new()
	port.name = "ChargePort"
	body.add_child(port)
	port.lid.position = LID_HINGE
	Wear.dent(lid, DENTS)
	lid.instance(port.lid, "Lid").position = -LID_HINGE
	var steel := Geo.material(Color(0.7, 0.71, 0.73), 0.35, 0.85)
	var case := Geo.material(Color(0.24, 0.29, 0.36), 0.55)
	var black := Geo.material(Color(0.04, 0.04, 0.045), 0.6)
	var orange := Geo.material(Color(0.95, 0.36, 0.04), 0.5)
	var red := Geo.material(Color(0.7, 0.05, 0.04), 0.5)
	var inside := Geo.new()
	inside.box(case, Vector3(0.34, 0.27, 0.09), Vector3(-0.12, 0.545, -0.895), Vector3.ZERO, 0.012)
	inside.box(black, Vector3(0.342, 0.03, 0.092), Vector3(-0.12, 0.655, -0.895), Vector3.ZERO, 0.01)
	VehiclePrint.put(inside, "liion", 0.11, Vector3(-0.17, 0.55, -0.9405), Vector3(0, 180, 0))
	VehiclePrint.put(inside, "warnung_strom", 0.06, Vector3(-0.03, 0.55, -0.9405), Vector3(0, 180, 0))
	# Rahmen der Buchse, vier Seiten um die Öffnung
	for side: float in [-1.0, 1.0]:
		inside.box(orange, Vector3(0.016, 0.082, 0.06), SOCKET + Vector3(side * 0.041, 0, 0.0), Vector3.ZERO, 0.004)
		inside.box(orange, Vector3(0.066, 0.016, 0.06), SOCKET + Vector3(0, side * 0.033, 0.0), Vector3.ZERO, 0.004)
		inside.hose(red if side < 0.0 else black, 0.008, [Vector3(-0.02 + side * 0.03, 0.665, -0.9), Vector3(0.03 + side * 0.02, 0.705, -0.905),
				Vector3(0.12 + side * 0.012, 0.69, -0.895), Vector3(SOCKET.x + side * 0.015, 0.6, -0.885)])
	inside.box(black, Vector3(0.07, 0.055, 0.01), SOCKET + Vector3(0, 0, 0.026))
	inside.cylinder(port.lamp(), 0.009, 0.008, SOCKET + Vector3(0, 0.07, 0.015), Vector3(90, 0, 0), -1.0, 12)
	# Gasdruckfeder-Halter und Scharniere
	for side: float in [-1.0, 1.0]:
		inside.cylinder(steel, 0.007, 0.07, LID_HINGE + Vector3(side * 0.2, -0.008, 0.006), Vector3(0, 0, 90), -1.0, 10)
	inside.instance(port.inside, "Battery")
	# Die Spitze des Steckers zeigt ins Gerät.
	port.socket.position = SOCKET + Vector3(0, 0, 0.012)
	port.socket.rotation.y = PI


## Genauer als die Kollision: Das Kabel liegt auf der Haube, der Schürze und den Gabeln auf, nicht in der Luft darüber.
func cable_blocks() -> Array[PowerCable.Block]:
	if port == null:
		return super.cable_blocks()
	var result: Array[PowerCable.Block] = []
	for box: Array in [
		[body, Vector3(0, 0.205, -0.785), Vector3(0.8, 0.33, 0.69)],
		[body, Vector3(0, 0.59, -0.665), Vector3(0.76, 0.44, 0.37)],
		[body, Vector3(0, 0.11, -0.22), Vector3(0.76, 0.1, 0.5)],
		[body, Vector3(0, 0.73, 0.15), Vector3(0.78, 1.36, 0.1)],
		[body, Vector3(0, 0.97, -0.78), Vector3(0.17, 0.34, 0.33)],
		[port.lid, Vector3(0, -0.215, -0.045), Vector3(0.74, 0.43, 0.09)],
		[fork, Vector3(-0.19, 0.07, 0.86 + reach / 2.0), Vector3(0.16, 0.055, 1.28 + reach)],
		[fork, Vector3(0.19, 0.07, 0.86 + reach / 2.0), Vector3(0.16, 0.055, 1.28 + reach)],
	]:
		result.append(PowerCable.Block.create(box[0], Transform3D(Basis.IDENTITY, box[1]), box[2]))
	return result


## Klemmbrett: der Auftrag, der am besten zur Palette passt. Das Display wiederholt ihn nicht, es zeigt nur den laufenden
## Schritt und wie weit er ist.
func show_orders(orders: Array[Order], pay := Callable()) -> void:
	var order := Order.best_for(orders, load_pallet)
	var next: Dictionary = pause_note.page
	if order:
		var contents := load_pallet.contents() if load_pallet else {}
		var packed := 0
		for good: StringName in order.lines:
			packed += mini(order.lines[good], contents.get(good, 0))
		next = {"sign": &"kiste" if load_pallet else &"palette", "bar": float(packed) / maxi(order.crates(), 1)}
		if load_pallet and order.matches(load_pallet):
			next.merge({"sign": &"verladen", "done": true}, true)
	board_order = order
	_list.show_order(order, load_pallet, "+" + Ui.euro(pay.call(order)) if order and pay.is_valid() else "", pause_note.team)
	page = next


func _animate(delta: float) -> void:
	_tiller.turned = steer * Balance.TILLER_TURN
	_tiller.set_state(wish, lifting, sounds.is_honking(), delta)
