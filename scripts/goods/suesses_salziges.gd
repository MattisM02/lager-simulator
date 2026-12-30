extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Süßes und Salziges"
const GOODS := {
	&"kekse": {"title": "Butterkekse", "size": Vector3(0.3, 0.19, 0.2), "weight": 3.6, "bears": 20.0, "buy": 1.1, "sell": 2.6,
		"look": {"form": "regalkarton", "item": "block", "grid": Vector3i(5, 1, 2), "low": 0.4, "board": Color(0.2, 0.42, 0.44), "paper": Color(0.26, 0.5, 0.52), "accent": Color(0.95, 0.62, 0.24), "motif": "keks", "brand": "Bröselbodo", "note": "18 × 200 g"}},
	&"schokolade": {"title": "Schokolade", "size": Vector3(0.27, 0.12, 0.18), "weight": 4.3, "bears": 35.0, "buy": 1.7, "sell": 3.8, "small": true,
		"look": {"form": "regalkarton", "item": "block", "grid": Vector3i(2, 1, 9), "low": 0.45, "board": Color(0.7, 0.36, 0.24), "paper": Color(0.44, 0.2, 0.1), "accent": Color(0.97, 0.88, 0.7), "motif": "schokolade", "brand": "Schmelzliese", "note": "40 × 100 g"}},
	&"fruchtgummi": {"title": "Fruchtgummi", "size": Vector3(0.4, 0.2, 0.3), "weight": 5.1, "bears": 25.0, "buy": 1.4, "sell": 3.2,
		"look": {"form": "regalkarton", "item": "beutel", "grid": Vector3i(3, 1, 4), "low": 0.42, "board": Color(0.93, 0.36, 0.5), "paper": Color(0.98, 0.9, 0.4), "accent": Color(0.86, 0.14, 0.3), "motif": "stern", "brand": "Zappelzoo", "note": "24 × 200 g"}},
	&"chips": {"title": "Chips", "size": Vector3(0.6, 0.36, 0.4), "weight": 2.7, "bears": 8.0, "buy": 1.6, "sell": 3.6,
		"look": {"form": "karton", "board": PackModels.KRAFT, "accent": Color(0.8, 0.12, 0.08), "motif": "chips", "brand": "Knusperkarl", "note": "14 × 175 g"}},
	&"salzstangen": {"title": "Salzstangen", "size": Vector3(0.4, 0.28, 0.2), "weight": 2.9, "bears": 12.0, "buy": 0.9, "sell": 2.2,
		"look": {"form": "regalkarton", "item": "beutel", "grid": Vector3i(5, 1, 2), "low": 0.36, "board": PackModels.WHITE, "paper": Color(0.78, 0.4, 0.2), "accent": Color(0.94, 0.74, 0.4), "motif": "stangen", "brand": "Knusperkarl", "note": "10 × 250 g"}},
	&"popcorn": {"title": "Popcorn", "size": Vector3(0.4, 0.36, 0.3), "weight": 1.7, "bears": 6.0, "buy": 1.14, "level": 13, "trait": &"empfindlich",
		"look": {"form": "karton", "board": Color(0.94, 0.92, 0.86), "accent": Color(0.08, 0.52, 0.48), "motif": "popcorn", "brand": "Ploppino", "note": "12 × 100 g", "layout": "feld"}},
	&"bonbons": {"title": "Bonbons", "size": Vector3(0.3, 0.14, 0.2), "weight": 5.4, "bears": 50.0, "buy": 1.41, "level": 17,
		"look": {"form": "regalkarton", "item": "beutel", "grid": Vector3i(3, 1, 3), "low": 0.42, "board": Color(0.24, 0.66, 0.72), "paper": Color(0.98, 0.94, 0.86), "accent": Color(0.32, 0.3, 0.7), "motif": "bonbon", "brand": "Lutschibald", "note": "18 × 300 g", "layout": "ecke"}},
	&"erdnuesse": {"title": "Erdnüsse", "size": Vector3(0.27, 0.13, 0.2), "weight": 4.6, "bears": 70.0, "buy": 1.58, "level": 24,
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 1, 3), "low": 0.26, "board": Color(0.2, 0.38, 0.22), "paper": Color(0.28, 0.46, 0.26), "accent": Color(0.72, 0.88, 0.5), "tint": Color(0.28, 0.46, 0.26), "motif": "erdnuss", "brand": "Knabberkalle", "note": "12 × 200 g"}},
	&"eiswaffeln": {"title": "Eiswaffeln", "size": Vector3(0.13333, 0.3, 0.15), "weight": 0.35, "bears": 2.0, "buy": 0.9, "level": 11, "trait": &"empfindlich",
		"look": {"form": "lose", "item": "waffel", "grid": Vector3i(1, 1, 1), "paper": Color(0.97, 0.94, 0.86), "accent": Color(0.42, 0.72, 0.86), "tint": Color(0.86, 0.6, 0.3), "cap": Color(0.93, 0.72, 0.42), "motif": "waffel", "brand": "Hörnchenhanne", "note": "6 Stück"}},
}
