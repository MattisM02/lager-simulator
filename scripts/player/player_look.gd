class_name PlayerLook
extends RefCounted
## Aussehen der Mitspieler. Farbe allein reicht nicht bei Farbschwäche und auf Abstand, darum trägt jeder
## zusätzlich seine Nummer, und der Helm hat eine andere Farbe als die Weste.

const DARK := Color(0.03, 0.035, 0.05)
const LOOKS: Array[Dictionary] = [
	{"vest": Color(1.0, 0.36, 0.04), "helmet": Color(0.95, 0.95, 0.92), "gloves": Color(0.2, 0.3, 0.34), "ink": Color.WHITE, "helmet_ink": DARK},
	{"vest": Color(0.08, 0.42, 1.0), "helmet": Color(1.0, 0.78, 0.05), "gloves": Color(0.75, 0.6, 0.08), "ink": Color.WHITE, "helmet_ink": DARK},
	{"vest": Color(0.75, 1.0, 0.06), "helmet": Color(0.1, 0.12, 0.15), "gloves": Color(0.2, 0.5, 0.1), "ink": Color(0.05, 0.06, 0.05), "helmet_ink": Color.WHITE},
	{"vest": Color(0.95, 0.12, 0.55), "helmet": Color(0.1, 0.62, 0.9), "gloves": Color(0.6, 0.1, 0.35), "ink": Color.WHITE, "helmet_ink": Color.WHITE},
	{"vest": Color(0.5, 0.2, 0.95), "helmet": Color(1.0, 0.45, 0.08), "gloves": Color(0.35, 0.18, 0.6), "ink": Color.WHITE, "helmet_ink": Color.WHITE},
	{"vest": Color(0.05, 0.8, 0.7), "helmet": Color(0.85, 0.08, 0.06), "gloves": Color(0.05, 0.4, 0.38), "ink": DARK, "helmet_ink": Color.WHITE},
	{"vest": Color(0.95, 0.95, 0.95), "helmet": Color(0.08, 0.5, 0.2), "gloves": Color(0.4, 0.42, 0.44), "ink": DARK, "helmet_ink": Color.WHITE},
	{"vest": Color(0.85, 0.06, 0.05), "helmet": Color(0.55, 0.9, 0.1), "gloves": Color(0.5, 0.08, 0.06), "ink": Color.WHITE, "helmet_ink": DARK},
]


static func of(number: int) -> Dictionary:
	return LOOKS[posmod(number, LOOKS.size())]
