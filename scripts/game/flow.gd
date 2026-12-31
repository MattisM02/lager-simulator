class_name Flow
extends RefCounted
## Die Kette des Lagers als Daten: Stationen, Arbeit dazwischen, Phase und der eine Engpass.
## Warenannahme -> (BT) -> Sonstige ab -> (Stapler) -> Reserve oben -> (Stapler) -> Greifplatz unten
## -> (Kommissionierer) -> Versandstellplatz -> (BT) -> Warenabgabe. Geld gibt es erst dort.
##
## Schnittstelle für alle Zweige, erreichbar als game.flow:
## - Halle: Flow.areas setzen (Sonstige ab, Versandstellplatz) und am Boden zeigen.
## - Personal: open(), next_work(), take(), finish(), backlog(), why_waiting(); people und acts setzen.
## - Oberfläche: phase, next_phase(), stations(), bottleneck(), report(), gaps.
## Gerechnet wird nur hier. Welt und Anzeige lesen dieselben Daten.

signal phase_changed(phase: int)
## Die bremsende Station hat gewechselt, &"" = keine.
signal bottleneck_changed(id: StringName)
signal work_done(work: Work)

# --- Stationen, in der Reihenfolge der Kette ---
const ANNAHME := &"annahme"
## Bereitstellplatz „Sonstige ab“.
const BEREIT := &"bereit"
const RESERVE := &"reserve"
const GREIFPLATZ := &"greifplatz"
const PACKEN := &"packen"
const VERSAND := &"versand"
const ABGABE := &"abgabe"
const CHAIN: Array[StringName] = [ANNAHME, BEREIT, RESERVE, GREIFPLATZ, PACKEN, VERSAND, ABGABE]

# --- Aufgaben: Arbeit zwischen zwei Stationen, und welche Rolle sie macht ---
const HOLEN := &"annahme"
const EINLAGERN := &"einlagern"
const NACHSTELLEN := &"nachstellen"
const KOMMISSIONIEREN := &"packen"
const VERLADEN := &"verladen"
## Leere Paletten von den Greifplätzen holen: gehört zum Nachstellen, lässt sich in acts aber einzeln schalten.
const LEERGUT := &"leergut"
const TASKS := {
	HOLEN: {"from": ANNAHME, "to": BEREIT, "role": &"bt"},
	EINLAGERN: {"from": BEREIT, "to": RESERVE, "role": &"stapler"},
	NACHSTELLEN: {"from": RESERVE, "to": GREIFPLATZ, "role": &"stapler"},
	KOMMISSIONIEREN: {"from": GREIFPLATZ, "to": VERSAND, "role": &"kommissionierer"},
	VERLADEN: {"from": VERSAND, "to": ABGABE, "role": &"bt"},
}
## Welche Einträge aus Balance.ROLES zu einer Rolle zählen.
const ROLES := {
	&"kommissionierer": [&"kommi_hand", &"personal", &"kommi_doppel", &"kuehl_profi"],
	&"stapler": [&"fahrer_stapler"],
	&"bt": [&"fahrer_bt"],
}

# --- Zustand einer Station ---
const CALM := 0
const TIGHT := 1
const STUCK := 2
## Wer eine Arbeit hat: −1 niemand, −2 der Spieler, ab 0 eine Arbeitskraft, ab 100 ein Fahrer ohne Körper.
const NOBODY := -1
const PLAYER := -2

## Flächen ohne feste Plätze, als Rechteck (x, z). Der Hallen-Zweig setzt sie passend zum Grundriss.
static var areas := {
	BEREIT: Rect2(4.4, -5.6, 6.6, 4.0),
	VERSAND: Rect2(16.5, -7.8, 6.6, 4.0),
}
## Abstand der Stellplätze darin (m).
const PITCH := Vector2(1.6, 2.0)
## Wahr, sobald das Personal am Versandstellplatz abstellt statt am Tor (ab Phase 3).
static var dispatch := false
## Welchen Platz am Versandstellplatz eine Arbeitskraft für ihren Auftrag belegt: {Nummer der Kraft: Platz}.
static var bays := {}


## Ein Stück Arbeit. Entsteht aus dem, was in der Halle steht und fehlt, nie aus einer Liste.
class Work:
	extends RefCounted
	var task: StringName
	## Was bewegt wird; beim Packen null.
	var pallet: Pallet
	var order: Order
	var good := &""
	var from := Vector3.INF
	## Ziel. Vector3.INF heißt: Dahinter ist kein Platz, es staut.
	var to := Vector3.INF
	## Ziel im Regal, sonst null und −1.
	var store: Store
	var slot := -1
	## Seit wann sie wartet, auf der Uhr der Kette (Flow.clock).
	var since := 0.0
	var taker := NOBODY
	## Leere Palette, die nur weg muss.
	var clears := false

	func is_blocked() -> bool:
		return not to.is_finite()


var clock := 0.0
## Höchste erreichte Phase, 1 bis 5. Folgt aus den Investitionen (Balance.PHASES) und geht nie zurück.
var phase := 1
## Leere Paletten am Stapel. Abgeräumte kommen dazu.
var empties := Balance.EMPTIES
## Wie viele Leute je Aufgabe eingeteilt sind und ihr Gerät haben. Setzt die Einteilung des Personals; solange
## dort nichts steht, gilt, was eingestellt ist, siehe hands().
var people := {}
## Welche Aufgaben die Kette selbst nach Zeit erledigt, solange niemand mit Körper sie fährt. Wer eine Aufgabe
## wirklich ausführt, setzt sie hier auf false und meldet mit take() und finish().
var acts := {HOLEN: true, EINLAGERN: true, NACHSTELLEN: true, LEERGUT: true, VERLADEN: true}
## Greifplätze, an denen offenen Aufträgen etwas fehlt: {good, state, at, short} mit state &"knapp" (zu wenig unten),
## &"leer" (unten nichts, Reserve da) oder &"fehlt" (auch keine Reserve).
var gaps: Array[Dictionary] = []

