class_name Stack
extends RefCounted
## Der Stapel aus Regalware auf einer Auftragspalette: was wo steht und ob es hält. Nur Rechnung, kein Bild.
## Ein Griff (Piece) sind gleiche Packungen als fester Block. Maße im Raum der Palette, y ab der Holzfläche.
##
## Vier einfache Regeln, alle Grenzen stehen in Balance.STACK_RULES:
##   Auflage     Genug von der Unterseite steht auf etwas, sonst wackelt es oder geht gar nicht.
##   Schwerpunkt Block samt allem darauf ruht über seiner Auflage.
##   Last        Was oben steht, wiegt höchstens, was die Packung darunter trägt.
##   Rand, Höhe  Fast nichts steht über, und die fertige Palette bleibt unter 2 m.

enum {GOOD, SHAKY, BAD}

## Holzfläche der Palette.
const DECK := Vector2(0.8, 1.2)
## So viel darf sich zweierlei berühren, ohne dass es als Überschneidung gilt.
const TOUCH := 0.004
## Gedachtes Raster der Palette: zwei Felder breit, vier tief. Die Steine belegen davon so viele.
const FIELD := Vector2(0.4, 0.3)
const FIELDS := Vector2i(2, 4)
const TILES: Array[Vector2i] = [Vector2i(1, 2), Vector2i(1, 1), Vector2i(2, 1)]


class Piece:
	var good: StringName
	var count := 1
	## Mitte der Unterseite.
	var at := Vector3.ZERO
	## Um 90 Grad gedreht?
	var turned := false
	## So viele Packungen darin sind eingedrückt.
	var hurt := 0
	## 0 = steht fest, ab 0,5 wackelt es, ab 1 hält es nicht. Rechnet Stack.weigh() aus.
	var risk := 0.0
	## Woran es liegt: &"auflage", &"schwerpunkt", &"last" oder leer.
	var why := &""
	## Was darauf lastet, in kg.
	var load := 0.0
	## Grundfläche und Oberkante, nur während weigh() gültig: Dort fragt jeder Block nach allen anderen.
	var area := Rect2()
	var upper := 0.0

	func _init(what := &"", many := 1) -> void:
		good = what
		count = many

	func size() -> Vector3:
		var box := Stack.block(good, count)
		return Vector3(box.z, box.y, box.x) if turned else box

	func rect() -> Rect2:
		var box := size()
		return Rect2(at.x - box.x / 2, at.z - box.z / 2, box.x, box.z)

	func top() -> float:
		return at.y + size().y

	func weight() -> float:
		return Packs.CATALOG[good].weight * count

	func to_data() -> Array:
		return [good, count, at, turned, hurt]

	static func from_data(data: Array) -> Piece:
		var result := Piece.new(data[0], data[1])
		result.at = data[2]
		result.turned = data[3]
		result.hurt = data[4]
		return result


static var _shapes := {}
## Ware -> Außenmaß je Anzahl: Wer einen Platz sucht, fragt tausendfach danach.
static var _blocks := {}

var pieces: Array[Piece] = []


## Die ersten Paletten verzeihen mehr; das Spiel setzt es.
static var easy := false


static func rules() -> Dictionary:
	return Balance.STACK_RULES[&"leicht" if easy else Balance.STACK_MODE]


## Form eines vollen Griffs: {cells: Packungen nach rechts, oben und hinten, tile: belegte Felder, turned}.
## Es gibt drei Steine: das Viertel der Palette, das halbe Viertel und den langen Riegel. Eine Ware nimmt den,
## den sie am besten füllt, und bleibt so hoch, wie man sie noch tragen kann.
static func shape(good: StringName) -> Dictionary:
	if not _shapes.has(good):
		var pack: Dictionary = Packs.CATALOG[good]
		var size: Vector3 = pack.size
		var best := {"cells": Vector3i.ONE, "tile": Vector2i(1, 2), "turned": false}
		var most := 0.0
		for tile: Vector2i in [Vector2i(1, 1)] if good in Packs.SMALL else TILES:
			for turned: bool in [false, true]:
				var lie := Vector2(tile) * FIELD
				if turned:
					lie = Vector2(lie.y, lie.x)
				var wide := int((lie.x + TOUCH) / size.x)
				var deep := int((lie.y + TOUCH) / size.z)
				for high in range(1, 8):
					var many := wide * deep * high
					if many == 0 or high * size.y > Balance.GRIP_HEIGHT or many > Balance.GRIP_PACKS or (high - 1) * pack.weight > pack.bears:
						break
					# Dicht zählt am meisten, dann ein ordentlicher Griff.
					var worth: float = wide * deep * size.x * size.z / (lie.x * lie.y) + minf(high * size.y * lie.x * lie.y / 0.12, 1.0) * 0.45
					if worth > most + 0.0001:
						most = worth
						best = {"cells": Vector3i(wide, high, deep), "tile": tile, "turned": turned}
		_shapes[good] = best
	return _shapes[good]


