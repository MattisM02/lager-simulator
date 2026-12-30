class_name Goods
## Warenkatalog. Hier steht das Obst, das in Kisten kommt (Preise pro Kiste); die Regalware in ihren eigenen
## Verpackungen steht in Packs. Alle fragen nur all(), of(), title() und so weiter und merken den Unterschied nicht.
## "store" sagt, wo die Ware lagert, und damit auch, welche Art Auftrag sie braucht: &"boden" für Obst in
## Bodenreihen, &"regal" für Regalware. Ein Auftrag hat immer nur eine Art. Umstellen heißt: dieses Wort ändern.

const CATALOG := {
	&"aepfel": {"name": "Äpfel", "color": Color(0.5, 0.018, 0.025), "ripe": Color(0.66, 0.13, 0.04), "mark": Color(0.8, 0.0, 0.13), "buy": 1.1, "sell": 2.6, "store": &"boden"},
	&"gurken": {"name": "Gurken", "color": Color(0.1, 0.27, 0.06), "ripe": Color(0.3, 0.45, 0.12), "mark": Color(0.12, 0.6, 0.14), "buy": 0.9, "sell": 2.2, "store": &"boden"},
	&"nektarinen": {"name": "Nektarinen", "color": Color(0.95, 0.4, 0.07), "ripe": Color(0.72, 0.13, 0.05), "mark": Color(1.0, 0.5, 0.08), "buy": 1.4, "sell": 3.3, "store": &"boden"},
	&"zitronen": {"name": "Zitronen", "color": Color(0.92, 0.72, 0.06), "ripe": Color(0.8, 0.76, 0.16), "mark": Color(1.0, 0.9, 0.12), "buy": 1.2, "sell": 2.9, "store": &"boden"},
}
## Alles Obst: das Grundsortiment und was mit der Stufe dazukommt (scripts/goods/obst.gd).
static var FRUITS: Dictionary = CATALOG.merged(preload("res://scripts/goods/obst.gd").GOODS)
const CRATE_SIZE := Vector3(0.39, 0.24, 0.59)
const PLASTIC := Color(0.21, 0.215, 0.225)

static var _meshes := {}
static var _fruits := {}
static var _black: StandardMaterial3D


## Andere Lagerart als im Katalog, für Tests: Ware -> &"boden" oder &"regal".
static var moved := {}

## Statt einer Ecke: eine einzelne offene Kiste, siehe far_load_mesh().
const SINGLE := -1


## Nur Obst, für Tests, die nichts mit Verpackungen zu tun haben.
static var only_fruit := false
## Lagerstufe, mit der das Sortiment wächst; setzt das Spiel.
static var level := 1
## Regalware gibt es erst mit Gang 1; setzt das Spiel.
static var shelved := true
## Ausbaustufe der Kühle: 0 = keine Kühlware.
static var cool := 0
## Ware aus einem älteren Spielstand, die noch im Lager steht oder bestellt ist: Sie bleibt zu haben, auch vor ihrer Stufe.
static var kept: Array[StringName] = []
## Regalware, von der noch nie etwas verkauft wurde.
static var unsold: Array[StringName] = []
static var _all := {}
static var _levels := {}
## Schwierige Ware -> Eigenschaft, Kühlware -> Ausbaustufe der Kühle
static var _traits := {}
static var _cools := {}
## Das letzte Ergebnis von listed() und wofür es galt: Danach fragen Anzeigen in jedem Bild.
static var _listed: Array[StringName] = []
static var _listed_for := []
## Ware -> [Namen, alles Übrige], zum Suchen vereinfacht
static var _index := {}


## Der ganze Katalog, auch was erst später dazukommt: Ware -> {name, color, mark, buy, sell, store}.
static func all() -> Dictionary:
	if _all.is_empty():
		_all = FRUITS.duplicate()
		for good: StringName in Packs.CATALOG:
			var pack: Dictionary = Packs.CATALOG[good]
			var tint: Color = PackModels.look_of(good).accent
			# Eine volle Palette kostet so viel wie eine Obstpalette mit diesem Kistenpreis.
			var part := float(Pallet.MAX_CRATES) / per_pallet(good)
			_all[good] = {"name": pack.title, "color": tint, "mark": tint, "buy": pack.buy * part, "sell": pack.sell * part * (Balance.COOL_PAY if is_cool(good) else 1.0) * float(Balance.GOOD_TRAITS.get(trait_of(good), {"pay": 1.0}).pay), "store": pack.get("store", &"regal")}
	return _all


