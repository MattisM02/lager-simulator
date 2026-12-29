class_name Tiller
extends Node3D
## Lenkgriff der Ameise: geschlossener Bügel mit einem grünen Fahrschalter je Seite, Tastenfeld für die Gabel, Kopf mit Hupen
## und rotem Bauchtaster. Die Hände umschließen den Bügel, die Daumen liegen auf den Schaltern. y zeigt zum Fahrer hin aus
## der Ebene des Bügels, −z nach vorn. Alles folgt aus set_state(), nichts aus der Tastatur.

const TUBE := 0.0165
## Rechte Hälfte des Bügels von oben über die Seite bis in den Kopf (x, z).
const LOOP: Array[Vector2] = [Vector2(0, -0.16), Vector2(0.06, -0.153), Vector2(0.108, -0.128), Vector2(0.14, -0.088), Vector2(0.156, -0.04),
		Vector2(0.166, 0.01), Vector2(0.168, 0.045), Vector2(0.161, 0.08), Vector2(0.14, 0.106), Vector2(0.11, 0.119), Vector2(0.07, 0.12)]
const SWITCH := Vector3(0.157, 0, -0.034)
const SWITCH_SIZE := 0.025
## So weit vor dem höchsten Punkt des Schalters liegt die Daumenkuppe (rad).
const THUMB_AT := 0.05
## Mitte des Bügels: Um sie dreht er sich wie ein Lenkrad.
const CENTRE := Vector3(0, 0, -0.02)
## Freie Stellen für die linke Hand, siehe WheelHands: der Griff und das Stück zwischen Tastenfeld und gegenüberliegendem Schalter.
const HOME := 1.84
const FREE := -0.88
## Tasten: x links und rechts, z für heben und senken, Höhe der Oberfläche.
const KEYS := Vector3(0.0225, 0.023, -0.088)
const KEY_DOWN := -0.04
const HORN := Vector3(-0.05, 0.03, 0.075)

## [links, rechts]
var grips: Array[HandGrip] = []
var _switches: Array[Node3D] = []
var _keys := {}
var _thumbs: Array[Node3D] = []
var _press := 0.0
var _goal := Vector3.ZERO
var _stay := 0.0
## Winkel des Rads, positiv nach links.
var turned := 0.0
var holds := WheelHands.new(HOME, [HOME, FREE])


func _init() -> void:
	name = "Tiller"
	var black := Geo.material(Color(0.035, 0.037, 0.042), 0.4)
	var grey := Geo.material(Color(0.42, 0.43, 0.45), 0.5)
	var dark := Geo.material(Color(0.1, 0.105, 0.115), 0.5)
	var red := Geo.material(Color(0.5, 0.025, 0.02), 0.42)
	var green := Geo.material(Color(0.02, 0.36, 0.22), 0.42)
	var rib := Geo.material(Color(0.01, 0.2, 0.12), 0.55)
	var geo := Geo.new()
	for side: float in [-1.0, 1.0]:
		var way: Array[Vector3] = []
		for point in LOOP:
			way.append(Vector3(side * point.x, 0, point.y))
		geo.hose(black, TUBE, way, 6, 18)
	# Tastenfeld und Kopf mit Bauchtaster
	geo.box(grey, Vector3(0.106, 0.03, 0.16), Vector3(0, 0.004, -0.072), Vector3.ZERO, 0.011)
	geo.box(dark, Vector3(0.11, 0.046, 0.05), Vector3(0, -0.002, 0.02), Vector3.ZERO, 0.014)
	geo.sphere(dark, 0.09, Vector3(0, -0.004, 0.078), Vector3(1.0, 0.36, 0.86), 32)
	geo.sphere(red, 0.075, Vector3(0, -0.002, 0.117), Vector3(1.0, 0.4, 0.78), 32)
	for side: float in [-1.0, 1.0]:
		_bugle(geo, side)
	geo.instance(self)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_switches.append(_switch(side, green, rib))
		var thumb := Node3D.new()
		_thumbs.append(thumb)
		add_child(thumb)
		grips.append(HandGrip.create(self, Vector3.ZERO, Vector3.FORWARD, Vector3.UP, TUBE, thumb))
		for up: bool in [true, false]:
			_keys[[i, up]] = _key(Vector3(side * KEYS.x, KEYS.y - 0.004, KEYS.z if up else KEY_DOWN), up)
	set_state(0.0, 0, false, 0.0)


