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
## So viel zählt eine einseitige Last auf einem Block, der ringsum aufliegt.
const FIRM := 0.7
## Gedachtes Raster der Palette: zwei Felder breit, vier tief. Die Steine belegen davon so viele.
const FIELD := Vector2(0.4, 0.3)
const FIELDS := Vector2i(2, 4)
## Ein Auftrag wird ausprobiert: aus so vielen Waren je Form und so oft von vorn. MIX_GRIPS: so viele Griffe hat er ungefähr.
const INVENT_GOODS := 5
const INVENT_TRIES := 100
## Richtungen, aus denen sich eine Lage füllen lässt.
const CORNERS: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
const MIX_RETRIES := 14
const MIX_GRIPS := 15
## Steht überall schon so viel (m), kommt die verlangte Ware an die Reihe, falls sie noch fehlt.
const SURE_FROM := 0.7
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
	## Woher die Last darauf drückt, Ort mal Gewicht. Auch nur für weigh().
	var moment := Vector2.ZERO
	## Hängt eine einzelne Packung darin in der Luft? Dann hält der ganze Griff nicht. Rechnet Stack.weigh() aus.
	var loose := false
	## Maß und Gewicht für diese Ware und Anzahl, siehe _look_up().
	var _what := &""
	var _many := -1
	var _box := Vector3.ZERO
	var _weight := 0.0

	func _init(what := &"", many := 1) -> void:
		good = what
		count = many

	func size() -> Vector3:
		if count != _many or good != _what:
			_look_up()
		return Vector3(_box.z, _box.y, _box.x) if turned else _box

	func _look_up() -> void:
		_what = good
		_many = count
		_box = Stack.block(good, count)
		_weight = Packs.CATALOG[good].weight * count

	func rect() -> Rect2:
		var box := size()
		return Rect2(at.x - box.x / 2, at.z - box.z / 2, box.x, box.z)

	func top() -> float:
		return at.y + size().y

	## Oberseiten als [Fläche, Höhe]. Ist die oberste Lage angebrochen, liegt der Rest eine Packung tiefer oder ist leer.
	func tops() -> Array:
		var many := Stack.cells(good)
		var layer := many.x * many.z
		var over := count % layer
		if over == 0:
			return [[rect(), top()]]
		var result := _rows(0, over, top())
		if count > layer:
			result.append_array(_rows(over, layer, top() - Packs.CATALOG[good].size.y))
		return result

	## Grundfläche: eine, bei weniger als einer Lage auch zwei.
	func feet() -> Array:
		var many := Stack.cells(good)
		return [rect()] if count >= many.x * many.z else _rows(0, count, 0.0).map(func(part: Array) -> Rect2: return part[0])

	## Die Packungen from bis to einer Lage, zu möglichst wenigen Flächen zusammengefasst.
	func _rows(from: int, to: int, high: float) -> Array:
		var wide := Stack.cells(good).x
		var result := []
		while from < to:
			var across := mini(wide - from % wide, to - from)
			var deep := (to - from) / wide if across == wide else 1
			result.append([cells_at(from % wide, from / wide, across, deep), high])
			from += across * deep
		return result

	## Fläche, die so viele Packungen einer Lage ab Spalte x, Reihe z einnehmen.
	func cells_at(x: int, z: int, wide := 1, deep := 1) -> Rect2:
		var many := Stack.cells(good)
		var one: Vector3 = Packs.CATALOG[good].size
		var own := Rect2((x - many.x / 2.0) * one.x, (z - many.z / 2.0) * one.z, wide * one.x, deep * one.z)
		if turned:
			own = Rect2(own.position.y, -own.end.x, own.size.y, own.size.x)
		return Rect2(own.position + Vector2(at.x, at.z), own.size)

	func weight() -> float:
		if count != _many or good != _what:
			_look_up()
		return _weight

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
## Zeile aus Balance.STACK_RULES. Eine Einstellung im Menü müsste nur das hier setzen.
static var mode := Balance.STACK_MODE
## In diesem Faden entsteht gerade ein Auftrag. Er muss nach den strengen Regeln aufgehen: Bis er dran ist, gelten sie vielleicht.
static var _mixes := -1
## Schwierigkeit, mit der dieser Faden angefangen hat: Stellt jemand sie um, rechnet er damit zu Ende.
static var _mix_mode := &""


