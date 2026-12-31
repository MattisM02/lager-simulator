class_name Stower
extends Node3D
## Der Einlagerer: fährt mit seinem Stapler Paletten aus dem Wareneingang in freie Fächer, erst auf den leeren Greifplatz
## unten, dann als Reserve darüber. Er stellt nach (Reserve herunter auf den leeren Greifplatz) und räumt leere Paletten ab.
## Er ist so fest wie jedes Fahrzeug und hält vor Leuten, Fahrzeugen und Ware an. Steht ihm lange jemand im
## Weg, setzt er zurück. Nur wer schon in ihm steckt, kommt hindurch wieder heraus: Eingeklemmt wird niemand.
## Prämie gibt es nur fürs eigene Einlagern: Wer schneller ist als er, verdient daran.
## Alles, was ihn ausmacht, steht hier. Der Host rechnet, beim Gast ist remote wahr und follow() zeigt nur (siehe shared()).

enum Step {DRIVE, LIFT, SLIDE, GRAB, DROP, SHED}

const NAME := "Isabella"
## So viel Platz braucht er ringsum.
const ROOM := Vector3(1.4, 1.2, 1.4)
const MASK := Layers.SOLID | Layers.LOOSE | Layers.PLAYER
## So weit vor der Palette richtet er sich aus. Die Lastmitte liegt 1,5 m vor seiner Mitte.
const RUN_UP := 1.45
## Stellplätze der Stapler, wenn die Ladestation sie vorgibt; leer: HOMES. Dort steht das Gerät nach Feierabend.
static var parking: Array[Vector3] = []
## Wo er wartet: der erste freie Platz. Auf dem letzten, im Fahrweg, darf nie ein Regal stehen.
const HOMES: Array[Vector3] = [Vector3(-27.0, 0, 22.0), Vector3(-27.0, 0, 26.0), Vector3(-27.0, 0, 30.0)]
const TRAVEL_HEIGHT := 0.15
## So hoch hebt er die Palette über das Fach, bevor er hineinfährt.
const CLEARANCE := 0.1
## Höchstens so viele Ziele prüft er auf einmal, sonst stockt das Bild.
const TRIES := 4
## So viele Proben hintereinander (je 0,3 m) dürfen auf einem Weg nicht frei sein, bevor er als versperrt gilt.
const GRAZE := 3
## So weit voraus schaut er auf seinem Weg, und so breit ist, was dort nicht stehen darf. Schmaler als ROOM:
## Wo er laut Wegenetz durchkommt, hält ihn dann auch nichts auf.
const SIGHT: Array[float] = [0.8, 1.6, 2.4]
const FRONT := Vector3(1.0, 1.0, 1.0)
## Wer so weit in ihm steckt, wird durchgelassen. Kleiner als er selbst: Anstoßen allein reicht nicht.
const BODY := Vector3(0.7, 1.0, 1.4)

var truck: Forklift
var remote := false
## Der wievielte Staplerfahrer er ist, und ob er gerade eingeteilt ist: setzt Staffing. Wer es nicht mehr ist, bringt
## zu Ende, was er auf der Gabel hat, stellt den Stapler ab und geht.
var number := 0
var hired := false
var nickname := NAME
static var _all: Array[Stower] = []
var _retiring := 0.0
## Wo er seinen Stapler zuletzt abgestellt hat.
var left_at := Vector3.INF
## Was er tun darf, siehe Staffing: &"einlagern", &"nachstellen".
var tasks: Array[StringName] = [&"einlagern", &"nachstellen"]
## Was er gerade tut, &"" = nichts, und warum er steht: &"" / &"platz" (kein Fach frei) / &"weg" (kein Durchkommen) /
## &"auftrag" (nichts zu tun).
var doing := &""
var waits := &""
var _game: Game
var _grid := WalkGrid.new(ROOM, MASK, 500)
var _avatar := Avatar.new()
var _speech := Speech.new()
## Was noch zu tun ist, der Reihe nach: [Step, …].
var _steps: Array[Array] = []
## Die Palette, um die es geht, und das Fach, in das sie soll: {rack, index} oder leer.
var _pallet: Pallet
var _slot := {}
## Fächer, in die er beladen nicht kam -> bis zu welchem Bild andere vorgehen.
var _shuns := {}
var _way := PackedVector3Array()
var _scanned := false
var _pause := 0.0
var _blocked := 0.0
## So lange (s) hält ihn schon etwas auf, das sein Umriss sonst träfe, und andersherum als auf dem kurzen Weg dreht er so.
var _bumped := 0.0
var _spin := 0.0
## So oft stieß er beim Drehen schon an und versuchte es andersherum.
var _swings := 0
var _shunts_at := 0
## So lange (s) wartet er noch, bis ein BT vorbei ist.
var _holds := 0.0
var _full := false
## Wo die Palette stand, als er losfuhr. Schiebt sie jemand weg, plant er neu.
var _from: Vector3
## Was dort stand, wo er zuletzt nachsah, und auf wen er deshalb wartet, zuletzt in diesem Bild.
var _found: Variant = null
var _waits_on: Variant = null
var _waited_at := -1000
## So lange (s) steht ihm schon jemand im Weg.
var _asks := 0.0
## Wie oft er schon vergebens um Platz gebeten hat.
var _vain := 0
## So viele Wege hat er in diesem Nachdenken schon geprüft, siehe TRIES.
var _tries := 0


func _init(game: Game, which := 0) -> void:
	number = which
	name = "Stower" if which == 0 else &"Stower" + str(which)
	_game = game


func _ready() -> void:
	add_child(_grid)
	add_to_group("stowers")
	_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)


## Wo er gleich zwischen den Paletten steht. Dort hält kein Packer.
func claims() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for step in _steps:
		if step[0] == Step.SLIDE:
			result.append(step[1])
	return result