## Was es auf dieser Lagerstufe zu kaufen gibt und Kunden bestellen: alles Obst und ein Teil der Regalware.
static func listed() -> Array[StringName]:
	var now := [only_fruit, shelved, level, cool, kept.hash()]
	if now != _listed_for:
		_listed.assign(FRUITS.keys().filter(func(good: StringName) -> bool: return FRUITS[good].get("level", 0) <= level or good in kept))
		if not only_fruit:
			_listed.append_array(Packs.listing().filter(func(good: StringName) -> bool: return shelved and level_of(good) <= level or good in kept))
			_listed.append_array(cool_goods(cool))
		_listed_for = now
	return _listed.duplicate()


## Ab welcher Lagerstufe es diese Ware gibt.
static func level_of(good: StringName) -> int:
	if _levels.is_empty():
		var rows := Packs.levels()
		for i in rows.size():
			for each: StringName in rows[i]:
				_levels[each] = i + 1
	return _levels.get(good, Balance.ZONES[&"kuehle"].level if is_cool(good) else 1)


## Was es noch nicht zu kaufen gibt, das Nächste zuerst.
static func locked() -> Array[StringName]:
	var result: Array[StringName] = []
	if not only_fruit:
		result.assign(Packs.listing().filter(func(good: StringName) -> bool: return (not shelved or level_of(good) > level) and good not in kept))
	return result


## Warum sie schwerer zu packen ist (Balance.GOOD_TRAITS), leer bei einfacher Ware.
static func trait_of(good: StringName) -> StringName:
	if _traits.is_empty():
		var found := {}
		for id: StringName in Balance.GOOD_TRAITS:
			for each: StringName in Balance.GOOD_TRAITS[id].goods:
				found[each] = id
		for each: StringName in Packs.CATALOG:
			if Packs.CATALOG[each].has("trait"):
				found[each] = Packs.CATALOG[each].trait
		_traits = found
	return _traits.get(good, &"")


## Kühlware bis zu dieser Ausbaustufe der Kühle.
static func cool_goods(stage: int) -> Array[StringName]:
	is_cool(&"")
	var result: Array[StringName] = []
	for at in range(1, stage + 1):
		for good: StringName in _cools:
			if _cools[good] == at:
				result.append(good)
	return result


static func is_cool(good: StringName) -> bool:
	if _cools.is_empty():
		var found := {}
		for i in Balance.COOL_GOODS.size():
			for each: StringName in Balance.COOL_GOODS[i]:
				found[each] = i + 1
		for each: StringName in Packs.CATALOG:
			if Packs.CATALOG[each].has("cool"):
				found[each] = Packs.CATALOG[each].cool
		_cools = found
	return _cools.has(good)


## Regalware bis einschließlich dieser Lagerstufe.
static func packs_at(at: int) -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(Packs.listing().filter(func(good: StringName) -> bool: return level_of(good) <= at))
	return result


## So schwer ist eine Kiste oder Packung (kg).
static func kilo(good: StringName) -> float:
	return Packs.CATALOG[good].weight if is_pack(good) else Balance.LOAD_CRATE


static func is_pack(good: StringName) -> bool:
	return Packs.CATALOG.has(good)


## Wo die Ware lagert: &"boden" oder &"regal".
static func store(good: StringName) -> StringName:
	return moved.get(good, all()[good].store)


## Alle gelisteten Waren dieser Lagerart.
static func of(kind: StringName) -> Array[StringName]:
	return listed().filter(func(good: StringName) -> bool: return store(good) == kind)


static func title(good: StringName) -> String:
	return Words.of(all()[good].name)


static func buy(good: StringName) -> float:
	return all()[good].buy


static func sell(good: StringName) -> float:
	return all()[good].sell


## Waren zu einem Suchtext, das Passendste zuerst: Anfang des Namens, Anfang eines Wortes darin, irgendwo im Namen, dann Marke und
## Abteilung. Deutsch und Englisch gelten immer beide, Umlaute auch als ae oder a. Ohne Text kommen alle, bei kleinen Tippfehlern das Ähnliche.
static func search(text: String, among: Array[StringName] = []) -> Array[StringName]:
	if _index.is_empty():
		var english := Words.english()
		for good: StringName in all():
			var name: String = all()[good].name
			var more := ""
			if is_pack(good):
				var department: String = Packs.title_of(Packs.CATALOG[good].department)
				more = " ".join([Packs.CATALOG[good].look.brand, department, english.get(department, "")])
			_index[good] = [" " + _plain(name) + " " + _plain(english.get(name, "")), " " + _plain(more)]
	var wanted := _fold(text.strip_edges())
	var ranks: Array[Array] = [[], [], [], []]
	for good: StringName in among if among else all().keys():
		var names: String = _index[good][0]
		if names.begins_with(" " + wanted):
			ranks[0].append(good)
		elif names.contains(" " + wanted):
			ranks[1].append(good)
		elif names.contains(wanted):
			ranks[2].append(good)
		elif String(_index[good][1]).contains(" " + wanted):
			ranks[3].append(good)
	var result: Array[StringName] = []
	for rank in ranks:
		result.append_array(rank)
	if result.is_empty() and wanted:
		# Nichts passt: vielleicht vertippt, je nach Länge ein oder zwei Zeichen.
		for good: StringName in among if among else all().keys():
			if Array(String(_index[good][0]).split(" ", false)).any(func(word: String) -> bool: return SkillSearch._match(wanted, word) > 0.0):
				result.append(good)
	return result