static func rules() -> Dictionary:
	return Balance.STACK_RULES[&"leicht"] if easy and OS.get_thread_caller_id() != _mixes else strict()


## Die eingestellte Schwierigkeit, auch solange die ersten Paletten noch leicht gehen.
static func strict() -> Dictionary:
	return Balance.STACK_RULES[_mix_mode if OS.get_thread_caller_id() == _mixes else mode]


## Schlägt alle Formen einmal nach. Danach darf auch ein anderer Faden rechnen.
static func warm() -> void:
	if _shapes.size() < Packs.CATALOG.size():
		for good: StringName in Packs.CATALOG:
			shape(good)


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


## Wie hoch etwas mit dieser Grundfläche zu stehen kommt.
func rest_height(area: Rect2, skip: Piece = null) -> float:
	var result := 0.0
	for piece in pieces:
		if piece == skip or piece.top() <= result or _overlap(piece.rect(), area) <= 0.0:
			continue
		for part: Array in piece.tops():
			if part[1] > result and _overlap(part[0], area) > 0.0:
				result = part[1]
	return result


func _rest_of(piece: Piece) -> float:
	var result := 0.0
	for foot: Rect2 in piece.feet():
		result = maxf(result, rest_height(foot, piece))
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
	piece.at.y = _rest_of(piece)
	var result := {"state": BAD, "risk": 1.0, "why": &"", "y": piece.at.y}
	var out := maxf(maxf(-DECK.x / 2 - area.position.x, area.end.x - DECK.x / 2), maxf(-DECK.y / 2 - area.position.y, area.end.y - DECK.y / 2))
	if out > limits.overhang + TOUCH:
		result.why = &"rand"
	elif piece.top() > Balance.STACK_TOP + TOUCH:
		result.why = &"hoch"
	elif not _is_carried(piece, limits.least_support):
		result.why = &"auflage"
	else:
		pieces.append(piece)
		var worst := weigh()
		var after := tilt()
		pieces.pop_back()
		result.state = GOOD if worst.risk < 0.5 or not _touches(piece, worst) else SHAKY
		result.risk = worst.risk if result.state == SHAKY else piece.risk
		result.why = worst.why if result.state == SHAKY else &""
		if after >= 0.5 and after > result.risk and after > tilt():
			result.state = SHAKY
			result.risk = after
			result.why = &"schwerpunkt"
	return result


## Hat dieser Block etwas mit dem Wackeln zu tun, oder stand das Wackelige schon vorher woanders?
func _touches(piece: Piece, worst: Piece) -> bool:
	return worst == piece or piece in above(worst)


func add(piece: Piece) -> void:
	piece.at.y = _rest_of(piece)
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
		piece.at.y = _rest_of(piece)
		pieces.append(piece)
	weigh()


## Stellt nach dem Laden um, was nach den heutigen Regeln nicht hielte: Alte Spielstände ließen Packungen in der Luft hängen.
## Was nirgends mehr hinpasst, bleibt stehen und fällt dann.
func mend() -> void:
	weigh()
	if not pieces.any(func(piece: Piece) -> bool: return piece.loose):
		return
	var fresh := Stack.new()
	var order := pieces.duplicate()
	order.sort_custom(func(a: Piece, b: Piece) -> bool: return a.at.y < b.at.y)
	for piece: Piece in order:
		var loose := piece.loose
		var found := fresh.check(piece)
		if not loose and found.state != BAD and found.risk < 1.0 or fresh.place(piece.good, piece.count, piece.hurt) == null:
			fresh.add(piece)
	if fresh.pieces.any(func(piece: Piece) -> bool: return piece.loose):
		fresh = _packed_anew()
	pieces = fresh.pieces
	weigh()