var _game: Game
var _works: Array[Work] = []
var _seen := {}
var _wait := 0.0
## Was die Kette selbst gerade fährt: {work, left}.
var _busy: Array[Dictionary] = []
var _amounts := {}
var _taken_bays := {}
var _now := &""
var _candidate := &""
var _candidate_for := 0.0
var _report := {}
var _stations: Array[Dictionary] = []


func _init(game: Game = null) -> void:
	_game = game
	dispatch = false
	bays.clear()


## Kennt die Halle ihre Flächen schon als Areas.STAGING und Areas.SHIPPING, gelten die.
static func _static_init() -> void:
	const PLAN := "res://scripts/warehouse/areas.gd"
	if not ResourceLoader.exists(PLAN):
		return
	var known: Dictionary = (load(PLAN) as Script).get_script_constant_map()
	for pair: Array in [[BEREIT, "staging"], [VERSAND, "shipping"]]:
		var area: Variant = known.get((pair[1] as String).to_upper())
		if area is Rect2:
			areas[pair[0]] = area


# --- Flächen ---

## Stellplätze auf einer Fläche.
static func room(id: StringName) -> int:
	if id == ANNAHME:
		return Report.INBOUND_SLOTS
	if not areas.has(id):
		return 0
	var size: Vector2 = (areas[id] as Rect2).size
	return maxi(int(size.x / PITCH.x), 1) * maxi(int(size.y / PITCH.y), 1)


static func slot(id: StringName, index: int) -> Vector3:
	if id == ANNAHME:
		return Hall.inbound_slot(index)
	var area: Rect2 = areas[id]
	var columns := maxi(int(area.size.x / PITCH.x), 1)
	@warning_ignore("integer_division")
	return Vector3(area.position.x + (index % columns + 0.5) * PITCH.x, 0, area.position.y + (index / columns + 0.5) * PITCH.y)


## Auf welcher Fläche dieser Punkt liegt: ANNAHME, BEREIT, VERSAND, ABGABE oder &"".
static func station_at(at: Vector3) -> StringName:
	var point := Vector2(at.x, at.z)
	for id: StringName in areas:
		if (areas[id] as Rect2).grow(0.4).has_point(point):
			return id
	if Hall.INBOUND_AREA.grow(1.0).has_point(point):
		return ANNAHME
	return ABGABE if Game.lane_at(at) >= 0 else &""


## Unten wird gegriffen, darüber steht Reserve. Bodenreihen haben nur Greifplätze.
static func is_pick(store: Store, index: int) -> bool:
	return store.is_pick(index)


## Die Phase, die zu diesen Investitionen gehört.
static func phase_of(progress: Progress) -> int:
	var result := 1
	for index in range(1, Balance.PHASES.size()):
		var needs: Dictionary = Balance.PHASES[index].needs
		if not needs.keys().any(func(id: StringName) -> bool: return progress.count(id) >= int(needs[id])):
			break
		result = index + 1
	return result


## Gibt es diese Station schon? Warenannahme, „Sonstige ab“ und Reserve kommen mit Gang 1, der Versandstellplatz mit
## dem ersten Kommissionierer. Vorher fährt man die fertige Palette selbst zur Warenabgabe.
func has(id: StringName) -> bool:
	match id:
		ANNAHME, BEREIT, RESERVE:
			return phase >= 2
		VERSAND:
			return dispatch
	return true


## Darf das Personal von dieser Palette nehmen? Ab Phase 2 nur vom Greifplatz, nie aus Reserve, Warenannahme,
## Bereitstellung oder von fertigen Paletten.
func is_pickable(pallet: Pallet) -> bool:
	if phase < 2:
		return true
	if pallet.rack:
		return is_pick(pallet.rack, pallet.rack_slot)
	return not pallet.fresh and station_at(pallet.global_position) == &""


## Bleibt diese leere Palette stehen, bis jemand sie abräumt? Im Fach ja, sobald die Kette gilt.
func keeps_empty(pallet: Pallet) -> bool:
	return phase >= 2 and pallet.rack != null


# --- Phasen ---

## Was die nächste Phase öffnet: {phase, name, ids} oder leer. ids sind Ausbauten, Bereiche und Rollen aus Balance,
## zu kaufen mit game.buy_upgrade(id); eine davon genügt.
func next_phase() -> Dictionary:
	if phase >= Balance.PHASES.size():
		return {}
	var entry: Dictionary = Balance.PHASES[phase]
	return {"phase": phase + 1, "name": entry.name, "ids": (entry.needs as Dictionary).keys()}


func _watch_phase() -> void:
	var reached := phase_of(_game.progress)
	if reached > phase:
		phase = reached
		phase_changed.emit(phase)
	dispatch = phase >= 3 and hands(KOMMISSIONIEREN) > 0


# --- Arbeit ---

## Offene Arbeit, die älteste zuerst. task: nur diese Aufgabe.
func open(task := &"") -> Array[Work]:
	var result: Array[Work] = []
	for work in _works:
		if task == &"" or work.task == task:
			result.append(work)
	return result