func is_hired() -> bool:
	return hired


static func homes() -> Array[Vector3]:
	return parking if parking else HOMES


## Hat ein Kollege diese Palette oder dieses Fach schon vor?
func _is_claimed(pallet: Pallet) -> bool:
	return _game.flow.is_hauled(pallet) or _all.any(func(other: Stower) -> bool: return other != self and other.wants(pallet))


func wants(pallet: Pallet) -> bool:
	return _pallet == pallet and not _steps.is_empty()


func _is_slot_claimed(store: Store, index: int) -> bool:
	return _all.any(func(other: Stower) -> bool: return other != self and other._slot and other._slot.rack == store and other._slot.index == index)


func _is_home() -> bool:
	return homes().any(func(home: Vector3) -> bool: return home.distance_to(truck.position) < 1.0)


## Was er gerade auf der Gabel hat, als Liste.
func cargo() -> Array[Pallet]:
	var result: Array[Pallet] = []
	if truck and is_instance_valid(truck.load_pallet) and truck.load_pallet.is_in_group("pallets"):
		result.append(truck.load_pallet)
	return result


## Das Fach, in das er seine Palette gerade bringt: Im Spielstand steht sie schon dort.
func brings(rack: Store, index: int) -> Pallet:
	return cargo()[0] if _slot and _slot.rack == rack and _slot.index == index and cargo() and _is_open(_slot) else null


## Ohne Ziel wird sie dort gespeichert, wo er gerade steht.
func strays() -> Array[Pallet]:
	return [] as Array[Pallet] if _slot and _is_open(_slot) else cargo()


## Wo er ist und ob ihm die Fächer fehlen, für die Mitspieler. Seine Palette steht in der Gruppe „pallets“ und gehört nicht dazu.
func shared() -> Dictionary:
	if truck == null:
		return {}
	return {"at": truck.position, "yaw": truck.rotation.y, "fork": truck.fork_height, "full": _full}


## Leer heißt: Es gibt ihn dort nicht (mehr).
func follow(state: Dictionary) -> void:
	if state.is_empty():
		_leave()
		return
	_hire(true)
	truck.position = state.at
	truck.rotation.y = state.yaw
	_set_fork(state.fork)
	_tell_full(state.full)


## Nimmt ihn aus der Halle. Was er gerade trägt, stellt er vorher ab.
func _leave() -> void:
	if truck == null:
		return
	for pallet in cargo():
		truck.load_pallet = null
		pallet.reparent(_game)
		pallet.global_position.y = 0.0
		pallet.set_carried(false)
	_steps.clear()
	_slot = {}
	_pallet = null
	_full = false
	doing = &""
	left_at = truck.position
	_avatar.get_parent().remove_child(_avatar)
	truck.remove_child(_speech)
	truck.queue_free()
	truck = null


## anywhere: Wo er steht, bestimmt gleich jemand anders.
func _hire(anywhere := false) -> void:
	if truck:
		return
	# Jeder an seinem Platz, der vierte wartet, bis einer weg ist: Zwei Stapler ineinander kämen nicht mehr auseinander.
	var start := HOMES[HOMES.size() - 1 - number % HOMES.size()]
	if not anywhere and _game.stowers().any(func(other: Stower) -> bool: return other.truck != null and other.truck.position.distance_to(start) < 3.0):
		return
	truck = Forklift.new()
	truck.position = start
	truck.rotation.y = PI
	add_child(truck)
	# Er fährt auf Wegen statt mit Physik, und niemand sonst steigt hier auf.
	truck.set_physics_process(false)
	truck.remove_from_group("vehicles")
	_grid.skip = [truck.get_rid()] as Array[RID]
	_avatar.outfit = Crew.outfit(4).merged({"hat_color": Color(0.5, 0.05, 0.05), "hat": &"kappe", "hair": Color(0.12, 0.06, 0.03, 0.9), "age": 0.35}, true)
	_avatar.position = truck.seat
	truck.body.add_child(_avatar)
	_speech.position.y = 2.6
	truck.add_child(_speech)
	_speech.hide()


func _process(_delta: float) -> void:
	if truck:
		_avatar.update(truck, 0.0, false, 0.0, false)


func _physics_process(delta: float) -> void:
	if truck:
		truck._animate(delta)
		_lets_out()
	if remote:
		return
	if not is_hired():
		if truck == null:
			return
		_retiring += delta
		if cargo().is_empty() and _steps.is_empty() and (_is_home() or _retiring > 45.0):
			_leave()
			return
	else:
		_retiring = 0.0
		_hire()
		if truck == null:
			return
	truck.speed = 0.0
	_pause = maxf(_pause - delta, 0.0)
	if _steps:
		_work(delta)
	elif _pause == 0.0:
		_think()


# --- Entscheiden --------------------------------------------------------------------------------