## Dieselbe Ware ganz neu gepackt, oder alles, wie es ist, wenn das nicht aufgeht.
func _packed_anew() -> Stack:
	var lines := {}
	var damage := {}
	for piece in pieces:
		lines[piece.good] = lines.get(piece.good, 0) + piece.count
		damage[piece.good] = damage.get(piece.good, 0) + piece.hurt
	var result := pack(lines)
	if result.flat().size() < flat().size() or result.risk() >= 1.0:
		return self
	for piece in result.pieces:
		piece.hurt = mini(damage[piece.good], piece.count)
		damage[piece.good] -= piece.hurt
	return result


## Rechnet für jeden Block aus, wie sicher er steht, und gibt den wackeligsten zurück (oder null).
## Wer einen Platz sucht, ruft das hundertfach in einem Bild: Darum stehen die Auflagen hier ausgeschrieben statt über _supports().
func weigh() -> Piece:
	var limits := rules()
	var least: float = limits.least_support
	var gap: float = limits.level_gap
	var warn: float = limits.load_warning
	var order := pieces.duplicate()
	order.sort_custom(func(a: Piece, b: Piece) -> bool: return a.at.y > b.at.y)
	var faces := []
	for piece in pieces:
		faces.append(piece.tops())
		piece.load = 0.0
		piece.area = piece.rect()
		piece.upper = piece.top()
		piece.moment = Vector2.ZERO
	var worst: Piece = null
	var under: Array[Piece] = []
	var shared: Array[Rect2] = []
	# Von oben nach unten: Jeder gibt sein Gewicht samt allem, was auf ihm steht, an die unter ihm weiter.
	for piece: Piece in order:
		var own := piece.weight()
		var weight := own + piece.load
		var middle := (Vector2(piece.at.x, piece.at.z) * own + piece.moment) / weight
		var area := piece.area
		var foot := piece.at.y
		var ground := Rect2()
		var carried := 0.0
		var held := false
		var whole := area.get_area()
		under.clear()
		shared.clear()
		if piece.count < cells(piece.good).x * cells(piece.good).z:
			whole = 0.0
			for part: Rect2 in piece.feet():
				whole += part.get_area()
		if foot < TOUCH:
			ground = area.intersection(Rect2(-DECK / 2, DECK))
			carried = minf(ground.get_area(), whole)
			held = true
		else:
			for i in pieces.size():
				var other := pieces[i]
				if other == piece or other.at.y >= foot - TOUCH or not other.area.intersects(area):
					continue
				for part: Array in faces[i]:
					if absf(part[1] - foot) >= gap:
						continue
					var both := (part[0] as Rect2).intersection(area)
					if both.size.x > TOUCH and both.size.y > TOUCH:
						under.append(other)
						shared.append(both)
						ground = ground.merge(both) if held else both
						carried += both.get_area()
						held = true
		var share := minf(carried / whole, 1.0)
		piece.loose = share < 0.99 and foot >= TOUCH and _hangs(piece, shared)
		piece.risk = 0.0
		piece.why = &""
		if share < 0.99:
			piece.risk = maxf((1.0 - share) / (1.0 - least), 0.0)
			piece.why = &"auflage"
		# Liegt er ringsum auf, hält er auch eine einseitige Last aus.
		var lean := (1.0 - _margin(middle, ground, area)) * (FIRM if share > 0.99 else 1.0) if held else 1.0
		if lean > piece.risk:
			piece.risk = lean
			piece.why = &"schwerpunkt"
		if piece.loose:
			piece.risk = maxf(piece.risk, 1.0)
			piece.why = &"auflage"
		var pressing := _load_risk(piece.load / bears(piece.good), warn)
		if pressing > piece.risk:
			piece.risk = pressing
			piece.why = &"last"
		if worst == null or piece.risk > worst.risk:
			worst = piece
		for i in under.size():
			var part := shared[i]
			var pressed := weight * part.get_area() / carried
			under[i].load += pressed
			under[i].moment += middle.clamp(part.position, part.end) * pressed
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