static func cells(good: StringName) -> Vector3i:
	return shape(good).cells


## So viele Packungen sind ein Griff.
static func grip(good: StringName) -> int:
	var many := cells(good)
	return many.x * many.y * many.z


## Außenmaß eines Griffs, auch eines angebrochenen: Er füllt sich Lage für Lage.
static func block(good: StringName, count: int) -> Vector3:
	var known: Dictionary = _blocks.get_or_add(good, {})
	if not known.has(count):
		var many := cells(good)
		var size: Vector3 = Packs.CATALOG[good].size
		known[count] = Vector3(many.x * size.x, ceilf(float(count) / (many.x * many.z)) * size.y, many.z * size.z)
	return known[count]


## Wo die Packung i eines Griffs steht, vom Boden der Blockmitte aus.
static func cell(good: StringName, i: int) -> Vector3:
	var many := cells(good)
	var size: Vector3 = Packs.CATALOG[good].size
	var layer := many.x * many.z
	return Vector3((i % many.x - (many.x - 1) / 2.0) * size.x, i / layer * size.y, (i % layer / many.x - (many.z - 1) / 2.0) * size.z)


## Was ein Griff dieser Ware auf sich trägt, in kg.
static func bears(good: StringName) -> float:
	var many := cells(good)
	return Packs.CATALOG[good].bears * many.x * many.z * rules().bears


func is_empty() -> bool:
	return pieces.is_empty()


func height() -> float:
	var result := 0.0
	for piece in pieces:
		result = maxf(result, piece.top())
	return result


func hurt() -> int:
	return pieces.reduce(func(sum: int, piece: Piece) -> int: return sum + piece.hurt, 0)


## Die Packungen einzeln, in der Reihenfolge, in der sie daraufkamen.
func flat() -> Array[StringName]:
	var result: Array[StringName] = []
	for piece in pieces:
		for i in piece.count:
			result.append(piece.good)
	return result


## Wie hoch ein Block mit dieser Grundfläche zu stehen kommt.
func rest_height(area: Rect2, skip: Piece = null) -> float:
	var result := 0.0
	for piece in pieces:
		if piece != skip and _overlap(piece.rect(), area) > 0.0:
			result = maxf(result, piece.top())
	return result


## Prüft einen Platz, ohne etwas zu ändern: {state, risk, why, y}. Bei BAD geht es dort nicht.
func check(piece: Piece) -> Dictionary:
	var result := _probe(piece)
	if not pieces.is_empty():
		weigh()
	return result


## Wie check, die Werte der stehenden Blöcke gelten danach aber noch mit dem geprüften.
func _probe(piece: Piece) -> Dictionary:
	var limits := rules()
	var area := piece.rect()
	piece.at.y = rest_height(area)
	var result := {"state": BAD, "risk": 1.0, "why": &"", "y": piece.at.y}
	var out := maxf(maxf(-DECK.x / 2 - area.position.x, area.end.x - DECK.x / 2), maxf(-DECK.y / 2 - area.position.y, area.end.y - DECK.y / 2))
	if out > limits.overhang + TOUCH:
		result.why = &"rand"
	elif piece.top() > Balance.STACK_TOP + TOUCH:
		result.why = &"hoch"
	elif _carried_share(piece) < limits.least_support or not _is_centred(piece):
		result.why = &"auflage"
	else:
		pieces.append(piece)
		var worst := weigh()
		pieces.pop_back()
		var before := tilt()
		pieces.append(piece)
		var after := tilt()
		pieces.pop_back()
		result.state = GOOD if worst.risk < 0.5 or not _touches(piece, worst) else SHAKY
		result.risk = worst.risk if result.state == SHAKY else piece.risk
		result.why = worst.why if result.state == SHAKY else &""
		if after >= 0.5 and after > before and after > result.risk:
			result.state = SHAKY
			result.risk = after
			result.why = &"schwerpunkt"
	return result


