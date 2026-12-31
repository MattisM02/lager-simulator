class_name Picking
extends RefCounted
## Ein Auftrag aus der Sicht dessen, der ihn packt: leere Palette holen, von Quelle zu Quelle ziehen, packen, an die Rampe
## stellen. Plant immer nur das nächste Stück und sieht vorher nach, was wirklich da ist: Geht eines schief, geht es weiter.

## Seitlich versetzt halten, wenn genau vor der Ware kein Platz ist (m).
const SHIFTS: Array[float] = [0.0, 0.9, -0.9, 1.8, -1.8, 2.7, -2.7]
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
var _checks := 0.0
var _hard_bays: Array[int] = []
var _backs_off := false
var _from: Pallet
## Der Halteplatz, der ihm gerade gehört: wo Gerät, Last und Person stehen. Kein anderer steuert ihn an.
var claim: Array[Vector3] = []
## Jedes Mal, wenn ein Packer neu planen musste. Nur zum Nachsehen: Im besten Fall bleibt das leer.
static var replanned: Array[String] = []
## So lange (s) geht nichts voran, bei wie vielen Packungen, und wie nah (m) er der Ware dabei schon war.
var _idle := 0.0
var _count := 0
var _nearest := INF
## Wie oft er bei dieser Ware schon neu geplant hat, und wo er nicht noch einmal hält.
var _plans := 0
var _shuns: Array[Vector3] = []
## So lange (s) ist bei dieser Ware schon jeder Halteplatz besetzt, und ob er nur deshalb zu Fuß geht.
var _queued := 0.0
var _walks_meanwhile := false
var _comes_close := false
## Dort wartet er mit dem Gerät auf einen Halteplatz. Kein anderer stellt sich dazu.
var waits_at := Vector3.INF
## So lange (s) wartet er schon auf einen Platz.
var waits := 0.0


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


## Einer muss weichen: erst Platz machen, dann neu ansetzen.
func make_room() -> void:
	waits = 0.0
	_backs_off = true
	claim.clear()
	if who.duty:
		who.errand.restart()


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
	_watch(delta)
	# Wer für eine Leerpalette ansteht, steht bei sich zu Hause und niemandem im Weg.
	waits = waits + delta if stuck == Duty.NO_SPACE and who.duty == null and is_instance_valid(pallet) else 0.0
	if _is_outrun():
		who.drop_duty()
	if who.duty and who.duty.kind == &"parken" and not is_instance_valid(pallet) and Engine.get_physics_frames() % 30 == 0 and _may_fetch():
		# Er fährt noch heim, und ein Leerstapel ist frei: gleich dorthin.
		who.duty.stays = true
		who.drop_duty()
	if delivered or who.duty or _pause > 0.0 or not who.lanes.is_usable():
		return
	var duty := _next()
	if duty == null:
		_pause = Balance.CREW_THINKS
		return
	duty.stays = true
	who.give(duty)


## Das Auffangnetz: Hat er lange nichts gepackt, plant er neu.
func _watch(delta: float) -> void:
	if delivered or not is_instance_valid(pallet) or jack.load_pallet != pallet or pallet.crates.size() >= goods.size():
		_idle = 0.0
		return
	if pallet.crates.size() != _count:
		# Zu Fuß bringt er alles von derselben Ware, danach versucht er es wieder mit dem Gerät.
		if goods[_count] != goods[pallet.crates.size()]:
			_plans = 0
			_shuns.clear()
			_walks_meanwhile = false
			_comes_close = false
		_count = pallet.crates.size()
		_queued = 0.0
		_nearest = INF
		_idle = 0.0
	if stuck == Duty.NO_SPACE and who.duty == null and _plans < 2:
		# Er wartet nur, bis ein anderer fertig ist. Das ist kein Klemmen, bis zur Obergrenze.
		_queued += delta
		if _queued > Balance.CREW_QUEUES:
			_queued = 0.0
			_walks_meanwhile = true
			_plans = 1
			_replan()
		return
	_idle += delta
	_checks -= delta
	if _checks > 0.0:
		return
	_checks = 1.0
	var source := _source(goods[_count])
	if source == null and who.grip.goods.is_empty():
		# Es fehlt Ware, da hilft kein anderer Plan.
		_idle = 0.0
		return
	if source and jack.position.distance_to(source.global_position) < _nearest - 1.0:
		_nearest = jack.position.distance_to(source.global_position)
		_idle = 0.0
	# Zu Fuß durch die halbe Halle und zurück dauert länger, das bricht er nicht ab.
	if _idle > Balance.CREW_REPLANS * (4.0 if _plans > 1 else 1.0):
		_replan()