## Was oben steht und zu dieser Seite hin zuerst abrutscht, höchstens Balance.RIDE_SHED Griffe.
func topmost(way: Vector3) -> Array[Piece]:
	var high := height()
	var result: Array[Piece] = pieces.filter(func(piece: Piece) -> bool: return above(piece).is_empty() and piece.top() > high - Balance.RIDE_TOPS)
	result.sort_custom(func(a: Piece, b: Piece) -> bool: return a.at.dot(way) > b.at.dot(way))
	return result.slice(0, Balance.RIDE_SHED)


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
		if other == piece or other.at.y >= foot - TOUCH or not (other.area if known else other.rect()).intersects(area):
			continue
		for part: Array in other.tops():
			if absf(part[1] - foot) < gap and _overlap(part[0], area) > 0.0:
				result.append([other, (part[0] as Rect2).intersection(area)])
	return result


## Liegt genug vom Boden auf, und die Mitte über der Auflage?
func _is_carried(piece: Piece, least: float) -> bool:
	var sum := 0.0
	var ground := Rect2()
	var parts := _supports(piece)
	if piece.at.y >= TOUCH and _hangs(piece, parts.map(func(part: Array) -> Rect2: return part[1])):
		return false
	for part: Array in parts:
		sum += part[1].get_area()
		ground = part[1] if ground.size == Vector2.ZERO else ground.merge(part[1])
	var whole := 0.0
	for foot: Rect2 in piece.feet():
		whole += foot.get_area()
	return sum / whole >= least and ground.has_point(Vector2(piece.at.x, piece.at.z))


## Hängt eine einzelne Packung der untersten Lage in der Luft? Jede braucht genug eigene Auflage und ihre Mitte darüber:
## Ein Griff ist nur gestapelt, nicht verklebt.
static func _hangs(piece: Piece, shared: Array) -> bool:
	var many := cells(piece.good)
	for i in mini(piece.count, many.x * many.z):
		var own := piece.cells_at(i % many.x, i / many.x)
		var sum := 0.0
		var ground := Rect2()
		for part: Rect2 in shared:
			var both := part.intersection(own)
			if both.has_area():
				ground = both if sum == 0.0 else ground.merge(both)
				sum += both.get_area()
		if sum < own.get_area() * Balance.PACK_SUPPORT or not ground.grow(TOUCH).has_point(own.get_center()):
			return true
	return false


## Abstand des Schwerpunkts zum nächsten Rand der Auflage: 1 = genau in der Mitte, 0 = auf der Kante.
static func _margin(middle: Vector2, ground: Rect2, area: Rect2) -> float:
	var near := Vector2(minf(middle.x - ground.position.x, ground.end.x - middle.x), minf(middle.y - ground.position.y, ground.end.y - middle.y))
	return clampf(minf(near.x / (area.size.x / 2), near.y / (area.size.y / 2)), 0.0, 1.0)


## Bis zur Warnschwelle ist die Last unauffällig, danach geht es schnell.
static func _load_risk(share: float, warn: float) -> float:
	return share / warn * 0.49 if share < warn else 0.5 + (share - warn) / (1.0 - warn) * 0.5


## Gemeinsame Fläche; bloßes Berühren zählt nicht.
static func _overlap(a: Rect2, b: Rect2) -> float:
	var both := a.intersection(b)
	return both.get_area() if both.size.x > TOUCH and both.size.y > TOUCH else 0.0


# --- Von allein packen ---

## Stellt einen Griff auf den besten freien Platz: möglichst niedrig und fest, in das Raster.
## null, wenn er nirgends sicher steht. lines: Auftrag, dessen Rest danach möglichst noch passen soll.
## corner: Von dieser Ecke aus füllt es sich, 0 bis 3.
func place(good: StringName, count: int, hurt_packs := 0, lines := {}, corner := 0) -> Piece:
	if lines:
		var kept := place_for(good, count, lines)
		if kept:
			kept.hurt = hurt_packs
			add(kept)
			return kept
	var best: Piece = null
	var least := INF
	var tries := tries_for(good, count)
	var way := CORNERS[corner]
	tries.sort_custom(func(a: Piece, b: Piece) -> bool:
		return a.at.y < b.at.y if a.at.y != b.at.y else a.at.z * way.y < b.at.z * way.y if a.at.z != b.at.z else a.at.x * way.x < b.at.x * way.x)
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


