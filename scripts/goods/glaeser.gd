extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Gläser"
const GOODS := {
	&"gurkenglas": {"title": "Gewürzgurken", "size": Vector3(0.3, 0.175, 0.2), "weight": 7.4, "bears": 60.0, "buy": 1.1, "sell": 2.6, "small": true, "spill": [&"wasser", 4.0, true],
		"look": {"form": "tablett", "item": "glas", "grid": Vector3i(3, 1, 2), "low": 0.22, "board": PackModels.KRAFT, "paper": Color(0.95, 0.94, 0.84), "accent": Color(0.2, 0.42, 0.12), "tint": Color(0.24, 0.32, 0.07), "cap": Color(0.14, 0.4, 0.16), "motif": "gurke", "brand": "Gurkentrude", "note": "6 × 670 g"}},
	&"nudelsosse": {"title": "Nudelsoße", "size": Vector3(0.3, 0.15, 0.225), "weight": 8.3, "bears": 60.0, "buy": 1.4, "sell": 3.1, "spill": [&"saft", 4.0, true],
		"look": {"form": "tablett", "item": "glas", "grid": Vector3i(4, 1, 3), "low": 0.26, "board": PackModels.KRAFT, "paper": Color(0.13, 0.13, 0.13), "accent": Color(0.9, 0.28, 0.12), "tint": Color(0.6, 0.08, 0.02), "cap": Color(0.12, 0.12, 0.12), "motif": "tomate", "brand": "Kellenkuno", "note": "12 × 400 g"}},
	&"ketchup": {"title": "Ketchup", "size": Vector3(0.3, 0.21, 0.2), "weight": 6.8, "bears": 30.0, "buy": 1.2, "sell": 2.7, "spill": [&"saft", 4.0, false],
		"look": {"form": "regalkarton", "item": "flakon", "grid": Vector3i(4, 1, 3), "low": 0.4, "board": Color(0.78, 0.66, 0.48), "paper": Color(0.97, 0.94, 0.86), "accent": Color(0.78, 0.09, 0.07), "tint": Color(0.7, 0.05, 0.03), "cap": Color(0.24, 0.5, 0.22), "motif": "tomate", "brand": "Klecksi", "note": "12 × 500 ml"}},
	&"senf": {"title": "Senf", "size": Vector3(0.2, 0.12, 0.15), "weight": 4.0, "bears": 60.0, "buy": 1.1, "level": 5, "small": true, "trait": &"zerbrechlich", "spill": [&"saft", 2.0, true],
		"look": {"form": "tablett", "item": "glas", "grid": Vector3i(4, 1, 3), "low": 0.3, "board": PackModels.KRAFT, "paper": Color(0.98, 0.92, 0.6), "accent": Color(0.55, 0.2, 0.12), "tint": Color(0.82, 0.6, 0.08), "cap": Color(0.55, 0.2, 0.12), "motif": "tropfen", "brand": "Scharfe Hilde", "note": "12 × 200 ml"}},
	&"oliven": {"title": "Grüne Oliven", "size": Vector3(0.27, 0.15, 0.2), "weight": 5.8, "bears": 60.0, "buy": 1.76, "level": 18, "trait": &"zerbrechlich", "spill": [&"wasser", 3.0, true],
		"look": {"form": "tablett", "item": "glas", "grid": Vector3i(4, 1, 3), "low": 0.22, "board": PackModels.WHITE, "paper": Color(0.95, 0.94, 0.86), "accent": Color(0.34, 0.2, 0.32), "tint": Color(0.36, 0.42, 0.1), "cap": Color(0.8, 0.68, 0.3), "motif": "olive", "brand": "Ölberta", "note": "12 × 340 g"}},
	&"krautsalat": {"title": "Krautsalat", "size": Vector3(0.2, 0.22, 0.2), "weight": 5.4, "bears": 45.0, "buy": 1.06, "level": 12, "spill": [&"wasser", 2.0, false],
		"look": {"form": "lose", "item": "eimer", "grid": Vector3i(1, 1, 1), "paper": Color(0.93, 0.94, 0.88), "accent": Color(0.9, 0.66, 0.16), "tint": Color(0.93, 0.94, 0.88), "cap": Color(0.26, 0.5, 0.2), "motif": "kohl", "brand": "Krautkönig", "note": "5 kg"}},
}