func _think() -> void:
	if not _scanned:
		_scanned = true
		_grid.scan(Hall.room_rect())
		return
	if _grid.is_scanning() or not _grid.is_usable():
		return
	_scanned = false
	_pause = Balance.STOWER.rest
	if cargo():
		if truck.load_pallet.crates.is_empty():
			_plan_shed()
			return
		# Das Fach ist weg, etwa weil jemand schneller war: ein anderes suchen, sonst warten.
		if _slot.is_empty() or not _is_open(_slot):
			_slot = _best_slot(truck.load_pallet, truck.position)
		if _slot:
			_plan_drop()
		_tell_full(_slot.is_empty())
		waits = &"platz" if _slot.is_empty() else &"weg" if _steps.is_empty() else &""
		return
	_pallet = null
	_slot = {}
	doing = &""
	waits = &"auftrag"
	_tries = 0
	# Vor der Ansage fängt niemand an, nach Feierabend auch nicht: Dann kommt das Gerät an seinen Platz.
	if is_hired() and not _game.day.is_before_work() and not (_game.day.running and _game.day.is_over()):
		if &"nachstellen" in tasks and _plan_refill():
			doing = &"nachstellen"
			waits = &""
			return
		var waiting := _waiting() if &"einlagern" in tasks else [] as Array[Pallet]
		var full := false
		for pallet in waiting:
			var slot := _best_slot(pallet, pallet.global_position)
			full = full or slot.is_empty()
			if slot.is_empty():
				continue
			if _plan_fetch(pallet, slot):
				_tell_full(false)
				doing = &"einlagern"
				waits = &""
				return
			waits = &"weg"
		if waiting:
			_tell_full(full)
			if full:
				waits = &"platz"
	for home in homes():
		if not _grid.is_free(home):
			continue
		if truck.position.distance_to(home) > 1.0:
			_way = _way_to(home)
			if _way:
				_steps = [[Step.DRIVE, home], [Step.LIFT, 0.0, PI]]
		return


## Holt eine Palette: vom Boden oder aus einem Fach in jeder Höhe. slot: wohin sie danach soll, oder leer.
func _plan_fetch(pallet: Pallet, slot: Dictionary) -> bool:
	var height := pallet.global_position.y
	for end in _ends(pallet.global_transform):
		_tries += 1
		if _tries > TRIES * 2:
			return false
		var way := _way_to(end.at)
		if way:
			_pallet = pallet
			_from = pallet.global_position
			_slot = slot
			_way = way
			_steps = [[Step.DRIVE, end.at], [Step.LIFT, height, end.yaw], [Step.SLIDE, end.goal], [Step.GRAB],
					[Step.LIFT, maxf(height + CLEARANCE, TRAVEL_HEIGHT), end.yaw], [Step.SLIDE, end.at]]
			if height > TRAVEL_HEIGHT:
				_steps.append([Step.LIFT, TRAVEL_HEIGHT, end.yaw])
			return true
	return false


## Nachstellen: Wo ein Greifplatz leer ist, räumt er erst die leere Palette ab und holt dann die Reserve herunter.
func _plan_refill() -> bool:
	for need in _game.refill_needs():
		if need.state != &"leer":
			continue
		var store: Store = need.store
		if not is_instance_valid(store) or not store.is_inside_tree():
			continue
		var there := store.slots[need.column]
		if _is_slot_claimed(store, need.column):
			continue
		if there:
			if _is_free_to_take(there) and _plan_fetch(there, {}):
				return true
			continue
		var from: Variant = need.from
		# Frisch Geliefertes bringt das Einlagern von selbst auf den leeren Greifplatz.
		if not is_instance_valid(from) or (from as Pallet).rack == null or not _is_free_to_take(from):
			continue
		var slot := {"rack": store, "index": need.column}
		if _is_open(slot) and _plan_fetch(from, slot):
			return true
	# Reicht der Rest unten für keinen Auftrag, wird er auch nie leer: Dann kommt die Reserve auf einen freien Greifplatz.
	for work in _game.flow.waiting([Flow.NACHSTELLEN]):
		var slot := {"rack": work.store, "index": work.slot}
		if work.clears or not is_instance_valid(work.store) or work.pallet.rack == null or _is_slot_claimed(work.store, work.slot):
			continue
		if _is_free_to_take(work.pallet) and _is_open(slot) and _plan_fetch(work.pallet, slot):
			return true
	return false


func _is_free_to_take(pallet: Pallet) -> bool:
	return pallet.is_in_group("pallets") and pallet.collision_layer != 0 and pallet.staged == null and not is_needed(pallet) and not _is_claimed(pallet)


## Leere Paletten kommen auf den Stapel. Führt kein Weg dorthin, nimmt er sie mit: Sonst stünde er für immer damit da.
func _plan_shed() -> void:
	doing = &"nachstellen"
	for place in _game.hall.empty_stacks():
		for end in _ends(place):
			_way = _way_to(end.at)
			if _way:
				_steps = [[Step.DRIVE, end.at], [Step.LIFT, TRAVEL_HEIGHT, end.yaw], [Step.SLIDE, end.goal], [Step.SHED], [Step.SLIDE, end.at]]
				return
	_shed()


func _shed() -> void:
	var pallet := truck.load_pallet
	truck.load_pallet = null
	if is_instance_valid(pallet):
		# Sie kommt zurück auf den Stapel der Leerpaletten.
		_game.flow.clear_away(pallet)
		Noises.play(_game, &"crate_wood", truck.global_position)


func _plan_drop() -> void:
	var place: Transform3D = _slot.rack.slot_transform(_slot.index)
	for end in _ends(place):
		_way = _way_to(end.at)
		if _way:
			_steps = [[Step.DRIVE, end.at], [Step.LIFT, place.origin.y + CLEARANCE, end.yaw], [Step.SLIDE, end.goal], [Step.DROP], [Step.SLIDE, end.at],
					[Step.LIFT, 0.0, end.yaw]]
			return
	_slot = {}


## Was noch im Wareneingang steht und niemand braucht, das Nächste zuerst.
func _waiting() -> Array[Pallet]:
	var result: Array[Pallet] = []
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.brings_bonus() and not pallet.crates.is_empty() and (Hall.INBOUND_AREA.grow(Balance.STOWER.around).has_point(Vector2(pallet.global_position.x, pallet.global_position.z))
				or Flow.station_at(pallet.global_position) == Flow.BEREIT) \
				and not is_needed(pallet) and not _is_claimed(pallet):
			result.append(pallet)
	var at := truck.position
	result.sort_custom(func(one: Pallet, other: Pallet) -> bool:
		return one.global_position.distance_squared_to(at) < other.global_position.distance_squared_to(at))
	return result


