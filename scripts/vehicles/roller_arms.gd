class_name RollerArms
extends Node3D
## Lastrollen unter den Gabelzinken: Je Zinke hängt ein Rollenpaar an einer Schwinge, die an der Gabel angelenkt ist. Hebt
## die Gabel, klappt die Schwinge nach unten aus und hält die Rollen am Boden. Alles folgt allein aus der Höhe der Gabel.

## Rollenachse über dem Boden, Drehpunkt der Schwinge über der gesenkten Gabel (m) und Länge der Schwinge.
const AXLE := 0.035
const HINGE := 0.066
const LONG := 0.34
const SIDES: Array[float] = [-0.19, 0.19]

var _fork: Node3D
var _hinge_z := 0.0
var _arms: Array[Node3D] = []
var _bogies: Array[Node3D] = []
var _height := NAN


## at: Mitte der Rollen bei gesenkter Gabel. parent steht am Boden, fork hebt sich darüber.
static func put(parent: Node3D, fork: Node3D, at: float, steel: Material, dark: Material) -> RollerArms:
	var result := RollerArms.new()
	result.name = "RollerArms"
	result._fork = fork
	result._hinge_z = at - sqrt(LONG * LONG - (HINGE - AXLE) * (HINGE - AXLE))
	result._build(steel, dark)
	parent.add_child(result)
	result.pose()
	return result


func _build(steel: Material, dark: Material) -> void:
	var tread := Geo.material(Color(0.82, 0.74, 0.55), 0.5)
	for side in SIDES:
		var arm := Node3D.new()
		var plates := Geo.new()
		for x: float in [-0.068, 0.068]:
			plates.box(steel, Vector3(0.009, 0.034, LONG + 0.03), Vector3(x, 0, LONG / 2.0), Vector3.ZERO, 0.004)
		# Drehbolzen an der Gabel, Achse der Rollen und dazwischen die Querstrebe
		plates.cylinder(steel, 0.013, 0.15, Vector3.ZERO, Vector3(0, 0, 90))
		plates.cylinder(steel, 0.013, 0.15, Vector3(0, 0, LONG), Vector3(0, 0, 90))
		plates.cylinder(dark, 0.011, 0.13, Vector3(0, 0, LONG * 0.42), Vector3(0, 0, 90))
		plates.instance(arm)
		add_child(arm)
		arm.position.x = side
		_arms.append(arm)
		var bogie := Node3D.new()
		var pair := Geo.new()
		for z: float in [-0.04, 0.04]:
			pair.cylinder(tread, AXLE, 0.1, Vector3(0, 0, z), Vector3(0, 0, 90), -1.0, 20)
			pair.cylinder(steel, 0.012, 0.126, Vector3(0, 0, z), Vector3(0, 0, 90))
		for x: float in [-0.056, 0.056]:
			pair.box(dark, Vector3(0.01, 0.03, 0.12), Vector3(x, 0, 0), Vector3.ZERO, 0.004)
		pair.instance(bogie)
		add_child(bogie)
		bogie.position = Vector3(side, AXLE, 0)
		_bogies.append(bogie)


func _process(_delta: float) -> void:
	if _fork.position.y != _height:
		pose()


func pose() -> void:
	_height = _fork.position.y
	var drop := clampf(HINGE + _height - AXLE, 0.0, LONG * 0.95)
	var angle := asin(drop / LONG)
	for i in _arms.size():
		_arms[i].position.y = AXLE + drop
		_arms[i].position.z = _hinge_z
		_arms[i].rotation.x = angle
		_bogies[i].position.z = _hinge_z + LONG * cos(angle)
