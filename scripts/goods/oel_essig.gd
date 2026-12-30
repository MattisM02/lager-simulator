extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Öl und Essig"
const GOODS := {
	&"oel": {"title": "Speiseöl", "size": Vector3(0.4, 0.28, 0.24), "weight": 14.3, "bears": 70.0, "buy": 2.1, "sell": 4.5, "spill": [&"oel", 8.0, true],
		"look": {"form": "tablett", "item": "flasche", "grid": Vector3i(5, 1, 3), "low": 0.24, "board": PackModels.KRAFT, "paper": Color(0.98, 0.86, 0.22), "accent": Color(0.16, 0.38, 0.14), "tint": Color(0.86, 0.62, 0.08), "cap": Color(0.95, 0.8, 0.1), "motif": "sonnenblume", "brand": "Ölfink", "note": "15 × 1 l"}},
	&"essig": {"title": "Essig", "size": Vector3(0.24, 0.28, 0.16), "weight": 5.3, "bears": 50.0, "buy": 0.7, "sell": 1.8, "spill": [&"weisswein", 6.0, true],
		"look": {"form": "tablett", "item": "flasche", "grid": Vector3i(3, 1, 2), "low": 0.24, "board": PackModels.WHITE, "paper": Color(0.94, 0.9, 0.78), "accent": Color(0.5, 0.14, 0.2), "tint": Color(0.62, 0.4, 0.16), "cap": Color(0.5, 0.1, 0.14), "motif": "traube", "brand": "Saure Sofie", "note": "6 × 750 ml"}},
	&"olivenoel": {"title": "Olivenöl", "size": Vector3(0.4, 0.28, 0.3), "weight": 14.8, "bears": 80.0, "buy": 2.82, "level": 14, "trait": &"schwer", "spill": [&"oel", 9.0, false],
		"look": {"form": "regalkarton", "item": "kanister", "grid": Vector3i(4, 1, 2), "low": 0.3, "board": PackModels.KRAFT, "paper": Color(0.93, 0.88, 0.66), "accent": Color(0.24, 0.34, 0.1), "tint": Color(0.3, 0.42, 0.14), "cap": Color(0.8, 0.64, 0.2), "motif": "olive", "brand": "Ölberta", "note": "4 × 3 l", "layout": "feld"}},
}