## Hat dieser Block etwas mit dem Wackeln zu tun, oder stand das Wackelige schon vorher woanders?
func _touches(piece: Piece, worst: Piece) -> bool:
	return worst == piece or piece in above(worst)


func add(piece: Piece) -> void:
	piece.at.y = rest_height(piece.rect())
	pieces.append(piece)
	weigh()


func remove(piece: Piece) -> void:
	pieces.erase(piece)
	settle()


## Lässt fallen, was nach dem Wegnehmen in der Luft hinge.
func settle() -> void:
	var waiting := pieces.duplicate()
	waiting.sort_custom(func(a: Piece, b: Piece) -> bool: return a.at.y < b.at.y)
	pieces.clear()
	for piece: Piece in waiting:
		piece.at.y = rest_height(piece.rect())
		pieces.append(piece)
	weigh()


## Rechnet für jeden Block aus, wie sicher er steht, und gibt den wackeligsten zurück (oder null).
func weigh() -> Piece:
	var limits := rules()
	var order := pieces.duplicate()
	order.sort_custom(func(a: Piece, b: Piece) -> bool: return a.at.y > b.at.y)
	var moments := {}
	for piece in pieces:
		piece.load = 0.0
		piece.area = piece.rect()
		piece.upper = piece.top()
		moments[piece] = Vector2.ZERO
	var worst: Piece = null
	# Von oben nach unten: Jeder gibt sein Gewicht samt allem, was auf ihm steht, an die unter ihm weiter.
	for piece: Piece in order:
		var weight := piece.weight() + piece.load
		var middle: Vector2 = (Vector2(piece.at.x, piece.at.z) * piece.weight() + moments[piece]) / weight
		var parts := _supports(piece, true)
		var carried := 0.0
		var ground := Rect2()
		for part: Array in parts:
			ground = part[1] if carried == 0.0 else ground.merge(part[1])
			carried += part[1].get_area()
		var area := piece.area
		var share := carried / area.get_area()
		var risks := {
			&"auflage": (1.0 - share) / (1.0 - limits.least_support) if share < 0.99 else 0.0,
			&"schwerpunkt": 1.0 - _margin(middle, ground, area) if parts else 1.0,
			&"last": _load_risk(piece.load / bears(piece.good)),
		}
		piece.risk = 0.0
		piece.why = &""
		for why: StringName in risks:
			if risks[why] > piece.risk:
				piece.risk = risks[why]
				piece.why = why
		if worst == null or piece.risk > worst.risk:
			worst = piece
		for part: Array in parts:
			var under: Piece = part[0]
			if under:
				var pressed: float = weight * part[1].get_area() / carried
				under.load += pressed
				var spot := middle.clamp(part[1].position, part[1].end)
				moments[under] += spot * pressed
	return worst


## Wie leicht der ganze Stapel umfällt: 0 = Schwerpunkt tief und in der Mitte, ab 0,5 wackelt er. Hoch und
## einseitig gebaut kippt am ehesten.
func tilt() -> float:
	var sum := Vector3.ZERO
	var weight := 0.0
	for piece in pieces:
		sum += (piece.at + Vector3.UP * piece.size().y / 2) * piece.weight()
		weight += piece.weight()
	if weight == 0.0:
		return 0.0
	var middle := sum / weight
	var out := maxf(absf(middle.x) / (DECK.x / 2), absf(middle.z) / (DECK.y / 2))
	return minf(out * middle.y / rules().topple, 1.5)


## Seite, zu der alles zusammen umfiele.
func heavy_side() -> Vector3:
	var all := Piece.new()
	for piece in pieces:
		all.at += piece.at * piece.weight()
	return Wobble.side(all)


## Lage voll und eben? Dann ihre Höhe, sonst 0.
func even() -> float:
	var low := INF
	var high := 0.0
	for spot in _spots(Vector2i.ONE):
		var top := rest_height(Rect2(spot - Vector2.ONE * 0.03, Vector2.ONE * 0.06))
		low = minf(low, top)
		high = maxf(high, top)
	return high if low > 0.0 and high - low < rules().level_gap else 0.0