## Umlaute und Eszett als Zeichennummern, sonst hielte tools/words.gd sie für Spieltext.
const _UMLAUTS := {0xe4: "ae", 0xf6: "oe", 0xfc: "ue", 0xdf: "ss"}


## Klein geschrieben, Umlaute ausgeschrieben oder ohne ihre Punkte.
static func _fold(text: String, dots := true) -> String:
	var result := text.to_lower()
	for sign: int in _UMLAUTS:
		var letters: String = _UMLAUTS[sign]
		result = result.replace(String.chr(sign), letters if dots or sign == 0xdf else letters[0])
	return result


static func _plain(text: String) -> String:
	var bare := _fold(text, false)
	return _fold(text) + ("" if bare == text.to_lower() else " " + bare)


## Farbe des Streifens auf den Kisten, auch für Auftragsliste und Wegweiser.
static func mark(good: StringName) -> Color:
	return all()[good].mark


## Kisten oder Packungen auf einer vollen sortenreinen Palette.
static func per_pallet(good: StringName) -> int:
	return Packs.per_pallet(good) if is_pack(good) else Pallet.MAX_CRATES


## So viele umfasst ein Griff.
static func grip(good: StringName) -> int:
	return Stack.grip(good) if is_pack(good) else Balance.GRIP_CRATES


## Was man auf einmal in der Hand hat: eine Obstkiste oder einen Umkarton. Gezählt werden überall die Packungen darin.
static func unit(good: StringName) -> int:
	return Stack.grip(good) if is_pack(good) else 1


## So viele Griffe sind das: volle Umkartons und ein angefangener, bei Obst einfach Kisten. So zählt jede Anzeige zum Auftrag.
static func units_in(good: StringName, packs: int) -> int:
	return ceili(float(packs) / unit(good))


## So viele der bestellten Griffe sind geschafft: alle außer denen, die für das Fehlende noch nötig sind.
static func units_done(good: StringName, have: int, wanted: int) -> int:
	return units_in(good, wanted) + units_in(good, have - wanted) if have > wanted else units_in(good, wanted) - units_in(good, wanted - have)


## „2/4“ für Auftrag und Hinweise.
static func share_text(good: StringName, have: int, wanted: int) -> String:
	return "%d/%d" % [units_done(good, have, wanted), units_in(good, wanted)]


## Eine Liste als Einheiten: [[Ware, Packungen darin]].
static func units(goods: Array[StringName]) -> Array[Array]:
	var result: Array[Array] = []
	for good in goods:
		if result and result[-1][0] == good and result[-1][1] < unit(good):
			result[-1][1] += 1
		else:
			result.append([good, 1])
	return result


static func unit_mesh(good: StringName, count: int) -> ArrayMesh:
	return Packs.case_mesh(good, count) if is_pack(good) else crate_mesh(good)


static func unit_size(good: StringName, count: int) -> Vector3:
	return Stack.block(good, count) if is_pack(good) else CRATE_SIZE


## Was eine Einheit in der Hand wiegt. Auf der Palette zählt weiter kilo() je Packung.
static func unit_kilo(good: StringName, count: int) -> float:
	return Packs.case_kilo(good, count) if is_pack(good) else Balance.LOAD_CRATE


## In Kisten einer Obstpalette umgerechnet: Damit zählen Erfahrung, Warenkunde und Bestzeit für beides gleich.
static func in_crates(good: StringName, count: int) -> float:
	return count * float(Pallet.MAX_CRATES) / per_pallet(good)


