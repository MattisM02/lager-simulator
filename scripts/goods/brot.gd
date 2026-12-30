extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Brot"
const GOODS := {
	&"toastbrot": {"title": "Toastbrot", "size": Vector3(0.6, 0.23, 0.4), "weight": 7.6, "bears": 40.0, "buy": 1.2, "sell": 2.8,
		"look": {"form": "kasten", "item": "beutel", "grid": Vector3i(5, 1, 2), "low": 0.62, "board": Color(0.12, 0.38, 0.3), "paper": Color(0.84, 0.91, 0.95), "accent": Color(0.62, 0.24, 0.08), "motif": "brot", "brand": "Krustian", "note": "10 × 750 g"}},
	&"knaeckebrot": {"title": "Knäckebrot", "size": Vector3(0.33, 0.17, 0.26), "weight": 3.4, "bears": 18.0, "buy": 1.0, "sell": 2.4,
		"look": {"form": "karton", "board": Color(0.78, 0.64, 0.44), "accent": Color(0.14, 0.3, 0.5), "motif": "aehre", "brand": "Krustian", "note": "12 × 250 g"}},
	&"zwieback": {"title": "Zwieback", "size": Vector3(0.4, 0.21, 0.2), "weight": 2.6, "bears": 12.0, "buy": 0.97, "level": 18, "trait": &"empfindlich",
		"look": {"form": "folie", "item": "block", "grid": Vector3i(4, 1, 2), "paper": Color(0.55, 0.72, 0.48), "accent": Color(0.5, 0.2, 0.48), "motif": "brot", "brand": "Krümelkasimir", "note": "8 × 225 g"}},
	&"baguettes": {"title": "Baguettes", "size": Vector3(0.2, 0.42, 0.15), "weight": 0.9, "bears": 6.0, "buy": 1.0, "level": 6,
		"look": {"form": "lose", "inside": Color(0.96, 0.88, 0.68), "item": "baguette", "grid": Vector3i(1, 1, 1), "paper": Color(0.95, 0.9, 0.8), "accent": Color(0.2, 0.42, 0.4), "tint": Color(0.95, 0.9, 0.8), "cap": Color(0.82, 0.55, 0.26), "motif": "aehre", "brand": "Krustian", "note": "5 Stück"}},
	&"gugelhupf": {"title": "Gugelhupf", "size": Vector3(0.2, 0.12, 0.2), "weight": 0.9, "bears": 4.0, "buy": 1.1, "level": 10, "trait": &"empfindlich",
		"look": {"form": "lose", "item": "gugelhupf", "grid": Vector3i(1, 1, 1), "paper": Color(0.97, 0.94, 0.9), "accent": Color(0.86, 0.46, 0.56), "tint": Color(0.7, 0.42, 0.18), "cap": Color(0.98, 0.95, 0.9), "motif": "gugelhupf", "brand": "Napfnapoleon", "note": "800 g"}},
}
