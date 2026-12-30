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

## Jedes Mal, wenn das Auffangnetz griff, für Tests und Prüfwerkzeuge.
static var replanned: Array[String] = []

## Das Auffangnetz: seit wann er nicht näher kommt, wie nah er war, womit, und wie oft er schon neu ansetzte.
var _idle := 0.0
var _nearest := INF
var _about: Pallet
var _loaded := false
var _plans := 0
## Wo die Palette stand, bevor er sie holte.
var _from := Transform3D()
var _returns := false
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
		# Der Platz war weg: neu entscheiden, wohin damit.
		_carry_on()
	elif _find_work(tasks):
		_from = _work.pallet.global_transform
		_give(Duty.new(_work.task, _work).mount(jack).grab(_work.pallet).set_down(_goal()))
	elif jack.position.distance_to(who.home) > 1.0:
		_give(Duty.new(&"parken").mount(jack).drive(who.home))
	elif tasks.is_empty() and who.errand.rides():
		who.give(Duty.new(&"absteigen").dismount())


## Ein Stück ist zu Ende.
func note(duty: Duty, reason: StringName) -> void:
	stuck = &"" if reason == Duty.DONE else reason
	if duty.kind == &"zurueck" and reason == Duty.DONE:
		_returns = false
		quit()
		return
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
	_work = _next_work(tasks) if tasks else null
	if _work and not game.flow.take(_work, Balance.HAULER_NUMBER + who.get_index()):
		_work = null
	return _work != null


## Das Dringendste, das er nicht gerade liegen lässt.
func _next_work(tasks: Array) -> Flow.Work:
	for work in game.flow.open():
		if work.task in tasks and work.taker == Flow.NOBODY and not work.is_blocked() and _shuns.get(work.pallet, 0) < Engine.get_physics_frames():
			return work
	return null


## Das Auffangnetz: Kommt er lange nicht näher, setzt er zurück und fährt anders. Hilft das nicht, bringt er die Palette
## wieder dorthin, wo sie stand, und holt erst einmal eine andere.
func _watch(delta: float) -> void:
	var pallet: Pallet = _work.pallet if _work and is_instance_valid(_work.pallet) else null
	if pallet == null:
		_idle = 0.0
		_about = null
		return
	if stuck == Duty.NO_SPACE and who.duty == null:
		# Am Ziel ist alles voll: Da hilft kein anderer Weg.
		_idle = 0.0
		return
	var loaded := jack.load_pallet != null
	if pallet != _about or loaded != _loaded:
		if pallet != _about:
			_plans = 0
		_about = pallet
		_loaded = loaded
		_nearest = INF
	var goal := pallet.global_position
	if loaded:
		goal = _from.origin if _returns else _work.to
	var far := Vector2(jack.position.x - goal.x, jack.position.z - goal.z).length()
	if far < _nearest - 1.0:
		_nearest = far
		_idle = 0.0
	_idle += delta
	if _idle > Balance.HAULER_REPLANS:
		_replan(loaded)


func _replan(loaded: bool) -> void:
	_idle = 0.0
	_nearest = INF
	_plans += 1
	_returns = loaded and _plans % 2 == 0
	replanned.append("%s %s %s %s %s" % [who.nickname, _work.task, "back" if _returns else "again" if loaded or _plans % 2 else "other", stuck, jack.position.snappedf(0.1)])
	if _plans % 2 == 0:
		_shuns[_work.pallet] = Engine.get_physics_frames() + int((Balance.CREW_SHUNS + Balance.HAULER_REPLANS) * Engine.physics_ticks_per_second)
	who.errand.restart()
	_pause = 0.0


func _carry_on() -> void:
	if _returns:
		if game.crew.is_bay_free(_from, who):
			_give(Duty.new(&"zurueck").mount(jack).set_down(_from))
			return
		_returns = false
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
