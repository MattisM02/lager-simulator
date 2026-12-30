extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Bier, Wein und Sekt"
const GOODS := {
	&"bierkasten": {"title": "Bierkasten", "size": Vector3(0.4, 0.29, 0.3), "weight": 17.5, "bears": 90.0, "buy": 1.8, "sell": 3.9, "spill": [&"bier", 10.0, true],
		"look": {"form": "kasten", "item": "flasche", "grid": Vector3i(5, 1, 4), "low": 0.6, "board": Color(0.52, 0.09, 0.08), "paper": Color(0.94, 0.9, 0.78), "accent": Color(0.97, 0.85, 0.5), "tint": Color(0.16, 0.06, 0.015), "cap": Color(0.85, 0.7, 0.3), "motif": "hopfen", "brand": "Kellerdachs", "layout": "stempel", "note": "20 × 0,5 l"}},
	&"bierdosen": {"title": "Dosenbier", "size": Vector3(0.4, 0.17, 0.267), "weight": 12.9, "bears": 100.0, "buy": 1.7, "sell": 3.7, "spill": [&"bier", 8.0, false],
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(6, 1, 4), "low": 0.24, "board": PackModels.KRAFT, "paper": Color(0.92, 0.9, 0.84), "accent": Color(0.12, 0.34, 0.2), "motif": "hopfen", "brand": "Dosendachs", "layout": "stempel", "note": "24 × 0,5 l"}},
	&"rotwein": {"title": "Rotwein", "size": Vector3(0.24, 0.335, 0.16), "weight": 7.9, "bears": 60.0, "buy": 2.3, "sell": 5.0, "spill": [&"rotwein", 4.5, true],
		"look": {"form": "weinkarton", "item": "flasche", "grid": Vector3i(3, 1, 2), "board": PackModels.WHITE, "accent": Color(0.48, 0.05, 0.13), "tint": Color(0.03, 0.05, 0.02), "cap": Color(0.45, 0.04, 0.1), "motif": "traube", "brand": "Rebentraut", "note": "6 × 0,75 l"}},
	&"weisswein": {"title": "Weißwein", "size": Vector3(0.24, 0.335, 0.16), "weight": 7.9, "bears": 60.0, "buy": 2.2, "sell": 4.8, "spill": [&"weisswein", 4.5, true],
		"look": {"form": "weinkarton", "item": "flasche", "grid": Vector3i(3, 1, 2), "board": PackModels.WHITE, "accent": Color(0.42, 0.54, 0.12), "tint": Color(0.36, 0.44, 0.14), "cap": Color(0.75, 0.62, 0.25), "motif": "traube", "brand": "Rebentraut", "note": "6 × 0,75 l"}},
	&"rosewein": {"title": "Roséwein", "size": Vector3(0.24, 0.335, 0.16), "weight": 7.9, "bears": 60.0, "buy": 2.2, "sell": 4.8, "spill": [&"weisswein", 4.5, true],
		"look": {"form": "weinkarton", "item": "flasche", "grid": Vector3i(3, 1, 2), "board": PackModels.WHITE, "accent": Color(0.88, 0.42, 0.46), "tint": Color(0.85, 0.42, 0.36), "cap": Color(0.9, 0.6, 0.6), "motif": "traube", "brand": "Rebentraut", "note": "6 × 0,75 l"}},
	&"sekt": {"title": "Sekt", "size": Vector3(0.285, 0.335, 0.19), "weight": 9.7, "bears": 70.0, "buy": 2.5, "sell": 5.4, "small": true, "spill": [&"weisswein", 4.5, true],
		"look": {"form": "karton", "board": Color(0.07, 0.13, 0.1), "accent": Color(0.86, 0.7, 0.34), "motif": "blasen", "brand": "Perlinde", "note": "6 × 0,75 l"}},
	&"partyfass": {"title": "Partyfass", "size": Vector3(0.4, 0.27, 0.2), "weight": 11.6, "bears": 100.0, "buy": 2.29, "level": 15, "spill": [&"bier", 8.0, false],
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(2, 1, 1), "low": 0.12, "board": PackModels.KRAFT, "paper": Color(0.14, 0.34, 0.2), "accent": Color(0.93, 0.52, 0.14), "motif": "fass", "brand": "Fassdachs", "layout": "stempel", "note": "2 × 5 l"}},
	&"kraeuterlikoer": {"title": "Kräuterlikör", "size": Vector3(0.2, 0.21, 0.15), "weight": 4.8, "bears": 60.0, "buy": 2.02, "level": 22, "small": true, "trait": &"zerbrechlich", "spill": [&"rotwein", 3.0, true],
		"look": {"form": "karton", "board": Color(0.1, 0.2, 0.12), "accent": Color(0.42, 0.2, 0.42), "motif": "keimling", "brand": "Moosmuhme", "note": "6 × 0,5 l", "layout": "rahmen"}},
	&"bierfass": {"title": "Bierfass", "size": Vector3(0.4, 0.36, 0.3), "weight": 26.0, "bears": 160.0, "buy": 1.5, "level": 18, "trait": &"schwer", "spill": [&"bier", 10.0, false],
		"look": {"form": "lose", "item": "fass", "grid": Vector3i(1, 1, 1), "paper": Color(0.12, 0.32, 0.2), "accent": Color(0.72, 0.84, 0.9), "tint": Color(0.72, 0.74, 0.76), "cap": Color(0.5, 0.5, 0.5), "motif": "hopfen", "brand": "Fassdachs", "layout": "stempel", "note": "20 l"}},
}
