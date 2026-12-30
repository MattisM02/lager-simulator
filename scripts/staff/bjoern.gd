class_name Bjoern
extends RefCounted
## Björn verkauft am Aufstellstand in der Halle. Frei erfunden, aus demselben Baukasten wie das Personal.

const LOOK := {"vest": Color(0.5, 0.5, 0.5), "cloth": Color(0.045, 0.05, 0.062), "helmet": Color.WHITE, "skin": Vector3.ONE, "tone": Vector3.ONE,
		"body": "m107", "head": "m107", "hat": &"ohne", "hair": Color(0.17, 0.085, 0.04, 0.95), "hairdo": &"tolle", "beard": 0.18, "flush": 0.3, "soil": 0.15,
		"shape": {&"jaw": 0.9, &"chin": 0.8, &"nose": 0.35, &"cheeks": 0.35, &"wide": 0.5, &"lips": 0.2}, "iris": Color(0.2, 0.11, 0.05, 1.0),
		"shirt": Color(0.03, 0.115, 0.13), "muscle": 1.0, "girth": -0.01, "neck": 0.0, "habit": &"huefte_links",
		"mood": {"smile": 0.55, "brows": 0.2, "squint": 0.15}, "gear": [&"namensschild"]}
## Die Figuren sind in der Ruhepose 1,81 m groß, er ist 1,80 m.
const SIZE := 0.995
