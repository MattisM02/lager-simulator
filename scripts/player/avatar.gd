class_name Avatar
extends Node3D
## Lagerarbeiter mit Warnweste. Bewegt Arme und Beine passend zu Gang und Fahrzeug.

var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _torso: Node3D
var _phase := 0.0


func _ready() -> void:
	var trousers := Geo.material(Color(0.12, 0.14, 0.2), 0.9)
	var shirt := Geo.material(Color(0.2, 0.22, 0.26), 0.9)
	var vest := Geo.material(Color(0.98, 0.42, 0.04), 0.75)
	var stripe := Geo.material(Color(0.85, 0.87, 0.85), 0.3, 0.2)
	var skin := Geo.material(Color(0.8, 0.58, 0.45), 0.7)
	var hair := Geo.material(Color(0.24, 0.15, 0.08), 0.95)
	var shoe := Geo.material(Color(0.05, 0.05, 0.06), 0.7)
	var glove := Geo.material(Color(0.16, 0.18, 0.2), 0.9)
	_torso = Node3D.new()
	_torso.position.y = 0.92
	add_child(_torso)
	var torso := Geo.new()
	torso.box(trousers, Vector3(0.34, 0.18, 0.21), Vector3(0, 0.02, 0), Vector3.ZERO, 0.05)
	torso.box(vest, Vector3(0.42, 0.52, 0.25), Vector3(0, 0.32, 0), Vector3.ZERO, 0.08)
	torso.box(stripe, Vector3(0.425, 0.05, 0.255), Vector3(0, 0.2, 0), Vector3.ZERO, 0.02)
	torso.box(stripe, Vector3(0.425, 0.05, 0.255), Vector3(0, 0.34, 0), Vector3.ZERO, 0.02)
	torso.cylinder(skin, 0.055, 0.12, Vector3(0, 0.61, 0))
	torso.sphere(skin, 0.115, Vector3(0, 0.75, 0), Vector3(0.88, 1.12, 1), 20)
	torso.sphere(hair, 0.12, Vector3(0, 0.785, 0.018), Vector3(0.93, 1.02, 1), 18)
	torso.sphere(skin, 0.02, Vector3(0, 0.74, -0.115))
	for side: float in [-1.0, 1.0]:
		torso.sphere(skin, 0.025, Vector3(side * 0.1, 0.745, 0.005), Vector3(0.5, 1.2, 0.9))
		torso.sphere(shoe, 0.011, Vector3(side * 0.04, 0.77, -0.108))
		torso.box(stripe, Vector3(0.05, 0.5, 0.262), Vector3(side * 0.11, 0.33, 0), Vector3.ZERO, 0.02)
		# Kopfhörer für die Sprachkommissionierung
		torso.cylinder(shoe, 0.042, 0.03, Vector3(side * 0.115, 0.745, 0.005), Vector3(0, 0, 90))
	torso.ring(shoe, 0.125, 0.008, Vector3(0, 0.76, 0.005), Vector3(90, 0, 0))
	torso.rod(shoe, 0.005, Vector3(-0.115, 0.735, -0.01), Vector3(-0.045, 0.69, -0.115))
	torso.box(shirt, Vector3(0.2, 0.06, 0.17), Vector3(0, 0.585, 0), Vector3.ZERO, 0.025)
	torso.box(shoe, Vector3(0.345, 0.035, 0.215), Vector3(0, 0.085, 0), Vector3.ZERO, 0.01)
	torso.instance(_torso)
	for side: float in [-1.0, 1.0]:
		var arm := _joint(_torso, Vector3(side * 0.25, 0.52, 0))
		Geo.new().cylinder(shirt, 0.055, 0.3, Vector3(0, -0.13, 0), Vector3.ZERO, 0.06).sphere(shirt, 0.065, Vector3.ZERO).instance(arm)
		var forearm := _joint(arm, Vector3(0, -0.28, 0))
		Geo.new().cylinder(shirt, 0.04, 0.26, Vector3(0, -0.12, 0), Vector3.ZERO, 0.052).sphere(glove, 0.052, Vector3(0, -0.28, 0)).instance(forearm)
		_arms.append(arm)
		_forearms.append(forearm)
		var leg := _joint(self, Vector3(side * 0.1, 0.9, 0))
		Geo.new().cylinder(trousers, 0.065, 0.42, Vector3(0, -0.21, 0), Vector3.ZERO, 0.085).instance(leg)
		var shin := _joint(leg, Vector3(0, -0.42, 0))
		Geo.new().cylinder(trousers, 0.055, 0.42, Vector3(0, -0.2, 0), Vector3.ZERO, 0.066).box(shoe,
				Vector3(0.1, 0.09, 0.27), Vector3(0, -0.43, -0.05), Vector3.ZERO, 0.03).instance(shin)
		_legs.append(leg)
		_shins.append(shin)


