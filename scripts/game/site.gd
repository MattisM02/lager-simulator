class_name Site
extends RefCounted
## Der Standort: Nach jedem Umzug ein neuer Ort mit eigenen Farben für Halle und Regale.

const LIST: Array[Dictionary] = [
	{"name": "Stammhaus", "wall": Color(0.03, 0.16, 0.42), "sign": Color(0.03, 0.2, 0.52), "rack": Color(0.08, 0.2, 0.56)},
	{"name": "Hafen", "wall": Color(0.02, 0.27, 0.2), "sign": Color(0.02, 0.34, 0.25), "rack": Color(0.03, 0.36, 0.25)},
	{"name": "Güterbahnhof", "wall": Color(0.4, 0.045, 0.04), "sign": Color(0.5, 0.05, 0.045), "rack": Color(0.5, 0.06, 0.05)},
	{"name": "Flughafen", "wall": Color(0.19, 0.08, 0.36), "sign": Color(0.25, 0.1, 0.46), "rack": Color(0.27, 0.12, 0.5)},
	{"name": "Autobahnkreuz", "wall": Color(0.06, 0.07, 0.085), "sign": Color(0.08, 0.09, 0.11), "rack": Color(0.13, 0.145, 0.17)},
]

## Steht fest, bevor die Halle gebaut wird.
static var current := 0


static func color(part: String) -> Color:
	return LIST[current % LIST.size()][part]


static func title(index := current) -> String:
	return LIST[index % LIST.size()].name
