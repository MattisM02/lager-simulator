class_name Picking
extends RefCounted
## Ein Auftrag aus der Sicht dessen, der ihn packt: leere Palette holen, von Quelle zu Quelle ziehen, packen, an die Rampe
## stellen. Plant immer nur das nächste Stück und sieht vorher nach, was wirklich da ist: Geht eines schief, geht es weiter.

## Seitlich versetzt halten, wenn genau vor der Ware kein Platz ist (m).
const SHIFTS: Array[float] = [0.0, 0.9, -0.9, 1.8, -1.8]
## Abstand der gezogenen Palette von der Ware, dazwischen steht man.
const AISLE := 0.95

var game: Game
var who: CrewMember
var order: Order
var jack: Vehicle
var pallet: Pallet
## So steht die Ware am Ende darauf, und in dieser Reihenfolge kommt sie dorthin.
var plan: Stack
var goods: Array[StringName] = []
## Steht fertig an der Rampe.
var delivered := false
## Warum es gerade nicht weitergeht, siehe Duty; leer, wenn alles läuft.
var stuck := &""

var _pause := 0.0
var _backs_off := false
var _from: Pallet


## So weit vor dem Gerät geht, wer es zieht, mindestens.
const STANDS := 1.4


func _init(for_game: Game, member: CrewMember, vehicle: Vehicle, task: Order) -> void:
	game = for_game
	who = member
	jack = vehicle
	order = task
	if order.is_stacked():
		plan = Stack.pack(order.lines)
		goods = plan.flat()
	else:
		for good: StringName in order.lines:
			for i in order.lines[good]:
				goods.append(good)


## Schon entnommen: auf der Palette oder in den Händen.
func picked() -> Dictionary:
	var result: Dictionary = pallet.contents().duplicate() if is_instance_valid(pallet) else {}
	for good in who.grip.goods:
		result[good] = result.get(good, 0) + 1
	return result


func part() -> float:
	if delivered:
		return 1.0
	return 0.05 + 0.85 * (pallet.crates.size() / float(maxi(goods.size(), 1)) if is_instance_valid(pallet) else 0.0)


func step(delta: float) -> void:
	_pause -= delta
	if delivered or who.duty or _pause > 0.0 or not who.lanes.is_usable():
		return
	var duty := _next()
	if duty == null:
		_pause = Balance.CREW_THINKS
		return
	duty.stays = true
	who.give(duty)


## Ein Stück ist zu Ende.
func note(duty: Duty, reason: StringName) -> void:
	stuck = &"" if reason == Duty.DONE else reason
	if reason != Duty.DONE:
		_pause = Balance.CREW_THINKS
		_backs_off = reason == Duty.NO_WAY and duty.kind != &"zurueck"
	elif duty.kind == &"abgeben":
		delivered = true
	if is_instance_valid(_from) and _from.crates.is_empty() and not game.flow.keeps_empty(_from):
		# Solange kein Stapler Leere holt, räumt sie weg, wer sie geleert hat.
		game.tidy(_from)
	_from = null


func _next() -> Duty:
	if _backs_off:
		# Verkeilt: erst einmal Platz machen.
		_backs_off = false
		return Duty.new(&"zurueck", order).mount(jack).drive(who.home)
	if not who.errand.rides():
		# Erst ans Gerät, dann anstellen: So hält niemand den Platz am Stapel frei, der noch weit weg ist.
		return Duty.new(&"losgehen", order).mount(jack)
	if not is_instance_valid(pallet):
		return _fetch_empty()
	if jack.load_pallet != pallet:
		return Duty.new(&"holen", order).mount(jack).grab(pallet) if _is_my_turn(pallet.global_position) else null
	var there := pallet.crates.size()
	if there >= goods.size():
		return _deliver()
	return _pick(there)


## Am Stapel ist nur für einen Platz, die anderen warten bei ihrem Gerät.
func _is_my_turn(at: Vector3) -> bool:
	for other in game.crew.members():
		if other != who and other.duty and other.duty.kind == &"holen" and other.picking and is_instance_valid(other.picking.pallet) and other.jack.load_pallet != other.picking.pallet and other.picking.pallet.global_position.distance_to(at) < 3.0:
			stuck = Duty.NO_SPACE
			return false
	return true


## Die unterste vom Stapel; er ist nie leer.
func _fetch_empty() -> Duty:
	var stacks := game.hall.empty_stacks()
	stacks.sort_custom(func(one: Transform3D, other: Transform3D) -> bool:
		return one.origin.distance_squared_to(jack.position) < other.origin.distance_squared_to(jack.position))
	stacks = stacks.filter(func(stack: Transform3D) -> bool: return _is_my_turn(stack.origin))
	if stacks.is_empty():
		return null
	pallet = Pallet.create()
	game.add_child(pallet)
	pallet.global_transform = stacks[0]
	# Sie gehört dem Personal: nicht greifbar, nicht im Bestand.
	pallet.remove_from_group("pallets")
	pallet.set_carried(true)
	return Duty.new(&"holen", order).mount(jack).grab(pallet)


