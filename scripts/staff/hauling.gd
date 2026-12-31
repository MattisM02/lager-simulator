class_name Hauling
extends RefCounted
## Was ein BT-Fahrer tut: Arbeit der Kette (Flow) nehmen, bis zu drei Paletten holen, ans Ziel fahren, abmelden. Ohne Arbeit steht
## er mit seinem BT an seinem Platz und wartet.

## So heißt ein Stück, das eine Palette ans Ziel bringt.
const BRINGS := &"bringen"
## So nah (m) muss die nächste Palette stehen, damit er sie gleich mitnimmt.
const NEAR := 9.0

var game: Game
var who: CrewMember
var jack: Vehicle
## Warum gerade nichts geht, siehe Duty; leer, wenn alles läuft.
var stuck := &""

## Was er vorhat und was davon schon auf der Gabel liegt, von innen nach außen.
var _works: Array[Flow.Work] = []
var _looks := 0.0
var _pause := 0.0

## Jedes Mal, wenn das Auffangnetz griff, für Tests und Prüfwerkzeuge.
static var replanned: Array[String] = []

## Das Auffangnetz: seit wann er nicht näher kommt, wie nah er war, womit, und wie oft er schon neu ansetzte.
var _idle := 0.0
var _nearest := INF
var _about: Pallet
var _loaded := false
var _plans := 0
## Palette -> wo sie stand, bevor er sie holte.
var _homes := {}
var _returns := false
## So oft holte er schon Ware, während fertige Aufträge warteten.
var _between := 0
## Palette -> bis zu welchem Bild er sie liegen lässt.
var _shuns := {}


func _init(for_game: Game, member: CrewMember, vehicle: Vehicle) -> void:
	game = for_game
	who = member
	jack = vehicle


## tasks: was er darf, das Dringendste zuerst; leer außerhalb der Arbeitszeit.
func step(delta: float, tasks: Array) -> void:
	_pause -= delta
	_watch(delta)
	if who.duty or _pause > 0.0 or not who.lanes.is_usable():
		return
	_pause = Balance.CREW_THINKS
	if jack.load_pallet:
		_bring()
	elif _find_works(tasks):
		var duty := Duty.new(_works[0].task, _works[0]).mount(jack)
		_homes.clear()
		for work in _works:
			_homes[work.pallet] = work.pallet.global_transform
			duty.grab(work.pallet)
		_give(duty)
	elif jack.position.distance_to(who.home) > 1.0:
		_give(Duty.new(&"parken").mount(jack).drive(who.home))
	elif tasks and not who.errand.rides():
		# Er wartet auf seinem Gerät, nicht am Pausentisch.
		_give(Duty.new(&"bereit").mount(jack))
	elif tasks.is_empty() and who.errand.rides():
		who.give(Duty.new(&"absteigen").dismount())


## Ein Stück ist zu Ende.
func note(duty: Duty, reason: StringName) -> void:
	stuck = &"" if reason == Duty.DONE else reason
	var loaded: Array[Pallet] = (jack as LongJack).loads()
	if duty.kind == &"zurueck" and reason == Duty.DONE:
		_returns = false
	# Steht sie am Ziel, zählt sie. Was weder dort noch auf der Gabel ist, darf ein anderer holen.
	for work in _works.duplicate():
		if work.pallet in loaded:
			continue
		_works.erase(work)
		if duty.about == work and reason == Duty.DONE and duty.kind == BRINGS:
			_deliver(work)
		else:
			game.flow.drop(work)
	if reason == Duty.DONE:
		_pause = 0.0


## Hört auf und gibt die Arbeit zurück, die noch nicht auf der Gabel liegt.
func quit() -> void:
	var loaded: Array[Pallet] = (jack as LongJack).loads()
	for work in _works.duplicate():
		if work.pallet not in loaded:
			game.flow.drop(work)
			_works.erase(work)


## Wo er diese Palette geholt hat, sonst die Identität.
func home_of(pallet: Pallet) -> Transform3D:
	return _homes.get(pallet, Transform3D.IDENTITY)


func task() -> StringName:
	return _works[0].task if _works else &""


## Fertige Aufträge gehen vor: Dort kommt das Geld herein, und der Versandplatz darf nicht volllaufen. Staut sich die Annahme
## oder fehlt den Packern etwas daraus, holt er dazwischen Ware.
func _find_works(tasks: Array) -> bool:
	_works.clear()
	var kinds := {}
	for work in _open(tasks):
		kinds.get_or_add(work.task, []).append(work)
	var waits := kinds.has(Flow.VERLADEN)
	if not waits:
		_between = 0
		return kinds.has(Flow.HOLEN) and _gather(kinds[Flow.HOLEN], LongJack.PLACES)
	if kinds.has(Flow.HOLEN) and _between < Balance.HAULER_FETCHES_BETWEEN:
		var missing: Array = kinds[Flow.HOLEN].filter(_is_missing)
		if (missing or game.free_inbound_slots().is_empty()) and _gather(missing if missing else kinds[Flow.HOLEN], Balance.HAULER_HURRIES):
			_between += 1
			return true
	_between = 0
	return _gather(kinds[Flow.VERLADEN], LongJack.PLACES)


