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
var _pause := 0.0


func _init(for_game: Game, member: CrewMember, vehicle: Vehicle) -> void:
	game = for_game
	who = member
	jack = vehicle


## tasks: was er darf, das Dringendste zuerst; leer außerhalb der Arbeitszeit.
func step(delta: float, tasks: Array) -> void:
	_pause -= delta
	if who.duty or _pause > 0.0 or not who.lanes.is_usable():
		return
	_pause = Balance.CREW_THINKS
	if jack.load_pallet:
		_bring()
	elif _find_works(tasks):
		var duty := Duty.new(_works[0].task, _works[0]).mount(jack)
		for work in _works:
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


func task() -> StringName:
	return _works[0].task if _works else &""


## Die dringendste Arbeit, und was gleich daneben auf denselben Weg wartet. Er beginnt mit der, die vorn steht.
func _find_works(tasks: Array) -> bool:
	_works.clear()
	var found := _open(tasks)
	if found.is_empty():
		return false
	var urgent := found[0]
	found = found.filter(func(work: Flow.Work) -> bool:
		return work.task == urgent.task and _far(work, urgent.pallet) < NEAR and (work.task != Flow.VERLADEN or _lane(work) == _lane(urgent)))
	var last: Node3D = jack
	while found and _works.size() < LongJack.PLACES:
		found.sort_custom(func(one: Flow.Work, other: Flow.Work) -> bool: return _far(one, last) < _far(other, last))
		var work: Flow.Work = found.pop_front()
		if game.flow.take(work, Balance.HAULER_NUMBER + who.get_index()):
			_works.append(work)
			last = work.pallet
	return not _works.is_empty()


## Was frei ist, ohne das, was der Stapler gerade holt.
func _open(tasks: Array) -> Array[Flow.Work]:
	return game.flow.waiting(tasks).filter(func(work: Flow.Work) -> bool:
		return not game.stowers().any(func(stower: Stower) -> bool: return stower.wants(work.pallet)))


static func _far(work: Flow.Work, thing: Node3D) -> float:
	return work.pallet.global_position.distance_to(thing.global_position)


## Bringt die äußerste Palette an ihren Platz, danach kommt die nächste dran.
func _bring() -> void:
	var mine := _works.filter(func(work: Flow.Work) -> bool: return work.pallet == jack.load_pallet)
	if mine.is_empty():
		_give(Duty.new(&"abstellen").mount(jack).set_down(game.crew.free_floor(jack.position)))
		return
	var work: Flow.Work = mine[0]
	var place := _goal(work)
	if game.crew.is_bay_free(place, who):
		_give(Duty.new(BRINGS, work).mount(jack).set_down(place))
	else:
		stuck = Duty.NO_SPACE


func _give(duty: Duty) -> void:
	duty.stays = true
	who.give(duty)


func _goal(work: Flow.Work) -> Transform3D:
	if work.task == Flow.VERLADEN:
		for i in Crew.BAYS:
			var place := Crew.bay_place(_lane(work), i)
			if game.crew.is_bay_free(place, who):
				return place
	return Transform3D(Basis.IDENTITY, work.to)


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