## So viel Arbeit dieser Art wartet noch auf jemanden, mit oder ohne Ziel.
func backlog(task: StringName) -> int:
	var result := 0
	for work in _works:
		if work.task == task and work.taker == NOBODY:
			result += 1
	return result


## Die älteste freie Arbeit dieser Aufgaben, die ein Ziel hat, oder null.
func next_work(tasks: Array) -> Work:
	for work in _works:
		if work.task in tasks and work.taker == NOBODY and not work.is_blocked():
			return work
	return null


func take(work: Work, who: int) -> bool:
	if work.taker != NOBODY or work not in _works:
		return false
	work.taker = who
	return true


## Was für diese Aufgaben zu tun und noch frei ist, das Dringendste zuerst.
func waiting(tasks: Array) -> Array[Work]:
	return _works.filter(func(work: Work) -> bool: return work.task in tasks and work.taker == NOBODY and not work.is_blocked() and is_instance_valid(work.pallet))


## Ist schon ein BT-Fahrer zu dieser Palette unterwegs?
func is_hauled(pallet: Pallet) -> bool:
	return _works.any(func(work: Work) -> bool: return work.pallet == pallet and work.taker >= Balance.HAULER_NUMBER)


func drop(work: Work) -> void:
	work.taker = NOBODY


## Die Arbeit ist getan, und zwar von jemandem mit Körper: Die Palette steht schon am Ziel. Ins Fach gestellt hat er sie
## mit store.put(), am Tor ruft er game.hand_over() oder setzt sie ab wie der Spieler.
func finish(work: Work) -> void:
	_works.erase(work)
	work_done.emit(work)


## Leute, die diese Aufgabe gerade machen können.
func hands(task: StringName) -> int:
	if people.has(task):
		return int(people[task])
	return _crew(TASKS[task].role)


func _crew(role: StringName) -> int:
	var result := 0
	for id: StringName in ROLES[role]:
		result += _game.progress.count(id)
	return result


## Warum dieser Auftrag gerade nicht gepackt wird: &"" (läuft oder kann beginnen), &"ware_fehlt" (liegt nicht am
## Greifplatz), &"kein_platz" (Versandstellplatz voll), &"niemand" (alle Kommissionierer beschäftigt oder keiner da).
func why_waiting(order: Order) -> StringName:
	if order.helper >= 0 or order.packed:
		return &""
	if gaps.any(func(gap: Dictionary) -> bool: return order.lines.has(gap.good)):
		return &"ware_fehlt"
	if not can_pack():
		return &"kein_platz"
	var packing := 0
	for other in _game.orders:
		packing += 1 if other.helper >= 0 else 0
	return &"niemand" if packing >= hands(KOMMISSIONIEREN) else &""


# --- Versandstellplatz ---

## Ist am Versandstellplatz noch ein Platz frei, den niemand für seinen Auftrag belegt hat?
func can_pack() -> bool:
	return not dispatch or _free_bay() >= 0


## Wo diese Kraft ihre fertige Palette abstellt.
static func bay_place(helper: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, slot(VERSAND, bays.get(helper, helper % maxi(room(VERSAND), 1))))


## Belegt einen Platz für den Auftrag dieser Kraft.
func claim_bay(helper: int) -> int:
	if not bays.has(helper):
		var free := _free_bay()
		bays[helper] = free if free >= 0 else helper % maxi(room(VERSAND), 1)
	return bays[helper]


func _free_bay() -> int:
	for index in room(VERSAND):
		if not _taken_bays.has(index) and index not in bays.values():
			return index
	return -1


## Das Personal hat fertig gepackt: Die Palette steht jetzt wirklich am Versandstellplatz und wartet auf den BT.
## Der Auftrag bleibt offen, bis sie an der Warenabgabe ist. pallet: die Palette, die jemand mit Körper selbst gepackt
## und schon dort abgestellt hat; ohne sie stellt die Kette eine hin.
func pack(order: Order, pallet: Pallet = null) -> Pallet:
	var index := claim_bay(order.helper)
	bays.erase(order.helper)
	if pallet == null:
		var crates := []
		for good: StringName in order.lines:
			for i in int(order.lines[good]):
				crates.append(good)
		pallet = Pallet.create()
		pallet.fill(crates)
		pallet.position = slot(VERSAND, index)
		_game.add_child(pallet)
	else:
		pallet.set_carried(false)
		if not pallet.is_in_group("pallets"):
			pallet.add_to_group("pallets")
	pallet.by_crew = true
	_taken_bays[index] = true
	order.packed = true
	order.work = 1.0
	order.helper = -1
	return pallet


## Der Auftrag, für den das Personal diese Palette gepackt hat, sonst null.
func packed_order(pallet: Pallet) -> Order:
	for order in _game.orders:
		if order.packed and order.matches(pallet):
			return order
	return null


## Fertige Paletten, die auf den Weg zur Warenabgabe warten.
func waiting_to_go() -> int:
	return open(VERLADEN).size()


# --- Leerpaletten ---

## Eine leere Palette kommt zurück auf den Stapel.
func clear_away(pallet: Pallet) -> void:
	pallet.remove_from_group("pallets")
	pallet.set_carried(true)
	pallet.queue_free()
	empties += 1
	_game.pay_cardboard()