## Schwarze Klappkiste mit Ware darin; ohne Namen ist sie leer. Regalware ist ihre Verpackung.
static func crate_mesh(good: StringName) -> ArrayMesh:
	if is_pack(good):
		return Packs.mesh(good)
	if _meshes.has(good):
		return _meshes[good]
	var black := _plastic()
	var label := Geo.paper(true)
	var hole := Geo.material(Color(0.01, 0.01, 0.012), 0.9)
	var s := CRATE_SIZE
	var geo := Geo.new()
	geo.box(black, Vector3(s.x, 0.03, s.z), Vector3(0, 0.015, 0))
	for side: float in [-1.0, 1.0]:
		geo.box(black, Vector3(0.02, s.y - 0.05, s.z), Vector3(side * (s.x / 2 - 0.018), s.y / 2, 0))
		geo.box(black, Vector3(s.x, s.y - 0.05, 0.02), Vector3(0, s.y / 2, side * (s.z / 2 - 0.018)))
		# Rand und Rippen
		geo.box(black, Vector3(0.036, 0.03, s.z), Vector3(side * (s.x / 2 - 0.018), s.y - 0.015, 0))
		geo.box(black, Vector3(s.x, 0.03, 0.036), Vector3(0, s.y - 0.015, side * (s.z / 2 - 0.018)))
		for rib: float in [-0.2, 0.0, 0.2]:
			geo.box(black, Vector3(0.018, s.y - 0.04, 0.02), Vector3(side * (s.x / 2 - 0.008), s.y / 2, rib))
		# Griff, Rippen und Etikett an der Stirnseite
		geo.box(hole, Vector3(0.12, 0.03, 0.004), Vector3(0, s.y - 0.055, side * (s.z / 2 - 0.007)))
		for rib: float in [-0.17, -0.1, 0.1, 0.17]:
			geo.box(black, Vector3(0.012, s.y - 0.05, 0.014), Vector3(rib, s.y / 2, side * (s.z / 2 - 0.004)))
		geo.sheet(label, Vector2(0.12, 0.09), Vector3(0.0, 0.08, side * (s.z / 2 - 0.0065)), Vector3(0, 0 if side > 0 else 180, 0))
		# Luftschlitze: zwei Reihen an den Längsseiten, je zwei Felder neben dem Etikett
		for y: float in [0.055, 0.098]:
			for i in 8:
				var z := (i - 3.5) * 0.066
				if absf(absf(z) - 0.2) < 0.02:
					continue
				geo.sheet(hole, Vector2(0.046, 0.024), Vector3(side * (s.x / 2 - 0.0072), y, z), Vector3(0, side * 90, 0))
			for x: float in [-0.135, 0.135]:
				geo.sheet(hole, Vector2(0.046, 0.024), Vector3(x, y, side * (s.z / 2 - 0.0072)), Vector3(0, 0 if side > 0 else 180, 0))
	if good:
		_fill(geo, good)
	_meshes[good] = geo.mesh_with_lods()
	return _meshes[good]


## Nur was in der Kiste liegt, dazu ihr Farbstreifen: Die Kisten selbst stecken im Netz des Stapels.
static func load_mesh(good: StringName) -> ArrayMesh:
	var key := "inhalt_" + good
	if not _meshes.has(key):
		var geo := Geo.new()
		_fill(geo, good)
		_meshes[key] = geo.mesh_with_lods()
	return _meshes[key]


static func _fill(geo: Geo, good: StringName) -> void:
	var s := CRATE_SIZE
	var fruit := _fruit_material(good)
	var stem := Geo.material(Color(0.2, 0.13, 0.05), 0.9)
	_mark(geo, good)
	if good == &"gurken":
		for i in 7:
			var at := Vector3(-0.144 + i * 0.048, 0.18 + 0.012 * (i % 2), (i * 5 % 7 - 3) * 0.005)
			var turn := (i % 3 - 1) * 3.0
			geo.cylinder(fruit, 0.026, 0.37, at, Vector3(90, turn, 0), -1.0, 14)
			for end: float in [-1.0, 1.0]:
				geo.sphere(fruit, 0.026, at + Vector3(0, 0, end * 0.185).rotated(Vector3.UP, deg_to_rad(turn)), Vector3(1, 1, 1.7), 14)
	elif FRUITS[good].has("grid"):
		_fill_grid(geo, good)
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(good)
		# Einlage unter dem Obst, sonst scheint der helle Kistenboden durch.
		geo.sheet(Geo.material(Color(0.035, 0.025, 0.04), 0.8), Vector2(s.x - 0.05, s.z - 0.05), Vector3(0, 0.15, 0), Vector3(-90, 0, 0))
		for x in 4:
			for z in 6:
				var at := Vector3(-0.129 + x * 0.086, 0.175 + 0.012 * ((x + z) % 2), -0.215 + z * 0.086)
				at += Vector3(rng.randf_range(-0.005, 0.005), rng.randf_range(-0.005, 0.005), rng.randf_range(-0.005, 0.005))
				# Zitronen liegen auf der Seite, alle anderen stehen schief.
				var lean := Vector3(PI / 2 + rng.randf_range(-0.3, 0.3), rng.randf_range(-0.7, 0.7) + PI * rng.randi_range(0, 1), 0) \
						if good == &"zitronen" else Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
				var turned := Basis.from_euler(lean)
				var size := rng.randf_range(0.044, 0.048)
				geo.append(fruit, _fruit(good), Transform3D(turned.scaled(Vector3.ONE * size), at), turned)
				if good == &"aepfel":
					geo.append(stem, _stalk(), Transform3D(turned, at + turned.y * size * 0.78), turned)