## Steht jemand davor, oder fehlt dem eigenen angefangenen Auftrag genau diese Ware und sie liegt sonst nirgends?
func is_needed(pallet: Pallet) -> bool:
	if _game.player.global_position.distance_to(pallet.global_position) < Balance.STOWER.keep_off:
		return true
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		if vehicle.contact.pushes == pallet or pallet in vehicle.contact.inside:
			return true
	# Was im Regal steht, nimmt er niemandem weg: Er stellt es ja gerade dafür nach.
	if pallet.rack:
		return false
	var work := Guide.left_work(_game)
	if work.is_empty():
		return false
	for good: StringName in pallet.contents():
		if (work.order as Order).lines.get(good, 0) > work.have.get(good, 0) \
				and not _game.sources_of(good).any(func(other: Pallet) -> bool: return other.rack != null):
			return true
	return false


## Erst der leere Greifplatz dieser Ware, dann Reserve über ihrem Greifplatz, dann ein Greifplatz ohne Ware, dann
## irgendeine Reserve; zuletzt nah. Fremde Greifplätze bleiben frei: Dort wird etwas anderes gegriffen.
func _best_slot(pallet: Pallet, from: Vector3) -> Dictionary:
	var good := pallet.crates[0] if pallet.crates else &""
	var found := []
	var stores := get_tree().get_nodes_in_group("stores")
	# Hat die Ware schon einen Greifplatz, bleiben die übrigen leeren für Neues frei.
	var has_pick := stores.any(func(store: Store) -> bool: return good in store.wares)
	for store: Store in stores:
		if not store.takes(pallet):
			continue
		for index in store.slots.size():
			if store.slots[index] == null and not _is_slot_claimed(store, index) and not Shoving.is_covered(get_tree(), store.slot_transform(index)):
				var place := store.slot_transform(index).origin
				var ware := store.wares[index % Store.PER_LEVEL]
				var rank := 0
				if store.is_pick(index):
					rank = 0 if ware == good else (1 if not has_pick else 5) if ware == &"" else 6
				else:
					rank = 2 if ware == good else 3 if ware == &"" else 4
				found.append([rank * 10000.0 + place.y * 100.0 + Vector2(place.x - from.x, place.z - from.z).length(), store, index])
	var now := Engine.get_physics_frames()
	for entry: Array in found:
		if _shuns.get(_key_of(entry[1], entry[2]), 0) > now:
			entry[0] += 1000000.0
	found.sort_custom(func(one: Array, other: Array) -> bool: return one[0] < other[0])
	for entry: Array in found:
		if _ends((entry[1] as Store).slot_transform(entry[2])):
			return {"rack": entry[1], "index": entry[2]}
	return {}


func _is_open(slot: Dictionary) -> bool:
	return is_instance_valid(slot.rack) and (slot.rack as Store).is_inside_tree() and (slot.rack as Store).slots[slot.index] == null \
			and not Shoving.is_covered(get_tree(), (slot.rack as Store).slot_transform(slot.index))


## Von welcher Seite er an einen Platz herankommt: [{at, goal, yaw}], erst ausrichten in at, dann gerade bis goal.
func _ends(place: Transform3D) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for side: float in [1.0, -1.0]:
		var out := (place.basis.z * side).normalized()
		var floor_at := Vector3(place.origin.x, 0, place.origin.z)
		var goal := floor_at - out * truck.load_z
		if _grid.is_free(goal + out * RUN_UP) and not _is_manned(goal, goal + out * RUN_UP):
			result.append({"at": goal + out * RUN_UP, "goal": goal, "yaw": atan2(out.x, out.z)})
	return result


## Leer, wenn es keinen freien Weg gibt: WalkGrid führt sonst notfalls quer durch die Regale.
## Eine gestreifte Ecke zählt nicht: Der Weg beginnt, wo der Stapler wirklich steht, nicht in der Mitte seines Felds.
## Sonst stünde er an manchem Platz für immer, obwohl der Weg frei ist.
func _way_to(goal: Vector3) -> PackedVector3Array:
	var way := _grid.path(truck.position, goal)
	for i in range(1, way.size()):
		var length := way[i - 1].distance_to(way[i])
		var blocked := 0
		for k in ceili(length / 0.3):
			var at := way[i - 1].move_toward(way[i], k * 0.3)
			blocked = blocked + 1 if at.distance_to(truck.position) > 1.5 and at.distance_to(goal) > 1.0 and not _grid.is_free(at) else 0
			if blocked >= GRAZE:
				return PackedVector3Array()
	return way


func _tell_full(full: bool) -> void:
	if full and not _full:
		_speech.show_text(tr("Kein Fach frei!"))
		_speech.show()
		var tween := create_tween()
		tween.tween_method(_speech.fade, 0.0, 1.0, 0.15)
		tween.tween_interval(3.0)
		tween.tween_method(_speech.fade, 1.0, 0.0, 0.3)
		tween.tween_callback(_speech.hide)
	_full = full


# --- Fahren -------------------------------------------------------------------------------------