## Fehlt diese Ware in der Halle, und ein offener Auftrag braucht sie?
func _is_missing(work: Flow.Work) -> bool:
	return game.flow.gaps.any(func(gap: Dictionary) -> bool: return gap.state == &"fehlt" and work.pallet.crates.has(gap.good))


## Die dringendste, und was gleich daneben auf denselben Weg wartet. Er beginnt mit der, die vorn steht.
func _gather(found: Array, most: int) -> bool:
	var urgent: Flow.Work = found[0]
	found = found.filter(func(work: Flow.Work) -> bool: return _far(work, urgent.pallet) < NEAR)
	var last: Node3D = jack
	while found and _works.size() < most:
		# Hinten in der Reihe kommt er erst heran, wenn vorn nichts mehr steht.
		var open := found.filter(_is_open_in_front)
		if open.is_empty():
			break
		open.sort_custom(func(one: Flow.Work, other: Flow.Work) -> bool: return _far(one, last) < _far(other, last))
		var work: Flow.Work = open[0]
		found.erase(work)
		if game.flow.take(work, Balance.HAULER_NUMBER + who.get_index()):
			_works.append(work)
			last = work.pallet
	return not _works.is_empty()


## Kommt er an sie heran? In den Wareneingang fährt er nur von der Halle aus, an den Versandplatz von zwei Seiten.
func _is_open_in_front(work: Flow.Work) -> bool:
	var at := work.pallet.global_position
	if work.task == Flow.HOLEN:
		return not _is_behind(at, Vector3.RIGHT)
	return not _is_behind(at, Vector3.FORWARD) or not _is_behind(at, Vector3.BACK) \
			and not Hall.columns().any(func(post: Vector2) -> bool: return absf(post.x - at.x) < 0.9 and post.y > at.z and post.y < at.z + 6.0)


## Steht auf dieser Seite noch eine davor, die er nicht selbst gleich mitnimmt?
func _is_behind(at: Vector3, out: Vector3) -> bool:
	return game.get_tree().get_nodes_in_group("pallets").any(func(pallet: Pallet) -> bool:
		var gap := pallet.global_position - at
		return gap.dot(out) > 0.8 and gap.dot(out) < 5.0 and absf(gap.dot(out.cross(Vector3.UP))) < 0.8 and pallet.global_position.y < 0.5 \
				and not _works.any(func(mine: Flow.Work) -> bool: return mine.pallet == pallet))


## Fährt er gerade in dieser Reihe des Wareneingangs, oder ist er dorthin unterwegs?
func uses_row(at: Vector3) -> bool:
	return is_in_row(jack.global_position, at) or _works.any(func(work: Flow.Work) -> bool:
		return work.task == Flow.HOLEN and is_instance_valid(work.pallet) and is_in_row(work.pallet.global_position, at))


## Steht das in der Reihe dieses Platzes, oder gerade davor?
static func is_in_row(what: Vector3, at: Vector3) -> bool:
	return absf(what.z - at.z) < 1.4 and what.x < Hall.INBOUND_AREA.end.x + 4.0


## Was frei ist, ohne das, was der Stapler gerade holt.
func _open(tasks: Array) -> Array[Flow.Work]:
	return game.flow.waiting(tasks).filter(func(work: Flow.Work) -> bool:
		return _shuns.get(work.pallet, 0) < Engine.get_physics_frames() and not game.stowers().any(func(stower: Stower) -> bool: return stower.wants(work.pallet)))


static func _far(work: Flow.Work, thing: Node3D) -> float:
	return work.pallet.global_position.distance_to(thing.global_position)


## Bringt die äußerste Palette an ihren Platz, danach kommt die nächste dran.
func _bring() -> void:
	var mine := _works.filter(func(work: Flow.Work) -> bool: return work.pallet == jack.load_pallet)
	if mine.is_empty():
		_give(Duty.new(&"abstellen").mount(jack).set_down(game.crew.free_floor(jack.position, 0.0, true)))
		return
	var work: Flow.Work = mine[0]
	if _returns:
		if _homes.has(work.pallet) and game.crew.is_bay_free(_homes[work.pallet], who):
			_give(Duty.new(&"zurueck").mount(jack).set_down(_homes[work.pallet]))
			return
		_returns = false
	var place := _goal(work)
	if work.task == Flow.HOLEN and not game.crew.is_bay_free(place, who):
		var other := game.flow.other_spot(work)
		if other.is_finite():
			work.to = other
			place = _goal(work)
	if game.crew.is_bay_free(place, who):
		_give(Duty.new(BRINGS, work).mount(jack).set_down(place))
	else:
		stuck = Duty.NO_SPACE


## Womit er gerade beschäftigt ist: mit der nächsten, die er holt, sonst mit der äußersten auf der Gabel.
func _current() -> Flow.Work:
	var loaded: Array[Pallet] = (jack as LongJack).loads()
	var brings: bool = loaded and (who.duty == null or who.duty.kind in [BRINGS, &"zurueck"])
	for work in _works:
		if is_instance_valid(work.pallet) and (work.pallet == jack.load_pallet if brings else work.pallet not in loaded):
			return work
	return null