func _switch(side: float, green: Material, rib: Material) -> Node3D:
	var turn := Node3D.new()
	turn.position = SWITCH * Vector3(side, 1, 1)
	turn.basis = Basis(Vector3.UP, side * -0.25)
	add_child(turn)
	var rocker := Node3D.new()
	turn.add_child(rocker)
	var geo := Geo.new()
	geo.sphere(green, SWITCH_SIZE, Vector3.ZERO, Vector3(1.0, 1.0, 1.05), 28)
	# Zwei Flügel, unter denen der Daumen Halt findet, und Rillen
	for wing: float in [-1.0, 1.0]:
		geo.sphere(green, 0.017, Vector3(wing * 0.021, 0.006, 0), Vector3(0.75, 0.85, 1.35), 20)
	for i in 7:
		var angle := -0.95 + i * 0.316
		for step in 6:
			var a := -0.75 + step * 0.25
			geo.rod(rib, 0.0011, _on_ball(angle, a), _on_ball(angle, a + 0.25), 5)
	geo.instance(rocker)
	return rocker


## Kleines Signalhorn auf dem Kopf, der Trichter zeigt nach außen.
func _bugle(geo: Geo, side: float) -> void:
	var ink := Geo.material(Color(0.78, 0.75, 0.66), 0.6)
	var at := Vector3(side * absf(HORN.x), HORN.y - 0.0045, HORN.z)
	geo.rod(ink, 0.0009, at + Vector3(side * -0.011, 0.002, 0), at + Vector3(side * 0.006, 0, 0), 5)
	for z: float in [-1.0, 1.0]:
		geo.rod(ink, 0.0009, at + Vector3(side * 0.006, 0, 0), at + Vector3(side * 0.012, -0.001, z * 0.006), 5)
	geo.rod(ink, 0.0009, at + Vector3(side * 0.012, -0.001, -0.006), at + Vector3(side * 0.012, -0.001, 0.006), 5)
	geo.rod(ink, 0.0009, at + Vector3(side * -0.006, 0.001, 0), at + Vector3(side * -0.006, 0, 0.006), 5)
	geo.rod(ink, 0.0009, at + Vector3(side * -0.006, 0, 0.006), at + Vector3(side * 0.001, 0, 0.006), 5)
	geo.rod(ink, 0.0009, at + Vector3(side * 0.001, 0, 0.006), at + Vector3(side * 0.001, 0, 0), 5)


static func _on_ball(across: float, along: float) -> Vector3:
	return Vector3(sin(across) * cos(along), cos(across) * cos(along), sin(along) * 1.05) * (SWITCH_SIZE + 0.0002)


func _key(at: Vector3, up: bool) -> Node3D:
	var key := Node3D.new()
	key.position = at
	add_child(key)
	var geo := Geo.new()
	var rim := Geo.material(Color(0.2, 0.21, 0.23), 0.5)
	var ink := Geo.material(Color(0.12, 0.12, 0.15), 0.6)
	geo.cylinder(rim, 0.0172, 0.003, Vector3.ZERO, Vector3.ZERO, -1.0, 24)
	geo.cylinder(Geo.material(Color(0.68, 0.69, 0.72), 0.35), 0.0158, 0.007, Vector3.ZERO, Vector3.ZERO, 0.0148, 24)
	var way := -1.0 if up else 1.0
	# Pfeil aus drei schmaler werdenden Strichen, davor der Balken
	for i in 4:
		geo.box(ink, Vector3(0.0125 - i * 0.0034, 0.0006, 0.0018), Vector3(0, 0.0037, way * (0.0005 + i * 0.0017)))
	geo.box(ink, Vector3(0.0125, 0.0006, 0.0018), Vector3(0, 0.0037, way * -0.0045))
	geo.instance(key).visibility_range_end = 6.0
	return key