func risk() -> float:
	return pieces.reduce(func(most: float, piece: Piece) -> float: return maxf(most, piece.risk), tilt())


## Alles, was mitfällt, wenn dieser Block nachgibt: was auf ihm steht und was wiederum darauf steht.
func above(piece: Piece) -> Array[Piece]:
	var result: Array[Piece] = []
	var order := pieces.duplicate()
	order.sort_custom(func(a: Piece, b: Piece) -> bool: return a.at.y < b.at.y)
	for each: Piece in order:
		if each == piece:
			continue
		for part: Array in _supports(each):
			if part[0] == piece or part[0] in result:
				result.append(each)
				break
	return result


func is_free(piece: Piece) -> bool:
	return above(piece).is_empty()


## Wie dicht gepackt ist: Anteil der Ware am Raum bis zur obersten Kante.
func density() -> float:
	if pieces.is_empty():
		return 0.0
	var volume := 0.0
	for piece in pieces:
		var size := piece.size()
		volume += size.x * size.y * size.z
	return volume / (DECK.x * DECK.y * height())


## Was ist worauf: [[Block oder null für das Holz, gemeinsame Fläche]]. known: Die Flächen sind frisch berechnet, siehe weigh().
func _supports(piece: Piece, known := false) -> Array:
	var area := piece.area if known else piece.rect()
	var foot := piece.at.y
	if foot < TOUCH:
		return [[null, area.intersection(Rect2(-DECK / 2, DECK))]]
	var result := []
	var gap: float = rules().level_gap
	for other in pieces:
		if other == piece or other.at.y >= foot - TOUCH or absf((other.upper if known else other.top()) - foot) >= gap:
			continue
		var under := other.area if known else other.rect()
		if _overlap(under, area) > 0.0:
			result.append([other, under.intersection(area)])
	return result


func _carried_share(piece: Piece) -> float:
	var sum := 0.0
	for part: Array in _supports(piece):
		sum += part[1].get_area()
	return sum / piece.rect().get_area()


func _is_centred(piece: Piece) -> bool:
	var ground := Rect2()
	for part: Array in _supports(piece):
		ground = part[1] if ground.size == Vector2.ZERO else ground.merge(part[1])
	return ground.has_point(Vector2(piece.at.x, piece.at.z))


## Abstand des Schwerpunkts zum nächsten Rand der Auflage: 1 = genau in der Mitte, 0 = auf der Kante.
static func _margin(middle: Vector2, ground: Rect2, area: Rect2) -> float:
	var near := Vector2(minf(middle.x - ground.position.x, ground.end.x - middle.x), minf(middle.y - ground.position.y, ground.end.y - middle.y))
	return clampf(minf(near.x / (area.size.x / 2), near.y / (area.size.y / 2)), 0.0, 1.0)


## Bis zur Warnschwelle ist die Last unauffällig, danach geht es schnell.
static func _load_risk(share: float) -> float:
	var warn: float = rules().load_warning
	return share / warn * 0.49 if share < warn else 0.5 + (share - warn) / (1.0 - warn) * 0.5


## Gemeinsame Fläche; bloßes Berühren zählt nicht.
static func _overlap(a: Rect2, b: Rect2) -> float:
	var both := a.intersection(b)
	return both.get_area() if both.size.x > TOUCH and both.size.y > TOUCH else 0.0


# --- Von allein packen ---

## Stellt einen Griff auf den besten freien Platz: möglichst niedrig und fest, in das Raster.
## null, wenn er nirgends sicher steht.
func place(good: StringName, count: int, hurt_packs := 0) -> Piece:
	var best: Piece = null
	var least := INF
	var tries: Array[Piece] = []
	for at in _spots(shape(good).tile):
		var piece := Piece.new(good, count)
		piece.turned = shape(good).turned
		piece.at = Vector3(at.x, 0, at.y)
		piece.at.y = rest_height(piece.rect())
		tries.append(piece)
	tries.sort_custom(func(a: Piece, b: Piece) -> bool: return a.at.y < b.at.y if a.at.y != b.at.y else a.at.z < b.at.z if a.at.z != b.at.z else a.at.x < b.at.x)
	for piece in tries:
		# Tiefer geht vor: Was schon höher anfängt als der beste Fund, braucht niemand mehr zu prüfen.
		if piece.at.y >= least - 0.001:
			break
		var found := _probe(piece)
		if found.state == BAD or found.risk >= 1.0:
			continue
		var cost: float = found.y + found.risk * 0.3 + (2.0 if found.state == SHAKY else 0.0)
		if cost < least - 0.001:
			least = cost
			best = piece
	if best:
		best.hurt = hurt_packs
		add(best)
	else:
		weigh()
	return best


