extends TestCase
## Jede Ware aus scripts/goods/ ist vollständig, lässt sich packen, kostet Übliches, ist übersetzt und hat ihr Bild.

const NEEDED: Array[String] = ["title", "size", "weight", "bears", "buy", "look"]
const MORE: Array[String] = ["sell", "slip", "level", "cool", "trait", "small", "spill", "case", "department"]
const FORMS := {"karton": [], "regalkarton": ["item", "grid", "low", "board", "paper"], "tablett": ["item", "grid", "low", "board", "paper"], "folie": ["item", "grid", "paper"],
	"sechser": ["item", "grid", "paper", "tint"], "weinkarton": ["item", "grid", "board", "tint", "cap"], "kasten": ["item", "grid", "low", "board", "paper"], "sack": ["paper"], "lose": ["item", "grid", "paper", "tint", "cap"]}
const ITEMS: Array[String] = ["dose", "glas", "flasche", "rolle", "block", "beutel", "flakon", "eier", "becher", "kanister", "eimer", "fass", "kanne", "kaktus",
	"zwerg", "styropor", "kiste", "giesskanne", "laib", "torte", "kuerbis", "strauss", "haus", "topf", "hase", "ballon", "baguette", "kratzbaum", "badeente", "rollen", "poempel", "tanne", "teekanne",
	"reifen", "kissen", "platten", "teppich", "holz", "globus", "gugelhupf", "knochen", "waffel"]
## So viele Waren dürfen in Maß, Bauform und Inhalt gleich sein. Mehr wären nur Umfärbungen.
const ALIKE := 3
## So viel darf ein eigener Verkaufspreis von der Formel abweichen.
const PRICE_SLACK := 0.15


func test_wares_are_complete() -> void:
	for good: StringName in Packs.CATALOG:
		var pack: Dictionary = Packs.CATALOG[good]
		for key in NEEDED:
			check(pack.has(key), "%s hat kein %s" % [good, key])
		for key: String in pack:
			check(key in NEEDED or key in MORE, "%s: „%s“ kennt niemand" % [good, key])
		var look: Dictionary = pack.look
		check(FORMS.has(look.form), "%s: Bauform %s gibt es nicht" % [good, look.form])
		for key: String in FORMS.get(look.form, []) + ["accent", "motif", "brand", "note"]:
			check(look.has(key) and str(look[key]) != "", "%s: im Aussehen fehlt %s" % [good, key])
		check(look.get("item", "dose") in ITEMS, "%s: %s gibt es nicht" % [good, look.get("item")])
		check(pack.get("trait", &"schwer") in Balance.GOOD_TRAITS, "%s: Eigenschaft %s gibt es nicht" % [good, pack.get("trait")])
		if pack.has("spill"):
			check(Spills.KINDS.has(pack.spill[0]) and pack.spill[1] > 0.0, "%s läuft falsch aus: %s" % [good, pack.spill])


## Genau ein Weg ins Sortiment, und Schweres erst später.
func test_wares_have_one_place_in_the_listing() -> void:
	var fixed := {}
	for row: Array in Balance.GOODS_LEVELS + Balance.COOL_GOODS:
		for good: StringName in row:
			fixed[good] = true
	for good: StringName in Packs.CATALOG:
		var pack: Dictionary = Packs.CATALOG[good]
		check(int(fixed.has(good)) + int(pack.has("level")) + int(pack.has("cool")) == 1, "%s hat keine oder mehrere Stufen" % good)
		check(pack.get("cool", 1) in range(1, Balance.ZONES[&"kuehle"].max + 1), "%s: So weit wächst die Kühle nicht" % good)
		if pack.has("level") and Goods.trait_of(good):
			check(pack.level > 3, "%s ist schwierig und kommt schon auf Stufe %d" % [good, pack.level])
		match Goods.trait_of(good):
			&"zerbrechlich": check(Breakage.is_glass(good), "%s zerbricht nicht" % good)
			&"schwer": check(pack.weight >= 14.0, "%s ist nicht schwer" % good)
			&"empfindlich": check(pack.bears <= 15.0, "%s ist nicht empfindlich" % good)


