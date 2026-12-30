class_name Packs
## Regalware in ihrer Handelsverpackung. Jede Abteilung hat eine Datei unter scripts/goods/, jede Ware dort einen Eintrag:
##   title  Name, eindeutig; die Übersetzung steht in translations/en/waren.po
##   size   Breite (vorn), Höhe, Tiefe in Metern; Ursprung ist die Mitte der Unterseite, vorn ist +z
##   weight Gewicht in kg
##   bears  so viele kg dürfen oben drauf stehen
##   slip   0 bis 1: rutschige Folie, hält in Kurven schlechter (fehlt = 0)
##   buy    Wert einer vollen Palette, geteilt durch die Kisten einer Obstpalette (siehe Goods.buy)
##   sell   Verkaufspreis; fehlt er, folgt er aus buy (Balance.PACK_SELL)
##   level  ab dieser Lagerstufe im Sortiment. Fehlt sie, steht die Ware in Balance.GOODS_LEVELS oder COOL_GOODS.
##   cool   Kühlware ab dieser Ausbaustufe der Kühle, statt level
##   trait  warum sie schwerer zu packen ist, siehe Balance.GOOD_TRAITS
##   small  nur als halbes Viertel zu greifen: die kleinen Steine, mit denen man Lücken füllt
##   spill  was beim Sturz ausläuft: Inhalt (Spills.KINDS), Liter je Packung und ob es Glas ist
##   case   Umkarton, wenn er von der Regel abweicht, siehe case_of()
##   look   Aussehen, siehe PackModels
## Die Höhe geht so auf, dass eine sortenreine Palette 1,8 bis 2 m hoch wird. tests/wares_test.gd prüft jeden Eintrag.
## Nach neuen Waren: tools/pack_prints.gd malt die fehlenden Bilder nach assets/goods/, geladen werden sie erst bei Bedarf.
## Regeln für jede neue Ware:
##   - Marke frei erfunden. Farbe, Form und Name dürfen zusammen an keine echte Marke erinnern, auch nicht im Scherz:
##     kein goldener Hase mit rotem Band, keine violette Schokolade, keine Spaghetti in Blau, kein schwarz-grüner Energydrink,
##     kein Toilettenpapier mit Schaf. Auch die Farbe des Umkartons (board) zählt. Fällt einem zu einer Packung sofort
##     eine echte ein, bekommt sie eine andere Farbe und eine andere Haltung.
##   - look.accent ist die Farbe auf Auftragskarte und Wegweiser. In einer Abteilung muss sie sich klar unterscheiden (wares_test).
##   - Die Kennung bleibt für immer, sie steht in Spielständen. Umbenannt werden nur title und brand.
##   - Eine Welle darf den Gewinn je Auftrag um höchstens einen Prozentpunkt heben (tools/goods_worth.gd).

const FOLDER := "res://scripts/goods/%s.gd"
## Die Abteilungen in der Reihenfolge, in der ihre Ware überall steht.
const DEPARTMENTS: Array[StringName] = [&"nudeln", &"backen", &"fruehstueck", &"konserven", &"glaeser", &"oel_essig", &"getraenke", &"milch_eier", &"kuehlware",
	&"bier_wein", &"kaffee_tee", &"suesses_salziges", &"brot", &"papier", &"putzen", &"hygiene", &"tierbedarf", &"aktion"]

## Ware -> Eintrag, dazu „department“.
static var CATALOG := _gather()

## Aus welcher Verpackung welche Umverpackung wird, wenn im Katalog nichts anderes steht.
const HULLS := {
	"karton": "karton", "regalkarton": "karton", "weinkarton": "karton", "tablett": "tray", "folie": "folie", "sechser": "folie",
	"kasten": "kasten", "sack": "sack", "lose": "lose",
}