func copy() -> Stack:
	var result := Stack.new()
	for piece in pieces:
		result.pieces.append(Piece.from_data(piece.to_data()))
	result.weigh()
	return result


## Findet ein Griff dieser Ware noch irgendwo guten Halt?
func has_room(good: StringName, count: int) -> bool:
	return pieces.any(func(piece: Piece) -> bool: return piece.good == good and piece.count + count <= grip(good) and is_free(piece)) \
			or copy().place(good, count) != null


## Passt alles, was vom Auftrag noch fehlt, darauf, wenn man es ordentlich weiterpackt?
func takes_rest(lines: Dictionary) -> bool:
	var plan := copy()
	var rest := lines.duplicate()
	for piece in plan.pieces:
		rest[piece.good] = rest.get(piece.good, 0) - piece.count
	for piece in plan.pieces:
		# Angebrochene Griffe füllen sich zuerst.
		var more := clampi(rest[piece.good], 0, grip(piece.good) - piece.count)
		if more and plan.is_free(piece):
			piece.count += more
			rest[piece.good] -= more
	for good: StringName in rest.keys():
		if rest[good] <= 0:
			rest.erase(good)
	return grips_of(rest).all(func(each: Array) -> bool: return plan.place(each[0], each[1]) != null)


## Mitten aller Plätze, die ein Stein im Raster haben kann.
static func _spots(tile: Vector2i) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for z in FIELDS.y - tile.y + 1:
		for x in FIELDS.x - tile.x + 1:
			result.append((Vector2(x, z) + Vector2(tile) / 2) * FIELD - DECK / 2)
	return result


## Schweres und Belastbares nach unten: die Reihenfolge, in der man packt und in der der Zettel steht.
static func sturdier(a: StringName, b: StringName) -> bool:
	var first: float = _press(a)
	var second: float = _press(b)
	return first > second if first != second else String(a) < String(b)


## Belastbarkeit und Gewicht je Fläche.
static func _press(good: StringName) -> float:
	var many := cells(good)
	var tile: Vector2i = shape(good).tile
	return (Packs.CATALOG[good].bears * many.x * many.z + Packs.CATALOG[good].weight * grip(good) * 0.5) / (tile.x * tile.y)


## Stellt einen ganzen Auftrag zusammen, so wie es das Personal täte.
static func pack(lines: Dictionary) -> Stack:
	var grips := grips_of(lines)
	var result := _tiled(grips)
	if result and result.risk() < 0.5 and result.height() <= Balance.STACK_TOP + TOUCH:
		return result
	# So einfach geht es nicht: jeden Griff einzeln dorthin, wo er am besten steht.
	result = Stack.new()
	for each: Array in grips:
		if result.place(each[0], each[1]) == null:
			break
	return result


## Die Griffe eines Auftrags von unten nach oben: [[Ware, Packungen]].
static func grips_of(lines: Dictionary) -> Array:
	var result := []
	for good in in_order(lines):
		var left: int = lines[good]
		while left > 0:
			result.append([good, mini(left, grip(good))])
			left -= grip(good)
	return result


static func in_order(lines: Dictionary) -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(lines.keys())
	result.sort_custom(sturdier)
	return result