## Früchte im Raster, siehe scripts/goods/obst.gd.
static func _fill_grid(geo: Geo, good: StringName) -> void:
	var fruit: Dictionary = FRUITS[good]
	var grid: Vector2i = fruit.grid
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(good)
	geo.sheet(Geo.material(Color(0.035, 0.025, 0.04), 0.8), Vector2(CRATE_SIZE.x - 0.05, CRATE_SIZE.z - 0.05), Vector3(0, 0.15, 0), Vector3(-90, 0, 0))
	for x in grid.x:
		for z in grid.y:
			if fruit.has("hand"):
				_hand(geo, good, _grid_spot(fruit, x, z), rng, (x + z) % 2 == 0)
				continue
			var lean := Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
			if fruit.has("long"):
				# Längs, mal so herum, mal so herum.
				lean = Vector3(PI / 2 + rng.randf_range(-0.06, 0.06), rng.randf() * TAU if fruit.has("wild") else rng.randf_range(-0.12, 0.12) + PI * ((x + z) % 2), 0)
			var turned := Basis.from_euler(lean)
			var size: float = fruit.radius * rng.randf_range(0.93, 1.0)
			var at := _grid_spot(fruit, x, z) + Vector3(rng.randf_range(-0.004, 0.004), 0, rng.randf_range(-0.004, 0.004))
			geo.append(_fruit_material(good), _fruit(good), Transform3D(turned.scaled(Vector3.ONE * size), at), turned)
			if fruit.has("stalk"):
				var thick: Vector2 = fruit.stalk
				var top := _skin(good, 0.0, 0.0).y * size
				geo.append(Geo.material(fruit.stalk_color, 0.9), _stalk(), Transform3D(turned * Basis.from_scale(Vector3(thick.x, thick.y, thick.x)), at + turned.y * (top + 0.004)), turned)


## Eine Hand Bananen: Die Finger sitzen nebeneinander am selben Strunk und biegen sich alle zur selben Seite.
static func _hand(geo: Geo, good: StringName, at: Vector3, rng: RandomNumberGenerator, swapped: bool) -> void:
	var fruit: Dictionary = FRUITS[good]
	var many: int = fruit.hand
	var whole := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.07, 0.07) + (PI if swapped else 0.0)), at + Vector3.DOWN * 0.012)
	var half: float = fruit.radius * fruit.long
	var stub := Geo.material(fruit.stalk_color, 0.9)
	# Der Bogen liegt schräg: So sieht man ihn von oben und von der Seite.
	var lying := Basis(Vector3.BACK, 0.95) * Basis(Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT)
	for i in many:
		var off := i - (many - 1) / 2.0
		var fan := Basis(Vector3.UP, off * 0.13)
		var size: float = fruit.radius * rng.randf_range(0.94, 1.0)
		var turned := whole.basis * fan * lying
		var middle := whole * (Vector3(off * 0.021, -absf(off) * 0.003, -half) + fan * Vector3(0, 0, half))
		geo.append(_fruit_material(good), _fruit(good), Transform3D(turned.scaled(Vector3.ONE * size), middle), turned)
		# Dunkle Spitze
		var tip := middle + turned * (_skin(good, 0.0, 1.0) * size)
		geo.append(stub, _stalk(), Transform3D(turned * Basis.from_scale(Vector3(1.8, 0.45, 1.8)), tip), turned)
	geo.box(stub, Vector3(many * 0.021, 0.02, 0.026), whole * Vector3(0, 0.004, -half * 0.98), whole.basis.get_euler() * 180.0 / PI)


## Mitte der Frucht im Raster. Oben bleibt sie unter dem Rand, sonst stünde die nächste Kiste darauf.
static func _grid_spot(fruit: Dictionary, x: int, z: int) -> Vector3:
	var grid: Vector2i = fruit.grid
	return Vector3((x + 0.5) / grid.x * 0.344 - 0.172, 0.234 - fruit.radius * 1.08 - 0.006 * ((x + z) % 2), (z + 0.5) / grid.y * 0.516 - 0.258)


