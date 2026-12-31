class_name HandJackModel
extends Node3D
## Aussehen der Hand-Ameise aus zwei Teilen: hinten Gabel und Akkukasten, vorn Antriebsrad, Haube und eine lange Deichsel, an der
## man sie führt. Dazwischen sitzt ein senkrechtes Drehgelenk; gelenkt wird, indem das ganze Vorderteil schwenkt.
## Auch ohne Vehicle zu gebrauchen: create(), dann point(). −z zeigt zu dem, der geht, die Gabel nach +z.

## Drehgelenk, genau über dem Antriebsrad. Hinter ihm ist das Vorderteil rund und streift den Akkukasten nie.
const JOINT := Vector3(0, 0, -0.33)
const ROUND := 0.25
## Bug des Vorderteils vor dem Gelenk.
const BOW := 0.29
## Kippachse der Deichsel auf dem Bug, vom Gelenk aus, und ihre Länge bis zu den Griffen.
const PIVOT := Vector3(0, 0.6, -0.2)
const LONG := 0.96
## Neigung aus der Senkrechten (rad): losgelassen, in beiden Händen und hinter sich hergezogen.
const UPRIGHT := deg_to_rad(7.0)
const HELD := deg_to_rad(61.0)
const PULLED := deg_to_rad(76.0)
## Griffstange eines Bügels: Halbmesser und Mitte neben der Deichsel.
const TUBE := 0.0155
## So weit rollt die ziehende Hand um das Rohr, und so schräg liegt sie darauf (rad).
const ROLLED := 0.6
const SLANTED := -0.3
const GRIP := 0.118

## [bei −x, bei +x]
var grips: Array[HandGrip] = []
var _thumbs: Array[Node3D] = []
var _rests: Array[Basis] = []
var _stay := 0.0
var _pressed := 0.0
var _key := 1
var fork := Node3D.new()
## Lacke für die Schwingen der Lastrollen
var metal: Material
var plate: Material
## Das Vorderteil
var _head := Node3D.new()
var _lean := Node3D.new()
var _switch := Node3D.new()


static func create(number := "12") -> HandJackModel:
	var model := HandJackModel.new()
	model._build(number)
	return model


## swing: nach links ausgeschwenkt (rad), tilt: Neigung, wish: Fahrschalter −1 bis 1.
func point(swing: float, tilt: float, wish := 0.0) -> void:
	_head.rotation.y = swing
	_lean.rotation.x = -tilt
	_switch.rotation.x = wish * Balance.THUMB_TURN


## Beim Ziehen kommt der Unterarm von oben vorn statt von hinten: Die Hand rollt um das Rohr mit und liegt schräger darauf,
## statt im Gelenk zu knicken. pulls 0 bis 1.
func loosen(pulls: float) -> void:
	for i in grips.size():
		grips[i].basis = _rests[i] * Basis(Vector3.RIGHT, lerpf(0.0, ROLLED, pulls))
		grips[i].slant = lerpf(0.3, SLANTED, pulls)


## Der Daumen dieses Griffs geht vom Fahrschalter zur Taste auf dem Kopf, solange die Gabel hebt oder senkt.
func press(which: int, lift: int, delta: float) -> void:
	_stay = Balance.THUMB_STAY if lift else maxf(_stay - delta, 0.0)
	if lift:
		_key = lift
	_pressed = move_toward(_pressed, 1.0 if _stay > 0.0 else 0.0, delta / Balance.THUMB_TIME)
	for i in _thumbs.size():
		var side := i * 2.0 - 1.0
		# Heben oben, Senken unten. Auf dem Weg hebt der Daumen kurz ab.
		var button := _switch.transform.affine_inverse() * Vector3(side * 0.03, LONG + (0.045 if _key > 0 else 0.02), 0.036)
		var share := smoothstep(0.0, 1.0, _pressed) if i == 1 - which else 0.0
		_thumbs[i].position = Vector3(side * 0.053, 0.022, 0.006).lerp(button, share) + Vector3(0, 0, 0.012 * sin(share * PI))


## Wo die Mitte zwischen den Griffen dabei liegt, im Raum des Modells.
static func handle(swing: float, tilt: float) -> Vector3:
	return JOINT + Basis(Vector3.UP, swing) * (PIVOT + Vector3(0, cos(tilt), -sin(tilt)) * LONG)


## Grundfläche des Vorderteils bei diesem Einschlag, achsenparallel zur Gabel.
static func footprint(swing: float) -> Rect2:
	var result := Rect2(JOINT.x - ROUND, JOINT.z - ROUND, ROUND * 2.0, ROUND * 2.0)
	for side: float in [-1.0, 1.0]:
		var corner := JOINT + Basis(Vector3.UP, swing) * Vector3(side * (ROUND - 0.03), 0, -BOW)
		result = result.expand(Vector2(corner.x, corner.z))
	return result


