class_name HandJackModel
extends Node3D
## Aussehen der Hand-Ameise: kurze Gabel, schmaler Akkukasten, flache Haube über dem Antriebsrad und eine lange Deichsel, an
## der man sie führt. Auch ohne Vehicle zu gebrauchen: create(), dann point(). −z zeigt zu dem, der geht, die Gabel nach +z.

## Drehpunkt der Deichsel und ihre Länge bis zu den Griffen.
const PIVOT := Vector3(0, 0.6, -0.36)
const LONG := 0.98
## Neigung aus der Senkrechten (rad): losgelassen, in beiden Händen und hinter sich hergezogen.
const UPRIGHT := deg_to_rad(7.0)
const HELD := deg_to_rad(61.0)
const PULLED := deg_to_rad(71.0)
## Griffstange eines Bügels: Halbmesser und Mitte neben der Deichsel.
const TUBE := 0.0155
const GRIP := 0.118

## [bei −x, bei +x]
var grips: Array[HandGrip] = []
var fork := Node3D.new()
var _swing := Node3D.new()
var _lean := Node3D.new()
var _drive := Node3D.new()
var _switch := Node3D.new()


static func create(number := "12") -> HandJackModel:
	var model := HandJackModel.new()
	model._build(number)
	return model


## swing: nach links ausgeschwenkt (rad), tilt: Neigung, wish: Fahrschalter −1 bis 1.
func point(swing: float, tilt: float, wish := 0.0) -> void:
	_swing.rotation.y = swing
	_lean.rotation.x = -tilt
	_drive.rotation.y = swing
	_switch.rotation.x = wish * Balance.THUMB_TURN


## Wo die Mitte zwischen den Griffen dabei liegt, im Raum des Modells.
static func handle(swing: float, tilt: float) -> Vector3:
	return PIVOT + Basis(Vector3.UP, swing) * Vector3(0, cos(tilt), -sin(tilt)) * LONG


func _build(number: String) -> void:
	var salt := number.to_float()
	var yellow := Wear.lacquer(Color(1.0, 0.64, 0.02), 0.0, {"reach": 0.8, "salt": salt})
	var grey := Wear.lacquer(Color(0.36, 0.37, 0.39), 0.0, {"reach": 0.6, "tender": 1.2, "salt": salt})
	var dark := Wear.plastic(Color(0.13, 0.15, 0.18), 0.6, {"reach": 0.5, "salt": salt})
	var steel := Wear.lacquer(Color(0.7, 0.71, 0.73), 0.85, {"reach": 0.4, "coat": 0.0})
	var rubber := Wear.plastic(Color(0.04, 0.04, 0.045), 0.9, {"reach": 0.4, "soil": 2.0})
	var roller := Geo.material(Color(0.82, 0.74, 0.55), 0.5)
	var seam := Geo.material(Color(0.03, 0.03, 0.03), 0.9)
	var hull := Geo.new()
	# Schürze, runde Haube, Akkukasten
	hull.hull(grey, [Vector2(-0.53, 0.05), Vector2(-0.58, 0.1), Vector2(-0.58, 0.2), Vector2(-0.53, 0.25), Vector2(0.02, 0.25), Vector2(0.02, 0.05)],
			0.62, Vector3.ZERO, 0.02, 0.09)
	hull.hull(yellow, [Vector2(-0.52, 0.25), Vector2(-0.55, 0.34), Vector2(-0.5, 0.47), Vector2(-0.4, 0.55), Vector2(-0.2, 0.58), Vector2(-0.06, 0.56),
			Vector2(-0.06, 0.25)], 0.56, Vector3.ZERO, 0.05, 0.1)
	hull.hull(dark, [Vector2(-0.055, 0.16), Vector2(-0.055, 0.68), Vector2(-0.02, 0.72), Vector2(0.12, 0.72), Vector2(0.15, 0.69), Vector2(0.15, 0.16)],
			0.6, Vector3.ZERO, 0.02, 0.03)
	hull.box(yellow, Vector3(0.4, 0.05, 0.12), Vector3(0, 0.728, 0.05), Vector3.ZERO, 0.014)
	hull.box(seam, Vector3(0.58, 0.005, 0.19), Vector3(0, 0.6, 0.05))
	# Tragegriff des Akkus und Ladeanzeige
	hull.hose(rubber, 0.01, [Vector3(-0.09, 0.75, 0.05), Vector3(-0.07, 0.785, 0.05), Vector3(0.07, 0.785, 0.05), Vector3(0.09, 0.75, 0.05)])
	for i in 4:
		hull.box(Geo.material(Color(0.2, 0.9, 0.35), 0.4, 0.0, 1.0), Vector3(0.018, 0.004, 0.02), Vector3(0.13 + i * 0.014 * 1.4, 0.755, 0.05))
	for side: float in [-1.0, 1.0]:
		hull.cylinder(rubber, 0.045, 0.035, Vector3(side * 0.26, 0.045, -0.3), Vector3(0, 0, 90))
		for z: float in [1.02, 1.1]:
			hull.cylinder(roller, 0.035, 0.1, Vector3(side * 0.19, 0.035, z), Vector3(0, 0, 90), -1.0, 20)
			hull.cylinder(steel, 0.012, 0.13, Vector3(side * 0.19, 0.035, z), Vector3(0, 0, 90))
		VehiclePrint.number(hull, number, 0.1, Vector3(side * 0.282, 0.4, -0.3), Vector3(0, side * 90, 0))
	VehiclePrint.put(hull, "nordhub_hell", 0.09, Vector3(0, 0.45, 0.152))
	hull.cylinder(steel, 0.05, 0.06, PIVOT + Vector3(0, -0.02, 0), Vector3.ZERO, -1.0, 24)
	hull.instance(self)

	var wheel := Geo.new()
	wheel.cylinder(rubber, 0.105, 0.075, Vector3(0, 0.105, 0), Vector3(0, 0, 90), -1.0, 28)
	wheel.cylinder(steel, 0.05, 0.08, Vector3(0, 0.105, 0), Vector3(0, 0, 90))
	add_child(_drive)
	_drive.position = PIVOT * Vector3(1, 0, 1)
	wheel.instance(_drive)
	_build_tiller(yellow, dark, steel)

	var forks := Geo.new()
	for side: float in [-0.19, 0.19]:
		forks.box(grey, Vector3(0.16, 0.05, 1.12), Vector3(side, 0.07, 0.76), Vector3.ZERO, 0.015)
		forks.hull(steel, [Vector2(1.3, 0.047), Vector2(1.3, 0.094), Vector2(1.34, 0.09), Vector2(1.4, 0.066), Vector2(1.4, 0.05)], 0.158,
				Vector3(side, 0, 0), 0.004, 0.004)
		forks.box(steel, Vector3(0.05, 0.003, 0.95), Vector3(side, 0.0955, 0.8))
	forks.box(grey, Vector3(0.56, 0.22, 0.05), Vector3(0, 0.16, 0.185), Vector3.ZERO, 0.015)
	forks.instance(fork)
	point(0.0, UPRIGHT)