func _work(delta: float) -> void:
	var step := _steps[0]
	# Bis er sie auf der Gabel hat, kann sie jeder nehmen: Dann lässt er sie.
	# Nach dem GRAB fragen, nicht nach _pallet: Eine inzwischen gelöschte gälte dort als keine.
	if _steps.any(func(one: Array) -> bool: return one[0] == Step.GRAB):
		if not is_instance_valid(_pallet) or not _pallet.is_in_group("pallets") or not (_pallet.brings_bonus() or _pallet.rack) or is_needed(_pallet) \
				or _pallet.global_position.distance_to(_from) > 0.05:
			_give_up()
			return
	if _slot and cargo() and step[0] == Step.DRIVE and not _is_open(_slot):
		# Unterwegs zugestellt: gleich ein anderes Fach suchen.
		_slot = {}
		_steps.clear()
		_pause = 0.0
		return
	match step[0]:
		Step.DRIVE:
			_drive(step[1], delta)
		Step.LIFT:
			if _waits_for_people(Vector3.ZERO, _swing_left(step[2]), delta):
				return
			# Woran die Gabel wirklich stieße, weiß _turn_to und dreht dann andersherum oder rangiert.
			if not _turn_to(step[2], delta):
				return
			_set_fork(move_toward(truck.fork_height, step[1], Vehicle.FORK_SPEED * _game.progress.fork_factor(&"stapler") * delta))
			if is_equal_approx(truck.fork_height, step[1]):
				_steps.pop_front()
		Step.SLIDE:
			_slide(step[1], delta)
		Step.GRAB:
			truck.grab(_pallet)
			_steps.pop_front()
		Step.DROP:
			_drop()
		Step.SHED:
			_shed()
			_steps.pop_front()


func _drive(goal: Vector3, delta: float) -> void:
	if _way.is_empty():
		_steps.pop_front()
		return
	var next := _way[0]
	var gap := next - truck.position
	if gap.length() < 0.05:
		_way.remove_at(0)
		return
	_holds -= delta
	if _holds > 0.0:
		return
	if not _is_way_clear():
		_notes(_found)
		_blocked += delta
		if _blocked > Balance.STOWER.patience:
			# Neu nachsehen: Der Weg führt dann um das Hindernis herum.
			_blocked = 0.0
			_steps.clear()
			_pause = 0.0
		return
	_blocked = 0.0
	var yaw := atan2(-gap.x, -gap.z)
	_turn_to(yaw, delta)
	# In der Kurve langsamer, damit er nicht seitlich rutscht.
	var off := absf(angle_difference(truck.rotation.y, yaw))
	_move(next, _pace() * clampf(1.0 - off / 0.7, 0.0, 1.0) * (0.5 if truck.position.distance_to(goal) < 1.5 else 1.0), delta)


func _slide(goal: Vector3, delta: float) -> void:
	var gap := goal - truck.position
	if _waits_for_people(gap, 0.0, delta) or gap.length() > StaffDrive.NEARLY and _waits(truck.position + gap.normalized() * 1.4, FRONT, delta):
		return
	_move(goal, _pace() * 0.4, delta)
	if truck.position.distance_to(goal) < 0.01:
		_steps.pop_front()


func _move(goal: Vector3, pace: float, delta: float) -> void:
	var before := truck.position
	var at := truck.position.move_toward(goal, pace * delta)
	# Unter Paletten und in Fächer gehört die Gabel beim Einschieben hinein, in andere Geräte nicht.
	if at != before and not _bumps(at, truck.rotation.y, delta, Layers.VEHICLE if _steps[0][0] == Step.SLIDE else Layers.SOLID | Layers.LOOSE):
		truck.position = at
	truck.speed = (truck.position - before).dot(-truck.global_basis.z) / delta


func _pace() -> float:
	return Balance.STOWER.speed * _game.progress.drive_factor(&"stapler")


## Schwenkte er mit Gabel oder Ladung in etwas hinein, dreht er andersherum. Geht auch das nicht, wartet er.
func _turn_to(yaw: float, delta: float) -> bool:
	var left := angle_difference(truck.rotation.y, yaw)
	if absf(left) < 0.005:
		_spin = 0.0
		_swings = 0
		return true
	if signf(left) == _spin:
		_spin = 0.0
	var turn := minf(deg_to_rad(Balance.STOWER.turn) * delta, absf(left)) * (_spin if _spin else signf(left))
	if not _bumps(truck.position, truck.rotation.y + turn, delta):
		truck.rotation.y += turn
	elif _spin == 0.0 and not _touches(truck.position, truck.rotation.y - turn):
		_spin = -signf(left)
		_swings += 1
		if _swings > Balance.STOWER.swings:
			_leaves_swinging(yaw)
	elif _bumped > 1.0:
		_shunt(yaw)
	return false


## Er stieß auf beiden Seiten an und pendelte dazwischen, ohne je länger zu stehen: Kein anderer Zähler merkt das.
func _leaves_swinging(yaw: float) -> void:
	var steps := _steps.duplicate()
	if _steps[0][0] == Step.DRIVE:
		_turn_elsewhere(yaw)
	if _steps == steps and _swings > Balance.STOWER.swings * 3:
		_swings = 0
		_back_out()
		if _steps == steps:
			_give_up()


## Dreht sich dorthin zurück, wo es gerade hinausgeht, fährt ein Stück und dreht erst dort ganz herum. Wer zwischen zwei Sachen
## steht, kommt nur so heraus.
func _turn_elsewhere(yaw: float) -> void:
	if Engine.get_physics_frames() < _shunts_at:
		return
	_shunts_at = Engine.get_physics_frames() + Engine.physics_ticks_per_second
	var here := truck.rotation.y
	for side: float in [0.0, 1.0, -1.0]:
		for i in range(0 if side == 0.0 else 1, 1 if side == 0.0 else 8):
			var faces := here + side * i * 0.4
			if _touches(truck.position, faces):
				break
			for way: float in [1.0, -1.0]:
				for far in range(1, 7):
					var at := truck.position + Basis(Vector3.UP, faces).z * way * far * 0.5
					if _touches(at, faces):
						break
					if far % 2 == 0 and _turns_free(at, faces, yaw):
						_steps.push_front([Step.SLIDE, at])
						_steps.push_front([Step.LIFT, truck.fork_height, faces])
						_swings = 0
						_spin = 0.0
						return