func _replan() -> void:
	_idle = 0.0
	_plans += 1
	replanned.append("%s #%d %s %d/%d %s %s %s" % [who.nickname, order.number, goods[_count], _count, goods.size(),
			"walk" if _plans > 1 else "stop", stuck, jack.position.snappedf(0.1)])
	if claim:
		_shuns.append(claim[0])
	claim.clear()
	waits = 0.0
	if who.duty:
		who.errand.restart()
	# Zu Fuß bleibt das Gerät, wo es ist.
	_backs_off = _plans == 1
	_pause = 0.0


## Ein Stück ist zu Ende.
func note(duty: Duty, reason: StringName) -> void:
	stuck = &"" if reason == Duty.DONE else reason
	if reason != Duty.DONE:
		_pause = Balance.CREW_THINKS
		_backs_off = reason == Duty.NO_WAY and duty.kind != &"zurueck"
		if duty.kind == &"abgeben" and Flow.bays.has(order.helper):
			_hard_bays.append(Flow.bays[order.helper])
	elif duty.kind == &"abgeben":
		delivered = true
		_hard_bays.clear()
	elif duty.kind == &"zurueck":
		# Erst die anderen vorbeilassen.
		_pause = Balance.CREW_JAM.pause
	if is_instance_valid(_from) and _from.crates.is_empty() and not game.flow.keeps_empty(_from):
		# Solange kein Stapler Leere holt, räumt sie weg, wer sie geleert hat.
		game.tidy(_from)
	_from = null
	if duty.kind == &"packen":
		claim.clear()


func _next() -> Duty:
	if _plans > 1 and is_instance_valid(pallet) and jack.load_pallet == pallet and pallet.crates.size() < goods.size():
		# Zu Fuß geht alles ohne das Gerät, sonst käme er hier nie weiter, wenn er gerade nicht an die Deichsel kommt.
		_backs_off = false
		return _pick(pallet.crates.size())
	if _backs_off:
		# Verkeilt: erst einmal Platz machen.
		_backs_off = false
		return Duty.new(&"zurueck", order).mount(jack).drive(game.crew.way_out(who))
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


## Am Stapel ist nur für einen Platz, die anderen warten bei ihrem Gerät. Wer deutlich früher oder später dort ist, stört nicht:
## Sonst sperrt einer, der noch quer durch die Halle muss, den Stapel für alle daneben.
func _is_my_turn(at: Vector3) -> bool:
	for other in game.crew.members():
		if other == who or other.duty == null or other.duty.kind != &"holen" or other.picking == null or not is_instance_valid(other.picking.pallet):
			continue
		if other.jack.load_pallet == other.picking.pallet or other.picking.pallet.global_position.distance_to(at) > 3.0:
			continue
		if absf(other.jack.position.distance_to(at) - jack.position.distance_to(at)) < Balance.CREW_APART_AT_STACK:
			stuck = Duty.NO_SPACE
			return false
	return true


func _may_fetch() -> bool:
	return game.hall.empty_stacks().any(func(stack: Transform3D) -> bool: return _is_my_turn(stack.origin))


## Die unterste vom Stapel; er ist nie leer.
func _fetch_empty() -> Duty:
	var stacks := game.hall.empty_stacks()
	stacks.sort_custom(func(one: Transform3D, other: Transform3D) -> bool:
		return one.origin.distance_squared_to(jack.position) < other.origin.distance_squared_to(jack.position))
	stacks = stacks.filter(func(stack: Transform3D) -> bool: return _is_my_turn(stack.origin))
	if stacks.is_empty():
		# Warten kann er bei den Stapeln, nicht am Versand.
		return Duty.new(&"parken", order).mount(jack).drive(who.home) if jack.position.distance_to(who.home) > Balance.CREW_APART_AT_STACK else null
	pallet = Pallet.create()
	pallet.by_crew = true
	game.add_child(pallet)
	pallet.global_transform = stacks[0]
	# Sie gehört dem Personal: nicht greifbar, nicht im Bestand.
	pallet.remove_from_group("pallets")
	pallet.set_carried(true)
	return Duty.new(&"holen", order).mount(jack).grab(pallet)


