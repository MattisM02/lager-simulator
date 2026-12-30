extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Papier"
const GOODS := {
	&"toilettenpapier": {"title": "Toilettenpapier", "size": Vector3(0.6, 0.44, 0.4), "weight": 6.6, "bears": 25.0, "slip": 0.6, "buy": 1.9, "sell": 4.2,
		"look": {"form": "sechser", "item": "rolle", "grid": Vector3i(6, 1, 4), "band": Vector2(0.14, 0.86), "layers": 4, "paper": Color(0.62, 0.8, 0.93), "accent": Color(0.16, 0.36, 0.7), "tint": Color(0.95, 0.95, 0.94), "motif": "vogel", "brand": "Flauschgustav", "note": "8 × 10 Rollen"}},
	&"kuechenrolle": {"title": "Küchenrolle", "size": Vector3(0.48, 0.44, 0.36), "weight": 4.7, "bears": 15.0, "slip": 0.6, "buy": 1.6, "sell": 3.6,
		"look": {"form": "sechser", "item": "rolle", "grid": Vector3i(4, 1, 3), "band": Vector2(0.18, 0.78), "layers": 2, "paper": Color(0.98, 0.85, 0.42), "accent": Color(0.82, 0.24, 0.16), "tint": Color(0.95, 0.95, 0.94), "motif": "blume", "brand": "Wischhelga", "note": "24 Rollen"}},
	&"taschentuecher": {"title": "Taschentücher", "size": Vector3(0.4, 0.28, 0.3), "weight": 4.3, "bears": 30.0, "buy": 1.2, "sell": 2.7,
		"look": {"form": "karton", "board": Color(0.86, 0.92, 0.96), "accent": Color(0.2, 0.5, 0.66), "motif": "blume", "brand": "Schnupfine", "note": "28 × 15 Päckchen"}},
	&"druckerpapier": {"title": "Druckerpapier", "size": Vector3(0.3, 0.27, 0.2), "weight": 12.5, "bears": 130.0, "buy": 1.58, "level": 11,
		"look": {"form": "karton", "board": PackModels.WHITE, "accent": Color(0.14, 0.44, 0.72), "motif": "blatt", "brand": "Blattmacher", "note": "5 × 500 Blatt", "layout": "ecke"}},
	&"servietten": {"title": "Servietten", "size": Vector3(0.4, 0.15, 0.15), "weight": 2.9, "bears": 40.0, "buy": 1.14, "level": 20,
		"look": {"form": "folie", "item": "block", "grid": Vector3i(3, 2, 1), "paper": Color(0.62, 0.12, 0.2), "accent": Color(0.98, 0.9, 0.8), "motif": "serviette", "brand": "Tafelfein", "note": "6 × 100 Stück"}},
	&"geschenkpapier": {"title": "Buntpapier", "size": Vector3(0.2, 0.44, 0.2), "weight": 1.6, "bears": 16.0, "buy": 1.0, "level": 10,
		"look": {"form": "lose", "inside": Color(0.9, 0.87, 0.8), "item": "rollen", "grid": Vector3i(1, 1, 1), "paper": Color(0.97, 0.95, 0.9), "accent": Color(0.95, 0.72, 0.2), "tint": Color(0.2, 0.5, 0.46), "cap": Color(0.76, 0.22, 0.34), "motif": "stern", "brand": "Tafelfein", "note": "7 Rollen"}},
	&"globen": {"title": "Globen", "size": Vector3(0.2, 0.3, 0.2), "weight": 0.8, "bears": 4.0, "buy": 1.3, "level": 17, "trait": &"empfindlich",
		"look": {"form": "lose", "item": "globus", "grid": Vector3i(1, 1, 1), "paper": Color(0.93, 0.95, 0.96), "accent": Color(0.44, 0.26, 0.14), "tint": Color(0.24, 0.5, 0.72), "cap": Color(0.5, 0.66, 0.3), "motif": "globus", "brand": "Weltenbummel", "note": "1 Stück"}},
}
