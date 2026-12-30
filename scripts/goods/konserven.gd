extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Konserven"
const GOODS := {
	&"tomaten": {"title": "Tomatenstücke", "size": Vector3(0.3, 0.115, 0.225), "weight": 5.8, "bears": 120.0, "buy": 0.9, "sell": 2.2, "spill": [&"saft", 4.0, false],
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 1, 3), "low": 0.3, "board": PackModels.KRAFT, "paper": Color(0.78, 0.1, 0.07), "accent": Color(0.98, 0.93, 0.82), "motif": "tomate", "brand": "Dosenfroh", "note": "12 × 400 g"}},
	&"mais": {"title": "Mais", "size": Vector3(0.3, 0.22, 0.225), "weight": 9.6, "bears": 120.0, "buy": 1.3, "sell": 2.9,
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 2, 3), "low": 0.2, "board": PackModels.KRAFT, "paper": Color(0.18, 0.34, 0.56), "accent": Color(0.99, 0.82, 0.18), "motif": "mais", "brand": "Dosenfroh", "note": "24 × 300 g"}},
	&"erbsen": {"title": "Erbsen", "size": Vector3(0.3, 0.125, 0.2), "weight": 5.5, "bears": 110.0, "buy": 0.9, "sell": 2.2, "small": true,
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(3, 1, 2), "low": 0.3, "board": PackModels.WHITE, "paper": Color(0.6, 0.76, 0.3), "accent": Color(0.93, 0.42, 0.1), "motif": "erbsen", "brand": "Dosenfroh", "note": "6 × 800 g"}},
	&"ravioli": {"title": "Ravioli", "size": Vector3(0.3, 0.25, 0.2), "weight": 10.9, "bears": 110.0, "buy": 1.5, "sell": 3.3,
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(3, 2, 2), "low": 0.18, "board": PackModels.KRAFT, "paper": Color(0.93, 0.62, 0.12), "accent": Color(0.7, 0.08, 0.06), "motif": "ravioli", "brand": "Kellenkuno", "note": "12 × 800 g"}},
	&"thunfisch": {"title": "Thunfisch", "size": Vector3(0.34, 0.13, 0.255), "weight": 7.2, "bears": 100.0, "buy": 2.0, "sell": 4.3,
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 3, 3), "low": 0.28, "board": Color(0.12, 0.3, 0.52), "paper": Color(0.1, 0.48, 0.7), "accent": Color(0.55, 0.8, 0.95), "motif": "fisch", "brand": "Flossenfranz", "note": "36 × 195 g"}},
	&"kokosmilch": {"title": "Kokosmilch", "size": Vector3(0.3, 0.11, 0.2), "weight": 5.3, "bears": 110.0, "buy": 1.6, "level": 8, "spill": [&"milch", 3.0, false],
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 1, 3), "low": 0.22, "board": PackModels.WHITE, "paper": Color(0.1, 0.5, 0.48), "accent": Color(0.74, 0.92, 0.58), "motif": "kokos", "brand": "Palmenpaul", "note": "12 × 400 ml"}},
	&"sauerkraut": {"title": "Sauerkraut", "size": Vector3(0.4, 0.18, 0.2), "weight": 9.8, "bears": 110.0, "buy": 0.97, "level": 16,
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 1, 2), "low": 0.2, "board": PackModels.KRAFT, "paper": Color(0.9, 0.9, 0.74), "accent": Color(0.26, 0.44, 0.16), "motif": "kohl", "brand": "Krautkönig", "note": "8 × 810 g"}},
	&"ananasstuecke": {"title": "Ananasstücke", "size": Vector3(0.4, 0.12, 0.3), "weight": 10.2, "bears": 120.0, "buy": 1.5, "level": 19,
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 1, 3), "low": 0.24, "board": Color(0.96, 0.82, 0.3), "paper": Color(0.98, 0.86, 0.34), "accent": Color(0.84, 0.28, 0.4), "motif": "ananas", "brand": "Palmenpaul", "note": "12 × 560 g"}},
}
