class_name Bjoern
extends RefCounted
## Björn verkauft am Aufstellstand in der Halle. Frei erfunden, aus demselben Baukasten wie das Personal.

## Heller Hautton: Gesicht und Hände kommen aus verschiedenen Bildern, damit passen sie zusammen.
const FACE := Vector3(1.15, 1.48, 1.95)
const HAND := Vector3(1.13, 1.42, 1.46)
const LOOK := {"vest": Color(0.5, 0.5, 0.5), "cloth": Color(0.2, 0.21, 0.24), "helmet": Color.WHITE, "skin": HAND, "tone": FACE, "own_skin": true,
		"body": "m107", "head": "m107", "hat": &"ohne", "hair": Color(0.29, 0.175, 0.1, 0.95), "hairdo": &"tolle", "beard": 0.18, "flush": 0.3, "soil": 0.15,
		"shape": {&"jaw": 0.65, &"chin": 0.8, &"nose": 0.35, &"cheeks": 0.1, &"wide": 0.1, &"lips": 0.2}, "iris": Color(0.2, 0.11, 0.05, 1.0),
		"shirt": Color(0.24, 0.42, 0.46), "muscle": 1.0, "girth": -0.01, "neck": 0.0, "stance": Vector3(0.0, 0.0, -0.05), "habit": &"huefte_links",
		"mood": {"smile": 0.55, "brows": 0.2, "squint": 0.15}, "gear": [&"namensschild"]}
## Die Figuren sind in der Ruhepose 1,81 m groß, er ist 1,80 m.
const SIZE := 0.995
