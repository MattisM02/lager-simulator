extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Kühlware"
const GOODS := {
	&"joghurt": {"title": "Joghurt", "size": Vector3(0.267, 0.17, 0.3), "weight": 5.3, "bears": 12.0, "buy": 1.4, "sell": 3.1, "spill": [&"milch", 3.0, false],
		"look": {"form": "tablett", "item": "becher", "grid": Vector3i(4, 2, 4), "low": 0.2, "board": PackModels.WHITE, "paper": Color(0.97, 0.95, 0.96), "accent": Color(0.86, 0.16, 0.36), "cap": Color(0.93, 0.42, 0.56), "motif": "beere", "brand": "Cremelda", "note": "32 × 150 g"}},
	&"butter": {"title": "Butter", "size": Vector3(0.3, 0.14, 0.2), "weight": 10.4, "bears": 90.0, "buy": 2.1, "sell": 4.5, "small": true,
		"look": {"form": "regalkarton", "item": "block", "grid": Vector3i(4, 2, 5), "low": 0.5, "board": Color(0.98, 0.8, 0.2), "paper": Color(0.99, 0.9, 0.5), "accent": Color(0.08, 0.32, 0.6), "motif": "butter", "brand": "Streichfried", "note": "40 × 250 g"}},
	&"kaese": {"title": "Käse", "size": Vector3(0.4, 0.2, 0.3), "weight": 9.6, "bears": 110.0, "buy": 2.3, "sell": 5.0,
		"look": {"form": "karton", "board": Color(0.96, 0.62, 0.12), "accent": Color(0.7, 0.14, 0.08), "motif": "kaese", "brand": "Löcherich", "note": "24 × 400 g"}},
	&"frischmilch": {"title": "Frischmilch", "size": Vector3(0.4, 0.28, 0.3), "weight": 14.2, "bears": 80.0, "buy": 1.5, "sell": 3.3, "spill": [&"milch", 9.0, false],
		"look": {"form": "kasten", "item": "flasche", "grid": Vector3i(4, 1, 3), "low": 0.42, "board": Color(0.3, 0.62, 0.86), "paper": Color(0.3, 0.66, 0.3), "accent": Color(0.98, 0.98, 0.96), "tint": Color(0.95, 0.95, 0.92), "cap": Color(0.16, 0.55, 0.2), "motif": "kuh", "brand": "Kuhnigunde", "note": "12 × 1 l"}},
	&"tiefkuehlpizza": {"title": "Tiefkühlpizza", "size": Vector3(0.4, 0.12, 0.4), "weight": 4.4, "bears": 100.0, "buy": 1.8, "sell": 3.9,
		"look": {"form": "karton", "board": Color(0.1, 0.34, 0.22), "accent": Color(0.95, 0.9, 0.78), "motif": "pizza", "brand": "Ofenfritz", "note": "10 × 380 g"}},
	&"eis": {"title": "Eis", "size": Vector3(0.4, 0.24, 0.267), "weight": 6.4, "bears": 3.0, "buy": 1.8, "sell": 3.9,
		"look": {"form": "tablett", "item": "becher", "grid": Vector3i(3, 2, 2), "low": 0.16, "board": Color(0.62, 0.86, 0.94), "paper": Color(0.7, 0.9, 0.96), "accent": Color(0.93, 0.36, 0.56), "cap": Color(0.98, 0.95, 0.86), "motif": "eis", "brand": "Schleckmatz", "note": "12 × 900 ml"}},
	&"fischstaebchen": {"title": "Fischstäbchen", "size": Vector3(0.4, 0.18, 0.3), "weight": 7.2, "bears": 80.0, "buy": 2.2, "cool": 2,
		"look": {"form": "karton", "board": Color(0.12, 0.34, 0.62), "accent": Color(0.98, 0.72, 0.12), "motif": "fischstab", "brand": "Flossenfranz", "note": "14 × 450 g", "layout": "ecke"}},
	&"quark": {"title": "Speisequark", "size": Vector3(0.3, 0.1, 0.2), "weight": 6.4, "bears": 20.0, "buy": 1.3, "cool": 1, "spill": [&"milch", 2.0, false],
		"look": {"form": "tablett", "item": "becher", "grid": Vector3i(3, 1, 2), "low": 0.24, "board": PackModels.WHITE, "paper": Color(0.93, 0.96, 0.99), "accent": Color(0.18, 0.44, 0.78), "cap": Color(0.24, 0.5, 0.84), "motif": "kuh", "brand": "Cremelda", "note": "6 × 500 g"}},
	&"raeucherlachs": {"title": "Räucherlachs", "size": Vector3(0.4, 0.15, 0.3), "weight": 5.0, "bears": 25.0, "buy": 2.0, "cool": 2,
		"look": {"form": "lose", "item": "styropor", "grid": Vector3i(1, 1, 1), "paper": Color(0.96, 0.97, 0.98), "accent": Color(0.1, 0.32, 0.52), "tint": Color(0.94, 0.95, 0.96), "cap": Color(0.94, 0.95, 0.96), "motif": "fisch", "brand": "Fjordfrieda", "note": "10 × 500 g"}},
	&"haehnchen": {"title": "Hähnchen", "size": Vector3(0.4, 0.14, 0.3), "weight": 8.4, "bears": 80.0, "buy": 1.5, "cool": 1,
		"look": {"form": "lose", "item": "kiste", "grid": Vector3i(1, 1, 1), "paper": Color(0.95, 0.8, 0.66), "accent": Color(0.62, 0.1, 0.08), "tint": Color(0.72, 0.09, 0.07), "cap": Color(0.72, 0.09, 0.07), "motif": "vogel", "brand": "Gackerhof", "note": "8 × 1 kg"}},
	&"naturjoghurt": {"title": "Naturjoghurt", "size": Vector3(0.2, 0.21, 0.2), "weight": 5.2, "bears": 40.0, "buy": 1.3, "cool": 1, "spill": [&"milch", 3.0, false],
		"look": {"form": "lose", "item": "eimer", "grid": Vector3i(1, 1, 1), "paper": Color(0.95, 0.96, 0.97), "accent": Color(0.14, 0.42, 0.72), "tint": Color(0.95, 0.96, 0.97), "cap": Color(0.2, 0.5, 0.8), "motif": "kuh", "brand": "Cremelda", "note": "5 kg"}},
	&"eiswuerfel": {"title": "Eiswürfel", "size": Vector3(0.4, 0.12, 0.3), "weight": 4.0, "bears": 30.0, "buy": 0.8, "cool": 3, "slip": 0.4,
		"look": {"form": "sack", "paper": Color(0.74, 0.88, 0.96), "accent": Color(0.1, 0.4, 0.72), "motif": "wuerfel", "brand": "Bibberbert", "note": "4 kg"}},
}
