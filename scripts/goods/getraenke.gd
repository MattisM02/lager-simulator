extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Getränke"
const GOODS := {
	&"wasser": {"title": "Wasser", "size": Vector3(0.27, 0.335, 0.18), "weight": 9.2, "bears": 75.0, "buy": 0.8, "sell": 2.0, "spill": [&"wasser", 9.0, false],
		"look": {"form": "sechser", "item": "flasche", "grid": Vector3i(3, 1, 2), "paper": Color(0.2, 0.56, 0.84), "accent": Color(0.96, 0.98, 1.0), "tint": Color(0.62, 0.8, 0.9), "cap": Color(0.1, 0.3, 0.7), "motif": "tropfen", "brand": "Gluckerich", "note": "6 × 1,5 l"}},
	&"orangenlimo": {"title": "Orangenlimo", "size": Vector3(0.27, 0.335, 0.18), "weight": 9.3, "bears": 75.0, "buy": 0.9, "sell": 2.2, "spill": [&"limo", 9.0, false],
		"look": {"form": "sechser", "item": "flasche", "grid": Vector3i(3, 1, 2), "paper": Color(0.96, 0.5, 0.06), "accent": Color(1.0, 0.95, 0.8), "tint": Color(0.95, 0.45, 0.05), "cap": Color(0.1, 0.5, 0.2), "motif": "orange", "brand": "Prickelpeter", "note": "6 × 1,5 l"}},
	&"cola": {"title": "Cola", "size": Vector3(0.285, 0.34, 0.19), "weight": 9.4, "bears": 75.0, "buy": 1.0, "sell": 2.3, "spill": [&"limo", 9.0, false],
		"look": {"form": "sechser", "item": "flasche", "grid": Vector3i(3, 1, 2), "paper": Color(0.16, 0.12, 0.3), "accent": Color(0.98, 0.76, 0.2), "tint": Color(0.05, 0.02, 0.015), "cap": Color(0.95, 0.72, 0.15), "motif": "blasen", "brand": "Prickelpeter", "note": "6 × 1,5 l"}},
	&"energydrink": {"title": "Energydrink", "size": Vector3(0.32, 0.135, 0.213), "weight": 6.7, "bears": 90.0, "buy": 1.4, "sell": 3.2, "spill": [&"saft", 6.0, false],
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(6, 1, 4), "low": 0.26, "board": Color(0.92, 0.86, 0.76), "paper": Color(0.92, 0.44, 0.34), "accent": Color(0.1, 0.34, 0.42), "motif": "blitz", "brand": "Wachmacherix", "note": "24 × 250 ml"}},
	&"wasserkasten": {"title": "Wasserkasten", "size": Vector3(0.36, 0.335, 0.27), "weight": 17.0, "bears": 90.0, "buy": 1.0, "sell": 2.4, "spill": [&"wasser", 9.0, false],
		"look": {"form": "kasten", "item": "flasche", "grid": Vector3i(4, 1, 3), "low": 0.5, "board": Color(0.08, 0.36, 0.64), "paper": Color(0.94, 0.96, 0.97), "accent": Color(0.3, 0.78, 0.85), "tint": Color(0.5, 0.72, 0.72), "cap": Color(0.85, 0.87, 0.9), "motif": "tropfen", "brand": "Gluckerich", "note": "12 × 0,7 l"}},
	&"orangensaft": {"title": "Orangensaft", "size": Vector3(0.28, 0.2, 0.18), "weight": 8.5, "bears": 60.0, "buy": 1.4, "sell": 3.1, "spill": [&"saft", 8.0, false],
		"look": {"form": "folie", "item": "block", "grid": Vector3i(4, 1, 2), "paper": Color(0.98, 0.66, 0.1), "accent": Color(0.16, 0.45, 0.16), "motif": "orange", "brand": "Saftmops", "note": "8 × 1 l"}},
	&"apfelsaft": {"title": "Apfelsaft", "size": Vector3(0.28, 0.2, 0.18), "weight": 8.5, "bears": 60.0, "buy": 1.3, "sell": 2.9, "spill": [&"saft", 8.0, false],
		"look": {"form": "folie", "item": "block", "grid": Vector3i(4, 1, 2), "paper": Color(0.62, 0.78, 0.24), "accent": Color(0.75, 0.1, 0.1), "motif": "apfel", "brand": "Saftmops", "note": "8 × 1 l"}},
	&"eistee": {"title": "Eistee Zitrone", "size": Vector3(0.4, 0.24, 0.3), "weight": 13.0, "bears": 80.0, "buy": 1.2, "level": 4, "spill": [&"limo", 9.0, false],
		"look": {"form": "folie", "item": "block", "grid": Vector3i(4, 1, 3), "paper": Color(0.74, 0.91, 0.84), "accent": Color(0.36, 0.18, 0.08), "motif": "zitrone", "brand": "Teelöwe", "note": "12 × 1 l"}},
	&"traubensaft": {"title": "Traubensaft", "size": Vector3(0.4, 0.3, 0.3), "weight": 16.4, "bears": 90.0, "buy": 1.67, "level": 12, "trait": &"schwer", "spill": [&"rotwein", 6.0, true],
		"look": {"form": "kasten", "item": "flasche", "grid": Vector3i(4, 1, 3), "low": 0.4, "board": Color(0.36, 0.16, 0.42), "paper": Color(0.94, 0.9, 0.96), "accent": Color(0.4, 0.12, 0.4), "tint": Color(0.14, 0.02, 0.1), "cap": Color(0.9, 0.86, 0.7), "motif": "traube", "brand": "Saftmops", "note": "12 × 0,7 l"}},
	&"sirup": {"title": "Himbeersirup", "size": Vector3(0.2, 0.26, 0.15), "weight": 5.0, "bears": 40.0, "buy": 1.67, "level": 20, "small": true, "spill": [&"saft", 4.0, false],
		"look": {"form": "tablett", "item": "flasche", "grid": Vector3i(3, 1, 2), "low": 0.2, "board": PackModels.WHITE, "paper": Color(0.99, 0.93, 0.94), "accent": Color(0.8, 0.1, 0.32), "tint": Color(0.62, 0.02, 0.14), "cap": Color(0.96, 0.96, 0.96), "motif": "beere", "brand": "Sprudelsusi", "note": "6 × 0,7 l"}},
	&"wasserballon": {"title": "Wasserspender", "size": Vector3(0.3, 0.46, 0.3), "weight": 19.0, "bears": 60.0, "buy": 1.5, "level": 7, "trait": &"schwer",
		"look": {"form": "lose", "item": "ballon", "grid": Vector3i(1, 1, 1), "paper": Color(0.92, 0.96, 0.97), "accent": Color(0.86, 0.5, 0.2), "tint": Color(0.5, 0.76, 0.86), "cap": Color(0.86, 0.5, 0.2), "motif": "tropfen", "brand": "Gluckerich", "note": "18 l"}},
}