## Leer am Stapel abgesetzt: Sie gehört wieder dazu. Wahr, wenn sie verschwunden ist.
func take_back(pallet: Pallet) -> bool:
	if phase < 2 or not pallet.crates.is_empty() or pallet.rack or pallet.staged:
		return false
	var at := pallet.global_position
	if not _game.hall.empty_stacks().any(func(stack: Transform3D) -> bool: return Vector2(stack.origin.x - at.x, stack.origin.z - at.z).length() < 1.8):
		return false
	clear_away(pallet)
	return true


# --- Takt ---

## In diesem Bild wurde die Halle gelesen: Anderes Teures wartet ein Bild.
var just_scanned := false
## Schon ein Bild vor dem Blick durch die Halle gezählt, sonst null.
var _pick_ahead: Variant = null


## working: Die Schicht läuft, das Personal arbeitet.
func tick(delta: float, working := true) -> void:
	clock += delta
	_wait += delta
	just_scanned = _wait >= 0.25 or _pick_ahead == null and _wait >= 0.23
	if just_scanned and _pick_ahead == null and delta < 0.1:
		# Erst zählen, ein Bild später planen: Bei voller Halle ist beides zusammen ein Ruckler. Wer große Schritte macht, bekommt beides.
		_pick_ahead = _count_pick()
	elif just_scanned:
		scan()
		_judge(_wait)
		_wait = 0.0
	if working:
		_act(delta)


## Was an Ware zum Greifen steht.
func _count_pick() -> Dictionary:
	var pick := {}
	if _game == null or not _game.is_inside_tree():
		return pick
	for pallet: Pallet in _game.get_tree().get_nodes_in_group("pallets"):
		if pallet.staged or pallet.is_queued_for_deletion():
			continue
		if pallet.collision_layer != 0 and (phase < 2 or
				(pallet.rack_slot < pallet.rack.first_reserve() if pallet.rack else is_pickable(pallet))):
			var there := pallet.contents()
			for good: StringName in there:
				pick[good] = pick.get(good, 0) + int(there[good])
	return pick


## Liest aus der Halle, was zu tun ist. Bekannte Arbeit behält ihr Alter und ihren Bearbeiter.
func scan() -> void:
	if _game == null or not _game.is_inside_tree():
		return
	_watch_phase()
	var found: Array[Work] = []
	var pick: Dictionary = _count_pick() if _pick_ahead == null else _pick_ahead
	_pick_ahead = null
	var reserve := {}
	var free_pick := {}
	var free_reserve := {}
	var empty_low: Array[Pallet] = []
	var counts := [0, 0, 0, 0]
	for store: Store in _game.get_tree().get_nodes_in_group("stores"):
		var first_reserve := store.first_reserve()
		for index in store.slots.size():
			var pallet := store.slots[index]
			var low := index < first_reserve
			counts[0 if low else 2] += 1
			if pallet == null:
				var free := free_pick if low else free_reserve
				if not free.has(store):
					free[store] = []
				(free[store] as Array).append(index)
			elif pallet.crates.is_empty():
				if low:
					empty_low.append(pallet)
			else:
				counts[1 if low else 3] += 1
				if not low:
					var good: StringName = pallet.crates[0]
					if not reserve.has(good):
						reserve[good] = []
					(reserve[good] as Array).append(pallet)
	# Was jemand schon anfährt, ist vergeben.
	for work in _works:
		if work.taker != NOBODY and work.store:
			_strike(free_pick, work.store, work.slot)
			_strike(free_reserve, work.store, work.slot)
	var need := {}
	var packed: Array[Order] = []
	for order: Order in _game.orders:
		if order.packed:
			packed.append(order)
			continue
		for good: StringName in order.lines:
			need[good] = need.get(good, 0) + int(order.lines[good])
	var arrived: Array[Pallet] = []
	var ready: Array[Pallet] = []
	var loose: Array[Pallet] = []
	_taken_bays.clear()
	for pallet: Pallet in _game.get_tree().get_nodes_in_group("pallets"):
		if pallet.rack or pallet.staged or pallet.is_queued_for_deletion() or pallet.crates.is_empty():
			continue
		loose.append(pallet)
		if pallet.collision_layer == 0:
			continue
		var at := station_at(pallet.global_position)
		if at == ANNAHME and pallet.fresh:
			arrived.append(pallet)
		elif at == BEREIT and pallet.fresh:
			ready.append(pallet)
		elif at == VERSAND:
			_note_bay(pallet.global_position)
	if dispatch:
		_plan_loading(packed, loose, found)
	_plan_supply(arrived, ready, pick, reserve, free_pick, free_reserve, empty_low, need, found)
	_note_gaps(pick, reserve, need)
	for order: Order in _game.orders:
		if not order.packed:
			_work(KOMMISSIONIEREN, null, found, order).taker = order.helper if order.helper >= 0 else NOBODY
	found.sort_custom(func(one: Work, other: Work) -> bool: return one.since < other.since)
	_works = found
	_seen.clear()
	for work in found:
		_seen[_key(work.task, work.pallet, work.order)] = work
	var waiting := 0
	for order: Order in _game.orders:
		waiting += 1 if order.helper < 0 and not order.packed else 0
	var staged := 0
	for job: Job in _game.jobs.list:
		staged += job.staged.size()
	_amounts = {
		ANNAHME: [Report.INBOUND_SLOTS - _game.free_inbound_slots().size(), Report.INBOUND_SLOTS],
		BEREIT: [ready.size(), room(BEREIT)],
		RESERVE: [counts[3], counts[2]],
		GREIFPLATZ: [counts[1], counts[0]],
		PACKEN: [waiting, _game.progress.max_orders()],
		VERSAND: [waiting_to_go(), room(VERSAND)],
		ABGABE: [staged, 0],
	}