## Eine einzelne Frucht, die herumliegt. Sie sitzt so hoch über ihrem Nullpunkt wie in der Kiste, denn der Werkstoff wird nach unten dunkler.
const FRUIT_HIGH := 0.2
static func fruit_mesh(good: StringName) -> ArrayMesh:
	var key := "einzeln_" + good
	if not _meshes.has(key):
		var geo := Geo.new()
		if good == &"gurken":
			geo.cylinder(_fruit_material(good), 0.026, 0.37, Vector3.UP * FRUIT_HIGH, Vector3(90, 0, 0), -1.0, 14)
		elif FRUITS[good].has("grid"):
			var turned := Basis.from_euler(Vector3(PI / 2, 0, 0)) if FRUITS[good].has("long") else Basis.IDENTITY
			geo.append(_fruit_material(good), _fruit(good), Transform3D(turned.scaled(Vector3.ONE * minf(FRUITS[good].radius, 0.046)), Vector3.UP * FRUIT_HIGH), turned)
		else:
			geo.append(_fruit_material(good), _fruit(good), Transform3D(Basis.from_scale(Vector3.ONE * 0.046), Vector3.UP * FRUIT_HIGH), Basis.IDENTITY)
		_meshes[key] = geo.mesh()
	return _meshes[key]


## Eine Frucht mit Radius 1, Stiel nach oben. UV: rundum und vom Stiel zur Blüte, wie bei Kugeln.
static func _fruit(good: StringName) -> Array:
	const RINGS := 11
	const AROUND := 16
	var key := "frucht_" + good
	if _meshes.has(key):
		return _meshes[key]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in RINGS + 1:
		# An der Stielmulde liegen die Ringe dichter.
		var down := pow(ring / float(RINGS), 1.25)
		for step in AROUND + 1:
			var round_at := step / float(AROUND)
			var along := _skin(good, round_at + 0.01, down) - _skin(good, round_at - 0.01, down)
			var below := _skin(good, round_at, minf(down + 0.01, 1.0)) - _skin(good, round_at, maxf(down - 0.01, 0.0))
			var out := along.cross(below)
			tool.set_uv(Vector2(round_at, down))
			tool.set_normal(out.normalized() if out.length() > 0.0001 else Vector3.UP if ring == 0 else Vector3.DOWN)
			tool.add_vertex(_skin(good, round_at, down))
	for ring in RINGS:
		for step in AROUND:
			var a := ring * (AROUND + 1) + step
			var b := a + AROUND + 1
			for index: int in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(index)
	_meshes[key] = tool.commit_to_arrays()
	return _meshes[key]


## Punkt auf der Schale: round_at einmal herum, down vom Stiel (0) bis zur Blüte (1).
static func _skin(good: StringName, round_at: float, down: float) -> Vector3:
	if FRUITS[good].has("shape"):
		return _shaped(FRUITS[good], round_at, down)
	var angle := down * PI
	var wide := sin(angle)
	var high := cos(angle)
	if good == &"aepfel":
		wide *= 1.0 + 0.07 * high
		high = high * 0.93 - 0.34 * exp(-pow(angle / 0.36, 2)) + 0.16 * exp(-pow((PI - angle) / 0.3, 2))
	elif good == &"nektarinen":
		# Die Naht läuft auf einer Seite vom Stiel zur Blüte.
		wide *= 1.0 - 0.08 * exp(-pow((fposmod(round_at + 0.5, 1.0) - 0.5) / 0.035, 2))
		high = high * 0.97 - 0.22 * exp(-pow(angle / 0.3, 2))
	else:
		wide = 0.94 * pow(wide, 1.15)
		high = high * 1.12 + 0.2 * (exp(-pow(angle / 0.3, 2)) - exp(-pow((PI - angle) / 0.34, 2)))
	return Vector3(cos(round_at * TAU) * wide, high, sin(round_at * TAU) * wide)


## Aus einer Kugel wird Obst: tall = Höhe, dip = Mulde am Stiel, lobes und lobe = Rippen (Anzahl, Tiefe), swirl = Rippen laufen schräg,
## taper = wird zur Blüte schmaler, neck = schmaler Hals am Stiel, tail = spitze Enden, bend = krumm, lump = Beulen.
static func _shaped(fruit: Dictionary, round_at: float, down: float) -> Vector3:
	var shape: Dictionary = fruit.shape
	var angle := down * PI
	var wide := sin(angle)
	var high := cos(angle)
	wide = pow(wide, 1.0 + float(shape.get("tail", 0.0)))
	wide *= 1.0 - float(shape.get("taper", 0.0)) * (1.0 - high) / 2.0
	wide *= 1.0 - float(shape.get("neck", 0.0)) * smoothstep(-0.3, 0.8, high)
	wide *= 1.0 + float(shape.get("lobe", 0.0)) * cos((round_at + float(shape.get("swirl", 0.0)) * down) * TAU * int(shape.get("lobes", 0)))
	wide *= 1.0 + float(shape.get("lump", 0.0)) * sin(round_at * TAU * 2.0 + 1.3) * sin(down * 9.0)
	high -= float(shape.get("dip", 0.0)) * exp(-pow(angle / 0.45, 2))
	high *= float(shape.get("tall", 1.0)) * float(fruit.get("long", 1.0))
	var out := Vector3(cos(round_at * TAU) * wide, high, sin(round_at * TAU) * wide)
	out.x += float(shape.get("bend", 0.0)) * (cos(angle) * cos(angle) - 0.5)
	return out