func test_wares_fit_pallet_and_hands() -> void:
	for good: StringName in Packs.CATALOG:
		var pack: Dictionary = Packs.CATALOG[good]
		var density: float = pack.weight / (pack.size.x * pack.size.y * pack.size.z) / 1000.0
		check(density > 0.02 and density < 1.5, "%s wiegt %.2f kg je Liter" % [good, density])
		var high := Pallet.SIZE.y + Packs.cases_high(good, Goods.per_pallet(good))
		check(high >= 1.8 and high <= 2.0, "%s: Palette %.3f m hoch" % [good, high])
		var shape := Stack.shape(good)
		var case := Stack.block(good, Stack.grip(good))
		var tile := Vector2(shape.tile) * Stack.FIELD
		# Das Grundsortiment darf Luft lassen, Neues soll seinen Platz füllen.
		check(case.x * case.z > tile.x * tile.y * (0.75 if pack.has("level") or pack.has("cool") else 0.5), "%s füllt nur %d %% seines Platzes" % [good, case.x * case.z / tile.x / tile.y * 100.0])
		check(case.y >= 0.2 and case.y <= Balance.GRIP_HEIGHT, "%s: Umkarton %.2f m hoch" % [good, case.y])
		var kilo := Packs.case_kilo(good, Stack.grip(good))
		check(kilo > 1.0 and kilo <= 30.0, "%s: Umkarton wiegt %.1f kg" % [good, kilo])


func test_wares_keep_the_price_rule() -> void:
	for good: StringName in Packs.CATALOG:
		var pack: Dictionary = Packs.CATALOG[good]
		check(pack.buy >= 0.7 and pack.buy <= 3.4, "%s kostet %.1f" % [good, pack.buy])
		var rule: float = pack.buy * Balance.PACK_SELL.x + Balance.PACK_SELL.y
		check(absf(pack.sell / rule - 1.0) < PRICE_SLACK, "%s bringt %.1f statt etwa %.1f" % [good, pack.sell, rule])


func test_wares_have_names_of_their_own_in_both_languages() -> void:
	var english := preload("res://tools/words.gd").entries()
	var seen := {}
	var seen_there := {}
	for good: StringName in Goods.all():
		var name: String = Goods.all()[good].name
		check(not seen.has(name), "„%s“ gibt es zweimal: %s und %s" % [name, good, seen.get(name)])
		seen[name] = good
		var there: String = english.get(name, "")
		check(there != "", "%s ist nicht übersetzt" % name)
		check(there == "" or not seen_there.has(there), "„%s“ heißt auf Englisch wie %s: %s" % [name, seen_there.get(there), there])
		seen_there[there] = name
	for department in Packs.DEPARTMENTS:
		check(Packs.department_title(department) != "", "%s hat keinen Namen" % department)


func test_wares_are_not_just_recoloured() -> void:
	var alike := {}
	for good: StringName in Packs.CATALOG:
		var pack: Dictionary = Packs.CATALOG[good]
		var key := [pack.size, pack.look.form, pack.look.get("item"), pack.look.get("grid")]
		alike[key] = alike.get(key, []) + [good]
	for key: Array in alike:
		check(alike[key].size() <= ALIKE, "Zu ähnlich: %s" % [alike[key]])
	var prints := {}
	for good: StringName in Packs.CATALOG:
		var look: Dictionary = Packs.CATALOG[good].look
		var key := [look.motif, look.brand, look.get("board"), look.get("paper"), look.accent]
		check(not prints.has(key), "%s sieht aus wie %s" % [good, prints.get(key)])
		prints[key] = good


func test_wares_have_their_picture() -> void:
	var keys: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/goods/keys.json"))
	for good: StringName in Packs.CATALOG:
		check(keys.get(good) == PackModels.print_key(good), "Bild von %s fehlt oder ist veraltet: tools/pack_prints.gd laufen lassen" % good)
		check(ResourceLoader.exists(PackModels.PRINT % good), "Bild von %s fehlt" % good)
	check(keys.size() == Packs.CATALOG.size(), "%d Bilder für %d Waren" % [keys.size(), Packs.CATALOG.size()])


## Bilder kommen erst in den Speicher, wenn ihre Ware gebaut wird.
func test_wares_load_on_demand() -> void:
	var before := PackModels.loaded()
	var fresh: Array = Packs.CATALOG.keys().filter(func(good: StringName) -> bool: return good not in before)
	Goods.all()
	Goods.listed()
	Stack.warm()
	check(PackModels.loaded().size() == before.size(), "Der Katalog allein lädt schon Bilder")
	if fresh:
		Packs.case_mesh(fresh[0], Stack.grip(fresh[0]))
		check(PackModels.loaded().size() == before.size() + 1, "Eine Ware lädt %d Bilder" % (PackModels.loaded().size() - before.size()))


