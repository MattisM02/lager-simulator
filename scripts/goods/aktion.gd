extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Aktionsware"
const GOODS := {
	&"akkuschrauber": {"title": "Akkuschrauber", "size": Vector3(0.47, 0.335, 0.36), "weight": 9.8, "bears": 50.0, "buy": 3.4, "sell": 7.0,
		"look": {"form": "karton", "board": Color(0.13, 0.14, 0.15), "accent": Color(0.98, 0.72, 0.08), "motif": "schrauber", "brand": "Werkelwolf", "note": "4 Stück"}},
	&"pfannen": {"title": "Pfannen", "size": Vector3(0.53, 0.16, 0.33), "weight": 7.1, "bears": 70.0, "buy": 2.9, "sell": 6.1,
		"look": {"form": "karton", "board": PackModels.KRAFT, "accent": Color(0.13, 0.13, 0.14), "motif": "pfanne", "brand": "Brutzelbert", "note": "6 Stück"}},
	&"gummistiefel": {"title": "Gummistiefel", "size": Vector3(0.58, 0.37, 0.4), "weight": 9.4, "bears": 40.0, "buy": 2.8, "sell": 6.0,
		"look": {"form": "karton", "board": Color(0.72, 0.8, 0.3), "accent": Color(0.1, 0.3, 0.24), "motif": "stiefel", "brand": "Matschmeister", "note": "8 Paar"}},
	&"grillkohle": {"title": "Grillkohle", "size": Vector3(0.4, 0.17, 0.6), "weight": 7.5, "bears": 40.0, "buy": 1.6, "level": 16, "slip": 0.5, "trait": &"sperrig",
		"look": {"form": "sack", "paper": Color(0.16, 0.15, 0.15), "accent": Color(0.94, 0.42, 0.08), "motif": "flamme", "brand": "Glutbert", "note": "7,5 kg"}},
	&"blumenerde": {"title": "Blumenerde", "size": Vector3(0.4, 0.14, 0.6), "weight": 17.0, "bears": 120.0, "buy": 0.9, "level": 17, "slip": 0.6, "trait": &"schwer",
		"look": {"form": "sack", "paper": Color(0.2, 0.36, 0.2), "accent": Color(0.93, 0.62, 0.7), "motif": "keimling", "brand": "Wurzelwilma", "note": "40 l"}},
	&"fussbaelle": {"title": "Fußbälle", "size": Vector3(0.4, 0.24, 0.6), "weight": 3.4, "bears": 20.0, "buy": 1.9, "level": 20, "trait": &"sperrig",
		"look": {"form": "karton", "board": PackModels.KRAFT, "accent": Color(0.1, 0.36, 0.2), "motif": "ball", "brand": "Bolzbüffel", "note": "6 Stück", "layout": "stempel"}},
	&"regenschirme": {"title": "Regenschirme", "size": Vector3(0.8, 0.14, 0.15), "weight": 5.6, "bears": 45.0, "buy": 1.8, "level": 23, "trait": &"sperrig",
		"look": {"form": "karton", "board": Color(0.2, 0.32, 0.46), "accent": Color(0.95, 0.76, 0.24), "motif": "schirm", "brand": "Trockenfuß", "note": "20 Stück", "layout": "streifen"}},
	&"ledlampen": {"title": "LED-Lampen", "size": Vector3(0.2, 0.17, 0.3), "weight": 1.4, "bears": 10.0, "buy": 1.9, "level": 24, "trait": &"empfindlich",
		"look": {"form": "regalkarton", "item": "block", "grid": Vector3i(3, 1, 4), "low": 0.4, "board": Color(0.95, 0.95, 0.95), "paper": Color(0.93, 0.95, 0.97), "accent": Color(0.1, 0.5, 0.56), "motif": "birne", "brand": "Lumenius", "note": "24 Stück", "layout": "rahmen"}},
	&"campingstuehle": {"title": "Campingstühle", "size": Vector3(0.8, 0.21, 0.3), "weight": 13.6, "bears": 70.0, "buy": 2.0, "level": 25, "trait": &"sperrig",
		"look": {"form": "karton", "board": PackModels.KRAFT, "accent": Color(0.18, 0.4, 0.3), "motif": "stuhl", "brand": "Zeltmeister", "note": "4 Stück", "layout": "ecke"}},
	&"kerzen": {"title": "Kerzen", "size": Vector3(0.3, 0.11, 0.2), "weight": 5.6, "bears": 55.0, "buy": 2.0, "level": 18,
		"look": {"form": "karton", "board": Color(0.9, 0.84, 0.74), "accent": Color(0.56, 0.1, 0.16), "motif": "kerze", "brand": "Dochtdoris", "note": "24 × 4 Stück", "layout": "feld"}},
	&"kakteen": {"title": "Kakteen", "size": Vector3(0.13333, 0.18, 0.15), "weight": 0.6, "bears": 3.0, "buy": 1.7, "level": 8, "trait": &"empfindlich",
		"look": {"form": "lose", "item": "kaktus", "grid": Vector3i(1, 1, 1), "paper": Color(0.2, 0.42, 0.18), "accent": Color(0.96, 0.9, 0.8), "tint": Color(0.66, 0.32, 0.18), "cap": Color(0.9, 0.3, 0.5), "motif": "keimling", "brand": "Wurzelwilma", "note": "1 Stück"}},
	&"wandfarbe": {"title": "Wandfarbe", "size": Vector3(0.2, 0.21, 0.2), "weight": 6.6, "bears": 60.0, "buy": 1.9, "level": 10, "spill": [&"milch", 4.0, false],
		"look": {"form": "lose", "item": "eimer", "grid": Vector3i(1, 1, 1), "paper": Color(0.96, 0.96, 0.95), "accent": Color(0.88, 0.36, 0.1), "tint": Color(0.95, 0.95, 0.94), "cap": Color(0.88, 0.36, 0.1), "motif": "tropfen", "brand": "Rollo Bunt", "note": "5 l"}},
	&"gartenzwerge": {"title": "Gartenzwerge", "size": Vector3(0.2, 0.36, 0.15), "weight": 2.4, "bears": 12.0, "buy": 2.1, "level": 14, "trait": &"zerbrechlich",
		"look": {"form": "lose", "item": "zwerg", "grid": Vector3i(1, 1, 1), "paper": Color(0.14, 0.32, 0.6), "accent": Color(0.95, 0.8, 0.3), "tint": Color(0.14, 0.32, 0.6), "cap": Color(0.78, 0.08, 0.06), "motif": "blume", "brand": "Zipfelmoritz", "note": "1 Stück"}},
	&"giesskannen": {"title": "Gießkannen", "size": Vector3(0.4, 0.3, 0.2), "weight": 0.9, "bears": 8.0, "buy": 1.5, "level": 19, "trait": &"sperrig",
		"look": {"form": "lose", "item": "giesskanne", "grid": Vector3i(1, 1, 1), "paper": Color(0.2, 0.48, 0.3), "accent": Color(0.96, 0.9, 0.7), "tint": Color(0.2, 0.48, 0.3), "cap": Color(0.94, 0.76, 0.2), "motif": "tropfen", "brand": "Wurzelwilma", "note": "10 l"}},
}
