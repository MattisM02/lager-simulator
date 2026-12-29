class_name Hauling
extends RefCounted
## Was ein BT-Fahrer tut: Arbeit der Kette (Flow) nehmen, die Palette holen, sie ans Ziel fahren, abmelden. Ohne Arbeit steht
## er mit seinem BT an seinem Platz und wartet.

var game: Game
var who: CrewMember
var jack: Vehicle
## Warum gerade nichts geht, siehe Duty; leer, wenn alles läuft.
var stuck := &""

var _work: Flow.Work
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
		# Der Platz war weg: neu entscheiden, wohin damit.
		_carry_on()
	elif _find_work(tasks):
		_give(Duty.new(_work.task, _work).mount(jack).grab(_work.pallet).set_down(_goal()))
	elif jack.position.distance_to(who.home) > 1.0:
		_give(Duty.new(&"parken").mount(jack).drive(who.home))
	elif tasks.is_empty() and who.errand.rides():
		who.give(Duty.new(&"absteigen").dismount())


## Ein Stück ist zu Ende.
func note(duty: Duty, reason: StringName) -> void:
	stuck = &"" if reason == Duty.DONE else reason
	if _work == null or duty.about != _work:
		return
	if reason == Duty.DONE:
		_deliver()
		_pause = 0.0
	elif jack.load_pallet == null:
		quit()


## Hört auf und gibt die Arbeit zurück.
func quit() -> void:
	if _work and jack.load_pallet == null:
		game.flow.drop(_work)
		_work = null


func task() -> StringName:
	return _work.task if _work else &""


func _find_work(tasks: Array) -> bool:
	_work = game.flow.next_work(tasks) if tasks else null
	if _work and not game.flow.take(_work, Balance.HAULER_NUMBER + who.get_index()):
		_work = null
	return _work != null


func _carry_on() -> void:
	if _work == null:
		_give(Duty.new(&"abstellen").mount(jack).set_down(game.crew.free_floor(jack.position)))
	elif game.crew.is_bay_free(_goal(), who):
		_give(Duty.new(_work.task, _work).mount(jack).set_down(_goal()))
	else:
		stuck = Duty.NO_SPACE


func _give(duty: Duty) -> void:
	duty.stays = true
	who.give(duty)


func _goal() -> Transform3D:
	if _work.task == Flow.VERLADEN:
		for i in Crew.BAYS:
			var place := Crew.bay_place(_lane(_work), i)
			if game.crew.is_bay_free(place, who):
				return place
	return Transform3D(Basis.IDENTITY, _work.to)


## Steht am Ziel. Am Tor zählt sie jetzt, und dann kommt das Geld.
func _deliver() -> void:
	var work := _work
	_work = null
	if is_instance_valid(work.pallet) and work.task == Flow.VERLADEN:
		if work.order.packed:
			game.hand_over(work.order, work.pallet, _lane(work))
		else:
			game._on_pallet_dropped(work.pallet)
	game.flow.finish(work)


static func _lane(work: Flow.Work) -> int:
	return clampi(work.order.lane, 0, Hall.outbound_gates().size() - 1)