## Versandstellplatz -> Warenabgabe: jede fertige Palette, wo immer sie steht.
func _plan_loading(packed: Array[Order], loose: Array[Pallet], found: Array[Work]) -> void:
	var used := {}
	for order in packed:
		var mine: Pallet = null
		for pallet in loose:
			if not used.has(pallet) and order.matches(pallet):
				mine = pallet
				break
		if mine == null:
			# Die Palette gibt es nicht mehr: Der Auftrag wird neu gepackt.
			order.packed = false
			order.work = 0.0
		else:
			used[mine] = true
			_aim_at_gate(_work(VERLADEN, mine, found, order), mine)
	# Selbst gepackt und am Versandstellplatz abgestellt: Auch die nimmt der BT mit.
	for pallet in loose:
		if not used.has(pallet) and pallet.collision_layer != 0 and station_at(pallet.global_position) == VERSAND:
			var order := _game.finished_order(pallet)
			if order and not order.packed:
				_aim_at_gate(_work(VERLADEN, pallet, found, order), pallet)


func _aim_at_gate(work: Work, pallet: Pallet) -> void:
	# Wer sie gerade auf der Gabel hat, fährt sie schon.
	if pallet.collision_layer == 0 and work.taker == NOBODY:
		work.taker = PLAYER
	elif pallet.collision_layer != 0 and work.taker == PLAYER:
		work.taker = NOBODY
	work.to = _gate_spot(work.order.lane)


## Warenannahme -> Sonstige ab -> Regal -> Greifplatz, dazu leere Paletten weg.
func _plan_supply(arrived: Array[Pallet], ready: Array[Pallet], pick: Dictionary, reserve: Dictionary, free_pick: Dictionary,
		free_reserve: Dictionary, empty_low: Array[Pallet], need: Dictionary, found: Array[Work]) -> void:
	if phase < 2:
		return
	# Leere Paletten auf Greifplätzen müssen weg, sonst kann dort niemand nachstellen.
	for pallet in empty_low:
		var work := _work(NACHSTELLEN, pallet, found)
		work.clears = true
		work.to = Hall.EMPTY_STACK
	# Der BT holt nur, wenn es den Bereitstellplatz gibt und jemand dafür da ist. Sonst lagert man direkt ein.
	var stowing := ready.duplicate()
	if has(BEREIT) and hands(HOLEN) > 0:
		var spots := _spots_taken(BEREIT) + _spots_promised()
		for pallet in arrived:
			var work := _work(HOLEN, pallet, found)
			if work.taker == NOBODY:
				work.to = _free_spot(BEREIT, spots)
			if work.to.is_finite():
				spots.append(work.to)
	else:
		stowing.append_array(arrived)
	# Ins Regal: nach unten, wenn dort nichts von der Ware liegt, sonst nach oben.
	var coming := {}
	for pallet in stowing:
		var work := _work(EINLAGERN, pallet, found)
		var good: StringName = pallet.crates[0]
		if work.taker != NOBODY and work.store:
			if is_pick(work.store, work.slot):
				coming[good] = int(coming.get(good, 0)) + pallet.crates.size()
			continue
		var down: bool = int(pick.get(good, 0)) + int(coming.get(good, 0)) == 0
		var place := _best(free_pick if down else free_reserve, pallet)
		if place.is_empty():
			place = _best(free_reserve if down else free_pick, pallet)
		_aim(work, place)
		if not place.is_empty():
			_strike(free_pick, place[0], place[1])
			_strike(free_reserve, place[0], place[1])
			if is_pick(place[0], place[1]):
				coming[good] = int(coming.get(good, 0)) + pallet.crates.size()
	# Reserve -> Greifplatz, sobald unten weniger liegt, als die Aufträge brauchen. Ab Phase 5 schon vorher.
	for good: StringName in reserve:
		var low: int = int(pick.get(good, 0)) + int(coming.get(good, 0))
		var ahead := int(Goods.per_pallet(good) * Balance.FLOW_AHEAD) if phase >= 5 or _game.progress.count(&"leitstand") else 0
		if low >= maxi(int(need.get(good, 0)) + ahead, 1):
			continue
		var pallet: Pallet = (reserve[good] as Array)[0]
		var work := _work(NACHSTELLEN, pallet, found)
		if work.taker != NOBODY and work.store:
			continue
		var place := _below(pallet, free_pick)
		_aim(work, place)
		if place:
			_strike(free_pick, place[0], place[1])


## Dieselbe Arbeit wie beim letzten Mal, sonst eine neue.
func _work(task: StringName, pallet: Pallet, found: Array[Work], order: Order = null) -> Work:
	var work: Work = _seen.get(_key(task, pallet, order))
	if work == null:
		work = Work.new()
		work.task = task
		work.pallet = pallet
		work.since = clock
	work.order = order
	if pallet:
		work.from = pallet.global_position
		work.good = pallet.crates[0] if pallet.crates else &""
	found.append(work)
	return work


static func _key(task: StringName, pallet: Pallet, order: Order) -> Array:
	return [task, pallet.get_instance_id() if pallet else order.get_instance_id()]


func _aim(work: Work, place: Array) -> void:
	work.store = place[0] if place else null
	work.slot = place[1] if place else -1
	work.to = work.store.slot_transform(work.slot).origin if place else Vector3.INF


static func _strike(free: Dictionary, store: Store, index: int) -> void:
	if free.has(store):
		(free[store] as Array).erase(index)


