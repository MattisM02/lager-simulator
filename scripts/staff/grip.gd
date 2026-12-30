class_name Grip
extends RefCounted
## Was eine Arbeitskraft in den Händen hat, vom Griff in die Palette bis zum Absetzen. Jede Kiste, die von einer Palette
## verschwindet, taucht im selben Bild an derselben Stelle in der Hand auf und umgekehrt.

enum Phase {NONE, REACH, LIFT, LOWER, RELEASE}

## Mitte der freien Hände neben dem Körper, von dort greifen sie los.
const AT_EASE := Vector3(0.26, 0.92, -0.16)

var who: Node3D
var goods: Array[StringName] = []
var phase := Phase.NONE

var _avatar: Avatar
## So viel lag auf der Palette, als er hinlangte.
var _stock := 0
## Bei wie vielen Packungen im Arm schon alles an seinem Platz ist, sonst -1.
var _calm := -1
## So hoch muss die Kiste über ihren Platz, um an den Nachbarn vorbeizukommen.
var _over := 0.0
var _nodes: Array[MeshInstance3D] = []
var _pose := {}
var _places: Array[Transform3D] = []
## Lage der Kisten auf der Palette, in der Welt, und in ihrem Raum: Sie kann inzwischen verrutschen.
var _there: Array[Transform3D] = []
var _pallet: Pallet
var _plan: Stack
var _wanted: Array[StringName] = []
var _part := 0.0
var _stoop := 0.0
var _deep := 0.0


func _init(member: Node3D, avatar: Avatar) -> void:
	who = member
	_avatar = avatar


func is_busy() -> bool:
	return phase != Phase.NONE


## Ist die Ware so weit angehoben oder schon abgestellt? Dann darf der Körper sich weiterdrehen.
func is_past(part: float) -> bool:
	return phase == Phase.RELEASE or phase == Phase.LIFT and _part > part


## Greift die obersten Kisten dieser Ware. false: Es sind nicht genug da.
func take(pallet: Pallet, amount: int, good: StringName) -> bool:
	if good == &"" and pallet.crates:
		good = pallet.crates[-1]
	var spots := _tops(pallet, amount, good)
	if spots.size() < amount or amount == 0:
		return false
	_pallet = pallet
	_wanted.clear()
	for i in amount:
		_wanted.append(good)
	_there = _by_unit(_wanted, spots)
	_stock = pallet.crates.size()
	_begin(Phase.REACH)
	return true


## Wo die obersten Kisten dieser Ware liegen.
static func _tops(pallet: Pallet, amount: int, good: StringName) -> Array[Transform3D]:
	var spots: Array[Transform3D] = []
	for i in range(pallet.crates.size() - 1, -1, -1):
		if spots.size() == amount:
			break
		if pallet.crates[i] == good:
			spots.push_front(pallet.global_transform * pallet._place_of(i))
	return spots


## Nimmt ein anderer ihm die oberste vor der Nase weg, langt er nach der nächsten.
func _follow(share: float) -> void:
	var spots := _tops(_pallet, _wanted.size(), _wanted[0])
	if spots.size() < _wanted.size():
		return
	var now := _by_unit(_wanted, spots)
	for i in now.size():
		_there[i] = _there[i].interpolate_with(now[i], share) if share < 1.0 else now[i]


## Setzt alles auf die nächsten freien Plätze. plan: der fertige Stapel, an dem sie sich orientiert.
func put(pallet: Pallet, plan: Stack = null) -> bool:
	var spots := _next_places(pallet, plan)
	if spots.size() < goods.size():
		return false
	_pallet = pallet
	_plan = plan
	_there = _by_unit(goods, spots)
	_over = _rise(pallet, _there[0])
	_begin(Phase.LOWER)
	return true


## Aus einem Platz je Packung einen je Umkarton oder Kiste: Man trägt und sieht nur ihn.
static func _by_unit(what: Array[StringName], spots: Array[Transform3D]) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	var first := 0
	for unit in Goods.units(what):
		result.append(spots[first])
		first += unit[1]
	return result


## Steht noch etwas im Griff nach einer Palette, die es nicht mehr gibt?
func has_lost() -> bool:
	return is_busy() and not is_instance_valid(_pallet)


## Lässt los, ohne etwas zu verbuchen: nur, wenn niemand hinsieht oder die Palette weg ist.
func let_go() -> void:
	phase = Phase.NONE
	goods.clear()
	_show()


func _begin(next: Phase) -> void:
	phase = next
	_part = 0.0
	_deep = who.to_local(_there[0].origin).y


func _next_places(pallet: Pallet, plan: Stack) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	var first := pallet.crates.size()
	var wood := pallet.global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * Pallet.SIZE.y)
	var stack := plan
	if stack == null and goods and Goods.is_pack(goods[0]):
		stack = pallet.stack.copy() if pallet.stack else Stack.new()
		var left := goods.size()
		while left > 0:
			var grip := mini(left, Goods.grip(goods[0]))
			if stack.place(goods[0], grip) == null:
				return result
			left -= grip
	if stack == null:
		if first + goods.size() > pallet.capacity():
			return result
		for i in goods.size():
			result.append(pallet.global_transform * pallet._place_of(first + i))
		return result
	var i := 0
	for piece in stack.pieces:
		for k in piece.count:
			if i >= first and result.size() < goods.size():
				result.append(wood * PackView.spot(piece))
			i += 1
	return result