## Stünde dieser Griff viel höher als der tiefste Platz, der noch frei ist? So entsteht ein Turm auf der halben Palette.
func towers(piece: Piece) -> bool:
	var high := _rest_of(piece)
	return high > Balance.TOWER_LEAD and tries_for(piece.good, piece.count).any(func(other: Piece) -> bool: return other.at.y < high - Balance.TOWER_LEAD)


## Ein Griff auf jedem Platz im Raster, jeweils so tief, wie er dort kommt.
func tries_for(good: StringName, count: int) -> Array[Piece]:
	var tries: Array[Piece] = []
	var areas: Array[Rect2] = []
	var tops := PackedFloat64Array()
	for piece in pieces:
		areas.append(piece.rect())
		tops.append(piece.top())
	for at in seats(good):
		var piece := Piece.new(good, count)
		piece.turned = shape(good).turned
		piece.at = Vector3(at.x, 0, at.y)
		var area := piece.rect()
		# Wie rest_height(), nur mit einmal für alle Plätze berechneten Flächen.
		var high := 0.0
		for i in tops.size():
			if tops[i] > high:
				var both := areas[i].intersection(area)
				if both.size.x > TOUCH and both.size.y > TOUCH:
					high = tops[i]
		piece.at.y = high
		tries.append(piece)
	return tries


func copy() -> Stack:
	var result := Stack.new()
	for piece in pieces:
		result.pieces.append(Piece.from_data(piece.to_data()))
	result.weigh()
	return result


## Findet ein Griff dieser Ware noch irgendwo guten Halt?
func has_room(good: StringName, count: int) -> bool:
	return open_grip(good, count) != null or copy().place(good, count) != null


## Ein angebrochener Griff dieser Ware, in den noch count Packungen passen, oder null.
func open_grip(good: StringName, count: int) -> Piece:
	for piece in pieces:
		if piece.good == good and piece.count + count <= grip(good) and is_free(piece):
			return piece
	return null


## Wohin dieser Griff kann, sodass danach auch der Rest des Auftrags noch passt. null, wenn er jetzt nirgends hin soll:
## Dann kommt erst etwas anderes dran. Geprüft wird jeder Platz mit takes_rest, damit Wegweiser und Stapel nie
## Verschiedenes sagen.
func place_for(good: StringName, count: int, lines: Dictionary) -> Piece:
	var next: Piece = plan_rest(lines, true).get("next")
	var tries: Array[Piece] = []
	if next and next.good == good:
		var piece := Piece.new(good, count)
		piece.turned = next.turned
		piece.at = next.at
		tries.append(piece)
	for corner in CORNERS.size():
		var found := copy().place(good, count, 0, {}, corner)
		if found and not tries.any(func(piece: Piece) -> bool: return piece.at.is_equal_approx(found.at)):
			tries.append(found)
	for piece in tries:
		if check(piece).state == BAD:
			continue
		var after := copy()
		after.add(Piece.from_data(piece.to_data()))
		if after.takes_rest(lines):
			return piece
	return null


## Findet dieser Griff einen Platz, nach dem der Rest noch passt? Ein angebrochener Griff derselben Ware zählt mit.
func takes_next(good: StringName, count: int, lines: Dictionary) -> bool:
	for i in pieces.size():
		if pieces[i].good == good and pieces[i].count + count <= grip(good) and is_free(pieces[i]):
			var after := copy()
			after.pieces[i].count += count
			after.settle()
			if after.takes_rest(lines):
				return true
	return place_for(good, count, lines) != null


