extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Frühstück"
const GOODS := {
	&"haferflocken": {"title": "Haferflocken", "size": Vector3(0.4, 0.22, 0.2), "weight": 5.4, "bears": 30.0, "buy": 1.0, "sell": 2.3,
		"look": {"form": "regalkarton", "item": "block", "grid": Vector3i(5, 1, 2), "low": 0.35, "board": PackModels.KRAFT, "paper": Color(0.2, 0.42, 0.66), "accent": Color(0.95, 0.85, 0.62), "motif": "aehre", "brand": "Körnlinde", "note": "10 × 500 g"}},
	&"muesli": {"title": "Müsli", "size": Vector3(0.4, 0.29, 0.2), "weight": 5.7, "bears": 25.0, "buy": 1.6, "sell": 3.5,
		"look": {"form": "regalkarton", "item": "block", "grid": Vector3i(4, 1, 2), "low": 0.4, "board": Color(0.88, 0.5, 0.14), "paper": Color(0.95, 0.9, 0.78), "accent": Color(0.78, 0.2, 0.24), "motif": "schale", "brand": "Löffellotte", "layout": "feld", "note": "8 × 700 g"}},
	&"cornflakes": {"title": "Cornflakes", "size": Vector3(0.6, 0.335, 0.3), "weight": 5.6, "bears": 15.0, "buy": 1.7, "sell": 3.7,
		"look": {"form": "karton", "board": Color(0.95, 0.76, 0.16), "accent": Color(0.8, 0.16, 0.1), "motif": "schale", "brand": "Löffellotte", "layout": "feld", "note": "14 × 375 g"}},
	&"marmelade": {"title": "Marmelade", "size": Vector3(0.32, 0.21, 0.16), "weight": 11.0, "bears": 60.0, "buy": 1.7, "sell": 3.8, "spill": [&"saft", 3.0, true],
		"look": {"form": "tablett", "item": "glas", "grid": Vector3i(4, 2, 2), "low": 0.2, "board": PackModels.KRAFT, "paper": Color(0.96, 0.93, 0.86), "accent": Color(0.76, 0.08, 0.14), "tint": Color(0.5, 0.03, 0.05), "cap": Color(0.82, 0.12, 0.14), "motif": "beere", "brand": "Mus & Muße", "note": "16 × 450 g"}},
	&"nusscreme": {"title": "Nusscreme", "size": Vector3(0.36, 0.12, 0.27), "weight": 6.4, "bears": 50.0, "buy": 1.9, "sell": 4.1, "small": true,
		"look": {"form": "tablett", "item": "glas", "grid": Vector3i(4, 1, 3), "low": 0.3, "board": PackModels.WHITE, "paper": Color(0.95, 0.88, 0.74), "accent": Color(0.36, 0.17, 0.07), "tint": Color(0.17, 0.07, 0.03), "cap": Color(0.95, 0.94, 0.9), "motif": "nuss", "brand": "Haselfritz", "note": "12 × 400 g"}},
	&"honig": {"title": "Honig", "size": Vector3(0.3, 0.1, 0.2), "weight": 6.6, "bears": 80.0, "buy": 2.6, "level": 7, "trait": &"zerbrechlich", "spill": [&"saft", 2.5, true],
		"look": {"form": "tablett", "item": "glas", "grid": Vector3i(4, 1, 3), "low": 0.25, "board": PackModels.KRAFT, "paper": Color(0.99, 0.95, 0.8), "accent": Color(0.86, 0.5, 0.06), "tint": Color(0.86, 0.46, 0.04), "cap": Color(0.93, 0.72, 0.16), "motif": "biene", "brand": "Summsebrumm", "note": "12 × 350 g"}},
	&"muesliriegel": {"title": "Müsliriegel", "size": Vector3(0.2, 0.12, 0.3), "weight": 2.4, "bears": 25.0, "buy": 1.6, "level": 13,
		"look": {"form": "regalkarton", "item": "block", "grid": Vector3i(2, 3, 3), "low": 0.5, "board": Color(0.2, 0.5, 0.5), "paper": Color(0.95, 0.86, 0.62), "accent": Color(0.16, 0.4, 0.42), "motif": "nuss", "brand": "Knusperkoffer", "note": "18 × 120 g", "layout": "ecke"}},
}