## Das nächste freie Fach, in das diese Palette darf: [Lagerplatz, Fach] oder leer. Neben gleicher Ware zuerst.
## free: Lagerplatz -> freie Fächer. Gezählt wird nur dort, wo ein Fach überhaupt noch näher sein kann.
func _best(free: Dictionary, pallet: Pallet) -> Array:
	const BESIDE_SAME := 15.0
	var best := []
	var least := INF
	var at := pallet.global_position
	var kinds := {}
	for good: StringName in pallet.contents():
		kinds[Goods.store(good)] = true
	for store: Store in free:
		if kinds.size() > 1 or not kinds.has(store.kind()):
			continue
		var near := INF
		var slot := -1
		for index: int in free[store]:
			var far := store.slot_spot(index).distance_to(at)
			if far < near:
				near = far
				slot = index
		if near - BESIDE_SAME >= least:
			continue
		if store.amount_of(pallet.crates[0]) > 0:
			near -= BESIDE_SAME
		if near < least:
			least = near
			best = [store, slot]
	return best


## Der Greifplatz unter dieser Reservepalette, sonst der nächste freie.
func _below(pallet: Pallet, free_pick: Dictionary) -> Array:
	var under := pallet.rack_slot % Store.PER_LEVEL
	if under in free_pick.get(pallet.rack, []):
		return [pallet.rack, under]
	return _best(free_pick, pallet)


func _spots_taken(id: StringName) -> Array:
	var result := []
	for pallet: Pallet in _game.get_tree().get_nodes_in_group("pallets"):
		if pallet.collision_layer != 0 and pallet.rack == null and station_at(pallet.global_position) == id:
			result.append(pallet.global_position)
	return result


## Was ein BT schon auf der Gabel hat, steht nicht mehr im Wareneingang, behält aber seinen Platz auf der Bereitstellfläche.
func _spots_promised(but: Work = null) -> Array:
	var result := []
	for member in _game.crew.haulers():
		# Ohne Fahrt und ohne Last gilt die Zusage nicht mehr.
		if member.hauling and (member.duty or member.hauling.jack.load_pallet):
			for work: Work in member.hauling._works:
				if work != but and work.task == HOLEN and work.to.is_finite() and is_instance_valid(work.pallet):
					result.append(work.to)
	return result


## Sein Platz ist inzwischen verstellt: ein anderer freier, sonst unendlich.
func other_spot(work: Work) -> Vector3:
	return _free_spot(BEREIT, _spots_taken(BEREIT) + _spots_promised(work))


func _free_spot(id: StringName, taken: Array) -> Vector3:
	for index in room(id):
		var spot := slot(id, index)
		if taken.all(func(at: Vector3) -> bool: return Vector2(at.x - spot.x, at.z - spot.z).length() > 1.2):
			return spot
	return Vector3.INF


func _note_bay(at: Vector3) -> void:
	for index in room(VERSAND):
		var spot := slot(VERSAND, index)
		if Vector2(at.x - spot.x, at.z - spot.z).length() < 1.0:
			_taken_bays[index] = true


func _gate_spot(lane: int) -> Vector3:
	var centre := Hall.outbound_lane(clampi(lane, 0, Hall.outbound_gates().size() - 1)).get_center()
	return Vector3(centre.x, 0, centre.y)


func _note_gaps(pick: Dictionary, reserve: Dictionary, need: Dictionary) -> void:
	gaps.clear()
	if phase < 2:
		return
	for good: StringName in need:
		var low: int = pick.get(good, 0)
		if low >= int(need[good]):
			continue
		var state := &"knapp" if low > 0 else (&"leer" if reserve.has(good) else &"fehlt")
		gaps.append({"good": good, "state": state, "at": _home(good, reserve), "short": int(need[good]) - low})


## Wo diese Ware hingehört: unter ihrer Reserve, sonst dort, wo noch etwas davon liegt.
func _home(good: StringName, reserve: Dictionary) -> Vector3:
	if reserve.has(good):
		var pallet: Pallet = (reserve[good] as Array)[0]
		return pallet.rack.slot_transform(pallet.rack_slot % Store.PER_LEVEL).origin
	for store: Store in _game.get_tree().get_nodes_in_group("stores"):
		if store.amount_of(good) > 0:
			return store.global_position
	return Vector3.INF


# --- Stationen und Engpass ---

## Die Kette für die Anzeige, je Station {id, amount, most, state, at, remedy, why}. Stationen, die es noch nicht
## gibt, fehlen. amount/most: was dort steht und wie viel Platz ist (most 0 = ohne Grenze); bei greifplatz und reserve
## gefüllte Fächer, bei packen wartende Aufträge. state: CALM, TIGHT, STUCK. at: Stelle in der Halle.
## remedy, was hilft: &"ware" (nachbestellen), &"rolle:kommissionierer", &"rolle:stapler", &"rolle:bt",
## &"bereich:<id>" oder &"" (selbst hingehen).
func stations() -> Array[Dictionary]:
	# Schon vor dem ersten Takt vollständig, damit in der Anzeige nichts nachrückt.
	if _stations.is_empty() and _game and _game.is_inside_tree():
		scan()
		_judge(0.0)
	return _stations


## Die eine Station, die gerade bremst, oder &"". Wechselt träge.
func bottleneck() -> StringName:
	return _now


