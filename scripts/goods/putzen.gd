extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Waschen und Putzen"
const GOODS := {
	&"waschpulver": {"title": "Waschpulver", "size": Vector3(0.4, 0.3, 0.27), "weight": 14.6, "bears": 70.0, "buy": 2.4, "sell": 5.1,
		"look": {"form": "karton", "board": Color(0.26, 0.56, 0.52), "accent": Color(0.98, 0.84, 0.2), "motif": "blasen", "brand": "Schaumbold", "note": "2 × 6,5 kg"}},
	&"fluessigwaschmittel": {"title": "Waschmittel", "size": Vector3(0.4, 0.335, 0.25), "weight": 12.5, "bears": 45.0, "buy": 2.3, "sell": 5.0, "spill": [&"wasser", 6.0, false],
		"look": {"form": "regalkarton", "item": "flakon", "grid": Vector3i(3, 1, 2), "low": 0.32, "board": PackModels.KRAFT, "paper": Color(0.95, 0.97, 0.99), "accent": Color(0.55, 0.2, 0.62), "tint": Color(0.4, 0.14, 0.56), "cap": Color(0.96, 0.8, 0.2), "motif": "blasen", "brand": "Schaumbold", "note": "6 × 2 l"}},
	&"spuelmittel": {"title": "Spülmittel", "size": Vector3(0.35, 0.25, 0.19), "weight": 8.6, "bears": 35.0, "buy": 1.1, "sell": 2.6, "spill": [&"wasser", 6.0, false],
		"look": {"form": "regalkarton", "item": "flakon", "grid": Vector3i(5, 1, 3), "low": 0.36, "board": PackModels.WHITE, "paper": Color(0.96, 0.97, 0.9), "accent": Color(0.1, 0.5, 0.3), "tint": Color(0.3, 0.75, 0.25), "cap": Color(0.95, 0.95, 0.95), "motif": "tropfen", "brand": "Tellerhannes", "note": "15 × 500 ml"}},
	&"muellbeutel": {"title": "Müllbeutel", "size": Vector3(0.36, 0.2, 0.24), "weight": 7.5, "bears": 60.0, "buy": 1.3, "sell": 2.9,
		"look": {"form": "karton", "board": Color(0.26, 0.28, 0.3), "accent": Color(0.95, 0.52, 0.1), "motif": "tonne", "brand": "Tonnentoni", "note": "30 × 20 Stück"}},
	&"schwaemme": {"title": "Putzschwämme", "size": Vector3(0.4, 0.42, 0.3), "weight": 1.9, "bears": 14.0, "buy": 0.97, "level": 12,
		"look": {"form": "folie", "item": "block", "grid": Vector3i(4, 6, 2), "paper": Color(0.98, 0.84, 0.3), "accent": Color(0.5, 0.34, 0.2), "motif": "schwamm", "brand": "Wischhelga", "note": "48 × 3 Stück"}},
	&"besen": {"title": "Besen", "size": Vector3(0.8, 0.15, 0.3), "weight": 8.4, "bears": 60.0, "buy": 1.85, "level": 19, "trait": &"sperrig",
		"look": {"form": "karton", "board": PackModels.KRAFT, "accent": Color(0.62, 0.14, 0.1), "motif": "besen", "brand": "Kehrkarla", "note": "10 Stück", "layout": "stempel"}},
	&"putzeimer": {"title": "Putzeimer", "size": Vector3(0.3, 0.34, 0.3), "weight": 3.2, "bears": 20.0, "buy": 1.32, "level": 23, "case": {"high": 1},
		"look": {"form": "folie", "item": "becher", "grid": Vector3i(1, 1, 1), "paper": Color(0.16, 0.5, 0.78), "accent": Color(0.98, 0.55, 0.42), "tint": Color(0.16, 0.5, 0.78), "cap": Color(0.1, 0.38, 0.64), "motif": "eimer", "brand": "Kehrkarla", "note": "8 Stück"}},
	&"bodenreiniger": {"title": "Bodenreiniger", "size": Vector3(0.2, 0.28, 0.15), "weight": 5.2, "bears": 50.0, "buy": 1.06, "level": 14, "spill": [&"wasser", 4.0, false],
		"look": {"form": "lose", "item": "kanister", "grid": Vector3i(1, 1, 1), "paper": Color(0.96, 0.97, 0.98), "accent": Color(0.1, 0.32, 0.62), "tint": Color(0.16, 0.42, 0.74), "cap": Color(0.9, 0.9, 0.92), "motif": "blasen", "brand": "Wischhelga", "note": "5 l"}},
	&"poempel": {"title": "Pömpel", "size": Vector3(0.15, 0.42, 0.15), "weight": 0.5, "bears": 6.0, "buy": 0.8, "level": 9,
		"look": {"form": "lose", "item": "poempel", "grid": Vector3i(1, 1, 1), "paper": Color(0.95, 0.93, 0.88), "accent": Color(0.8, 0.26, 0.16), "tint": Color(0.8, 0.26, 0.16), "cap": Color(0.82, 0.62, 0.36), "motif": "tropfen", "brand": "Rohrrudi", "note": "1 Stück"}},
}