## So viele Packungen gehören von hier an noch in denselben Umkarton. Obst: immer eine Kiste.
func _unit_at(there: int) -> int:
	if plan == null:
		return 1
	for piece in plan.pieces:
		if there < piece.count:
			return piece.count - there
		there -= piece.count
	return 1


## Von unten: Was oben liegt, holt der Stapler herunter.
func _source(good: StringName) -> Pallet:
	var all := _sources(good)
	return all[0] if all else null


## Alles, woraus er diese Ware greifen kann: Angebrochene zuerst, sonst die nächste.
func _sources(good: StringName) -> Array[Pallet]:
	var ways := {}
	for found in game.pick_sources(good):
		if is_within_reach(found) and good in found.crates:
			ways[found] = found.global_position.distance_to(jack.position) + found.crates.size() * 0.1
	var result: Array[Pallet] = []
	result.assign(ways.keys())
	result.sort_custom(func(one: Pallet, other: Pallet) -> bool: return ways[one] < ways[other])
	return result


static func is_within_reach(found: Pallet) -> bool:
	return found.global_position.y < Balance.CREW_REACH


func _pick(there: int) -> Duty:
	var good := goods[there]
	var sources := _sources(good)
	if sources.is_empty():
		stuck = Duty.NO_GOODS
		return null
	var source := sources[0]
	var walks := _plans > 1
	var stop := {}
	if not walks or _walks_meanwhile:
		# Ist vor der einen kein Platz, nimmt er dieselbe Ware von der nächsten.
		for other in sources:
			stop = _stop_beside(other)
			if stop:
				source = other
				break
	if walks and _walks_meanwhile and not stop.is_empty():
		# Der Platz ist frei geworden: weiter mit dem Gerät.
		_plans = 0
		_walks_meanwhile = false
		walks = false
	if walks and _walks_meanwhile and not _comes_close and (jack.position.distance_to(source.global_position) > Balance.CREW_WALKS_FAR or Crew.is_before_a_rack(game, jack.position)):
		# Nicht quer durch die Halle tragen, und mit dem Gerät niemandem den Halteplatz nehmen: einmal je Ware
		# stellt er es in der Nähe ab, ein paar Meter vor dem Regal.
		return _come_close(source)
	if stop.is_empty() and not walks:
		if not _comes_close and (jack.position.distance_to(source.global_position) > Balance.CREW_WALKS_FAR or Crew.is_before_a_rack(game, jack.position)):
			# Gewartet wird bei der Ware, aber nicht in der Gasse: Dort käme der Stapler nicht heraus. Am Stapel stünde er dem
			# Nächsten im Weg und hätte die Fahrt noch vor sich.
			return _come_close(source)
		stuck = Duty.NO_SPACE
		return null
	waits_at = Vector3.INF
	claim.assign(stop.get("stands", []))
	for other in game.crew.members():
		# Wer noch weit weg ist, sucht sich nachher einen anderen Platz.
		if other != who and other.picking and other.picking != self and _is_near(claim, other.picking.claim):
			other.picking.claim.clear()
	stuck = &""
	_from = source
	var duty := Duty.new(&"packen", order)
	if not walks:
		duty.mount(jack)
	if not walks and jack.position.distance_to(stop.at) > 0.3:
		duty.drive(stop.at, stop.look)
	# Alles, was hier liegt, in einem Halt, Einheit für Einheit.
	var left: int = source.contents().get(good, 0)
	while there < goods.size() and goods[there] == good and left > 0:
		var many := mini(_unit_at(there), left)
		duty.take(source, many, good).put(pallet, plan)
		there += many
		left -= many
		if walks and _walks_meanwhile:
			# Nach jedem Gang sieht er nach, ob der Platz inzwischen frei ist.
			break
	return duty


