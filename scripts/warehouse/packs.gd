class_name Packs
## Regalware in ihrer Handelsverpackung. Eine Zeile je Packung:
##   size   Breite (vorn), Höhe, Tiefe in Metern; Ursprung ist die Mitte der Unterseite, vorn ist +z
##   weight Gewicht in kg
##   bears  so viele kg dürfen oben drauf stehen
##   slip   0 bis 1: rutschige Folie, hält in Kurven schlechter (fehlt = 0)
##   buy, sell  Wert einer vollen Palette, geteilt durch die Kisten einer Obstpalette (siehe Goods.buy)
## Die Höhe geht so auf, dass eine sortenreine Palette 1,8 bis 2 m hoch wird; test_every_delivery prüft das.
## Das Aussehen steht unter derselben Kennung in PackModels.LOOKS; ohne Eintrag wird es ein schlichter Karton.

const CATALOG := {
	&"spaghetti": {"title": "Spaghetti", "group": "Nudeln und Reis", "size": Vector3(0.3, 0.16, 0.27), "weight": 10.4, "bears": 60.0, "buy": 1.3, "sell": 2.9, "case": {"turned": true}},
	&"penne": {"title": "Penne", "group": "Nudeln und Reis", "size": Vector3(0.4, 0.22, 0.3), "weight": 6.4, "bears": 40.0, "buy": 1.2, "sell": 2.7},
	&"spiralnudeln": {"title": "Spiralnudeln", "group": "Nudeln und Reis", "size": Vector3(0.4, 0.25, 0.3), "weight": 6.6, "bears": 45.0, "buy": 1.2, "sell": 2.7},
	&"reis": {"title": "Reis", "group": "Nudeln und Reis", "size": Vector3(0.26, 0.19, 0.28), "weight": 10.2, "bears": 80.0, "buy": 1.4, "sell": 3.0},
	&"mehl": {"title": "Mehl", "group": "Backen", "size": Vector3(0.4, 0.16, 0.2), "weight": 12.3, "bears": 90.0, "buy": 0.9, "sell": 2.2},
	&"zucker": {"title": "Zucker", "group": "Backen", "size": Vector3(0.35, 0.14, 0.18), "weight": 10.2, "bears": 100.0, "buy": 1.0, "sell": 2.3},
	&"salz": {"title": "Salz", "group": "Backen", "size": Vector3(0.27, 0.14, 0.2), "weight": 9.4, "bears": 90.0, "buy": 0.7, "sell": 1.8},
	&"haferflocken": {"title": "Haferflocken", "group": "Frühstück", "size": Vector3(0.4, 0.22, 0.2), "weight": 5.4, "bears": 30.0, "buy": 1.0, "sell": 2.3},
	&"muesli": {"title": "Müsli", "group": "Frühstück", "size": Vector3(0.4, 0.29, 0.2), "weight": 5.7, "bears": 25.0, "buy": 1.6, "sell": 3.5},
	&"cornflakes": {"title": "Cornflakes", "group": "Frühstück", "size": Vector3(0.6, 0.335, 0.3), "weight": 5.6, "bears": 15.0, "buy": 1.7, "sell": 3.7},
	&"marmelade": {"title": "Marmelade", "group": "Frühstück", "size": Vector3(0.32, 0.21, 0.16), "weight": 11.0, "bears": 60.0, "buy": 1.7, "sell": 3.8},
	&"nusscreme": {"title": "Nusscreme", "group": "Frühstück", "size": Vector3(0.36, 0.12, 0.27), "weight": 6.4, "bears": 50.0, "buy": 1.9, "sell": 4.1},
	&"tomaten": {"title": "Tomatenstücke", "group": "Konserven", "size": Vector3(0.3, 0.115, 0.225), "weight": 5.8, "bears": 120.0, "buy": 0.9, "sell": 2.2},
	&"mais": {"title": "Mais", "group": "Konserven", "size": Vector3(0.3, 0.22, 0.225), "weight": 9.6, "bears": 120.0, "buy": 1.3, "sell": 2.9},
	&"erbsen": {"title": "Erbsen", "group": "Konserven", "size": Vector3(0.3, 0.125, 0.2), "weight": 5.5, "bears": 110.0, "buy": 0.9, "sell": 2.2},
	&"ravioli": {"title": "Ravioli", "group": "Konserven", "size": Vector3(0.3, 0.25, 0.2), "weight": 10.9, "bears": 110.0, "buy": 1.5, "sell": 3.3},
	&"thunfisch": {"title": "Thunfisch", "group": "Konserven", "size": Vector3(0.34, 0.13, 0.255), "weight": 7.2, "bears": 100.0, "buy": 2.0, "sell": 4.3},
	&"gurkenglas": {"title": "Gewürzgurken", "group": "Gläser", "size": Vector3(0.3, 0.175, 0.2), "weight": 7.4, "bears": 60.0, "buy": 1.1, "sell": 2.6},
	&"nudelsosse": {"title": "Nudelsoße", "group": "Gläser", "size": Vector3(0.3, 0.15, 0.225), "weight": 8.3, "bears": 60.0, "buy": 1.4, "sell": 3.1},
	&"ketchup": {"title": "Ketchup", "group": "Gläser", "size": Vector3(0.3, 0.21, 0.2), "weight": 6.8, "bears": 30.0, "buy": 1.2, "sell": 2.7},
	&"oel": {"title": "Speiseöl", "group": "Öl und Essig", "size": Vector3(0.4, 0.28, 0.24), "weight": 14.3, "bears": 70.0, "buy": 2.1, "sell": 4.5},
	&"essig": {"title": "Essig", "group": "Öl und Essig", "size": Vector3(0.24, 0.28, 0.16), "weight": 5.3, "bears": 50.0, "buy": 0.7, "sell": 1.8},
	&"wasser": {"title": "Wasser", "group": "Getränke", "size": Vector3(0.27, 0.335, 0.18), "weight": 9.2, "bears": 75.0, "buy": 0.8, "sell": 2.0},
	&"orangenlimo": {"title": "Orangenlimo", "group": "Getränke", "size": Vector3(0.27, 0.335, 0.18), "weight": 9.3, "bears": 75.0, "buy": 0.9, "sell": 2.2},
	&"cola": {"title": "Cola", "group": "Getränke", "size": Vector3(0.285, 0.34, 0.19), "weight": 9.4, "bears": 75.0, "buy": 1.0, "sell": 2.3},
	&"energydrink": {"title": "Energydrink", "group": "Getränke", "size": Vector3(0.32, 0.135, 0.213), "weight": 6.7, "bears": 90.0, "buy": 1.4, "sell": 3.2},
	&"wasserkasten": {"title": "Wasserkasten", "group": "Getränke", "size": Vector3(0.36, 0.335, 0.27), "weight": 17.0, "bears": 90.0, "buy": 1.0, "sell": 2.4},
	&"orangensaft": {"title": "Orangensaft", "group": "Getränke", "size": Vector3(0.28, 0.2, 0.18), "weight": 8.5, "bears": 60.0, "buy": 1.4, "sell": 3.1},
	&"apfelsaft": {"title": "Apfelsaft", "group": "Getränke", "size": Vector3(0.28, 0.2, 0.18), "weight": 8.5, "bears": 60.0, "buy": 1.3, "sell": 2.9},
	&"milch": {"title": "H-Milch", "group": "Milch und Eier", "size": Vector3(0.285, 0.2, 0.27), "weight": 12.7, "bears": 90.0, "buy": 1.4, "sell": 3.0, "case": {"turned": true}},
	&"eier": {"title": "Eier", "group": "Milch und Eier", "size": Vector3(0.5, 0.21, 0.3), "weight": 11.3, "bears": 2.0, "buy": 2.4, "sell": 5.2},
	&"joghurt": {"title": "Joghurt", "group": "Kühlware", "size": Vector3(0.267, 0.17, 0.3), "weight": 5.3, "bears": 12.0, "buy": 1.4, "sell": 3.1},
	&"butter": {"title": "Butter", "group": "Kühlware", "size": Vector3(0.3, 0.14, 0.2), "weight": 10.4, "bears": 90.0, "buy": 2.1, "sell": 4.5},
	&"kaese": {"title": "Käse", "group": "Kühlware", "size": Vector3(0.4, 0.2, 0.3), "weight": 9.6, "bears": 110.0, "buy": 2.3, "sell": 5.0},
	&"frischmilch": {"title": "Frischmilch", "group": "Kühlware", "size": Vector3(0.4, 0.28, 0.3), "weight": 14.2, "bears": 80.0, "buy": 1.5, "sell": 3.3},
	&"tiefkuehlpizza": {"title": "Tiefkühlpizza", "group": "Kühlware", "size": Vector3(0.4, 0.12, 0.4), "weight": 4.4, "bears": 100.0, "buy": 1.8, "sell": 3.9},
	&"eis": {"title": "Eis", "group": "Kühlware", "size": Vector3(0.4, 0.24, 0.267), "weight": 6.4, "bears": 3.0, "buy": 1.8, "sell": 3.9},
	&"bierkasten": {"title": "Bierkasten", "group": "Bier, Wein und Sekt", "size": Vector3(0.4, 0.29, 0.3), "weight": 17.5, "bears": 90.0, "buy": 1.8, "sell": 3.9},
	&"bierdosen": {"title": "Dosenbier", "group": "Bier, Wein und Sekt", "size": Vector3(0.4, 0.17, 0.267), "weight": 12.9, "bears": 100.0, "buy": 1.7, "sell": 3.7},
	&"rotwein": {"title": "Rotwein", "group": "Bier, Wein und Sekt", "size": Vector3(0.24, 0.335, 0.16), "weight": 7.9, "bears": 60.0, "buy": 2.3, "sell": 5.0},
	&"weisswein": {"title": "Weißwein", "group": "Bier, Wein und Sekt", "size": Vector3(0.24, 0.335, 0.16), "weight": 7.9, "bears": 60.0, "buy": 2.2, "sell": 4.8},
	&"rosewein": {"title": "Roséwein", "group": "Bier, Wein und Sekt", "size": Vector3(0.24, 0.335, 0.16), "weight": 7.9, "bears": 60.0, "buy": 2.2, "sell": 4.8},
	&"sekt": {"title": "Sekt", "group": "Bier, Wein und Sekt", "size": Vector3(0.285, 0.335, 0.19), "weight": 9.7, "bears": 70.0, "buy": 2.5, "sell": 5.4},
	&"kaffee": {"title": "Kaffee", "group": "Kaffee und Tee", "size": Vector3(0.38, 0.15, 0.18), "weight": 6.3, "bears": 60.0, "buy": 2.6, "sell": 5.6},
	&"kaffeebohnen": {"title": "Kaffeebohnen", "group": "Kaffee und Tee", "size": Vector3(0.4, 0.335, 0.27), "weight": 8.5, "bears": 35.0, "buy": 3.0, "sell": 6.3},
	&"tee": {"title": "Kräutertee", "group": "Kaffee und Tee", "size": Vector3(0.3, 0.16, 0.2), "weight": 1.6, "bears": 20.0, "buy": 1.0, "sell": 2.4},
	&"kekse": {"title": "Butterkekse", "group": "Süßes und Salziges", "size": Vector3(0.3, 0.19, 0.2), "weight": 3.6, "bears": 20.0, "buy": 1.1, "sell": 2.6},
	&"schokolade": {"title": "Schokolade", "group": "Süßes und Salziges", "size": Vector3(0.27, 0.12, 0.18), "weight": 4.3, "bears": 35.0, "buy": 1.7, "sell": 3.8},
	&"fruchtgummi": {"title": "Fruchtgummi", "group": "Süßes und Salziges", "size": Vector3(0.4, 0.2, 0.3), "weight": 5.1, "bears": 25.0, "buy": 1.4, "sell": 3.2},
	&"chips": {"title": "Chips", "group": "Süßes und Salziges", "size": Vector3(0.6, 0.36, 0.4), "weight": 2.7, "bears": 8.0, "buy": 1.6, "sell": 3.6},
	&"salzstangen": {"title": "Salzstangen", "group": "Süßes und Salziges", "size": Vector3(0.4, 0.28, 0.2), "weight": 2.9, "bears": 12.0, "buy": 0.9, "sell": 2.2},
	&"toastbrot": {"title": "Toastbrot", "group": "Brot", "size": Vector3(0.6, 0.23, 0.4), "weight": 7.6, "bears": 40.0, "buy": 1.2, "sell": 2.8},
	&"knaeckebrot": {"title": "Knäckebrot", "group": "Brot", "size": Vector3(0.33, 0.17, 0.26), "weight": 3.4, "bears": 18.0, "buy": 1.0, "sell": 2.4},
	&"toilettenpapier": {"title": "Toilettenpapier", "group": "Papier", "size": Vector3(0.6, 0.44, 0.4), "weight": 6.6, "bears": 25.0, "slip": 0.6, "buy": 1.9, "sell": 4.2},
	&"kuechenrolle": {"title": "Küchenrolle", "group": "Papier", "size": Vector3(0.48, 0.44, 0.36), "weight": 4.7, "bears": 15.0, "slip": 0.6, "buy": 1.6, "sell": 3.6},
	&"taschentuecher": {"title": "Taschentücher", "group": "Papier", "size": Vector3(0.4, 0.28, 0.3), "weight": 4.3, "bears": 30.0, "buy": 1.2, "sell": 2.7},
	&"waschpulver": {"title": "Waschpulver", "group": "Waschen und Putzen", "size": Vector3(0.4, 0.3, 0.27), "weight": 14.6, "bears": 70.0, "buy": 2.4, "sell": 5.1},
	&"fluessigwaschmittel": {"title": "Waschmittel", "group": "Waschen und Putzen", "size": Vector3(0.4, 0.335, 0.25), "weight": 12.5, "bears": 45.0, "buy": 2.3, "sell": 5.0},
	&"spuelmittel": {"title": "Spülmittel", "group": "Waschen und Putzen", "size": Vector3(0.35, 0.25, 0.19), "weight": 8.6, "bears": 35.0, "buy": 1.1, "sell": 2.6},
	&"muellbeutel": {"title": "Müllbeutel", "group": "Waschen und Putzen", "size": Vector3(0.36, 0.2, 0.24), "weight": 7.5, "bears": 60.0, "buy": 1.3, "sell": 2.9},
	&"windeln": {"title": "Windeln", "group": "Hygiene", "size": Vector3(0.6, 0.36, 0.29), "weight": 8.2, "bears": 30.0, "slip": 0.6, "buy": 2.7, "sell": 5.8},
	&"shampoo": {"title": "Shampoo", "group": "Hygiene", "size": Vector3(0.28, 0.2, 0.16), "weight": 4.9, "bears": 25.0, "buy": 1.4, "sell": 3.2},
	&"zahnpasta": {"title": "Zahnpasta", "group": "Hygiene", "size": Vector3(0.22, 0.15, 0.19), "weight": 2.2, "bears": 30.0, "buy": 1.2, "sell": 2.8},
	&"hundefutter": {"title": "Hundefutter", "group": "Tierbedarf", "size": Vector3(0.4, 0.14, 0.6), "weight": 10.1, "bears": 50.0, "slip": 0.8, "buy": 1.9, "sell": 4.1},
	&"katzenfutter": {"title": "Katzenfutter", "group": "Tierbedarf", "size": Vector3(0.3, 0.22, 0.225), "weight": 11.2, "bears": 110.0, "buy": 1.5, "sell": 3.3},
	&"katzenstreu": {"title": "Katzenstreu", "group": "Tierbedarf", "size": Vector3(0.36, 0.15, 0.5), "weight": 10.2, "bears": 60.0, "slip": 0.8, "buy": 0.9, "sell": 2.2},
	&"akkuschrauber": {"title": "Akkuschrauber", "group": "Aktionsware", "size": Vector3(0.47, 0.335, 0.36), "weight": 9.8, "bears": 50.0, "buy": 3.4, "sell": 7.0},
	&"pfannen": {"title": "Pfannen", "group": "Aktionsware", "size": Vector3(0.53, 0.16, 0.33), "weight": 7.1, "bears": 70.0, "buy": 2.9, "sell": 6.1},
	&"gummistiefel": {"title": "Gummistiefel", "group": "Aktionsware", "size": Vector3(0.58, 0.37, 0.4), "weight": 9.4, "bears": 40.0, "buy": 2.8, "sell": 6.0},
}