## Woran man erkennt, ob sich der Stapel geändert hat.
func mark() -> int:
	return pieces.map(func(piece: Piece) -> Array: return [piece.good, piece.count, piece.at.snapped(Vector3.ONE * 0.01), piece.turned]).hash()


## Passt alles, was vom Auftrag noch fehlt, darauf, wenn man es ordentlich weiterpackt?
func takes_rest(lines: Dictionary) -> bool:
	return not plan_rest(lines).is_empty()


## So geht der Auftrag auf: {stack: fertiger Stapel, next: der nächste neue Griff}, leer, wenn es so nicht geht.
## Dieselbe Reihenfolge wie im Wegweiser: das Schwerste zuerst, angebrochene Griffe vor neuen.
## firm sucht weiter, solange etwas wackelt, und nimmt notfalls das erste, das hält.
func plan_rest(lines: Dictionary, firm := false) -> Dictionary:
	var spare := {}
	# Wer in einer anderen Ecke angefangen hat, kommt vielleicht nur von dort aus hin.
	for corner in CORNERS.size():
		var plan := copy()
		var next: Piece = null
		var fits := true
		for good in in_order(lines):
			var rest: int = lines[good]
			for piece in plan.pieces:
				if piece.good == good:
					rest -= piece.count
			for piece in plan.pieces:
				var more := clampi(rest, 0, grip(good) - piece.count) if piece.good == good else 0
				if more and plan.is_free(piece):
					piece.count += more
					rest -= more
			plan.settle()
			while rest > 0 and fits:
				var fresh := plan.place(good, mini(rest, grip(good)), 0, {}, corner)
				fits = fresh != null
				if next == null:
					next = fresh
				rest -= grip(good)
			if not fits:
				break
		if fits and plan.pieces.all(func(piece: Piece) -> bool: return piece.risk < 1.0):
			if not firm or plan.pieces.all(func(piece: Piece) -> bool: return piece.risk < 0.5):
				return {"stack": plan, "next": next}
			if spare.is_empty():
				spare = {"stack": plan, "next": next}
	return spare


## Mitten aller Plätze, die ein Griff dieser Ware im Raster haben kann. Er sitzt bündig an der Kante der Palette und nicht
## in der Mitte seines Feldes: So schließen auch verschieden große Griffe übereinander ab.
static func seats(good: StringName) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for spot in _spots(shape(good).tile):
		result.append(_flush(good, spot))
	return result


static func _flush(good: StringName, spot: Vector2) -> Vector2:
	var lie := block(good, grip(good))
	var free := (Vector2(shape(good).tile) * FIELD - (Vector2(lie.z, lie.x) if shape(good).turned else Vector2(lie.x, lie.z))) / 2
	return spot + Vector2(signf(snappedf(spot.x, 0.001)), signf(snappedf(spot.y, 0.001))) * free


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
		var spot := _flat_spot(tops, tile)
		var best := Vector2i(int(spot.x), int(spot.y))
		var lowest := spot.z
		if best.x < 0:
			return null
		var piece := Piece.new(each[0], each[1])
		piece.turned = shape(each[0]).turned
		var middle := _flush(each[0], (Vector2(best) + Vector2(tile) / 2) * FIELD - DECK / 2)
		piece.at = Vector3(middle.x, lowest, middle.y)
		_raise(tops, best, tile, lowest + piece.size().y)
		result.pieces.append(piece)
	result.settle()
	return result