func _build(number: String) -> void:
	var salt := number.to_float()
	var yellow := Wear.lacquer(Color(1.0, 0.64, 0.02), 0.0, {"reach": 0.8, "salt": salt})
	var grey := Wear.lacquer(Color(0.36, 0.37, 0.39), 0.0, {"reach": 0.6, "tender": 1.2, "salt": salt})
	var dark := Wear.plastic(Color(0.13, 0.15, 0.18), 0.6, {"reach": 0.5, "salt": salt})
	var steel := Wear.lacquer(Color(0.7, 0.71, 0.73), 0.85, {"reach": 0.4, "coat": 0.0})
	var rubber := Wear.plastic(Color(0.04, 0.04, 0.045), 0.9, {"reach": 0.4, "soil": 2.0})
	var seam := Geo.material(Color(0.03, 0.03, 0.03), 0.9)
	var hull := Geo.new()
	# Akkukasten auf dem Gabelteil
	hull.hull(dark, [Vector2(-0.055, 0.16), Vector2(-0.055, 0.68), Vector2(-0.02, 0.72), Vector2(0.12, 0.72), Vector2(0.15, 0.69), Vector2(0.15, 0.16)],
			0.6, Vector3.ZERO, 0.02, 0.03)
	hull.box(yellow, Vector3(0.4, 0.05, 0.12), Vector3(0, 0.728, 0.05), Vector3.ZERO, 0.014)
	hull.box(seam, Vector3(0.58, 0.005, 0.19), Vector3(0, 0.6, 0.05))
	# Tragegriff des Akkus und Ladeanzeige
	hull.hose(rubber, 0.01, [Vector3(-0.09, 0.75, 0.05), Vector3(-0.07, 0.785, 0.05), Vector3(0.07, 0.785, 0.05), Vector3(0.09, 0.75, 0.05)])
	for i in 4:
		hull.box(Geo.material(Color(0.2, 0.9, 0.35), 0.4, 0.0, 1.0), Vector3(0.018, 0.004, 0.02), Vector3(0.13 + i * 0.014 * 1.4, 0.755, 0.05))
	VehiclePrint.put(hull, "nordhub_hell", 0.09, Vector3(0, 0.45, 0.152))
	hull.cylinder(steel, 0.05, 0.06, PIVOT + Vector3(0, -0.02, 0), Vector3.ZERO, -1.0, 24)
	hull.instance(self)
	metal = steel
	plate = dark

	# Zwei Laschen vom Gabelrücken greifen über und unter die Haube und halten den Drehbolzen.
	var yoke := Geo.new()
	yoke.box(grey, Vector3(0.17, 0.034, 0.3), Vector3(0, 0.582, JOINT.z + 0.15), Vector3.ZERO, 0.008)
	yoke.cylinder(grey, 0.085, 0.034, Vector3(0, 0.582, JOINT.z), Vector3.ZERO, -1.0, 32)
	yoke.box(grey, Vector3(0.24, 0.026, 0.3), Vector3(0, 0.265, JOINT.z + 0.15), Vector3.ZERO, 0.006)
	for side: float in [-0.07, 0.07]:
		yoke.box(grey, Vector3(0.014, 0.05, 0.2), Vector3(side, 0.62, JOINT.z + 0.2), Vector3.ZERO, 0.004)
	yoke.cylinder(steel, 0.045, 0.024, Vector3(0, 0.61, JOINT.z), Vector3.ZERO, -1.0, 28)
	yoke.cylinder(steel, 0.028, 0.03, Vector3(0, 0.634, JOINT.z), Vector3.ZERO, -1.0, 6)
	yoke.instance(self)

	add_child(_head)
	_head.position = JOINT
	var head := Geo.new()
	# Schürze und Haube: hinten rund um das Gelenk, vorn der Bug; dazwischen der Schlitz für die untere Lasche
	head.cylinder(grey, ROUND, 0.17, Vector3(0, 0.155, 0), Vector3.ZERO, -1.0, 48)
	head.hull(grey, [Vector2(-BOW + 0.03, 0.05), Vector2(-BOW, 0.09), Vector2(-BOW, 0.2), Vector2(-BOW + 0.03, 0.24), Vector2(0.02, 0.24), Vector2(0.02, 0.05)],
			ROUND * 2.0, Vector3.ZERO, 0.02, 0.03)
	head.cylinder(seam, 0.11, 0.08, Vector3(0, 0.265, 0), Vector3.ZERO, -1.0, 24)
	head.box(seam, Vector3(0.44, 0.06, 0.12), Vector3(0, 0.265, -0.19))
	head.cylinder(yellow, ROUND - 0.005, 0.225, Vector3(0, 0.4025, 0), Vector3.ZERO, -1.0, 48)
	head.cylinder(yellow, ROUND - 0.005, 0.02, Vector3(0, 0.525, 0), Vector3.ZERO, ROUND - 0.03, 48)
	head.hull(yellow, [Vector2(-BOW + 0.01, 0.29), Vector2(-BOW + 0.01, 0.42), Vector2(-BOW + 0.06, 0.51), Vector2(-BOW + 0.1, 0.535), Vector2(0.0, 0.535), Vector2(0.0, 0.29)],
			ROUND * 2.0 - 0.01, Vector3.ZERO, 0.02, 0.025)
	# Drehkranz unter der oberen Lasche
	head.cylinder(steel, 0.12, 0.03, Vector3(0, 0.55, 0), Vector3.ZERO, -1.0, 36)
	# Lagerbock der Deichsel
	head.box(dark, Vector3(0.18, 0.05, 0.12), PIVOT - Vector3(0, 0.055, 0), Vector3.ZERO, 0.012)
	for side: float in [-1.0, 1.0]:
		head.box(dark, Vector3(0.022, 0.1, 0.08), PIVOT + Vector3(side * 0.066, -0.02, 0), Vector3.ZERO, 0.01)
		head.cylinder(rubber, 0.045, 0.035, Vector3(side * 0.2, 0.045, 0.02), Vector3(0, 0, 90))
		VehiclePrint.number(head, number, 0.1, Vector3(side * (ROUND - 0.003), 0.4, -0.1), Vector3(0, side * 90, 0))
	head.cylinder(rubber, 0.105, 0.075, Vector3(0, 0.105, 0), Vector3(0, 0, 90), -1.0, 28)
	head.cylinder(steel, 0.05, 0.08, Vector3(0, 0.105, 0), Vector3(0, 0, 90))
	head.instance(_head)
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
	_head.add_child(_lean)
	_lean.position = PIVOT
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
		_thumbs.append(thumb)
		_rests.append(grips[-1].basis)