func _turns_free(at: Vector3, from: float, yaw: float) -> bool:
	var short := angle_difference(from, yaw)
	return [short, short - TAU * signf(short)].any(func(turn: float) -> bool:
		var steps := ceili(absf(turn) / 0.25)
		return not range(1, steps + 1).any(func(i: int) -> bool: return _touches(at, from + turn * i / steps)))


## So herum kommt er hier nicht weiter. Er rangiert: gerade vor oder zurück bis dorthin, wo er am weitesten weiterdrehen kann. Steht er
## dafür schon richtig, weil der Kollege auf der anderen Seite inzwischen weg ist, dreht er dort herum.
func _shunt(yaw: float) -> void:
	if Engine.get_physics_frames() < _shunts_at:
		return
	_shunts_at = Engine.get_physics_frames() + Engine.physics_ticks_per_second
	var here := truck.rotation.y
	var best := _left_over(truck.position, yaw)
	best.x -= 0.2
	var goal := Vector3.INF
	# Gleich geht es gerade in ein Fach: Dafür steht er schon in der Reihe und bleibt dort.
	var ways: Array[Vector3] = []
	if _steps[0][0] == Step.DRIVE:
		ways = [truck.global_basis.z.normalized(), -truck.global_basis.z.normalized()]
	for way in ways:
		for i in range(1, 9):
			var at := truck.position + way * i * 0.4
			if _touches(at, here):
				break
			var over := _left_over(at, yaw)
			if over.x < best.x:
				best = over
				goal = at
	if goal.is_finite():
		_steps.push_front([Step.SLIDE, goal])
		_bumped = 0.0
		_swings = 0
		_spin = best.y
	elif best.y != _spin and not _touches(truck.position, here - 0.25 * (_spin if _spin else signf(angle_difference(here, yaw)))):
		_spin = best.y
		_swings += 1
		if _swings > Balance.STOWER.swings:
			_leaves_swinging(yaw)


## Wie viel Drehung dort fehlte, wenn er bis zum ersten Hindernis drehte (x), und ob andersherum (y wie _spin).
func _left_over(at: Vector3, yaw: float) -> Vector2:
	var short := angle_difference(truck.rotation.y, yaw)
	var best := Vector2(INF, 0.0)
	for turn: float in [short, short - TAU * signf(short)]:
		var steps := ceili(absf(turn) / 0.25)
		var done := 0
		while done < steps and not _touches(at, truck.rotation.y + turn * (done + 1) / steps):
			done += 1
		var over := absf(turn) * (steps - done) / steps
		if over < best.x:
			best = Vector2(over, 0.0 if turn == short else -signf(short))
	return best


## Steckt der Spieler in ihm, darf der heraus. Nur für ihn: Für alle anderen bleibt der Stapler immer fest, sonst sähe ihn
## niemand mehr, sobald er jemanden streift, und alle führen durch ihn und seine Ladung.
func _lets_out() -> void:
	var stuck := _is_taken(truck.position, BODY, Layers.PLAYER)
	if stuck == is_letting_out():
		return
	if stuck:
		_game.player.add_collision_exception_with(truck)
	else:
		_game.player.remove_collision_exception_with(truck)


func is_letting_out() -> bool:
	return truck in _game.player.get_collision_exceptions()


## Hielte ihn dieser Schritt neu an etwas fest? Dann bleibt er, wo er ist. Dauert es, setzt er zurück oder lässt den Auftrag liegen.
func _bumps(at: Vector3, yaw: float, delta: float, mask := Layers.SOLID | Layers.LOOSE) -> bool:
	if not _touches(at, yaw, mask):
		_bumped = maxf(_bumped - delta, 0.0)
		return false
	_notes(_found)
	_bumped += delta
	if _bumped > Balance.STOWER.patience * 3.0:
		_bumped = 0.0
		var steps := _steps
		_back_out()
		if _steps == steps:
			_give_up()
	return true


## Woran Stapler und Gabel samt Ladung dort tiefer hineinkämen als jetzt. Gerade in ein Fach hinein darf er, siehe _slide. Auf Leute
## achtet schon _waits_for_people.
func _touches(at: Vector3, yaw: float, mask := Layers.SOLID | Layers.LOOSE) -> bool:
	var there := Transform3D(Basis(Vector3.UP, yaw), at)
	for slim in StaffDrive.SLIMS:
		var hits := _outline_hits(there, slim, mask)
		if hits.is_empty():
			return false
		var known := _outline_hits(truck.transform, slim, mask).map(func(hit: Dictionary) -> Array: return [hit.rid, hit.shape, hit.part])
		for hit in hits:
			if [hit.rid, hit.shape, hit.part] not in known:
				_found = hit.collider
				return true
	return false


func _outline_hits(there: Transform3D, slim: float, mask: int) -> Array[Dictionary]:
	var box := BoxShape3D.new()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = mask
	query.exclude = [truck.get_rid()]
	var hits: Array[Dictionary] = []
	for part: Array in [[Vector3(1.06, 1.0, 1.96), 0.2], [Vector3(0.84 if cargo() else 0.54, 1.0, 1.4), -1.45]]:
		box.size = (part[0] - Vector3(slim, 0, slim)).maxf(0.04)
		query.transform = there * Transform3D(Basis.IDENTITY, Vector3(0, StaffDrive.LOOKS, part[1]))
		for hit in get_world_3d().direct_space_state.intersect_shape(query, StaffDrive.MOST):
			hit.part = part[1]
			hits.append(hit)
		var room := StaffDrive._outline(query.transform, -box.size.x / 2.0, box.size.x / 2.0, -box.size.z / 2.0, box.size.z / 2.0)
		for other in _game.crew.forks():
			if is_instance_valid(other) and other != truck and other.global_position.distance_to(there.origin) < 7.0 \
					and Geometry2D.intersect_polygons(room, StaffDrive.fork_outline(other)):
				hits.append({"rid": other.get_rid(), "collider": other, "shape": -1, "part": part[1]})
	return hits


