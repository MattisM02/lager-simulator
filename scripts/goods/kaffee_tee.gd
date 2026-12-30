extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Kaffee und Tee"
const GOODS := {
	&"kaffee": {"title": "Kaffee", "size": Vector3(0.38, 0.15, 0.18), "weight": 6.3, "bears": 60.0, "buy": 2.6, "sell": 5.6, "small": true,
		"look": {"form": "folie", "item": "block", "grid": Vector3i(4, 1, 3), "paper": Color(0.32, 0.05, 0.07), "accent": Color(0.92, 0.75, 0.42), "motif": "bohne", "brand": "Tante Röstig", "note": "12 × 500 g"}},
	&"kaffeebohnen": {"title": "Kaffeebohnen", "size": Vector3(0.4, 0.335, 0.27), "weight": 8.5, "bears": 35.0, "buy": 3.0, "sell": 6.3,
		"look": {"form": "regalkarton", "item": "beutel", "grid": Vector3i(3, 1, 3), "low": 0.38, "board": Color(0.2, 0.12, 0.08), "paper": Color(0.1, 0.1, 0.1), "accent": Color(0.85, 0.55, 0.2), "motif": "bohne", "brand": "Tante Röstig", "note": "9 × 1 kg"}},
	&"tee": {"title": "Kräutertee", "size": Vector3(0.3, 0.16, 0.2), "weight": 1.6, "bears": 20.0, "buy": 1.0, "sell": 2.4, "small": true,
		"look": {"form": "regalkarton", "item": "block", "grid": Vector3i(4, 2, 1), "low": 0.35, "board": PackModels.KRAFT, "paper": Color(0.36, 0.56, 0.3), "accent": Color(0.97, 0.94, 0.8), "motif": "tasse", "brand": "Kannenkauz", "note": "8 × 25 Beutel"}},
	&"kaffeekapseln": {"title": "Kaffeekapseln", "size": Vector3(0.4, 0.16, 0.3), "weight": 3.8, "bears": 25.0, "buy": 2.64, "level": 14,
		"look": {"form": "karton", "board": Color(0.13, 0.12, 0.14), "accent": Color(0.72, 0.46, 0.2), "motif": "kapsel", "brand": "Tante Röstig", "note": "20 × 10 Stück", "layout": "streifen"}},
	&"kakaopulver": {"title": "Kakaopulver", "size": Vector3(0.4, 0.18, 0.2), "weight": 4.9, "bears": 45.0, "buy": 2.2, "level": 10,
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 1, 2), "low": 0.2, "board": PackModels.KRAFT, "paper": Color(0.55, 0.78, 0.72), "accent": Color(0.42, 0.2, 0.08), "tint": Color(0.55, 0.78, 0.72), "motif": "tasse", "brand": "Schokofant", "note": "8 × 500 g"}},
	&"teekannen": {"title": "Teekannen", "size": Vector3(0.2, 0.2, 0.2), "weight": 0.9, "bears": 6.0, "buy": 1.3, "level": 14, "trait": &"empfindlich",
		"look": {"form": "lose", "inside": Color(0.92, 0.9, 0.86), "item": "teekanne", "grid": Vector3i(1, 1, 1), "paper": Color(0.95, 0.93, 0.88), "accent": Color(0.18, 0.36, 0.46), "tint": Color(0.32, 0.56, 0.62), "cap": Color(0.93, 0.9, 0.82), "motif": "tasse", "brand": "Kannenkauz", "note": "1 Stück"}},
}