## Diese greift man nur als halbes Viertel: die kleinen Steine, mit denen man Lücken füllt.
const SMALL: Array[StringName] = [&"tee", &"schokolade", &"salz", &"nusscreme", &"sekt", &"gurkenglas", &"zahnpasta", &"zucker", &"kaffee", &"erbsen", &"butter"]

## Was beim Sturz zerbrechen oder platzen kann: Inhalt (Spills.KINDS), Liter je Packung und ob es Glas ist.
const BREAKS := {
	&"marmelade": [&"saft", 3.0, true], &"gurkenglas": [&"wasser", 4.0, true], &"nudelsosse": [&"saft", 4.0, true], &"tomaten": [&"saft", 4.0, false], &"ketchup": [&"saft", 4.0, false],
	&"oel": [&"oel", 8.0, true], &"essig": [&"weisswein", 6.0, true], &"wasser": [&"wasser", 9.0, false], &"wasserkasten": [&"wasser", 9.0, false], &"orangenlimo": [&"limo", 9.0, false], &"cola": [&"limo", 9.0, false],
	&"energydrink": [&"saft", 6.0, false], &"orangensaft": [&"saft", 8.0, false], &"apfelsaft": [&"saft", 8.0, false], &"milch": [&"milch", 10.0, false], &"frischmilch": [&"milch", 9.0, false], &"joghurt": [&"milch", 3.0, false], &"eier": [&"milch", 2.0, false],
	&"bierkasten": [&"bier", 10.0, true], &"bierdosen": [&"bier", 8.0, false], &"rotwein": [&"rotwein", 4.5, true], &"weisswein": [&"weisswein", 4.5, true], &"rosewein": [&"weisswein", 4.5, true],
	&"sekt": [&"weisswein", 4.5, true], &"fluessigwaschmittel": [&"wasser", 6.0, false], &"spuelmittel": [&"wasser", 6.0, false], &"shampoo": [&"wasser", 3.0, false],
}