## So viele der nächsten Kisten, wie man auf einmal trägt.
func _handful(from: int) -> int:
	var good := goods[from]
	if plan == null:
		var count := 0
		while from + count < goods.size() and goods[from + count] == good and count < CrewMember.HANDFUL:
			count += 1
		return count
	var before := 0
	var result := 0
	var high := 0.0
	for piece in plan.pieces:
		if before >= from:
			var size := Stack.block(good, piece.count).y
			if piece.good != good or result and high + size > HoldPose.MOST_HIGH:
				break
			result += piece.count
			high += size
		before += piece.count
	return maxi(result, 1)


## Von unten: Was oben liegt, holt der Stapler herunter.
func _source(good: StringName, amount: int) -> Pallet:
	var best: Pallet = null
	var least := INF
	for found in game.pick_sources(good):
		if not is_within_reach(found) or found.contents().get(good, 0) < mini(amount, order.lines[good]):
			continue
		# Angebrochene zuerst, sonst die nächste.
		var far := found.global_position.distance_to(jack.position) + found.crates.size() * 0.1
		if far < least:
			least = far
			best = found
	return best


static func is_within_reach(found: Pallet) -> bool:
	return found.global_position.y < Balance.CREW_REACH


func _pick(there: int) -> Duty:
	var good := goods[there]
	var amount := _handful(there)
	var source := _source(good, amount)
	if source == null:
		stuck = Duty.NO_GOODS
		return null
	var stop := _stop_beside(source)
	if stop.is_empty():
		stuck = Duty.NO_WAY
		return null
	stuck = &""
	_from = source
	var duty := Duty.new(&"packen", order).mount(jack)
	if jack.position.distance_to(stop.at) > 0.3:
		duty.drive(stop.at, stop.look)
	# Alles, was hier liegt, in einem Halt.
	var left: int = source.contents().get(good, 0)
	while there < goods.size() and goods[there] == good:
		amount = _handful(there)
		if amount > left:
			break
		duty.take(source, amount, good).put(pallet, plan)
		there += amount
		left -= amount
	return duty


## Wo das Gerät hält, damit seine Palette neben der Ware steht und man dazwischen Platz hat: {at, look}.
func _stop_beside(source: Pallet) -> Dictionary:
	var best := {}
	var least := INF
	var sides: Array[Vector3] = [Vector3(0, 0, 1), Vector3(0, 0, -1)]
	if source.rack == null:
		sides += [Vector3(1, 0, 0), Vector3(-1, 0, 0)] as Array[Vector3]
	for side in sides:
		var out := (source.global_basis * side).normalized()
		var along := out.cross(Vector3.UP)
		var half := Pallet.SIZE.z / 2 if side.z != 0.0 else Pallet.SIZE.x / 2
		var middle := source.global_position * Vector3(1, 0, 1) + out * (half + AISLE + Pallet.SIZE.x / 2)
		for shift in SHIFTS:
			for way: float in [1.0, -1.0]:
				var back := along * way
				var at := middle + along * shift - back * jack.load_z
				if not who.lanes.is_free(at) or not who.lanes.is_free(middle + along * shift) or not who.lanes.is_free(at - back * STANDS) or _is_taken(at, middle + along * shift):
					continue
				var from := at - jack.position
				# Am liebsten so, wie er ohnehin ankommt: Wenden schwenkt im Gang weit aus.
				var far := from.length() + absf(shift) * 2.0 + 3.0 * (1.0 + from.normalized().dot(back))
				if from.length() < 0.3:
					# Steht schon richtig.
					far = -1.0
				if far < least:
					least = far
					best = {"at": at, "look": at - back}
	return best


## Steht dort schon ein anderer?
func _is_taken(at: Vector3, load: Vector3) -> bool:
	for block in who.around.blocks:
		if block.thing != jack and block.thing != pallet and not block.drives and minf(block.gap(Surroundings.flat(at)), block.gap(Surroundings.flat(load))) < 0.6:
			return true
	return false


func _deliver() -> Duty:
	if Flow.dispatch:
		# Der BT holt sie von hier. Der eigene Platz zuerst, sonst irgendein freier.
		var own: int = game.flow.claim_bay(order.helper)
		var bays: Array = [own] + range(Flow.room(Flow.VERSAND)).filter(func(i: int) -> bool: return i != own and i not in Flow.bays.values())
		for i: int in bays:
			var place := Transform3D(Basis.IDENTITY, Flow.slot(Flow.VERSAND, i))
			if game.crew.is_bay_free(place, who):
				Flow.bays[order.helper] = i
				return Duty.new(&"abgeben", order).mount(jack).set_down(place)
		stuck = Duty.NO_SPACE
		return null
	for i in Crew.BAYS:
		var place := Crew.bay_place(order.lane, i)
		if game.crew.is_bay_free(place, who):
			return Duty.new(&"abgeben", order).mount(jack).set_down(place)
	stuck = Duty.NO_SPACE
	return null