## Legt die Griffe der Reihe nach ins Raster, jeden auf den niedrigsten ebenen Platz. null, wenn das nicht aufgeht.
static func _tiled(grips: Array) -> Stack:
	var result := Stack.new()
	var tops: Array[float] = []
	tops.resize(FIELDS.x * FIELDS.y)
	tops.fill(0.0)
	for each: Array in grips:
		var tile: Vector2i = shape(each[0]).tile
		var best := Vector2i(-1, -1)
		var lowest := INF
		for z in FIELDS.y - tile.y + 1:
			for x in FIELDS.x - tile.x + 1:
				var low := INF
				var high := 0.0
				for i in tile.x * tile.y:
					var top := tops[(z + i / tile.x) * FIELDS.x + x + i % tile.x]
					low = minf(low, top)
					high = maxf(high, top)
				if high - low < rules().level_gap and high < lowest - 0.005:
					lowest = high
					best = Vector2i(x, z)
		if best.x < 0:
			return null
		var piece := Piece.new(each[0], each[1])
		piece.turned = shape(each[0]).turned
		var middle := (Vector2(best) + Vector2(tile) / 2) * FIELD - DECK / 2
		piece.at = Vector3(middle.x, lowest, middle.y)
		for i in tile.x * tile.y:
			tops[(best.y + i / tile.x) * FIELDS.x + best.x + i % tile.x] = lowest + piece.size().y
		result.pieces.append(piece)
	result.settle()
	return result


## Denkt sich einen Auftrag aus, der aufgeht: volle Lagen aus Steinen gleicher Höhe, zusammen so hoch wie geplant.
## kinds: wenigste und meiste Sorten. sure: Diese Ware ist dabei. Leer, wenn sich nichts findet.
static func invent(pool: Array[StringName], kinds: Vector2i, rng: RandomNumberGenerator, sure := &"") -> Dictionary:
	var tall_of := {}
	for good in pool + ([sure] if sure else []):
		tall_of[good] = block(good, grip(good)).y
	for attempt in 900:
		var lines := {}
		var height := Pallet.SIZE.y
		while height < Balance.STACK_PLAN.x:
			# Lieber etwas, das schon dabei ist: Sonst werden es zu viele Sorten.
			var first: StringName = sure if sure and lines.is_empty() else pool[rng.randi_range(0, pool.size() - 1)]
			if lines.size() >= kinds.x and rng.randf() < 0.6 or lines.size() >= kinds.y:
				first = lines.keys()[rng.randi_range(0, lines.size() - 1)]
			height += _layer(lines, first, tall_of, rng)
		if height > Balance.STACK_PLAN.y or grips_of(lines).size() > Balance.MOST_GRIPS or lines.size() < kinds.x or lines.size() > (kinds.y if attempt < 600 else maxi(kinds.y, Order.MOST_KINDS)):
			continue
		var tried := _tiled(grips_of(lines))
		if tried and tried.risk() < 0.5 and tried.height() <= Balance.STACK_PLAN.y - Pallet.SIZE.y + TOUCH and tried.height() >= Balance.STACK_PLAN.x - Pallet.SIZE.y - TOUCH:
			var sorted := {}
			for good in in_order(lines):
				sorted[good] = lines[good]
			# Es muss auch aufgehen, wenn man einfach immer die tiefste Lücke füllt: Kein Auftrag ist eine Falle.
			if Stack.new().takes_rest(sorted):
				return sorted
	return {}


## Füllt eine Lage mit first und, wo es passt, mit Steinen gleicher Höhe, und gibt ihre Höhe zurück.
static func _layer(lines: Dictionary, first: StringName, tall_of: Dictionary, rng: RandomNumberGenerator) -> float:
	var high: float = tall_of[first]
	var others := tall_of.keys().filter(func(good: StringName) -> bool: return good != first and absf(tall_of[good] - high) < 0.03)
	var left := FIELDS.x * FIELDS.y
	var goods := [first]
	if others and rng.randf() < 0.75:
		goods.append(others[rng.randi_range(0, others.size() - 1)])
	while left > 0:
		var good: StringName = goods[rng.randi_range(0, goods.size() - 1)]
		var tile: Vector2i = shape(good).tile
		# Riegel und Viertel gibt es nur paarweise je Reihe, das halbe Viertel füllt den Rest.
		var many := mini(2 if tile == Vector2i(1, 2) or tile == Vector2i(1, 1) and rng.randf() < 0.7 else 1, left / (tile.x * tile.y))
		if many == 0:
			good = goods.filter(func(each: StringName) -> bool: return shape(each).tile.x * shape(each).tile.y <= left).front() if goods.any(func(each: StringName) -> bool: return shape(each).tile.x * shape(each).tile.y <= left) else &""
			if good == &"":
				break
			many = 1
			tile = shape(good).tile
		lines[good] = lines.get(good, 0) + many * grip(good)
		left -= many * tile.x * tile.y
		high = minf(high, tall_of[good])
	return high
