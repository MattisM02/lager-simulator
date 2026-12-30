extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Hygiene"
const GOODS := {
	&"windeln": {"title": "Windeln", "size": Vector3(0.6, 0.36, 0.29), "weight": 8.2, "bears": 30.0, "slip": 0.6, "buy": 2.7, "sell": 5.8,
		"look": {"form": "folie", "item": "beutel", "grid": Vector3i(3, 1, 1), "paper": Color(0.97, 0.85, 0.55), "accent": Color(0.99, 0.95, 0.85), "motif": "ente", "brand": "Windelwicht", "note": "3 × 56 Stück"}},
	&"shampoo": {"title": "Shampoo", "size": Vector3(0.28, 0.2, 0.16), "weight": 4.9, "bears": 25.0, "buy": 1.4, "sell": 3.2, "spill": [&"wasser", 3.0, false],
		"look": {"form": "tablett", "item": "flakon", "grid": Vector3i(5, 1, 3), "low": 0.24, "board": PackModels.WHITE, "paper": Color(0.98, 0.95, 0.96), "accent": Color(0.75, 0.2, 0.45), "tint": Color(0.86, 0.45, 0.62), "cap": Color(0.96, 0.9, 0.92), "motif": "blume", "brand": "Lockenlotte", "note": "15 × 300 ml"}},
	&"zahnpasta": {"title": "Zahnpasta", "size": Vector3(0.22, 0.15, 0.19), "weight": 2.2, "bears": 30.0, "buy": 1.2, "sell": 2.8, "small": true,
		"look": {"form": "karton", "board": Color(0.94, 0.96, 0.97), "accent": Color(0.08, 0.6, 0.62), "motif": "kristall", "brand": "Beißblank", "note": "24 × 75 ml"}},
	&"seife": {"title": "Handseife", "size": Vector3(0.2, 0.09, 0.15), "weight": 3.6, "bears": 70.0, "buy": 1.32, "level": 15, "small": true,
		"look": {"form": "karton", "board": Color(0.84, 0.92, 0.86), "accent": Color(0.14, 0.5, 0.42), "motif": "seife", "brand": "Schaumschläger", "note": "36 × 100 g", "layout": "rahmen"}},
	&"wattestaebchen": {"title": "Wattestäbchen", "size": Vector3(0.27, 0.12, 0.2), "weight": 1.0, "bears": 15.0, "buy": 1.06, "level": 22,
		"look": {"form": "folie", "item": "becher", "grid": Vector3i(4, 1, 3), "paper": Color(0.8, 0.92, 0.98), "accent": Color(0.16, 0.44, 0.72), "tint": Color(0.86, 0.94, 0.98), "cap": Color(0.2, 0.56, 0.82), "motif": "staebchen", "brand": "Beißblank", "note": "12 × 200 Stück"}},
	&"sonnencreme": {"title": "Sonnencreme", "size": Vector3(0.3, 0.18, 0.15), "weight": 3.8, "bears": 35.0, "buy": 1.85, "level": 25,
		"look": {"form": "tablett", "item": "flakon", "grid": Vector3i(5, 1, 2), "low": 0.24, "board": Color(0.14, 0.5, 0.76), "paper": Color(1.0, 0.93, 0.62), "accent": Color(0.94, 0.42, 0.08), "tint": Color(0.98, 0.76, 0.2), "cap": Color(0.14, 0.46, 0.74), "motif": "sonne", "brand": "Bräunhilde", "note": "10 × 200 ml"}},
	&"badeenten": {"title": "Badeenten", "size": Vector3(0.2, 0.2, 0.2), "weight": 0.4, "bears": 3.0, "buy": 0.9, "level": 8,
		"look": {"form": "lose", "item": "badeente", "grid": Vector3i(1, 1, 1), "paper": Color(0.86, 0.95, 0.97), "accent": Color(0.2, 0.5, 0.66), "tint": Color(0.98, 0.8, 0.14), "cap": Color(0.95, 0.45, 0.08), "motif": "ente", "brand": "Plantschpaula", "note": "1 Stück"}},
}
