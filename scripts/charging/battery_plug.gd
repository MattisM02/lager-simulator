class_name BatteryPlug
extends RefCounted
## Große zweipolige Batteriestecker mit Bügelgriff. Ursprung an der Stirnfläche, die nach -Z zeigt; das Kabel geht nach +Z ab.
## Die Buchse (female) des Geräts ist orange. Sie passt auf den schwarzen Gerätestecker und auf den grünen Ladestecker (male).

const SIZE := Vector2(0.092, 0.056)
## Mitte des Griffs, dort greift die Hand.
const HANDLE := Vector3(0, 0.068, 0.072)
const ORANGE := Color(0.95, 0.33, 0.03)
const GREEN := Color(0.05, 0.5, 0.28)


static func female(into: Node3D) -> void:
	var geo := Geo.new()
	_housing(geo, Geo.material(ORANGE, 0.45), 0.1)
	var hole := Geo.material(Color(0.03, 0.03, 0.03), 0.9)
	for side: float in [-1.0, 1.0]:
		geo.box(hole, Vector3(0.026, 0.03, 0.004), Vector3(side * 0.022, 0, -0.0005))
	geo.instance(into, "Female")


static func male(into: Node3D) -> void:
	var geo := Geo.new()
	_housing(geo, Geo.material(GREEN, 0.45), 0.13)
	_blades(geo, Transform3D.IDENTITY)
	geo.instance(into, "Male")


## Fester Stecker im Gerät, ohne Griff. at: Stirnfläche, wie oben.
static func fixed(geo: Geo, at: Transform3D) -> void:
	var black := Geo.material(Color(0.04, 0.04, 0.045), 0.6)
	var turn := at.basis.get_euler() * (180.0 / PI)
	geo.box(Geo.material(Color(0.62, 0.64, 0.66), 0.5), Vector3(SIZE.x + 0.03, SIZE.y + 0.03, 0.01), at * Vector3(0, 0, 0.05), turn, 0.003)
	geo.box(black, Vector3(SIZE.x + 0.012, SIZE.y + 0.012, 0.05), at * Vector3(0, 0, 0.028), turn, 0.006)
	_blades(geo, at)


static func _blades(geo: Geo, at: Transform3D) -> void:
	var copper := Geo.material(Color(0.85, 0.62, 0.3), 0.3, 1.0)
	for side: float in [-1.0, 1.0]:
		geo.box(copper, Vector3(0.02, 0.012, 0.034), at * Vector3(side * 0.022, 0, -0.015), at.basis.get_euler() * (180.0 / PI), 0.002)


static func _housing(geo: Geo, color: Material, deep: float) -> void:
	var black := Geo.material(Color(0.04, 0.04, 0.045), 0.6)
	geo.box(color, Vector3(SIZE.x, SIZE.y, deep - 0.012), Vector3(0, 0, (deep - 0.012) / 2.0), Vector3.ZERO, 0.007)
	# Rippen für den Halt, Knickschutz der beiden Leitungen
	for i in 3:
		geo.box(color, Vector3(SIZE.x + 0.006, SIZE.y - 0.012, 0.007), Vector3(0, 0, 0.028 + i * 0.016), Vector3.ZERO, 0.002)
	geo.box(black, Vector3(0.06, 0.036, 0.024), Vector3(0, 0, deep), Vector3.ZERO, 0.008)
	# Bügelgriff
	for side: float in [-1.0, 1.0]:
		geo.rod(black, 0.007, Vector3(side * 0.04, 0.02, HANDLE.z), Vector3(side * 0.04, HANDLE.y, HANDLE.z))
	geo.rod(black, 0.0105, HANDLE - Vector3(0.046, 0, 0), HANDLE + Vector3(0.046, 0, 0), 12)


## Griffstelle für eine Hand am Bügel.
static func grip(plug: Node3D) -> HandGrip:
	return HandGrip.create(plug, HANDLE, Vector3.LEFT, Vector3.UP, 0.0105)