func _come_close(source: Pallet) -> Duty:
	_comes_close = true
	waits_at = game.crew.free_floor(source.global_position, 3.0, true).origin
	return Duty.new(&"heran", order).mount(jack).drive(waits_at)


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
		var trips := {}
		for shift in SHIFTS:
			for way: float in [1.0, -1.0]:
				var back := along * way
				var at := middle + along * shift - back * jack.load_z
				if not who.lanes.is_free(at) or not who.lanes.is_free(middle + along * shift) or not who.lanes.is_free(at - back * STANDS) or _is_taken(at, middle + along * shift):
					continue
				var stands: Array[Vector3] = [at, middle + along * shift, at - back * STANDS]
				if _is_claimed(stands) or _shuns.any(func(place: Vector3) -> bool: return place.distance_to(at) < 0.5):
					continue
				if not trips.has(way):
					trips[way] = _trip(at)
				var trip: Dictionary = trips[way]
				if trip.shut and at.distance_to(jack.position) > 0.3:
					continue
				# Am liebsten so, wie er ohnehin ankommt: Wenden schwenkt im Gang weit aus.
				var far: float = trip.far + absf(shift) * 2.0 + 4.0 * (1.0 + trip.comes.dot(back))
				if at.distance_to(jack.position) < 0.3:
					# Steht schon richtig.
					far = -1.0
				if far < least:
					least = far
					best = {"at": at, "look": at - back, "stands": stands}
	return best


## Wie weit es dorthin ist, und aus welcher Richtung er ankommt. Um ein Regal herum ist das eine andere als die Luftlinie.
## shut: Unterwegs arbeitet ein Stapler am Regal, an ihm kommt in der Gasse niemand vorbei.
func _trip(at: Vector3) -> Dictionary:
	var way := who.lanes.path(jack.position, at)
	var far := 0.0
	var comes := Vector3.ZERO
	var shut := false
	var busy := game.stowers().filter(func(stower: Stower) -> bool: return stower.is_at_a_rack()).map(func(stower: Stower) -> Vector3: return stower.truck.position)
	for i in range(1, way.size()):
		var leg := (way[i] - way[i - 1]) * Vector3(1, 0, 1)
		shut = shut or busy.any(func(there: Vector3) -> bool:
			return Geometry3D.get_closest_point_to_segment(there, way[i - 1], way[i]).distance_to(there) < Balance.CREW_STAND_GAP)
		far += leg.length()
		if leg.length() > 0.5:
			comes = leg.normalized()
	return {"far": far, "comes": comes, "shut": shut}


## Will dort schon ein anderer halten?
func _is_claimed(stands: Array[Vector3]) -> bool:
	var far := jack.position.distance_to(stands[0])
	for stower in game.stowers():
		if _is_near(stands, stower.claims()) and _counts(stower.truck.position.distance_to(stands[0]), far):
			return true
	for other in game.crew.members():
		if other == who or other.picking == null or other.picking == self:
			continue
		if _is_near(stands, other.picking.claim) and _counts(other.jack.position.distance_to(stands[0]), far):
			return true
	return false


static func _is_near(stands: Array[Vector3], theirs: Array[Vector3]) -> bool:
	return theirs.any(func(there: Vector3) -> bool: return stands.any(func(at: Vector3) -> bool: return at.distance_to(there) < Balance.CREW_STAND_GAP))


## Wer noch weit weg ist, hält niemandem den Platz frei, der näher dran ist.
static func _counts(theirs: float, own: float) -> bool:
	return theirs < Balance.CREW_CLAIMS or theirs <= own


## Ein anderer war schneller an seinem Halteplatz. Ist er fast da, sucht er sich einen neuen.
func _is_outrun() -> bool:
	return who.duty != null and who.duty.kind == &"packen" and claim.is_empty() and _plans < 2 and who.grip.goods.is_empty() \
			and is_instance_valid(_from) and jack.position.distance_to(_from.global_position) < Balance.CREW_CLAIMS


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
		# Wohin er schon einmal nicht kam, dorthin erst wieder, wenn sonst nichts frei ist.
		bays = bays.filter(func(i: int) -> bool: return i not in _hard_bays) + bays.filter(func(i: int) -> bool: return i in _hard_bays)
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