func _set_fork(height: float) -> void:
	truck.set_fork(height)


## Fährt er gerade eine Strecke, statt zu rangieren?
func is_driving() -> bool:
	return not _steps.is_empty() and _steps[0][0] == Step.DRIVE and not _way.is_empty()


## Wartet kurz, siehe RightOfWay.
func hold(seconds: float, on: Node3D = null) -> void:
	_holds = maxf(_holds, seconds)
	_notes(on)


func _notes(thing: Variant) -> void:
	_waits_on = thing
	_waited_at = Engine.get_physics_frames()


## Worauf er gerade wartet, sonst null, siehe Standoff.
func waiting_on() -> Node3D:
	return _waits_on if is_instance_valid(_waits_on) and Engine.get_physics_frames() - _waited_at < 20 else null


## Kann er seine Stelle jetzt räumen? Mit der Gabel im Regal nicht.
func can_clear() -> bool:
	return not _steps.is_empty() and _steps[0][0] in [Step.DRIVE, Step.LIFT] and truck.fork_height <= TRAVEL_HEIGHT + 0.05


func has_room_at(at: Vector3) -> bool:
	var steps := ceili(truck.position.distance_to(at) / 0.4)
	# Die erste Probe liegt noch bei ihm selbst.
	return range(2, steps + 1).all(func(i: int) -> bool: return _grid.is_free(truck.position.lerp(at, float(i) / steps))) and not _is_taken(at, ROOM + Vector3(0.4, 0, 0.4), MASK)


## Wohin er gerade einschiebt oder herausfährt, sonst unendlich.
func slides_to() -> Vector3:
	return _steps[0][1] if _steps and _steps[0][0] == Step.SLIDE else Vector3.INF


## Dreht er sich gerade auf der Stelle, mit einem guten Stück vor sich?
func swings() -> bool:
	return _steps and _steps[0][0] == Step.LIFT and absf(angle_difference(truck.rotation.y, _steps[0][2])) > 0.2


## Macht einem BT die Spur frei und überlegt danach neu, womit er weitermacht.
func pull_over(at: Vector3, yaw: float) -> void:
	_way = PackedVector3Array([at])
	_steps = [[Step.DRIVE, at], [Step.LIFT, truck.fork_height, yaw]]
	_pause = maxf(_pause, Balance.CREW_MEETS.lets_pass)


## Steht auf den nächsten Metern des Wegs jemand oder etwas?
func _is_way_clear() -> bool:
	for far in SIGHT:
		var at := truck.position
		var along := Vector3.ZERO
		for next in _way:
			var length := at.distance_to(next)
			along = (next - at) * Vector3(1, 0, 1)
			at = at.move_toward(next, far)
			far -= length
			if far <= 0.0:
				break
		if _is_taken(at, FRONT, MASK & ~Layers.WORLD, along):
			return false
		for member in _game.crew.members():
			if not member.is_resting() and Vector2(member.global_position.x - at.x, member.global_position.z - at.z).length() < 1.1:
				_found = member
				return false
	return true


## Wer zu Fuß ist: das Personal und der Spieler.
func _people() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for member in _game.crew.members():
		if not member.errand.rides() or member.jack is HandJack:
			result.append(member.global_position)
	if _game.player.vehicle == null:
		result.append(_game.player.global_position)
	return result


## Arbeitet dort gerade jemand? Dann fährt er nicht erst hin.
func _is_manned(goal: Vector3, at: Vector3) -> bool:
	return _people().any(func(who: Vector3) -> bool:
		return Geometry3D.get_closest_point_to_segment(who * Vector3(1, 0, 1), goal * Vector3(1, 0, 1), at * Vector3(1, 0, 1)).distance_to(who * Vector3(1, 0, 1)) < 0.6 + Balance.STOWER_KEEPS)


## Steht jemand zu nah, dort wohin er fährt, dreht oder hebt, wartet er. Durch Leute fährt er nie; dauert es, bittet er um Platz.
## turn: So weit (Bogenmaß) dreht er dabei noch, mit Vorzeichen. Es zählt nur, wer dort steht, wo die Gabel vorbeikommt.
func _waits_for_people(way: Vector3, turn: float, delta: float) -> bool:
	var ahead := way.dot(-truck.global_basis.z) >= 0.0
	var close := func(who: Vector3) -> bool:
		var local := truck.to_local(who)
		if turn:
			return _is_in_swing(local, turn)
		if absf(local.x) > 0.6 + Balance.STOWER_KEEPS:
			return false
		return local.z < 0.0 and local.z > -2.1 - Balance.STOWER_KEEPS if ahead else local.z > 0.0 and local.z < 1.3 + Balance.STOWER_KEEPS
	if turn and _spin == 0.0 and _people().any(close):
		# Andersherum steht vielleicht niemand.
		var other := turn - TAU * signf(turn)
		if not _people().any(func(who: Vector3) -> bool: return _is_in_swing(truck.to_local(who), other)) and _swings <= Balance.STOWER.swings \
				and not _touches(truck.position, truck.rotation.y + signf(other) * 0.05):
			_spin = signf(other)
			_swings += 1
			return false
	if not _people().any(close):
		_asks = 0.0
		_vain = 0
		return false
	truck.speed = 0.0
	for member in _game.crew.members():
		if close.call(member.global_position):
			_notes(member)
	_asks += delta
	if _asks > Balance.STOWER.patience * 3.0:
		_asks = 0.0
		for member in _game.crew.members():
			if member.picking and not member.grip.is_busy() and member.grip.goods.is_empty() and close.call(member.global_position):
				member.picking.make_room()
		_vain += 1
		if _vain > 1 and ahead:
			var steps := _steps
			_back_out()
			if turn and _steps == steps:
				# Zurück geht es auch nicht. Stünde er weiter hier, versperrte er allen die Gasse.
				_vain = 0
				_give_up()
	return true