## Denkt sich einen Auftrag aus, der aufgeht: verschiedene Formen und Höhen, Schweres zuerst, zusammen so hoch wie
## geplant. stage: Zeile aus Balance.SHELF_STAGES. sure: Diese Ware ist dabei. Leer, wenn sich nichts findet.
static func invent(pool: Array[StringName], stage: Dictionary, rng: RandomNumberGenerator, sure := &"", tries := INVENT_TRIES) -> Dictionary:
	# Aus jeder Form gleich viele, sonst sind es fast nur Viertel.
	var by_shape := TILES.map(func(tile: Vector2i) -> Array: return pool.filter(func(good: StringName) -> bool: return shape(good).tile == tile))
	_mix_mode = mode
	_mixes = OS.get_thread_caller_id()
	for attempt in tries:
		var some := {}
		for each: Array in by_shape:
			for i in mini(INVENT_GOODS, each.size() * 2):
				some[each[rng.randi_range(0, each.size() - 1)]] = 1
		if sure:
			some[sure] = 1
		var lines := _mix(in_order(some), stage, rng, sure)
		if lines.is_empty():
			continue
		var tried := _tiled(grips_of(lines))
		if tried == null or tried.risk() >= 0.5:
			continue
		# Es muss auch aufgehen, wenn man einfach immer die tiefste Lücke füllt: Kein Auftrag ist eine Falle.
		if Stack.new().takes_rest(lines):
			_mixes = -1
			return lines
	_mixes = -1
	return {}


## Baut eine Palette so auf, wie _tiled sie später hinstellt: Griffe von schwer nach leicht, jeder auf den tiefsten
## ebenen Platz. Geht es mit einer Sorte nicht weiter, probiert er an ihrer Stelle eine andere. Leer, wenn sie nicht
## aufgeht. goods: Auswahl, Schweres zuerst.
static func _mix(goods: Array[StringName], stage: Dictionary, rng: RandomNumberGenerator, sure: StringName) -> Dictionary:
	var kinds := rng.randi_range(stage.kinds.x, stage.kinds.y)
	var tops: Array[float] = []
	tops.resize(FIELDS.x * FIELDS.y)
	tops.fill(0.0)
	# Je Feld die Griffe darin als [Last, Tragkraft je Feld]: Was unten steht, muss den Rest aushalten.
	var now := {"tops": tops, "lines": {}, "columns": range(tops.size()).map(func(_i: int) -> Array: return []), "at": -1, "many": 0, "grips": 0}
	var before := []
	var retries := MIX_RETRIES
	while true:
		var kinds_left: int = kinds - now.lines.size()
		# Neue Ware, wenn es genug von der alten gibt, und so oft, dass am Ende alle Sorten dabei sind.
		# Leichtes und Empfindliches steht oben. Ohne diesen Sprung wäre die Palette voll, bevor es an die Reihe kommt.
		var due: bool = sure != &"" and not now.lines.has(sure) and now.lines.size() > 0 and now.tops.min() >= _sure_from(sure)
		var fresh: bool = due or now.at < 0 or now.many >= stage.same or rng.randf() * maxi(MIX_GRIPS - now.grips, 1) < kinds_left
		if fresh and kinds_left == 0 or now.grips >= Balance.MOST_GRIPS or not _mix_step(now, goods, fresh, kinds, before, rng, sure):
			if before.is_empty() or retries == 0:
				return {}
			retries -= 1
			now = before.pop_back()
			# Bleibt der Stand stehen, darf der nächste Versuch ihn wieder nehmen.
			if not _mix_step(now, goods, true, kinds, before, rng, sure):
				continue
		if now.tops.max() + Pallet.SIZE.y >= Balance.STACK_PLAN.x and now.tops.min() + Pallet.SIZE.y >= Balance.STACK_PLAN.x - Balance.STACK_STEP:
			var shapes := {}
			for good: StringName in now.lines:
				shapes[shape(good).tile] = 1
			return now.lines if now.lines.size() == kinds and shapes.size() >= stage.shapes else {}
	return {}