## pose: walk, carry, stand, sit oder bike.
func animate(pose: StringName, speed: float, delta: float, pedal := 0.0) -> void:
	_phase = wrapf(_phase + speed * 2.1 * delta, 0.0, TAU)
	var swing := clampf(speed / 4.5, 0.0, 1.0)
	var blend := 1.0 - exp(-14.0 * delta)
	var lift := absf(sin(_phase)) * 0.035 * swing
	var base := Vector3(0, 0.92, 0)
	var bend := 0.0
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var stride := sin(_phase + (PI if i == 1 else 0.0))
		var leg := stride * 0.62 * swing
		var shin := -maxf(0.0, cos(_phase + (PI if i == 1 else 0.0))) * 0.95 * swing
		var arm := Vector3(-stride * 0.5 * swing, 0, side * 0.07)
		var forearm := 0.25 + 0.35 * swing
		match pose:
			&"carry":
				arm = Vector3(0.45, 0, side * 0.02)
				forearm = 1.1
			&"stand":
				leg = 0.04
				shin = -0.08
				arm = Vector3(0.62, 0, side * -0.12)
				forearm = 0.75
			&"sit":
				base = Vector3(0, 0.5, 0)
				leg = 1.42
				shin = -1.25
				arm = Vector3(0.75, 0, side * -0.18)
				forearm = 0.55
			&"bike":
				base = Vector3(0, 0.98, 0)
				bend = -0.2
				var angle := pedal + (PI if i == 0 else 0.0)
				var foot := Vector2(0.21 - sin(angle) * 0.17, -0.55 + cos(angle) * 0.17)
				var bent := _knee(foot)
				leg = bent.x
				shin = bent.y
				arm = Vector3(0.95, 0, side * 0.1)
				forearm = 0.3
		_legs[i].position.y = lerpf(_legs[i].position.y, base.y - 0.02, blend)
		_legs[i].rotation.x = lerp_angle(_legs[i].rotation.x, leg, blend)
		_shins[i].rotation.x = lerp_angle(_shins[i].rotation.x, shin, blend)
		_arms[i].rotation = _arms[i].rotation.lerp(arm, blend)
		_forearms[i].rotation.x = lerpf(_forearms[i].rotation.x, forearm, blend)
	_torso.position = _torso.position.lerp(base + Vector3(0, lift, 0), blend)
	_torso.rotation.x = lerpf(_torso.rotation.x, bend, blend)


## Winkel von Hüfte und Knie, damit der Fuß (vorwärts, hoch) auf dem Pedal steht.
func _knee(foot: Vector2) -> Vector2:
	const THIGH := 0.42
	const SHIN := 0.4
	var distance := clampf(foot.length(), 0.1, THIGH + SHIN - 0.01)
	var direction := atan2(foot.x, -foot.y)
	var hip := acos(clampf((THIGH * THIGH + distance * distance - SHIN * SHIN) / (2 * THIGH * distance), -1, 1))
	var knee := PI - acos(clampf((THIGH * THIGH + SHIN * SHIN - distance * distance) / (2 * THIGH * SHIN), -1, 1))
	return Vector2(direction + hip, -knee)


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node