## Ein Bild weiter. pace: so viel schneller als gemütlich.
func step(delta: float, pace := 1.0) -> void:
	if phase == Phase.NONE and goods.is_empty() and (_nodes.is_empty() or not _nodes[0].visible) and _stoop < 0.001 and _avatar.strain == 0.0:
		return
	if phase == Phase.REACH and is_instance_valid(_pallet) and _pallet.crates.size() != _stock:
		_follow(1.0 - exp(-12.0 * delta))
	if phase != Phase.NONE:
		_part += delta / maxf(Balance.CREW_GRIP[phase] / pace, _swing())
		if _part >= 1.0:
			_finish()
	var bends := phase != Phase.NONE and phase != Phase.RELEASE
	var low := clampf(1.0 - _deep / Balance.STOOP_FROM, 0.0, 1.0) * Balance.STOOP_MOST if bends else 0.0
	if phase == Phase.LIFT:
		low *= 1.0 - _part
	_stoop = lerpf(_stoop, low, 1.0 - exp(-Balance.STOOP_EASE * delta))
	_avatar.stoop = _stoop
	var lean: float = _pose.get("lean", 0.0) if goods else 0.0
	if bends:
		# Weit hinten auf der Palette: vorbeugen statt schweben lassen.
		var far := -who.to_local(_there[0].origin).z
		lean = -clampf((far - 0.5) * 0.5, 0.0, 0.3) * (1.0 - _part if phase == Phase.LIFT else 1.0)
	_avatar.strain = move_toward(_avatar.strain, lean, delta * 0.7)
	# Im Arm liegt alles still: Das muss nicht jedes Bild neu gerechnet werden.
	var now := goods.size() if phase == Phase.NONE and _stoop < 0.001 and _avatar.strain == lean else -1
	if now < 0 or now != _calm:
		_show()
	_calm = now


## So lange (s) braucht eine Kiste mindestens für ihren Weg: Weit hinten geholt, schwingt sie sonst zu schnell heran.
func _swing() -> float:
	if phase not in [Phase.LIFT, Phase.LOWER]:
		return 0.0
	var spot := who.to_local(_there[0].origin)
	var held: Vector3 = _places[0].origin + Vector3.UP * _pose.height
	var top: float = maxf(held.y, spot.y + _over)
	# Anteile und Beiwert 1,5 kommen von den Kurven in _between: So schnell ist es in deren Mitte.
	var across := Vector2(spot.x - held.x, spot.z - held.z).length() / 0.76
	var up: float = (top - spot.y) / clampf(0.4 + top - spot.y - _over, 0.4, 0.9)
	var down: float = (top - held.y) / 0.45
	return 1.5 * Vector2(across, maxf(up, down)).length() / Balance.CREW_CRATE_PACE


func _finish() -> void:
	match phase:
		Phase.REACH:
			if not is_instance_valid(_pallet) or _pallet.contents().get(_wanted[0], 0) < _wanted.size():
				let_go()
				return
			_follow(1.0)
			for good in _wanted:
				_pallet.remove_crate(good)
			goods.assign(_wanted)
			_pose = HoldPose.of(goods)
			_places = HoldPose.places(goods, _pose)
			Noises.play(who, &"staff_grab", who.global_position + Vector3.UP * _pose.height)
			_part = 0.0
			phase = Phase.LIFT
			_over = _rise(_pallet, _there[0])
		Phase.LIFT:
			phase = Phase.NONE
		Phase.LOWER:
			if not is_instance_valid(_pallet):
				phase = Phase.NONE
				return
			if _plan:
				_pallet.show_part(_plan, _pallet.crates.size() + goods.size())
			else:
				_pallet.add_crates(goods[0], goods.size())
			goods.clear()
			Noises.play(who, &"staff_put", _there[0].origin)
			_part = 0.0
			phase = Phase.RELEASE
		Phase.RELEASE:
			phase = Phase.NONE


