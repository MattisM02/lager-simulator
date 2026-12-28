class_name CleaningStation
## Stellplatz der Scheuersaugmaschine an der Ostwand: Ladegerät, Wasserhahn mit Schlauch, Ablauf
## im Boden und gelber Rahmen. Wer hier hält, dessen Schmutzwasser läuft von selbst ab.

const DRAIN := Vector3(23.0, 0, 0.9)
## So nah an seinem Platz leert sich der Tank (m).
const REACH := 2.0


static func is_near(at: Vector3) -> bool:
	return Vector2(at.x - Scrubber.HOME.x, at.z - Scrubber.HOME.z).length() < REACH


static func build(parent: Node3D) -> void:
	var geo := Geo.new()
	var wall := Hall.EAST
	var middle := Scrubber.HOME.z
	var dark := Geo.material(Color(0.05, 0.05, 0.06), 0.6)
	var steel := Geo.material(Color(0.6, 0.62, 0.64), 0.35, 0.8)
	var grey := Geo.paint(Color(0.32, 0.35, 0.39))
	var yellow := Geo.paint(Color(0.95, 0.68, 0.05))
	var rubber := Geo.material(Color(0.03, 0.03, 0.035), 0.8)
	var blue := Geo.material(Color(0.05, 0.2, 0.5), 0.5)
	# Ladegerät an der Wand, Kabel im Bogen am Haken
	var box := Vector3(wall - 0.14, 1.25, middle + 0.62)
	geo.box(grey, Vector3(0.26, 0.5, 0.42), box, Vector3.ZERO, 0.02)
	geo.box(dark, Vector3(0.01, 0.1, 0.2), box + Vector3(-0.131, 0.13, 0))
	geo.box(Geo.material(Color(0.2, 1.0, 0.35), 0.4, 0.0, 2.5), Vector3(0.012, 0.025, 0.12), box + Vector3(-0.133, 0.13, -0.02))
	for i in 5:
		geo.box(dark, Vector3(0.006, 0.012, 0.3), box + Vector3(-0.131, -0.06 - i * 0.03, 0))
	geo.hose(rubber, 0.013, [box + Vector3(-0.05, -0.25, 0.1), box + Vector3(-0.08, -0.6, 0.12), box + Vector3(-0.08, -0.72, 0.0), box + Vector3(-0.07, -0.4, -0.12), box + Vector3(-0.05, -0.1, -0.24)], 7)
	VehiclePrint.put(geo, "warnung_strom", 0.09, box + Vector3(-0.1315, -0.2, 0.13), Vector3(0, -90, 0))
	# Wasserhahn mit aufgerolltem Schlauch
	var tap := Vector3(wall - 0.06, 1.05, middle - 0.55)
	geo.rod(steel, 0.013, Vector3(wall - 0.03, 0.0, tap.z), Vector3(wall - 0.03, 1.08, tap.z))
	geo.rod(steel, 0.016, tap + Vector3(0.04, 0, 0), tap + Vector3(-0.08, 0, 0))
	geo.rod(steel, 0.012, tap + Vector3(-0.07, 0, 0), tap + Vector3(-0.07, -0.07, 0))
	geo.box(blue, Vector3(0.012, 0.012, 0.08), tap + Vector3(-0.03, 0.03, 0))
	for i in 4:
		geo.ring(blue, 0.17 - i * 0.008, 0.013, Vector3(wall - 0.05 - i * 0.024, 0.72, tap.z - 0.38), Vector3(0, 0, 90))
	geo.box(steel, Vector3(0.14, 0.03, 0.06), Vector3(wall - 0.07, 0.9, tap.z - 0.38), Vector3.ZERO, 0.006)
	VehiclePrint.put(geo, "frischwasser", 0.09, Vector3(wall - 0.012, 1.32, tap.z), Vector3(0, -90, 0))
	# Wischer und Schrubber lehnen in der Halterung
	for i in 2:
		var at := Vector3(wall - 0.06, 0, middle - 1.24 - i * 0.16)
		geo.rod(Geo.material(Color(0.68, 0.5, 0.28), 0.7), 0.012, at + Vector3(-0.1, 0.06, 0), at + Vector3(0, 1.45, 0))
		geo.box([yellow, blue][i], Vector3(0.05, 0.05, 0.13), at + Vector3(-0.1, 0.05, 0), Vector3.ZERO, 0.01)
	# Ablauf im Boden: dunkler Schacht, Rost darüber
	geo.box(dark, Vector3(0.36, 0.004, 0.7), DRAIN + Vector3(0, 0.003, 0))
	for i in 12:
		geo.box(steel, Vector3(0.34, 0.006, 0.02), DRAIN + Vector3(0, 0.007, -0.32 + i * 0.058))
	for side: float in [-1.0, 1.0]:
		geo.box(steel, Vector3(0.02, 0.007, 0.7), DRAIN + Vector3(side * 0.17, 0.007, 0))
	# Gelber Rahmen am Boden
	var area := Hall.CLEANING_AREA
	var paint := Geo.material(Color(0.85, 0.6, 0.05), 0.65)
	for z: float in [area.position.y + 0.06, area.end.y - 0.06]:
		geo.sheet(paint, Vector2(area.size.x - 0.2, 0.09), Vector3(area.get_center().x, 0.006, z), Vector3(-90, 0, 0))
	geo.sheet(paint, Vector2(0.09, area.size.y - 0.03), Vector3(area.position.x + 0.06, 0.006, area.get_center().y), Vector3(-90, 0, 0))
	VehiclePrint.put(geo, "rutschgefahr", 0.16, Vector3(wall - 0.012, 1.95, middle), Vector3(0, -90, 0))
	geo.instance(parent, "CleaningStation").layers = Layers.INDOOR