## wish: Fahrwunsch von −1 (zurück) bis 1 (vor), lift: 1 hebt, −1 senkt, horn: Hupe gedrückt.
func set_state(wish: float, lift: int, horn: bool, delta: float) -> void:
	basis = Basis(Vector3.UP, turned)
	position = CENTRE - basis * CENTRE
	holds.update(turned, delta)
	# So steht, was zum Fahrer hin ausgerichtet bleibt, im gedrehten Rad.
	var upright := Basis(Vector3.UP, -turned)
	for i in 2:
		# Beide Schalter sitzen auf einer Welle.
		_switches[i].rotation.x = -wish * Balance.THUMB_TURN
	if lift != 0:
		_goal = Vector3(-KEYS.x, KEYS.y, KEYS.z if lift > 0 else KEY_DOWN)
	elif horn:
		_goal = HORN
	_stay = Balance.THUMB_STAY if horn or lift != 0 else maxf(_stay - delta, 0.0)
	_press = move_toward(_press, 1.0 if _stay > 0.0 else 0.0, delta / Balance.THUMB_TIME)
	for key: Array in _keys:
		var down: bool = key[0] == 0 and _stay > 0.0 and _press > 0.8 and is_equal_approx(_goal.z, KEYS.z if key[1] else KEY_DOWN)
		(_keys[key] as Node3D).position.y = KEYS.y - (0.0065 if down else 0.004)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var on_switch := to_local_of(_switches[i], Vector3(side * -0.004, cos(THUMB_AT), sin(THUMB_AT)) * Vector3(1, SWITCH_SIZE + 0.005, SWITCH_SIZE + 0.005))
		var place := holds.place(i)
		var home := holds.at_home(i)
		var mirror := Vector3(-side, 1, 1)
		var out := Vector3(-sin(place), 0, -cos(place)) * mirror
		var at := _rim(place) * mirror
		var along := Vector3(cos(place), 0, -sin(place)) * mirror
		# Oben liegt die Hand von oben auf dem Kranz, an der Seite von außen.
		var level := sin(clampf(place - side * turned, 0.0, PI))
		var hold := HandGrip.frame(along, out * lerpf(0.15, 1.0, level) + Vector3.UP * Balance.HAND_TILT)
		on_switch = (at + along * 0.052 + hold.y * (TUBE + 0.008)).lerp(on_switch, home)
		grips[i].radius = TUBE + holds.open(i) * Balance.REGRIP_OPEN
		if i == 0 and _press > 0.0:
			# Nur die linke Hand verlässt den Griff, die rechte fährt weiter.
			var part := smoothstep(0.0, 1.0, _press)
			at = at.lerp(_goal + upright * Vector3(-0.05, 0.014 - _goal.y, 0.042), part)
			on_switch = on_switch.lerp(_goal + upright * Vector3(0, 0.0065, 0.004), part)
			hold = hold.slerp(upright * HandGrip.frame(Vector3(0.35, 0, -1), Vector3(-1, 0.7, 0)), part)
		grips[i].transform = Transform3D(hold, at)
		_thumbs[i].position = on_switch


## Mitte des Rohrs an einer Stelle des Kranzes, gezählt wie für die linke Hand.
static func _rim(place: float) -> Vector3:
	var side := -1.0 if place >= 0.0 else 1.0
	var from := LOOP[0]
	for point in LOOP.slice(1):
		var a := atan2(from.x, CENTRE.z - from.y)
		var b := atan2(point.x, CENTRE.z - point.y)
		if absf(place) <= b:
			var part := from.lerp(point, inverse_lerp(a, b, absf(place)))
			return Vector3(side * part.x, 0, part.y)
		from = point
	return Vector3(side * from.x, 0, from.y)


## Punkt eines Schalters im Raum des Griffs, auch wenn der noch nicht im Baum hängt.
static func to_local_of(rocker: Node3D, at: Vector3) -> Vector3:
	return (rocker.get_parent() as Node3D).transform * (rocker.transform * at)
