extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Backen"
const GOODS := {
	&"mehl": {"title": "Mehl", "size": Vector3(0.4, 0.16, 0.2), "weight": 12.3, "bears": 90.0, "buy": 0.9, "sell": 2.2,
		"look": {"form": "folie", "item": "block", "grid": Vector3i(4, 1, 3), "paper": Color(0.94, 0.92, 0.86), "accent": Color(0.8, 0.28, 0.12), "motif": "aehre", "brand": "Staubmüllerin", "note": "12 × 1 kg"}},
	&"zucker": {"title": "Zucker", "size": Vector3(0.35, 0.14, 0.18), "weight": 10.2, "bears": 100.0, "buy": 1.0, "sell": 2.3, "small": true,
		"look": {"form": "folie", "item": "block", "grid": Vector3i(5, 1, 2), "paper": Color(0.93, 0.95, 0.97), "accent": Color(0.12, 0.4, 0.78), "motif": "wuerfel", "brand": "Rübenzahm", "note": "10 × 1 kg"}},
	&"salz": {"title": "Salz", "size": Vector3(0.27, 0.14, 0.2), "weight": 9.4, "bears": 90.0, "buy": 0.7, "sell": 1.8, "small": true,
		"look": {"form": "folie", "item": "block", "grid": Vector3i(4, 1, 2), "paper": Color(0.1, 0.34, 0.62), "accent": Color(0.95, 0.95, 0.95), "motif": "kristall", "brand": "Schollensalz", "note": "8 × 1 kg"}},
	&"rosinen": {"title": "Rosinen", "size": Vector3(0.4, 0.12, 0.15), "weight": 5.0, "bears": 40.0, "buy": 1.8, "level": 9,
		"look": {"form": "regalkarton", "item": "beutel", "grid": Vector3i(5, 1, 2), "low": 0.38, "board": Color(0.42, 0.2, 0.32), "paper": Color(0.96, 0.86, 0.6), "accent": Color(0.44, 0.16, 0.36), "motif": "traube", "brand": "Schrumpelino", "note": "10 × 500 g", "layout": "streifen"}},
	&"hefe": {"title": "Trockenhefe", "size": Vector3(0.2, 0.1, 0.15), "weight": 1.1, "bears": 25.0, "buy": 1.32, "level": 21, "small": true,
		"look": {"form": "karton", "board": Color(0.95, 0.93, 0.86), "accent": Color(0.88, 0.4, 0.12), "motif": "blasen", "brand": "Aufgeher", "note": "80 × 7 g", "layout": "rahmen"}},
}