static var _cases := {}
static var _layers := {}
static var _listing: Array[StringName] = []
static var _levels: Array[Array] = []
static var _prepared := {}
static var _waiting: Array[Array] = []
static var _task := -1
## [Ware, Größe, Stufe, fertiges Netz] zur laufenden Arbeit
static var _made := []
static var _pause := 0.0
## Waren, deren Umkarton noch vorab entsteht.
static var _ahead: Array[StringName] = []


static func _gather() -> Dictionary:
	var result := {}
	for department in DEPARTMENTS:
		var goods: Dictionary = (load(FOLDER % department) as GDScript).get_script_constant_map().GOODS
		for id: StringName in goods:
			var pack: Dictionary = goods[id].duplicate()
			pack.department = department
			if not pack.has("sell"):
				pack.sell = snappedf(pack.buy * Balance.PACK_SELL.x + Balance.PACK_SELL.y, 0.1)
			result[id] = pack
	return result


## Name der Abteilung auf Deutsch, zugleich der Schlüssel zum Übersetzen.
static func title_of(department: StringName) -> String:
	return (load(FOLDER % department) as GDScript).get_script_constant_map().TITLE


static func department_title(department: StringName) -> String:
	return Words.of(title_of(department))


## Alle Packungen in der Reihenfolge, in der sie ins Sortiment kommen, ohne Kühlware.
static func listing() -> Array[StringName]:
	if _listing.is_empty():
		for row in levels():
			_listing.append_array(row)
	return _listing


## Je Lagerstufe, was neu dazukommt: das Grundsortiment aus Balance.GOODS_LEVELS, danach alles mit eigener Stufe.
static func levels() -> Array[Array]:
	if _levels.is_empty():
		_levels = Balance.GOODS_LEVELS.duplicate(true)
		for id: StringName in CATALOG:
			var level: int = CATALOG[id].get("level", 0)
			while _levels.size() < level:
				_levels.append([])
			if level > 0:
				_levels[level - 1].append(id)
	return _levels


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


## Der Umkarton einer Ware, an dieser einen Stelle: hull ist die Hülle (karton, tray, folie, kasten, sack), kilo sein Gewicht in
## der Hand, high höchstens so viele Lagen Packungen darin, turned legt ihn längs. Abweichungen stehen im Katalog unter „case“.
static func case_of(id: StringName) -> Dictionary:
	if not _cases.has(id):
		var result := {"hull": HULLS.get(PackModels.look_of(id).form, "karton"), "high": 7, "turned": null}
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
## count: Packungen im Umkarton, 0 = voll.
static func prepare(id: StringName, count := 0) -> void:
	if not CATALOG.has(id):
		return
	var many := count if count else Stack.grip(id)
	if _prepared.has([id, many]):
		return
	_prepared[[id, many]] = true
	for stage: PackModels.Damage in [PackModels.Damage.DENTED, PackModels.Damage.BURST]:
		_waiting.append([id, stage, many])


## Umkartons, die bald gebraucht werden: Bilder kommen im Hintergrund, das Netz entsteht eines je Bild.
static func fetch(goods: Array[StringName]) -> void:
	_ahead.append_array(goods.filter(func(good: StringName) -> bool: return CATALOG.has(good) and good not in _ahead))


static func _fetch_next() -> void:
	if _ahead.is_empty():
		return
	for good: StringName in _ahead.slice(0, 4):
		PackModels.ask(good)
	if PackModels.is_here(_ahead[0]):
		var good: StringName = _ahead.pop_front()
		case_mesh(good, Stack.grip(good))


## Baut höchstens ein Modell auf einmal, im Hintergrund. Ohne Fenster gleich, dort stockt nichts.
static func prepare_next(delta: float) -> void:
	_fetch_next()
	_pause -= delta
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		finish()
	if _waiting.is_empty() or _pause > 0.0 or _task >= 0:
		return
	_pause = 0.15
	var next: Array = _waiting.pop_front()
	var size := Stack.block(next[0], next[2])
	var name := StringName(next[0] + PackModels.CASE)
	if PackModels.knows(name, size, next[1]):
		return
	if DisplayServer.get_name() == "headless":
		case_damaged(next[0], next[2], next[1])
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