static func _stalk() -> Array:
	if not _meshes.has("stiel"):
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0022
		mesh.bottom_radius = 0.0014
		mesh.height = 0.022
		mesh.radial_segments = 5
		mesh.rings = 0
		_meshes["stiel"] = mesh.get_mesh_arrays()
	return _meshes["stiel"]


## Nur die Farbstreifen, für Kisten an diesen Stellen, deren Ware verdeckt ist. key: Bit je Kiste.
static func mark_mesh(good: StringName, key: int, places: Array[Transform3D]) -> ArrayMesh:
	var name := ["streifen", good, key]
	if not _meshes.has(name):
		var geo := Geo.new()
		for place in places:
			_mark(geo, good, place)
		_meshes[name] = geo.mesh()
	return _meshes[name]


## Der Kunststoff einer einzelnen Kiste mit dieser Abnutzung.
static func worn_plastic(tint: Color) -> StandardMaterial3D:
	var result: StandardMaterial3D = _plastic().duplicate()
	result.albedo_color = (PLASTIC.srgb_to_linear() * tint).linear_to_srgb()
	return result


## Farbstreifen rundum und darunter der Umriss der Sorte: So erkennt man die Ware auch von der Seite und hoch oben im Regal.
## crate: Lage der Kiste, out: So weit steht der Streifen zusätzlich vor.
static func _mark(geo: Geo, good: StringName, crate := Transform3D.IDENTITY, out := 0.0) -> void:
	var turned := crate.basis.get_euler() * 180.0 / PI
	var color := Geo.material(FRUITS[good].mark, 0.55)
	var s := CRATE_SIZE
	for side: float in [-1.0, 1.0]:
		geo.sheet(color, Vector2(0.33, 0.04), crate * Vector3(0, 0.148, side * (s.z / 2 + 0.0045 + out)), turned + Vector3(0, 0 if side > 0 else 180, 0))
		geo.sheet(color, Vector2(0.52, 0.04), crate * Vector3(side * (s.x / 2 + 0.003 + out), 0.148, 0), turned + Vector3(0, side * 90, 0))
		_sign(geo, color, good, crate * Transform3D(Basis(Vector3.UP, 0.0 if side > 0 else PI), Vector3(side * SIGN_ASIDE, 0.07, side * (s.z / 2 + 0.0045 + out))))
		_sign(geo, color, good, crate * Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3(side * (s.x / 2 + 0.003 + out), 0.07, 0)))


## Neben dem Etikett an der Stirnseite
const SIGN_ASIDE := 0.12
const SIGN_HIGH := 0.1
static func _sign(geo: Geo, color: Material, good: StringName, where: Transform3D) -> void:
	var flat := FruitSigns.triangles(good)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	# Von vorn gesehen laufen die Ecken rechtsherum.
	for i in range(0, flat.size(), 3):
		for k: int in [0, 2, 1]:
			points.append(Vector3(flat[i + k].x, flat[i + k].y, 0) * SIGN_HIGH / 2)
			normals.append(Vector3.BACK)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(points.size()))
	geo.append(color, arrays, where, where.basis)


## Kistenkörper für die Ferne: gleiche Maße und Farben, ein Bruchteil der Dreiecke.
static func far_crate_mesh() -> ArrayMesh:
	if not _meshes.has("fern"):
		var black := _plastic()
		var s := CRATE_SIZE
		var geo := Geo.new()
		for side: float in [-1.0, 1.0]:
			geo.box(black, Vector3(0.03, s.y, s.z), Vector3(side * (s.x / 2 - 0.015), s.y / 2, 0))
			geo.box(black, Vector3(s.x, s.y, 0.03), Vector3(0, s.y / 2, side * (s.z / 2 - 0.015)))
		_meshes["fern"] = geo.mesh_with_lods()
	return _meshes["fern"]