static func _mix_step(now: Dictionary, goods: Array[StringName], fresh: bool, kinds: int, before: Array, rng: RandomNumberGenerator, sure: StringName) -> bool:
	for trying in 5:
		var index: int = now.at
		if fresh or trying > 0:
			if now.lines.size() >= kinds or now.at + 1 >= goods.size():
				return false
			index = rng.randi_range(now.at + 1, mini(now.at + 1 + goods.size() / kinds, goods.size() - 1))
			if sure and not now.lines.has(sure):
				var at := goods.find(sure)
				# Die letzte Sorte muss es sein, und ab halber Höhe wird es Zeit.
				if now.tops.min() >= _sure_from(sure) or now.lines.size() == kinds - 1 and _bears_itself(sure):
					index = at
				elif now.lines.size() == kinds - 1:
					return false
				else:
					index = mini(index, at)
		var good := goods[index]
		var many := cells(good)
		var size: Vector3 = Packs.CATALOG[good].size
		var tile: Vector2i = shape(good).tile
		var spot := _flat_spot(now.tops, tile)
		var layers := mini(many.y, int((Balance.STACK_PLAN.y - Pallet.SIZE.y - spot.z) / size.y)) if spot.x >= 0 else 0
		if layers < 1 or not _bears_more(now.columns, spot, good, layers):
			continue
		if index != now.at:
			before.append(now.duplicate(true))
		var count := layers * many.x * many.z
		_raise(now.tops, Vector2i(int(spot.x), int(spot.y)), tile, spot.z + layers * size.y)
		for field: int in _fields(spot, tile):
			for below: Array in now.columns[field]:
				below[0] += Packs.CATALOG[good].weight * count / (tile.x * tile.y)
			now.columns[field].append([0.0, bears(good) / (tile.x * tile.y)])
		now.lines[good] = now.lines.get(good, 0) + count
		# Ein angebrochener Griff ist immer der letzte seiner Ware.
		now.many = 1000 if layers < many.y else now.many + 1 if index == now.at else 1
		now.at = index
		now.grips += 1
		return true
	return false


## Trägt die Ware eine zweite Lage von sich selbst? Eier nicht: Sie kommen nur ganz obenauf.
static func _bears_itself(good: StringName) -> bool:
	return bears(good) >= Packs.CATALOG[good].weight


static func _sure_from(good: StringName) -> float:
	return SURE_FROM if _bears_itself(good) else Balance.STACK_PLAN.x - Pallet.SIZE.y - Packs.CATALOG[good].size.y - 0.15


static func _fields(spot: Vector3, tile: Vector2i) -> Array:
	return range(tile.x * tile.y).map(func(i: int) -> int: return (int(spot.y) + i / tile.x) * FIELDS.x + int(spot.x) + i % tile.x)


static func _bears_more(columns: Array, spot: Vector3, good: StringName, layers: int) -> bool:
	var tile: Vector2i = shape(good).tile
	var more: float = Packs.CATALOG[good].weight * layers * cells(good).x * cells(good).z / (tile.x * tile.y)
	for field: int in _fields(spot, tile):
		for below: Array in columns[field]:
			if below[0] + more > below[1] * strict().load_warning * 0.8:
				return false
	return true


## Tiefster ebener Platz im Raster für einen Stein: (Spalte, Reihe, Höhe), Spalte -1 heißt keiner.
static func _flat_spot(tops: Array[float], tile: Vector2i) -> Vector3:
	var best := Vector3(-1, -1, INF)
	for z in FIELDS.y - tile.y + 1:
		for x in FIELDS.x - tile.x + 1:
			var low := INF
			var high := 0.0
			for i in tile.x * tile.y:
				var top := tops[(z + i / tile.x) * FIELDS.x + x + i % tile.x]
				low = minf(low, top)
				high = maxf(high, top)
			if high - low < rules().level_gap and high < best.z - 0.005:
				best = Vector3(x, z, high)
	return best


static func _raise(tops: Array[float], at: Vector2i, tile: Vector2i, top: float) -> void:
	for i in tile.x * tile.y:
		tops[(at.y + i / tile.x) * FIELDS.x + at.x + i % tile.x] = top


## Anteil der Griffe über der ersten Lage, die auf mindestens zweien stehen: So hält ein Verband zusammen.
func bond() -> float:
	var high := 0
	var tied := 0
	for piece in pieces:
		if piece.at.y < TOUCH:
			continue
		high += 1
		# Nur wer deutlich übergreift, zählt.
		tied += int(_supports(piece).filter(func(part: Array) -> bool: return part[0] and part[1].get_area() > piece.rect().get_area() * 0.2).size() > 1)
	return float(tied) / high if high else 0.0