## Aus welcher Verpackung welche Umverpackung wird, wenn im Katalog nichts anderes steht.
const HULLS := {
	"karton": "karton", "regalkarton": "karton", "weinkarton": "karton", "tablett": "tray", "folie": "folie", "sechser": "folie",
	"kasten": "kasten", "sack": "sack",
}

static var _cases := {}
static var _layers := {}
static var _listing: Array[StringName] = []
static var _prepared := {}
static var _waiting: Array[Array] = []
static var _task := -1
## [Ware, Größe, Stufe, fertiges Netz] zur laufenden Arbeit
static var _made := []
static var _pause := 0.0


## Alle Packungen in der Reihenfolge, in der sie ins Sortiment kommen.
static func listing() -> Array[StringName]:
	if _listing.is_empty():
		for row in Balance.GOODS_LEVELS:
			_listing.append_array(row)
	return _listing


## Wie eine sortenreine Palette gestapelt ist: [längs gedreht?, nach rechts, nach hinten, Lagen].
static func layers(id: StringName) -> Array:
	var size: Vector3 = CATALOG[id].size
	var best := [false, 0, 0, 0]
	for turned: bool in [false, true]:
		var wide := int((Stack.DECK.x + 0.02) / (size.z if turned else size.x))
		var deep := int((Stack.DECK.y + 0.02) / (size.x if turned else size.z))
		if wide * deep > best[1] * best[2]:
			best = [turned, wide, deep, ceili((1.8 - Pallet.SIZE.y) / size.y - 0.001)]
	return best


