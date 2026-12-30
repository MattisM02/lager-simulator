extends Object
## Obst und Gemüse in offenen Kisten, zusätzlich zum Grundsortiment (Goods.CATALOG). Es wird mit der Stufe freigeschaltet.
## color, ripe: Farben, zwischen denen jede Frucht liegt. mark: Streifen auf der Kiste.
## grid: Früchte je Kiste quer und längs, radius (m). long: so viel länger als dick, liegt dann längs in der Kiste, mit wild kreuz und quer. hand: Finger je Hand, statt einzelner Früchte.
## shape: Abweichung von der Kugel, siehe Goods._shaped(). skin: Werte für fruit.gdshader.
## stalk: Stiel, vergrößert um x (dick) und y (lang); stalk_color.

const TITLE := "Obst und Gemüse"
const LEAF := Color(0.12, 0.26, 0.05)
const GOODS := {
	&"strauchtomaten": {"name": "Tomaten", "color": Color(0.72, 0.035, 0.015), "ripe": Color(0.8, 0.13, 0.02), "mark": Color(0.95, 0.2, 0.08), "buy": 1.3, "sell": 3.0, "store": &"boden", "level": 5,
		"grid": Vector2i(5, 7), "radius": 0.037, "shape": {"tall": 0.84, "dip": 0.16, "lobes": 5, "lobe": 0.025}, "skin": {"shine": 0.24}, "stalk": Vector2(3.2, 0.5), "stalk_color": LEAF},
	&"paprika": {"name": "Paprika", "color": Color(0.7, 0.02, 0.01), "ripe": Color(0.78, 0.1, 0.01), "mark": Color(0.7, 0.05, 0.3), "buy": 1.5, "sell": 3.4, "store": &"boden", "level": 7,
		"grid": Vector2i(4, 5), "radius": 0.045, "shape": {"tall": 1.1, "dip": 0.42, "lobes": 4, "lobe": 0.1, "taper": 0.16}, "skin": {"shine": 0.2}, "stalk": Vector2(3.4, 1.7), "stalk_color": LEAF},
	&"bananen": {"name": "Bananen", "color": Color(0.9, 0.62, 0.05), "ripe": Color(0.7, 0.68, 0.12), "mark": Color(1.0, 0.78, 0.3), "buy": 1.2, "sell": 2.8, "store": &"boden", "level": 9,
		"grid": Vector2i(2, 3), "hand": 4, "radius": 0.022, "long": 4.3, "shape": {"bend": 1.7, "lobes": 5, "lobe": 0.05, "tail": 0.35}, "stalk_color": Color(0.35, 0.3, 0.06)},
	&"kartoffeln": {"name": "Kartoffeln", "color": Color(0.5, 0.33, 0.14), "ripe": Color(0.6, 0.43, 0.2), "mark": Color(0.55, 0.36, 0.16), "buy": 0.8, "sell": 1.9, "store": &"boden", "level": 11,
		"grid": Vector2i(5, 5), "radius": 0.038, "long": 1.3, "wild": true, "shape": {"lump": 0.16}, "skin": {"pores": 1.0, "shine": 0.85}},
	&"auberginen": {"name": "Auberginen", "color": Color(0.1, 0.012, 0.11), "ripe": Color(0.19, 0.025, 0.17), "mark": Color(0.52, 0.24, 0.78), "buy": 1.5, "sell": 3.4, "store": &"boden", "level": 13,
		"grid": Vector2i(5, 2), "radius": 0.034, "long": 3.4, "shape": {"neck": 0.42}, "skin": {"shine": 0.2}, "stalk": Vector2(8.0, 1.4), "stalk_color": LEAF},
	&"moehren": {"name": "Möhren", "color": Color(0.85, 0.27, 0.02), "ripe": Color(0.9, 0.36, 0.05), "mark": Color(1.0, 0.42, 0.0), "buy": 0.8, "sell": 1.9, "store": &"boden", "level": 15,
		"grid": Vector2i(8, 2), "radius": 0.02, "long": 5.6, "shape": {"taper": 0.62, "lump": 0.03}, "skin": {"shine": 0.65}, "stalk": Vector2(4.0, 0.7), "stalk_color": LEAF},
	&"melonen": {"name": "Melonen", "color": Color(0.3, 0.5, 0.13), "ripe": Color(0.03, 0.1, 0.02), "mark": Color(0.2, 0.75, 0.4), "buy": 1.4, "sell": 3.3, "store": &"boden", "level": 17,
		"grid": Vector2i(2, 3), "radius": 0.082, "shape": {}, "skin": {"stripes": 8.0, "shine": 0.4}, "stalk": Vector2(2.5, 0.8), "stalk_color": LEAF},
	&"birnen": {"name": "Birnen", "color": Color(0.5, 0.52, 0.08), "ripe": Color(0.66, 0.5, 0.1), "mark": Color(0.65, 0.8, 0.2), "buy": 1.2, "sell": 2.9, "store": &"boden", "level": 20,
		"grid": Vector2i(4, 4), "radius": 0.042, "long": 1.35, "shape": {"neck": 0.5}, "skin": {"pores": 0.6}, "stalk": Vector2(1.2, 1.2), "stalk_color": Color(0.2, 0.13, 0.05)},
	&"rotkohl": {"name": "Rotkohl", "color": Color(0.3, 0.05, 0.2), "ripe": Color(0.46, 0.13, 0.34), "mark": Color(0.78, 0.26, 0.66), "buy": 1.0, "sell": 2.4, "store": &"boden", "level": 23,
		"grid": Vector2i(2, 3), "radius": 0.08, "shape": {"tall": 0.94, "lobes": 7, "lobe": 0.045, "swirl": 0.35}, "skin": {"shine": 0.55, "veins": 5.0}},
}
