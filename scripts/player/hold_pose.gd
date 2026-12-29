class_name HoldPose
extends Object
## Wie man Ware trägt: aus Ware und Menge die Lage der Packungen und die beiden Hände, ohne Spieler oder Kamera.
## Alles im Raum der Figur (vorn ist -z), Höhen über pose(…).height. Welche Haltung gilt, steht in Balance.HOLDS.
##
##   var pose := HoldPose.of(goods)
##   var places := HoldPose.places(goods, pose)            # je Packung eine Lage
##   var hands := HoldPose.hands(pose, HoldPose.box(goods, pose))   # [links, rechts], {} = freie Hand
##
## Die Hände sind {at: Transform3D, bend: float}, zu lesen wie PalmRest: y von der Ware zum Handrücken, -z Fingerrichtung.

## So hoch ist ein Stapel im Arm höchstens; darüber wird er kleiner gezeigt, damit man darüber hinwegsieht.
const MOST_HIGH := 0.5
## Hände an einer Kiste: über ihrem Boden und vor ihrer Mitte (m).
const HANDLE := Vector2(0.08, 0.06)
## Abstand der Hände von den Ecken, wenn sie darunter fassen.
const INSET := 0.07
## Beide Hände seitlich an etwas, das man gerade nimmt oder absetzt.
const REACH := {"left": &"griff", "right": &"griff"}


static func weight(goods: Array[StringName]) -> float:
	var result := 0.0
	for good in goods:
		result += Goods.kilo(good)
	return result


## obst oder die Form der Verpackung (PackModels.LOOKS).
static func form(good: StringName) -> String:
	return PackModels.LOOKS.get(good, {}).get("form", "karton") if Goods.is_pack(good) else "obst"


## Die erste passende Zeile aus Balance.HOLDS, dazu layer: in welcher Lage Obstkisten man anfasst.
static func of(goods: Array[StringName]) -> Dictionary:
	var pose := _row(goods).duplicate()
	pose.layer = 0
	if goods and not Goods.is_pack(goods[0]):
		var high := (goods.size() + 1) / 2 * Goods.CRATE_SIZE.y
		var usual: float = pose.height
		pose.height = clampf(Balance.HOLD_TOP - high, Balance.HOLD_LOWEST, usual)
		pose.layer = clampi(roundi((usual - pose.height) / Goods.CRATE_SIZE.y), 0, (goods.size() - 1) / 2)
	return pose


static func _row(goods: Array[StringName]) -> Dictionary:
	if goods.is_empty():
		return Balance.HOLDS[-1]
	var kind := form(goods[0])
	var wide: float = Packs.CATALOG[goods[0]].size.x if Goods.is_pack(goods[0]) else Goods.CRATE_SIZE.z
	var heavy := weight(goods)
	for row: Dictionary in Balance.HOLDS:
		if (row.forms.is_empty() or kind in row.forms) and goods.size() <= row.most and heavy <= row.kg and wide <= row.wide:
			return row
	return Balance.HOLDS[-1]


## Obstkisten zwei hintereinander, dann die nächste Lage; Regalware griffweise übereinander.
static func places(goods: Array[StringName], pose: Dictionary) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	if goods.is_empty():
		return result
	if not Goods.is_pack(goods[0]):
		for i in goods.size():
			result.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, i / 2 * Goods.CRATE_SIZE.y, -pose.gap - Goods.CRATE_SIZE.x / 2 - i % 2 * (Goods.CRATE_SIZE.x + 0.01))))
		return result
	var y := 0.0
	var deep := 0.0
	for block: Array in _blocks(goods):
		var size: Vector3 = block[2].size
		for i: int in block[1]:
			result.append(Transform3D(Basis(Vector3.UP, 0.0 if size.x >= size.z else PI / 2), Vector3(0, y, 0)) * Transform3D(Basis.IDENTITY, Stack.cell(block[0], i) - block[2].get_center() * Vector3(1, 0, 1)))
		y += size.y
		deep = maxf(deep, minf(size.x, size.z))
	var part := minf(1.0, MOST_HIGH / y)
	for i in result.size():
		result[i] = Transform3D(Basis.from_scale(Vector3.ONE * part), Vector3(pose.side, 0, -pose.gap - deep * part / 2)) * result[i]
	return result