func _build_tiller(yellow: Material, dark: Material, steel: Material) -> void:
	add_child(_swing)
	_swing.position = PIVOT
	_swing.add_child(_lean)
	var black := Geo.material(Color(0.035, 0.037, 0.042), 0.45)
	var red := Geo.material(Color(0.5, 0.025, 0.02), 0.42)
	var geo := Geo.new()
	geo.box(dark, Vector3(0.1, 0.12, 0.09), Vector3(0, 0.03, 0), Vector3.ZERO, 0.02)
	geo.rod(steel, 0.021, Vector3(0, 0.05, 0), Vector3(0, LONG - 0.12, 0))
	geo.box(yellow, Vector3(0.09, 0.15, 0.055), Vector3(0, LONG - 0.07, 0), Vector3.ZERO, 0.018)
	geo.box(dark, Vector3(0.08, 0.075, 0.06), Vector3(0, LONG + 0.02, 0), Vector3.ZERO, 0.02)
	# Bauchtaster ganz oben
	geo.sphere(red, 0.036, Vector3(0, LONG + 0.065, 0), Vector3(1.0, 0.75, 0.8), 24)
	for side: float in [-1.0, 1.0]:
		geo.hose(black, TUBE, [Vector3(side * 0.03, LONG, 0), Vector3(side * 0.08, LONG, 0), Vector3(side * 0.165, LONG, 0), Vector3(side * 0.187, LONG - 0.02, 0),
				Vector3(side * 0.18, LONG - 0.07, 0), Vector3(side * 0.13, LONG - 0.115, 0), Vector3(side * 0.035, LONG - 0.12, 0)], 6, 16)
	geo.instance(_lean)
	# Fahrschalter: eine Welle, zwei Flügel
	_lean.add_child(_switch)
	_switch.position = Vector3(0, LONG + 0.008, 0)
	var rocker := Geo.new()
	var green := Geo.material(Color(0.02, 0.36, 0.22), 0.42)
	for side: float in [-1.0, 1.0]:
		rocker.cylinder(green, 0.021, 0.022, Vector3(side * 0.051, 0, 0), Vector3(0, 0, 90), -1.0, 24)
		rocker.box(green, Vector3(0.02, 0.03, 0.016), Vector3(side * 0.051, 0.012, 0.016), Vector3(35, 0, 0), 0.006)
	rocker.instance(_switch)
	for side: float in [-1.0, 1.0]:
		var thumb := Node3D.new()
		thumb.position = Vector3(side * 0.053, 0.022, 0.006)
		_switch.add_child(thumb)
		# In der Hand liegt die Deichsel flach: Ihr +z zeigt dann nach oben.
		grips.append(HandGrip.create(_lean, Vector3(side * GRIP, LONG, 0), Vector3(-side, 0, 0), Vector3(0, 0.55, 0.85), TUBE, thumb))