## Kisten und Hände dorthin, wo sie gerade sind.
func _show() -> void:
	var home := who.global_transform.affine_inverse()
	var way := smoothstep(0.0, 1.0, _part)
	var units := Goods.units(goods)
	while _nodes.size() < units.size():
		var node := MeshInstance3D.new()
		node.layers = Layers.INDOOR
		who.add_child(node)
		_nodes.append(node)
	for i in _nodes.size():
		_nodes[i].visible = i < units.size()
	var held: Array[Transform3D] = []
	for i in units.size():
		var at := _places[i].translated(Vector3.UP * _pose.height)
		if phase == Phase.LIFT or phase == Phase.LOWER:
			var spot := home * _there[i]
			at = _between(spot, at, _part if phase == Phase.LIFT else 1.0 - _part, _over)
		held.append(at)
		_nodes[i].mesh = Goods.unit_mesh(units[i][0], units[i][1])
		_nodes[i].transform = at
	_avatar.hugs = goods and Goods.is_pack(goods[0]) and phase == Phase.NONE
	if goods.is_empty() and phase == Phase.NONE:
		return
	var arms: Array[Dictionary] = []
	if goods:
		arms = HoldPose.hands(_pose, HoldPose.box(goods, _pose))
		var lag: Vector3 = held[0].origin - _places[0].origin
		for arm in arms:
			if arm:
				arm.at = (arm.at as Transform3D).translated(lag)
	if phase != Phase.NONE:
		var near := HoldPose.hands(HoldPose.PULL, _box_of(held if goods else _local(home)))
		# Beim Greifen und Absetzen liegen die Hände an den Seiten, im Arm so, wie die Haltung es will.
		var share := 1.0 if goods.is_empty() else 1.0 - way if phase == Phase.LIFT else way
		var loose := 1.0 - way if phase == Phase.REACH else way if phase == Phase.RELEASE else 0.0
		for i in 2:
			var at: Transform3D = near[i].at
			var bend: float = near[i].bend
			if goods and arms[i]:
				at = (arms[i].at as Transform3D).interpolate_with(at, share)
				bend = lerpf(arms[i].bend, bend, share)
			if goods:
				at.origin = _onto(held, units, at.origin)
			at.origin = at.origin.lerp(AT_EASE * Vector3(-1.0 if i == 0 else 1.0, 1, 1), loose)
			# Im Bogen von oben, nicht durch die Kisten davor.
			at.origin.y += sin(loose * PI) * 0.18
			near[i] = {"at": at, "bend": bend}
		arms = near
	_avatar.hold(arms)


## Der Weg der Kiste vom Stapel (0) in den Arm (1): über die Nachbarn heben, frei ziehen, dann drehen und senken. Geradewegs
## ginge sie durch die Kisten darunter und daneben. over: So hoch ragen die Nachbarn über ihren Platz.
static func _between(spot: Transform3D, held: Transform3D, share: float, over: float) -> Transform3D:
	var top := maxf(held.origin.y, spot.origin.y + over)
	var across := smoothstep(0.12, 0.88, share)
	var at := spot.interpolate_with(held, smoothstep(0.45, 1.0, share))
	at.origin = spot.origin.lerp(held.origin, across)
	at.origin.y = lerpf(lerpf(spot.origin.y, top, smoothstep(0.0, clampf(0.4 + top - spot.origin.y - over, 0.4, 0.9), share)), held.origin.y, smoothstep(0.55, 1.0, share))
	return at


## Wie weit die Kisten, die liegen bleiben, neben diesem Platz hochragen (m), samt etwas Luft.
static func _rise(pallet: Pallet, spot: Transform3D) -> float:
	var up := 0.0
	for i in pallet.crates.size():
		var at := pallet.global_transform * pallet._place_of(i)
		var good := pallet.crates[i]
		var top := at.origin.y + Goods.unit_size(good, Goods.unit(good)).y - spot.origin.y
		if top > 0.02 and top < 0.45 and at.origin.distance_to(spot.origin) > 0.05:
			up = maxf(up, top)
	return up + 0.03


## Die Hand bleibt an der Ware, auch wenn sie sich beim Anheben dreht.
static func _onto(held: Array[Transform3D], units: Array[Array], hand: Vector3) -> Vector3:
	var best := hand
	var least := INF
	for i in held.size():
		var size := Goods.unit_size(units[i][0], units[i][1])
		var local := held[i].affine_inverse() * hand
		var on := held[i] * local.clamp(Vector3(-size.x / 2, 0, -size.z / 2), Vector3(size.x / 2, size.y, size.z / 2))
		if on.distance_to(hand) < least:
			least = on.distance_to(hand)
			best = on
	return best


func _local(home: Transform3D) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for at in _there:
		result.append(home * at)
	return result


## Umriss der Kisten im Raum der Figur, höchstens so breit, wie die Arme reichen.
func _box_of(places: Array[Transform3D]) -> AABB:
	var units := Goods.units(goods if goods else _wanted)
	var result := AABB()
	for i in places.size():
		var size := Goods.unit_size(units[i][0], units[i][1]) if i < units.size() else Goods.CRATE_SIZE
		var one := places[i] * AABB(Vector3(-size.x / 2, 0, -size.z / 2), size)
		result = result.merge(one) if i else one
	var middle := result.get_center()
	var wide := minf(result.size.x, Balance.CREW_SPAN)
	return AABB(Vector3(middle.x - wide / 2, result.position.y, result.position.z), Vector3(wide, result.size.y, result.size.z))


## Lädt jemand noch etwas oder hat er etwas im Arm?
func uses_hands() -> bool:
	return phase != Phase.NONE or not goods.is_empty()