static func per_pallet(id: StringName) -> int:
	var how := layers(id)
	return how[1] * how[2] * how[3]


## Ein Kasten mit Bildern statt des Modells, für die Ferne.
static func far_mesh(id: StringName) -> ArrayMesh:
	return PackModels.far_mesh(id, CATALOG[id].size)


## Der Umkarton einer Ware, an dieser einen Stelle: hull ist die Hülle (karton, tray, folie, kasten, sack), kilo sein Gewicht in
## der Hand, high höchstens so viele Lagen Packungen darin, turned legt ihn längs. Abweichungen stehen im Katalog unter „case“.
static func case_of(id: StringName) -> Dictionary:
	if not _cases.has(id):
		var result := {"hull": HULLS.get(PackModels.LOOKS.get(id, PackModels.PLAIN).form, "karton"), "high": 7, "turned": null}
		result.merge(CATALOG[id].get("case", {}), true)
		_cases[id] = result
	return _cases[id]


## Was so ein Umkarton wiegt. Schweres bleibt schwerer als Leichtes, aber einer allein kann ihn heben.
static func case_kilo(id: StringName, count: int) -> float:
	var whole: float = case_of(id).get("kilo", Balance.CASE_KILO * pow(CATALOG[id].weight * Stack.grip(id) / Balance.CASE_HEAVY, 0.6))
	return minf(whole * count / Stack.grip(id), CATALOG[id].weight * count)