## Die unterste Kiste oder der unterste Griff: Daran halten die Hände.
static func box(goods: Array[StringName], pose: Dictionary) -> AABB:
	if goods.is_empty():
		return AABB()
	if not Goods.is_pack(goods[0]):
		var crate := Vector3(Goods.CRATE_SIZE.z, Goods.CRATE_SIZE.y, Goods.CRATE_SIZE.x)
		return AABB(Vector3(-crate.x / 2, pose.layer * crate.y, -pose.gap - crate.z), crate)
	var y := 0.0
	var deep := 0.0
	var lowest := Vector3.ZERO
	for block: Array in _blocks(goods):
		var size: Vector3 = block[2].size
		if y == 0.0:
			lowest = Vector3(maxf(size.x, size.z), size.y, minf(size.x, size.z))
		y += size.y
		deep = maxf(deep, minf(size.x, size.z))
	var part := minf(1.0, MOST_HIGH / y)
	return AABB(Vector3(pose.side - lowest.x * part / 2, 0, -pose.gap - (deep + lowest.z) * part / 2), lowest * part)


## Wo die Hände an held anliegen, [links, rechts].
static func hands(pose: Dictionary, held: AABB) -> Array[Dictionary]:
	return [_hand(pose.left, -1.0, held), _hand(pose.right, 1.0, held)]


static func _hand(grip: StringName, side: float, held: AABB) -> Dictionary:
	var middle := held.get_center()
	var edge := middle.x + side * held.size.x / 2
	match grip:
		&"griff":
			# Finger im Griffloch an der Stirnseite.
			return _rest(Vector3(edge, held.position.y + minf(HANDLE.x, held.size.y / 2), middle.z + HANDLE.y), Vector3(side, 0, 0), Vector3(0, -0.4, -1), 0.8)
		&"seite":
			# Flach an der Seite, bei Hohem weiter oben, die Fingerspitzen etwas nach unten um die Kante.
			return _rest(Vector3(edge, held.position.y + clampf(held.size.y * 0.55, 0.03, 0.26), middle.z + minf(held.size.z * 0.2, 0.06)), Vector3(side, 0, 0), Vector3(0, -0.25, -1), 0.0)
		&"kante":
			# Daumenballen an der Seite, Finger unter der unteren Kante.
			return _rest(Vector3(edge, held.position.y, middle.z + minf(held.size.z * 0.2, 0.06)), Vector3(side, -0.9, 0), Vector3(-side * 0.5, -0.5, -1), 0.0)
		&"unten":
			var x := middle.x + side * maxf(held.size.x / 2 - INSET, minf(held.size.x / 4, 0.06))
			return _rest(Vector3(x, held.position.y, middle.z + minf(held.size.z * 0.2, 0.08)), Vector3.DOWN, Vector3(-side * 0.15, 0, -1), 0.0)
		&"mitte":
			# Eine Hand trägt allein.
			return _rest(Vector3(middle.x + side * 0.02, held.position.y, middle.z), Vector3.DOWN, Vector3(-side * 0.5, 0, -1), 0.0)
		&"oben":
			# Hängt am gestreckten Arm, die Finger haken sich ein.
			return _rest(Vector3(middle.x, held.end.y, middle.z), Vector3(side, 0, 0), Vector3.DOWN, 0.9)
	return {}


static func _rest(at: Vector3, back: Vector3, fingers: Vector3, bend: float) -> Dictionary:
	var y := back.normalized()
	var z := -(fingers - y * fingers.dot(y)).normalized()
	return {"at": Transform3D(Basis(y.cross(z), y, z), at), "bend": bend}


## [Ware, Anzahl, Umriss] je Griff, von unten nach oben. Ein angebrochener Griff ist so breit wie das, was da ist.
static func _blocks(goods: Array[StringName]) -> Array[Array]:
	var result: Array[Array] = []
	var seen := {}
	for good in goods:
		if seen.has(good):
			continue
		seen[good] = true
		var left := goods.count(good)
		while left > 0:
			var many := mini(left, Goods.grip(good))
			var size: Vector3 = Packs.CATALOG[good].size
			var around := AABB(Stack.cell(good, 0) - Vector3(size.x / 2, 0, size.z / 2), size)
			for i in many:
				around = around.merge(AABB(Stack.cell(good, i) - Vector3(size.x / 2, 0, size.z / 2), size))
			result.append([good, many, around])
			left -= many
	return result
