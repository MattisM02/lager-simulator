extends Object
## Waren dieser Abteilung. Was die Einträge heißen, steht in Packs.

const TITLE := "Tierbedarf"
const GOODS := {
	&"hundefutter": {"title": "Hundefutter", "size": Vector3(0.4, 0.14, 0.6), "weight": 10.1, "bears": 50.0, "slip": 0.8, "buy": 1.9, "sell": 4.1,
		"look": {"form": "sack", "paper": Color(0.78, 0.4, 0.12), "accent": Color(0.98, 0.92, 0.78), "motif": "pfote", "brand": "Wedelwolf", "note": "10 kg"}},
	&"katzenfutter": {"title": "Katzenfutter", "size": Vector3(0.3, 0.22, 0.225), "weight": 11.2, "bears": 110.0, "buy": 1.5, "sell": 3.3,
		"look": {"form": "tablett", "item": "dose", "grid": Vector3i(4, 2, 3), "low": 0.2, "board": PackModels.KRAFT, "paper": Color(0.9, 0.54, 0.44), "accent": Color(0.98, 0.84, 0.5), "motif": "pfote", "brand": "Schnurrbertha", "note": "24 × 400 g"}},
	&"katzenstreu": {"title": "Katzenstreu", "size": Vector3(0.36, 0.15, 0.5), "weight": 10.2, "bears": 60.0, "slip": 0.8, "buy": 0.9, "sell": 2.2,
		"look": {"form": "sack", "paper": Color(0.88, 0.9, 0.92), "accent": Color(0.14, 0.52, 0.4), "motif": "pfote", "brand": "Schnurrbertha", "note": "10 l"}},
	&"vogelfutter": {"title": "Vogelfutter", "size": Vector3(0.4, 0.12, 0.3), "weight": 6.0, "bears": 50.0, "buy": 1.2, "level": 9, "slip": 0.7,
		"look": {"form": "sack", "paper": Color(0.36, 0.62, 0.34), "accent": Color(0.3, 0.2, 0.42), "motif": "vogel", "brand": "Piepmatz", "note": "5 kg"}},
	&"heu": {"title": "Kaninchenheu", "size": Vector3(0.4, 0.34, 0.3), "weight": 4.0, "bears": 30.0, "buy": 0.88, "level": 21, "slip": 0.3, "case": {"high": 1},
		"look": {"form": "sack", "paper": Color(0.74, 0.74, 0.36), "accent": Color(0.36, 0.24, 0.1), "motif": "hase", "brand": "Hoppelheinz", "note": "4 kg"}},
	&"meisenknoedel": {"title": "Meisenknödel", "size": Vector3(0.2, 0.21, 0.2), "weight": 2.6, "bears": 30.0, "buy": 1.06, "level": 13,
		"look": {"form": "lose", "item": "eimer", "grid": Vector3i(1, 1, 1), "paper": Color(0.96, 0.86, 0.5), "accent": Color(0.26, 0.4, 0.16), "tint": Color(0.3, 0.5, 0.24), "cap": Color(0.2, 0.36, 0.16), "motif": "vogel", "brand": "Piepmatz", "note": "30 Stück"}},
	&"kratzbaeume": {"title": "Kratzbäume", "size": Vector3(0.3, 0.46, 0.3), "weight": 3.0, "bears": 14.0, "buy": 1.5, "level": 15, "trait": &"sperrig",
		"look": {"form": "lose", "inside": Color(0.7, 0.55, 0.36), "item": "kratzbaum", "grid": Vector3i(1, 1, 1), "paper": Color(0.92, 0.9, 0.86), "accent": Color(0.86, 0.36, 0.26), "tint": Color(0.5, 0.62, 0.66), "cap": Color(0.82, 0.7, 0.48), "motif": "pfote", "brand": "Schnurrbertha", "note": "1 Stück"}},
	&"kauknochen": {"title": "Kauknochen", "size": Vector3(0.4, 0.1, 0.15), "weight": 0.8, "bears": 10.0, "buy": 1.0, "level": 9,
		"look": {"form": "lose", "item": "knochen", "grid": Vector3i(1, 1, 1), "paper": Color(0.96, 0.93, 0.86), "accent": Color(0.2, 0.5, 0.72), "tint": Color(0.9, 0.8, 0.6), "cap": Color(0.96, 0.93, 0.86), "motif": "knochen", "brand": "Knabberknut", "note": "1 Stück"}},
}