## count Packungen in einem geschlossenen Umkarton. Angebrochen ist er flacher.
static func case_mesh(id: StringName, count: int, crushed := false) -> ArrayMesh:
	return PackModels.mesh(StringName(id + PackModels.CASE), Stack.block(id, count), crushed)


static func case_far(id: StringName, count: int) -> ArrayMesh:
	return PackModels.mesh(StringName(id + PackModels.CASE_FAR), Stack.block(id, count))


static func case_damaged(id: StringName, count: int, stage: PackModels.Damage) -> ArrayMesh:
	return PackModels.damaged(StringName(id + PackModels.CASE), Stack.block(id, count), stage)


## Plätze der Umkartons in einer Lage der sortenreinen Palette: längs und quer so gemischt, dass die meisten hineingehen.
static func case_layer(id: StringName) -> Array[Transform3D]:
	if not _layers.has(id):
		var size := Stack.block(id, Stack.grip(id))
		var deck := Stack.DECK + Vector2(0.02, 0.02)
		var best: Array[Rect2] = []
		for first: Vector2 in [Vector2(size.x, size.z), Vector2(size.z, size.x)]:
			var second := Vector2(first.y, first.x)
			for along in 2:
				var room := deck if along == 0 else Vector2(deck.y, deck.x)
				var a := first if along == 0 else second
				var b := Vector2(a.y, a.x)
				for columns in int(room.x / a.x) + 1:
					var some: Array[Rect2] = []
					for x in columns:
						for y in int(room.y / a.y):
							some.append(Rect2(Vector2(x, y) * a, a))
					for x in int((room.x - columns * a.x) / b.x):
						for y in int(room.y / b.y):
							some.append(Rect2(Vector2(columns * a.x + x * b.x, y * b.y), b))
					if some.size() > best.size():
						best = some
						if along == 1:
							best.assign(some.map(func(rect: Rect2) -> Rect2: return Rect2(rect.position.y, rect.position.x, rect.size.y, rect.size.x)))
		if Stack.grip(id) == 1:
			# Eine Packung ist schon der Umkarton: Danach richtet sich die Menge je Palette.
			var how := layers(id)
			var step := Vector2(size.z, size.x) if how[0] else Vector2(size.x, size.z)
			best.clear()
			for i: int in how[1] * how[2]:
				best.append(Rect2(Vector2(i % how[1], i / how[1]) * step, step))
		var around := best[0]
		for rect in best:
			around = around.merge(rect)
		var result: Array[Transform3D] = []
		for rect in best:
			var at := rect.get_center() - around.get_center()
			result.append(Transform3D(Basis(Vector3.UP, 0.0 if is_equal_approx(rect.size.x, size.x) else PI / 2), Vector3(at.x, 0, at.y)))
		_layers[id] = result
	return _layers[id]