## Wie weit er noch dreht, bis er so steht, mit Vorzeichen; 0, wenn es kaum der Rede wert ist.
func _swing_left(yaw: float) -> float:
	var left := angle_difference(truck.rotation.y, yaw)
	if absf(left) <= 0.05:
		return 0.0
	return left - TAU * signf(left) if _spin and signf(left) != _spin else left


## Steht jemand (in seinem Raum) dort, wo Gabel oder Heck beim Drehen vorbeikommen, mit etwas Abstand?
func _is_in_swing(local: Vector3, turn: float) -> bool:
	var far := Vector2(local.x, local.z).length()
	if far < 1.2 + Balance.STOWER_KEEPS:
		return true
	if far > 2.1 + Balance.STOWER_KEEPS:
		return false
	var at := atan2(-local.x, -local.z)
	var room := (0.5 + Balance.STOWER_KEEPS) / far
	return [at - TAU, at, at + TAU].any(func(one: float) -> bool: return one > minf(turn, 0.0) - room and one < maxf(turn, 0.0) + room)


## Wer vor ihm steht, kommt nicht weg: Dann setzt er selbst gerade zurück, lässt ihn heraus und nimmt danach neu Anlauf.
func _back_out() -> void:
	var out := truck.global_basis.z.normalized()
	if _is_taken(truck.position + out * 1.4, FRONT, Layers.PLAYER | Layers.VEHICLE):
		# Dort hielte ihn _slide gleich wieder an.
		return
	# So weit, wie hinter ihm frei ist. Das Heck reicht einen guten halben Meter hinter seine Mitte.
	var far := 0.0
	for step: float in Balance.STOWER_BACKS.far:
		var clear := truck.position + out * (step + 0.6)
		if _is_taken(clear, FRONT, MASK) or _people().any(func(who: Vector3) -> bool: return who.distance_to(clear) < 1.2):
			break
		far = step
	if far == 0.0:
		return
	_vain = 0
	_pallet = null
	_shun_slot()
	_steps = [[Step.SLIDE, truck.position + out * far], [Step.LIFT, TRAVEL_HEIGHT, truck.rotation.y]]
	_pause = Balance.STOWER_BACKS.pause


## Beim Rangieren wartet er auf Leute und Fahrzeuge. Dauert es, setzt er zurück und nimmt neu Anlauf. Will er gerade rückwärts
## heraus, bleibt ihm nur zu warten: Hindurch fährt er nie.
func _waits(at: Vector3, room: Vector3, delta: float) -> bool:
	if not _is_taken(at, room, Layers.PLAYER | Layers.VEHICLE):
		_blocked = 0.0
		return false
	_notes(_found)
	_blocked += delta
	if _blocked >= Balance.STOWER.patience * 3.0:
		_blocked = 0.0
		if (at - truck.position).dot(truck.global_basis.z) < 0.0:
			_back_out()
	return true


## along: Fahrtrichtung dort. Ohne sie gilt, wie er gerade steht.
func _is_taken(at: Vector3, room: Vector3, mask: int, along := Vector3.ZERO) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = room
	query.shape = box
	query.collision_mask = mask
	query.exclude = [truck.get_rid()]
	# Gleich über dem Boden, damit auch eine leere Palette zählt.
	query.transform = Transform3D(Basis(Vector3.UP, atan2(-along.x, -along.z)) if along else truck.global_basis, at + Vector3.UP * (0.1 + room.y / 2.0))
	var hits := get_world_3d().direct_space_state.intersect_shape(query, 1)
	_found = hits[0].collider if hits else null
	return not hits.is_empty()


## Hierher kam er nicht: Beladen nähme er sonst gleich wieder dasselbe Fach. Eine Weile gehen andere vor.
func _shun_slot() -> void:
	if _slot and cargo():
		_shuns[_key_of(_slot.rack, _slot.index)] = Engine.get_physics_frames() + int(Balance.STOWER_SHUNS * Engine.physics_ticks_per_second)
	_slot = {}


static func _key_of(rack: Store, index: int) -> String:
	return "%d/%d" % [rack.get_instance_id(), index]


## Lässt den Auftrag liegen. Steckt er schon zwischen den Paletten, fährt er erst gerade zurück.
func _give_up() -> void:
	_pallet = null
	_shun_slot()
	# Der letzte gerade Weg führt aus dem Fach heraus; danach kommt höchstens noch das Senken der Gabel.
	var back := _steps.filter(func(one: Array) -> bool: return one[0] == Step.SLIDE)
	var inside: bool = _steps[0][0] in [Step.SLIDE, Step.GRAB]
	_steps.clear()
	if inside and back:
		_steps = [back[-1], [Step.LIFT, TRAVEL_HEIGHT, truck.rotation.y]]


func _drop() -> void:
	if not cargo():
		# Das Personal hat unterwegs die letzte Kiste davon verpackt.
		truck.load_pallet = null
		_steps.pop_front()
		return
	if not _is_open(_slot):
		# Zurück in die Gasse, dort sucht er neu.
		_steps = [_steps[1], [Step.LIFT, TRAVEL_HEIGHT, truck.rotation.y]]
		_slot = {}
		return
	var pallet := truck.load_pallet
	var stat := &"stowed" if pallet.fresh else &"refilled"
	truck._drop(_slot.rack.slot_transform(_slot.index), _slot)
	pallet.reparent(_game)
	pallet.fresh = false
	pallet.show_bonus()
	_game.progress.stats[stat] = _game.progress.stat(stat) + 1
	_slot = {}
	_steps.pop_front()