func test_wares_can_be_searched() -> void:
	check(Goods.search("wein")[0] in [&"rotwein", &"weisswein", &"rosewein"], "Wein: %s" % [Goods.search("wein")])
	check(&"muesli" in Goods.search("mues") and &"muesli" in Goods.search("MÜS"), "Müsli findet man nicht: %s" % [Goods.search("mues")])
	check(Goods.search("mehl")[0] == &"mehl", "Mehl steht nicht vorn: %s" % [Goods.search("mehl")])
	check(&"cola" in Goods.search("prickelpeter") and &"cola" in Goods.search("getränke"), "Marke oder Abteilung findet nichts")
	check(&"mehl" in Goods.search("flour"), "Englisch findet nichts")
	check(Goods.search("xyzxyz").is_empty() and Goods.search("").size() == Goods.all().size(), "Leere Suche stimmt nicht")


## Obst liegt offen in stapelbaren Kisten: Nichts darf über den Rand ragen oder durch die Wand.
func test_wares_fruit_fits_its_crate_and_the_rules() -> void:
	var english := Words.english()
	var names := {}
	for good: StringName in Goods.FRUITS:
		var fruit: Dictionary = Goods.FRUITS[good]
		check(not Packs.CATALOG.has(good), "%s gibt es auch als Regalware" % good)
		check(not names.has(fruit.name), "Doppelter Name: %s" % fruit.name)
		names[fruit.name] = true
		check(english.has(fruit.name), "%s hat keinen englischen Namen" % good)
		check(absf(fruit.sell / fruit.buy - 2.4) < 0.15, "%s: Verkauf %.1f passt nicht zum Einkauf %.1f" % [good, fruit.sell, fruit.buy])
		var box := Goods.load_mesh(good).get_aabb()
		check(box.end.y < Goods.CRATE_SIZE.y + 0.012, "%s ragt bis %.3f über die Kiste" % [good, box.end.y])
		check(box.size.x < Goods.CRATE_SIZE.x + 0.02 and box.size.z < Goods.CRATE_SIZE.z + 0.02, "%s ragt durch die Wand: %s" % [good, box.size])
		check(Goods.load_mesh(good).surface_get_array_index_len(0) / 3 < 14000, "%s hat zu viele Dreiecke" % good)


func test_wares_fruit_comes_with_the_level() -> void:
	Goods.level = 1
	check(Goods.of(&"boden").size() == Goods.CATALOG.size(), "Auf Stufe 1 gibt es %d Sorten Obst" % Goods.of(&"boden").size())
	Goods.level = 30
	check(Goods.of(&"boden").size() == Goods.FRUITS.size(), "Am Ende fehlt Obst")
	Goods.level = 1


## Auftragskarte und Wegweiser zeigen look.accent. In einer Abteilung dürfen sich zwei Waren darin nicht gleichen.
func test_wares_of_a_department_have_their_own_color() -> void:
	for shelf in Packs.DEPARTMENTS:
		var goods: Array = Packs.CATALOG.keys().filter(func(good: StringName) -> bool: return Packs.CATALOG[good].department == shelf)
		for i in goods.size():
			for k in i:
				var apart := _oklab(PackModels.look_of(goods[i]).accent).distance_to(_oklab(PackModels.look_of(goods[k]).accent))
				check(apart > 0.05, "%s und %s haben fast dieselbe Farbe (%.3f)" % [goods[k], goods[i], apart])


## Farbraum, in dem gleicher Abstand gleich verschieden aussieht.
func _oklab(color: Color) -> Vector3:
	var c := color.srgb_to_linear()
	var l := pow(0.4122 * c.r + 0.5363 * c.g + 0.0514 * c.b, 1.0 / 3.0)
	var m := pow(0.2119 * c.r + 0.6807 * c.g + 0.1074 * c.b, 1.0 / 3.0)
	var s := pow(0.0883 * c.r + 0.2817 * c.g + 0.63 * c.b, 1.0 / 3.0)
	return Vector3(0.2105 * l + 0.7936 * m - 0.0041 * s, 1.978 * l - 2.4286 * m + 0.4506 * s, 0.0259 * l + 0.7828 * m - 0.8087 * s)