## Wo der Umkarton i auf der sortenreinen Palette steht. Was mit Luft dazwischen höher würde als eine volle Palette sein darf,
## steht dort etwas flacher.
static func case_spot(id: StringName, i: int) -> Transform3D:
	var layer := case_layer(id)
	var flat := _flatter(id)
	return Transform3D(Basis.from_scale(Vector3(1, flat, 1)), Vector3.UP * (i / layer.size() * Stack.block(id, Stack.grip(id)).y * flat)) * layer[i % layer.size()]


static func _flatter(id: StringName) -> float:
	var layers := ceili(ceilf(float(per_pallet(id)) / Stack.grip(id)) / case_layer(id).size())
	return minf(1.0, (Balance.SUPPLY_TOP - Pallet.SIZE.y) / (layers * Stack.block(id, Stack.grip(id)).y))


## So hoch stehen count Packungen in Umkartons auf der sortenreinen Palette.
static func cases_high(id: StringName, count: int) -> float:
	var last := (count - 1) / Stack.grip(id)
	var full := Stack.block(id, Stack.grip(id)).y * _flatter(id)
	var under := last / case_layer(id).size()
	return under * full + (full if last % case_layer(id).size() > 0 else Stack.block(id, count - last * Stack.grip(id)).y * _flatter(id))


