extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Nudeln und Reis"
const GOODS := {
	&"spaghetti": {"title": "Spaghetti", "size": Vector3(0.3, 0.16, 0.27), "weight": 10.4, "bears": 60.0, "buy": 1.3, "sell": 2.9, "case": {"turned": true},
		"look": {"form": "folie", "item": "block", "grid": Vector3i(5, 4, 1), "paper": Color(0.1, 0.36, 0.34), "accent": Color(0.96, 0.78, 0.3), "motif": "spaghetti", "brand": "Nudelwicht", "note": "20 × 500 g"}},
	&"penne": {"title": "Penne", "size": Vector3(0.4, 0.22, 0.3), "weight": 6.4, "bears": 40.0, "buy": 1.2, "sell": 2.7,
		"look": {"form": "regalkarton", "item": "beutel", "grid": Vector3i(4, 1, 3), "low": 0.42, "board": PackModels.KRAFT, "paper": Color(0.74, 0.12, 0.1), "accent": Color(0.98, 0.97, 0.93), "motif": "penne", "brand": "Nudelwicht", "note": "12 × 500 g"}},
	&"spiralnudeln": {"title": "Spiralnudeln", "size": Vector3(0.4, 0.25, 0.3), "weight": 6.6, "bears": 45.0, "buy": 1.2, "sell": 2.7,
		"look": {"form": "karton", "board": Color(0.12, 0.42, 0.24), "accent": Color(0.95, 0.54, 0.2), "motif": "spirale", "brand": "Nudelwicht", "note": "12 × 500 g"}},
	&"reis": {"title": "Reis", "size": Vector3(0.26, 0.19, 0.28), "weight": 10.2, "bears": 80.0, "buy": 1.4, "sell": 3.0,
		"look": {"form": "folie", "item": "block", "grid": Vector3i(2, 1, 5), "paper": Color(0.93, 0.9, 0.8), "accent": Color(0.1, 0.45, 0.3), "motif": "reis", "brand": "Körnlinde", "note": "10 × 1 kg"}},
	&"lasagneplatten": {"title": "Lasagneplatten", "size": Vector3(0.3, 0.12, 0.2), "weight": 6.2, "bears": 70.0, "buy": 1.3, "level": 6,
		"look": {"form": "karton", "board": Color(0.93, 0.88, 0.76), "accent": Color(0.75, 0.2, 0.25), "motif": "lasagne", "brand": "Nudelwicht", "note": "12 × 500 g", "layout": "feld"}},
	&"couscous": {"title": "Couscous", "size": Vector3(0.2, 0.14, 0.15), "weight": 4.3, "bears": 60.0, "buy": 1.23, "level": 17, "small": true,
		"look": {"form": "regalkarton", "item": "block", "grid": Vector3i(4, 1, 2), "low": 0.4, "board": Color(0.86, 0.66, 0.34), "paper": Color(0.96, 0.9, 0.72), "accent": Color(0.66, 0.24, 0.14), "motif": "reis", "brand": "Dünensack", "note": "8 × 500 g", "layout": "rahmen"}},
}