## Dasselbe mit allem, was dazugehört: {id, task, why, good, at, remedy, queue, oldest} oder leer.
## why: &"niemand" (keiner dafür da), &"ueberlastet", &"voll" (dahinter kein Platz), &"leerpalette" (Greifplatz
## blockiert), &"ware" (nicht in der Halle: nachbestellen).
func report() -> Dictionary:
	return _report if _now != &"" else {}


func _judge(delta: float) -> void:
	if _game == null or _amounts.is_empty():
		return
	var found := find()
	var id: StringName = found.get("id", &"")
	if id != _candidate:
		_candidate = id
		_candidate_for = 0.0
	_candidate_for += delta
	# Ein neuer Engpass muss sich halten, bevor er gilt, und ein gelöster verschwindet nicht sofort.
	if id != _now and _candidate_for >= (Balance.FLOW_SETTLE if id != &"" else Balance.FLOW_SETTLE * 2.0):
		_now = id
		bottleneck_changed.emit(id)
	if id == _now:
		_report = found
	_stations.clear()
	for station in CHAIN:
		if not has(station):
			continue
		var amount: Array = _amounts[station]
		var state := CALM
		if (amount[1] > 0 and amount[0] >= amount[1] and station != GREIFPLATZ and station != RESERVE) or (station == GREIFPLATZ and not gaps.is_empty()):
			state = TIGHT
		var braking := station == _now
		_stations.append({"id": station, "amount": amount[0], "most": amount[1], "state": STUCK if braking else state, "at": _spot(station),
				"remedy": _report.get("remedy", &"") if braking else &"", "why": _report.get("why", &"") if braking else &""})


func _spot(station: StringName) -> Vector3:
	if station == _now and (_report.get("at", Vector3.INF) as Vector3).is_finite():
		return _report.at
	match station:
		ANNAHME:
			return (slot(ANNAHME, 0) + slot(ANNAHME, Report.INBOUND_SLOTS - 1)) / 2.0
		BEREIT, VERSAND:
			var centre := (areas[station] as Rect2).get_center()
			return Vector3(centre.x, 0, centre.y)
		ABGABE, PACKEN:
			return _gate_spot(0)
	for gap in gaps:
		if (gap.at as Vector3).is_finite():
			return gap.at
	var stores := _game.get_tree().get_nodes_in_group("stores")
	return (stores[0] as Store).global_position if stores else Vector3.ZERO


## Die eine Rechnung, sofort und ohne Trägheit: vom Kunden rückwärts durch die Kette bis zur ersten Stelle, an der
## es hängt. Leer, wenn nichts bremst.
func find() -> Dictionary:
	# 1. Fertiges steht herum: Es fehlt der Weg zur Warenabgabe.
	var going: Array[Work] = []
	for work in open(VERLADEN):
		if work.taker == NOBODY:
			going.append(work)
	if going and (clock - going[0].since > Balance.FLOW_WAIT or not can_pack()):
		return _found(VERSAND, VERLADEN, going)
	var waiting: Array[Order] = []
	for order in _game.orders:
		if order.helper < 0 and not order.packed and not (order.job and order.job.own) and order.quirks.is_empty():
			waiting.append(order)
	if waiting.is_empty() or phase < 2:
		return {}
	# 2. Aufträge warten, und ihre Ware liegt unten bereit: Es fehlen Hände.
	var short := {}
	for gap in gaps:
		short[gap.good] = gap
	var ready: Array[Order] = []
	for order in waiting:
		if not order.lines.keys().any(func(good: StringName) -> bool: return short.has(good)):
			ready.append(order)
	var packing := 0
	for order in _game.orders:
		packing += 1 if order.helper >= 0 else 0
	if ready:
		var since := _waiting_since(ready[0])
		if packing < hands(KOMMISSIONIEREN) or clock - since < Balance.FLOW_WAIT:
			return {}
		return {"id": PACKEN, "task": KOMMISSIONIEREN, "why": &"niemand" if hands(KOMMISSIONIEREN) == 0 else &"ueberlastet", "good": &"",
				"at": _gate_spot(ready[0].lane), "remedy": _role(KOMMISSIONIEREN), "queue": ready.size(), "oldest": clock - since}
	# 3. Ware fehlt unten. Wo sie liegen bleibt, bremst es.
	var worst: Dictionary = {}
	for each: StringName in waiting[0].lines:
		if short.has(each) and (worst.is_empty() or short[each].short > worst.short):
			worst = short[each]
	var good: StringName = worst.good
	for task: StringName in [NACHSTELLEN, EINLAGERN, HOLEN]:
		var queue: Array[Work] = []
		for work in open(task):
			if work.good == good and not work.clears:
				queue.append(work)
		if queue.is_empty():
			continue
		var station: StringName = GREIFPLATZ if task == NACHSTELLEN else station_at(queue[0].from)
		var result := _found(station if station != &"" else ANNAHME, task, queue)
		result.good = good
		if task == NACHSTELLEN and (worst.at as Vector3).is_finite():
			result.at = worst.at
		if queue[0].is_blocked():
			# Kein Fach frei. Stehen unten leere Paletten, müssen erst die weg.
			var clearing: Array[Work] = []
			for work in open(NACHSTELLEN):
				if work.clears:
					clearing.append(work)
			if clearing:
				result.why = &"leerpalette"
				result.id = GREIFPLATZ
				result.task = NACHSTELLEN
				result.at = clearing[0].from
				result.remedy = _role(NACHSTELLEN)
			else:
				result.why = &"voll"
				result.remedy = _role(EINLAGERN) if task == HOLEN else StringName("bereich:%s" % (&"kuehle" if Goods.is_cool(good) else &"obst" if Goods.store(good) == &"boden" else &"gang"))
		return result
	# 4. Nirgends in der Halle: bestellen. Ist die Warenannahme voll, bremst, wer sie leeren müsste.
	if _game.is_on_the_way(good) or _game.crates_coming(good) > 0:
		return {}
	if _game.free_inbound_slots().is_empty():
		var leaving := HOLEN if has(BEREIT) and hands(HOLEN) > 0 else EINLAGERN
		var full := _found(ANNAHME, leaving, open(leaving))
		full.why = &"voll"
		return full
	return {"id": ANNAHME, "task": &"", "why": &"ware", "good": good, "at": _spot(ANNAHME), "remedy": &"ware", "queue": 0, "oldest": 0.0}