## Alle Packungen teilen sich ein Material. crushed: eingedrückt, wenn zu viel darauf steht.
static func mesh(id: StringName, crushed := false) -> ArrayMesh:
	return PackModels.mesh(id, CATALOG[id].size, crushed)


## Beschädigt nach Sturz oder Wurf: verbeult, aufgerissen oder geplatzt.
static func damaged(id: StringName, stage: PackModels.Damage) -> ArrayMesh:
	return PackModels.damaged(id, CATALOG[id].size, stage)


## Was auf einer Palette steht, kann umfallen. Eingedrückt und aufgerissen entsteht hier nebenbei,
## nicht alles auf einmal im Augenblick des Einsturzes.
static func prepare(id: StringName) -> void:
	if _prepared.has(id) or not CATALOG.has(id):
		return
	_prepared[id] = true
	for stage: PackModels.Damage in [PackModels.Damage.DENTED, PackModels.Damage.BURST]:
		_waiting.append([id, stage])


## Baut höchstens ein Modell auf einmal, im Hintergrund. Ohne Fenster gleich, dort stockt nichts.
static func prepare_next(delta: float) -> void:
	_pause -= delta
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		finish()
	if _waiting.is_empty() or _pause > 0.0 or _task >= 0:
		return
	_pause = 0.15
	var next: Array = _waiting.pop_front()
	var size := Stack.block(next[0], Stack.grip(next[0]))
	var name := StringName(next[0] + PackModels.CASE)
	if PackModels.knows(name, size, next[1]):
		return
	if DisplayServer.get_name() == "headless":
		case_damaged(next[0], Stack.grip(next[0]), next[1])
		return
	var work := PackModels.break_up(name, size, next[1])
	var made := [name, size, next[1], null]
	_made = made
	_task = WorkerThreadPool.add_task(func() -> void: made[3] = work.call())


## Holt das Modell aus dem Hintergrund ab und wartet notfalls darauf, etwa vor dem Beenden.
static func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		PackModels.keep.callv(_made)
		_made = []