func _is_gone(work: Flow.Work) -> bool:
	return not is_instance_valid(work.pallet) or work.pallet.collision_layer == 0 and work.pallet not in (jack as LongJack).loads()


func _is_blocked(work: Flow.Work) -> bool:
	# Seine eigenen setzt er beim Abstellen kurz daneben ab, die zählen nicht.
	return game.get_tree().get_nodes_in_group("pallets").any(func(pallet: Pallet) -> bool:
		return pallet.collision_layer != 0 and pallet.global_position.distance_to(work.to) < 0.9 \
				and not _works.any(func(mine: Flow.Work) -> bool: return mine.pallet == pallet)) \
			and game.flow.other_spot(work).is_finite()


## Das Auffangnetz: Kommt er lange nicht näher, setzt er zurück und fährt anders. Hilft das nicht, bringt er die Palette
## wieder dorthin, wo sie stand, und holt erst einmal eine andere.
func _watch(delta: float) -> void:
	if who.duty and _works.any(_is_gone):
		# Weg oder schon auf einer anderen Gabel: Er fährt ihr nicht nach und gibt auch ihren Platz frei.
		for gone: Flow.Work in _works.filter(_is_gone):
			game.flow.drop(gone)
			_works.erase(gone)
		who.drop_duty()
	var work := _current()
	if work == null:
		_idle = 0.0
		_about = null
		return
	if who.duty and who.errand.drive.is_queued():
		_idle = 0.0
		return
	_looks -= delta
	if _looks <= 0.0:
		_looks = 1.0
		if work.task == Flow.HOLEN and who.duty and who.duty.kind == BRINGS and _is_blocked(work):
			# Unterwegs hat jemand etwas auf seinen Platz gestellt: gleich einen anderen suchen, nicht erst davor.
			who.drop_duty()
	if stuck == Duty.NO_SPACE and who.duty == null:
		# Am Ziel ist alles voll: Da hilft kein anderer Weg.
		_idle = 0.0
		return
	var loaded := work.pallet in (jack as LongJack).loads()
	if work.pallet != _about or loaded != _loaded:
		if work.pallet != _about:
			_plans = 0
		_about = work.pallet
		_loaded = loaded
		_nearest = INF
	var goal := work.pallet.global_position
	if loaded:
		goal = (_homes[work.pallet] as Transform3D).origin if _returns and _homes.has(work.pallet) else work.to
	var far := Vector2(jack.position.x - goal.x, jack.position.z - goal.z).length()
	# Auf dem Weg zu seinem Gerät kommt auch das nicht näher, das ist kein Klemmen.
	if far < _nearest - 1.0 or not who.errand.rides() and who.gait.speed > 0.3:
		_nearest = minf(far, _nearest)
		_idle = 0.0
	_idle += delta
	if _idle > Balance.HAULER_REPLANS:
		_replan(work, loaded)


func _replan(work: Flow.Work, loaded: bool) -> void:
	_idle = 0.0
	_nearest = INF
	_plans += 1
	var again := _plans % 2 == 1
	_returns = loaded and not again
	replanned.append("%s %s %s %s %s" % [who.nickname, work.task, "again" if again else "back" if loaded else "other", stuck, jack.position.snappedf(0.1)])
	if not again:
		_shuns[work.pallet] = Engine.get_physics_frames() + int((Balance.CREW_SHUNS + Balance.HAULER_REPLANS) * Engine.physics_ticks_per_second)
	who.errand.restart()
	_pause = 0.0


func _give(duty: Duty) -> void:
	duty.stays = true
	who.give(duty)


func _goal(work: Flow.Work) -> Transform3D:
	if work.task == Flow.VERLADEN:
		for i in Crew.BAYS:
			var place := Crew.bay_place(_lane(work), i)
			if game.crew.is_bay_free(place, who) and not _pokes_the_wall(place):
				return place
	return Transform3D(Basis.IDENTITY, work.to)


## Liegt die Palette nicht ganz außen auf der Gabel, ragt die Spitze weit darüber hinaus und dicht am Tor bis in die Wand.
func _pokes_the_wall(place: Transform3D) -> bool:
	var on := (jack as LongJack).load_pallet
	if on == null:
		return false
	var over := BtModel.FORK_TIP - jack.to_local(on.global_position).z
	var out := place.basis.z.normalized() * signf(place.basis.z.dot(place.origin))
	var tip := place.origin + out * over
	return not Hall.room_rect().has_point(Vector2(tip.x, tip.z))


## Steht am Ziel. Am Tor zählt sie jetzt, und dann kommt das Geld.
func _deliver(work: Flow.Work) -> void:
	if is_instance_valid(work.pallet) and work.task == Flow.VERLADEN:
		if work.order.packed:
			game.hand_over(work.order, work.pallet, _lane(work))
		else:
			game._on_pallet_dropped(work.pallet)
	game.flow.finish(work)


static func _lane(work: Flow.Work) -> int:
	return clampi(work.order.lane, 0, Hall.outbound_gates().size() - 1)