func _found(id: StringName, task: StringName, queue: Array[Work]) -> Dictionary:
	var first: Work = queue[0] if queue else null
	return {"id": id, "task": task, "why": &"niemand" if hands(task) == 0 else &"ueberlastet", "good": first.good if first else &"",
			"at": first.from if first and first.from.is_finite() else _spot(id), "remedy": _role(task), "queue": queue.size(),
			"oldest": clock - first.since if first else 0.0}


## Was hilft: die Rolle, sobald man jemanden dafür einstellen kann. Sonst bleibt nur, selbst hinzugehen.
func _role(task: StringName) -> StringName:
	var role: StringName = TASKS[task].role
	for id: StringName in ROLES[role]:
		if Balance.ROLES.has(id) and _game.progress.is_open(id):
			return StringName("rolle:%s" % role)
	return &""


func _waiting_since(order: Order) -> float:
	var work: Work = _seen.get(_key(KOMMISSIONIEREN, null, order))
	return work.since if work else clock


# --- Die Kette fährt selbst, solange niemand mit Körper es tut ---

func _act(delta: float) -> void:
	for entry: Dictionary in _busy.duplicate():
		entry.left -= delta
		var work: Work = entry.work
		if work not in _works:
			_busy.erase(entry)
		elif entry.left <= 0.0:
			_busy.erase(entry)
			_carry_out(work)
	for role: StringName in [&"stapler", &"bt"]:
		var tasks: Array[StringName] = []
		# Das Fertige zuerst: verladen vor holen, nachstellen vor einlagern.
		for task: StringName in [VERLADEN, NACHSTELLEN, EINLAGERN, HOLEN]:
			if TASKS[task].role == role and (acts.get(task, false) or (task == NACHSTELLEN and acts.get(LEERGUT, false))):
				tasks.append(task)
		var crew := _crew(role)
		var busy := {}
		var all := 0
		for entry in _busy:
			var task: StringName = (entry.work as Work).task
			if TASKS[task].role == role:
				busy[task] = busy.get(task, 0) + 1
				all += 1
		for work in _works:
			if all >= crew:
				break
			if work.task in tasks and work.taker == NOBODY and not work.is_blocked() and busy.get(work.task, 0) < hands(work.task) \
					and acts.get(LEERGUT if work.clears else work.task, false):
				work.taker = 100 + all
				_busy.append({"work": work, "left": _time(work)})
				busy[work.task] = busy.get(work.task, 0) + 1
				all += 1


func _time(work: Work) -> float:
	var role: StringName = TASKS[work.task].role
	var per_trip := float(Balance.ROLES[&"fahrer_bt"].pallets) if role == &"bt" else 1.0
	var way := work.from.distance_to(work.to) if work.from.is_finite() else 10.0
	var pace := Balance.GATE_PACE if role == &"bt" and _game.progress.count(&"rolltor") else 1.0
	return (float(Balance.FLOW_HANDLING[work.task]) + 2.0 * way / float(Balance.FLOW_SPEED[role]) / per_trip) / pace


## Die Palette steht jetzt am Ziel.
func _carry_out(work: Work) -> void:
	var pallet := work.pallet
	if not is_instance_valid(pallet) or pallet.collision_layer == 0 or work.is_blocked():
		drop(work)
		return
	if work.clears:
		clear_away(pallet)
	elif work.task == VERLADEN:
		var lane := clampi(work.order.lane, 0, Hall.outbound_gates().size() - 1)
		if work.order.packed:
			_game.hand_over(work.order, pallet, lane)
		else:
			pallet.global_position = work.to
			pallet.reset_physics_interpolation()
			_game._on_pallet_dropped(pallet)
	elif work.store:
		if work.store.slots[work.slot] != null:
			# Jemand war schneller: Die Arbeit wartet auf ein neues Ziel.
			drop(work)
			work.store = null
			return
		if pallet.rack:
			pallet.rack.slots[pallet.rack_slot] = null
		pallet.global_transform = work.store.slot_transform(work.slot)
		pallet.reset_physics_interpolation()
		work.store.put(pallet, work.slot)
		pallet.fresh = false
	else:
		pallet.global_position = work.to
		pallet.reset_physics_interpolation()
	finish(work)


# --- Spielstand ---

func to_save() -> Dictionary:
	return {"phase": phase, "empties": empties}


## Alte Spielstände kennen die Kette nicht: Ihre Phase folgt aus dem, was schon gekauft ist.
func from_save(data: Dictionary) -> void:
	phase = clampi(maxi(int(data.get("phase", 1)), phase_of(_game.progress)), 1, Balance.PHASES.size())
	empties = int(data.get("empties", Balance.EMPTIES))
	dispatch = phase >= 3 and hands(KOMMISSIONIEREN) > 0
