extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Milch und Eier"
const GOODS := {
	&"milch": {"title": "H-Milch", "size": Vector3(0.285, 0.2, 0.27), "weight": 12.7, "bears": 90.0, "buy": 1.4, "sell": 3.0, "case": {"turned": true}, "spill": [&"milch", 10.0, false],
		"look": {"form": "tablett", "item": "block", "grid": Vector3i(4, 1, 3), "low": 0.28, "board": PackModels.WHITE, "paper": Color(0.95, 0.96, 0.98), "accent": Color(0.14, 0.4, 0.75), "motif": "kuh", "brand": "Kuhnigunde", "note": "12 × 1 l"}},
	&"eier": {"title": "Eier", "size": Vector3(0.5, 0.21, 0.3), "weight": 11.3, "bears": 2.0, "buy": 2.4, "sell": 5.2, "spill": [&"milch", 2.0, false],
		"look": {"form": "tablett", "item": "eier", "grid": Vector3i(2, 3, 3), "low": 0.2, "board": PackModels.KRAFT, "paper": Color(0.94, 0.88, 0.5), "accent": Color(0.6, 0.28, 0.1), "tint": Color(0.46, 0.47, 0.45), "motif": "ei", "brand": "Gackerliese", "note": "18 × 10 Stück"}},
	&"kondensmilch": {"title": "Kondensmilch", "size": Vector3(0.27, 0.085, 0.2), "weight": 4.8, "bears": 110.0, "buy": 1.32, "level": 11, "spill": [&"milch", 2.0, false],
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 1, 3), "low": 0.3, "board": Color(0.2, 0.42, 0.72), "paper": Color(0.97, 0.95, 0.88), "accent": Color(0.16, 0.36, 0.66), "motif": "kuh", "brand": "Kuhnigunde", "note": "12 × 340 g"}},
	&"hafermilch": {"title": "Haferdrink", "size": Vector3(0.2, 0.24, 0.3), "weight": 6.4, "bears": 70.0, "buy": 1.5, "level": 16, "spill": [&"milch", 5.0, false],
		"look": {"form": "folie", "item": "block", "grid": Vector3i(2, 1, 3), "paper": Color(0.86, 0.92, 0.9), "accent": Color(0.1, 0.36, 0.42), "motif": "aehre", "brand": "Halmhelene", "note": "6 × 1 l"}},
	&"landmilch": {"title": "Landmilch", "size": Vector3(0.2, 0.28, 0.2), "weight": 7.4, "bears": 60.0, "buy": 1.6, "cool": 2, "spill": [&"milch", 6.0, false],
		"look": {"form": "lose", "item": "kanne", "grid": Vector3i(1, 1, 1), "paper": Color(0.95, 0.95, 0.92), "accent": Color(0.2, 0.42, 0.24), "tint": Color(0.74, 0.76, 0.78), "cap": Color(0.66, 0.68, 0.7), "motif": "kuh", "brand": "Kuhnigunde", "note": "7 l"}},
}