## Die offene Ware oben auf dem Stapel für die Ferne, ohne die Kisten: ein Netz für alle Paletten, damit
## der Renderer sie zusammenfasst. first: Ecke, in der die unterste der vier offenen Kisten steht (0 bis 3).
## Mit SINGLE ist es nur eine Kiste ohne Platz: Aus ihr setzen sich gemischte und angebrochene Lagen zusammen,
## damit nicht jede neue Mischung mitten im Spiel ein eigenes Netz braucht.
static func far_load_mesh(good: StringName, first: int) -> ArrayMesh:
	var key := ["fern", good, first]
	if not _meshes.has(key):
		var fruit := _fruit_material(good, true)
		var geo := Geo.new()
		for i in 1 if first == SINGLE else 4:
			var at := Vector3.ZERO if first == SINGLE else crate_spot(first + i)
			# Die Kisten darunter stehen je Palette etwas anders, der Streifen muss vor jeder liegen.
			_mark(geo, good, Transform3D(Basis.IDENTITY, at), 0.006)
			if good == &"gurken":
				for k in 7:
					geo.cylinder(fruit, 0.026, 0.44, at + Vector3(-0.144 + k * 0.048, 0.186, 0), Vector3(90, 0, 0), -1.0, 4)
			elif FRUITS[good].has("grid"):
				var grid: Vector2i = FRUITS[good].grid
				var r: float = FRUITS[good].radius
				for x in grid.x:
					for z in grid.y:
						if FRUITS[good].has("hand"):
							for k: int in FRUITS[good].hand:
								geo.cylinder(fruit, r * 0.9, r * 1.8 * FRUITS[good].long, at + _grid_spot(FRUITS[good], x, z) + Vector3((k - (FRUITS[good].hand - 1) / 2.0) * r * 1.5, 0, 0), Vector3(90, 0, 0), -1.0, 4)
						elif FRUITS[good].has("long"):
							geo.cylinder(fruit, r * 0.9, r * 1.8 * FRUITS[good].long, at + _grid_spot(FRUITS[good], x, z), Vector3(90, 0, 0), -1.0, 4)
						else:
							geo.sphere(fruit, r, at + _grid_spot(FRUITS[good], x, z), Vector3.ONE, 5)
			else:
				for x in 4:
					for z in 6:
						geo.sphere(fruit, 0.046, at + Vector3(-0.129 + x * 0.086, 0.181, -0.215 + z * 0.086), Vector3.ONE, 5)
		_meshes[key] = geo.mesh_with_lods()
	return _meshes[key]


## Baut beim Laden, was sonst mitten im Spiel entstünde, sobald jemand von einer vollen Palette nimmt.
static func warm_up() -> void:
	# Auch, was noch gesperrt ist: Es käme sonst mitten im Spiel dazu.
	for good: StringName in FRUITS:
		load_mesh(good)
		for first in range(SINGLE, 4):
			far_load_mesh(good, first)


## Wo die Kiste i in einem gerade gestapelten Stapel steht: vier je Lage.
static func crate_spot(i: int) -> Vector3:
	return Vector3(-0.2 if i % 2 == 0 else 0.2, i / 4 * CRATE_SIZE.y, -0.3 if i % 4 < 2 else 0.3)


## Kistenkunststoff; die Farbe der einzelnen Kiste kommt aus dem MultiMesh dazu.
static func _plastic() -> StandardMaterial3D:
	if _black == null:
		_black = StandardMaterial3D.new()
		_black.albedo_color = PLASTIC
		_black.roughness = 0.5
		_black.vertex_color_use_as_albedo = true
		Geo.like_all(_black)
	return _black


static func _fruit_material(good: StringName, stacked := false) -> ShaderMaterial:
	var key := [good, stacked]
	if _fruits.has(key):
		return _fruits[key]
	var result := ShaderMaterial.new()
	_fruits[key] = result
	result.set_shader_parameter("stacked", float(stacked))
	result.shader = load("res://assets/shaders/fruit.gdshader")
	result.set_shader_parameter("color", FRUITS[good].color)
	result.set_shader_parameter("ripe", FRUITS[good].ripe)
	result.set_shader_parameter("spots", load("res://assets/textures/floor_stains.jpg"))
	if FRUITS[good].has("grid"):
		result.set_shader_parameter("cell", Vector2(0.344, 0.516) / Vector2(FRUITS[good].grid))
		for what: String in FRUITS[good].get("skin", {}):
			result.set_shader_parameter(what, FRUITS[good].skin[what])
	elif good == &"gurken":
		result.set_shader_parameter("cell", Vector2(0.048, 2.0))
		result.set_shader_parameter("origin", Vector2(0.168, 1.0))
		result.set_shader_parameter("bumps", 1.0)
	elif good == &"aepfel":
		result.set_shader_parameter("crown", 0.85)
		result.set_shader_parameter("streaks", 1.0)
	elif good == &"nektarinen":
		result.set_shader_parameter("shine", 0.42)
		result.set_shader_parameter("blush", 1.0)
	elif good == &"zitronen":
		result.set_shader_parameter("pores", 1.0)
	return result
