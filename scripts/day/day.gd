class_name Day
extends Node
## Der Arbeitstag: am Auto ankommen, umziehen, stempeln, arbeiten, ausstempeln, am Auto Feierabend machen.
## Aufträge, Eilaufträge und Personal laufen nur, solange man eingestempelt ist (siehe Game._process).

## Ein Schritt des Tages ist getan, für Klang und Anzeige.
signal stepped(what: StringName)
## Der Tag ist um und schon gebucht: {number, earned, shipped, own, crates, wages, before, rise}, dazu goal, bet und record, siehe _settle().
signal ended(result: Dictionary)
## Ein neuer Morgen am Auto.
signal began(number: int)
## An der Tafel im Büro: die Ausbauten zeigen.
signal board_used
## Vor einem Bereich, den man gleich kaufen kann.
signal zone_used(id: StringName)
## Am Funkgerät im Büro: Die Ansage lässt sich ändern.
signal radio_used
## Die Wette am Brett ist angenommen.
signal bet_taken
## Vor den Andenken an die Meilensteine.
signal trophies_used

## MORNING: vom Auto bis zur Stempeluhr. WORK: eingestempelt. EVENING: ausgestempelt, auf dem Weg
## zum Auto. HOME: Der Tag ist abgerechnet, bis es weitergeht.
## MEETING: gestempelt, aber die Ansage im Lager steht noch aus.
enum Phase { MORNING, WORK, EVENING, HOME, MEETING }

## Welche Zahlen aus der Statistik abends in der Bilanz stehen.
const COUNTED: Array[StringName] = [&"earned", &"shipped", &"own", &"crates"]
## Dazu, woran sich die Tagesziele messen (Briefing.FOCUS).
const MEASURED: Array[StringName] = [&"swift", &"clean", &"stored", &"trained", &"quirks"]
## So nah muss man an Spind, Uhr und Auto stehen.
const REACH := 1.7
const CHANGE_TIME := 2.0
## So weit vor der Tür zum Eingang bleibt ein Fahrzeug stehen, damit der Weg frei ist.
const GET_OFF := 3.0

var phase := Phase.WORK
var number := 1
var minutes := float(Balance.DAY_START)
var changed := true
## Läuft die Uhr? Tests und Werkzeuge, die nur die Szene einbauen, arbeiten in einer Schicht ohne Ende.
var running := false
## Schwerpunkt aus der Ansage und wie viel davon heute das Ziel ist. Leer an Tagen ohne Ansage.
var focus := &""
var goal := 0
## Stand der Zählung, als die Ansage geändert wurde; davor zählt nichts für das neue Ziel.
var goal_from := 0
## Heute schon gefunkt? Einmal am Tag hört das Team zu.
var radioed := false
var meeting: Meeting
var incidents: Incidents
var bet := Bet.new()
## Der alte Chef: führt am ersten Tag durchs Lager.
var tour: Tutorial
## Die Stufen vom Feierabend, bis man sie gesehen hat: {steps: [{level, signs}]}, sonst leer. Wer vorher beendet, sieht sie
## am nächsten Morgen.
var feast := {}
## Ist dieser Tag gebucht? Ein Stand aus der früheren Heimfahrt ist es vielleicht nicht, siehe _catch_up().
var _settled := true
## Nur beim Laden eines älteren Stands: Ziel, Wette, Rekord und Stufen sind schon gezahlt.
var _paid_early := false
## Wie lange die Taste zum Überspringen schon gehalten wird, 0 bis 1.
var skipping := 0.0
## Zahlen vom Morgen und die Bilanz des Vortags.
var _before := {}
var _last := {}
var _said_end := false
var _nodding := false
var _busy := 0.0
var _skip_held := false

var _game: Game
var _place: Entrance


func _init(game: Game) -> void:
	name = "Day"
	_game = game
	meeting = Meeting.new(game)
	incidents = Incidents.new(game)
	tour = Tutorial.new(game)


func _ready() -> void:
	_place = _game.entrance
	add_child(meeting)
	add_child(incidents)
	add_child(tour)
	if _before.is_empty():
		_count()


# --- Was andere wissen wollen -------------------------------------------------------------------


## Laufen Aufträge, Fristen und Personal gerade?
func is_working() -> bool:
	return phase == Phase.WORK


## Kommen noch neue Aufträge, und fängt das Personal noch etwas an?
func takes_orders() -> bool:
	return is_working() and minutes < Balance.DAY_LAST_ORDER


## Vom Auto bis zur Ansage, und danach noch, bis der Kreis sich auflöst.
func is_before_work() -> bool:
	return running and (phase in [Phase.MORNING, Phase.MEETING] or _nodding)


## Zeit für die Pause in der Kantine?
func is_lunch() -> bool:
	return running and is_working() and minutes >= Balance.DAY_LUNCH.x and minutes < Balance.DAY_LUNCH.y


## Der wievielte Tag der Langzeitkurve heute ist. Ältere Spielstände haben dort schon mehr Tage hinter sich als hier.
func season() -> int:
	var variety := _game.progress.variety
	if not phase in [Phase.MORNING, Phase.MEETING]:
		return variety.day
	return maxi(number, variety.day + (1 if number > 1 else 0))


func is_over() -> bool:
	return minutes >= Balance.DAY_END


static func clock_text(at: float) -> String:
	return "%02d:%02d" % [int(at) / 60, int(at) % 60]


## 0 am Schichtbeginn, 1 am Feierabend.
func part() -> float:
	return clampf((minutes - Balance.DAY_START) / (Balance.DAY_END - Balance.DAY_START), 0.0, 1.0)


# --- Ablauf -------------------------------------------------------------------------------------


## Neuer Tag am Auto.
func arrive() -> void:
	running = true
	phase = Phase.MORNING
	_settled = false
	minutes = Balance.DAY_ARRIVE
	changed = false
	_said_end = false
	focus = &""
	goal = 0
	goal_from = 0
	radioed = false
	_game.progress.variety.clocked = false
	incidents.begin(number)
	bet.offer(number, _last.get(&"own", 0))
	_count()
	meeting.call_in()
	_game.player.dress(false)
	_put(Entrance.CAR_SPOT, Entrance.CAR_YAW)
	Noises.play(_place, &"car_door", Entrance.CAR + Vector3.UP)
	tour.new_day(number)
	began.emit(number)


## Ein geladener Stand mitten am Tag, oder ein älterer ohne Tag: gleich in der Schicht.
func resume() -> void:
	running = true
	# Der Tag gibt die besonderen Tage vor, nicht deren eigene Uhr.
	_game.progress.variety.clocked = false
	_apply_focus()
	tour.resume.call_deferred()
	match phase:
		Phase.MEETING:
			_put(Entrance.CLOCK, Entrance.CLOCK_YAW)
		Phase.MORNING:
			_game.player.dress(changed)
			_put(Entrance.CAR_SPOT, Entrance.CAR_YAW)
		Phase.EVENING:
			_game.player.dress(changed)
			_put(Entrance.CLOCK, Entrance.CLOCK_YAW)
		Phase.HOME:
			_catch_up()
			_next()


func _count() -> void:
	for id in COUNTED + MEASURED:
		_before[id] = Briefing.count(_game.progress, id)
	_before[&"xp"] = _game.progress.xp


func _put(at: Vector3, yaw: float) -> void:
	var player := _game.player
	if player.vehicle:
		var left := player.vehicle
		left.driver = null
		left.speed = 0.0
		player.vehicle = null
		player.get_node("Shape").set_deferred("disabled", false)
	player.velocity = Vector3.ZERO
	player.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.02)
	player.rig.yaw = yaw
	player.rig.pitch = 0.0
	player.reset_physics_interpolation()


func _process(delta: float) -> void:
	if not running:
		return
	_busy = maxf(_busy - delta, 0.0)
	match phase:
		Phase.MORNING:
			minutes = minf(minutes + delta * (Balance.DAY_START - Balance.DAY_ARRIVE) / Balance.DAY_MORNING, Balance.DAY_START - 1.0)
			if not tour.replaces_meeting():
				meeting.tick()
		Phase.MEETING:
			meeting.tick()
			if not meeting.is_open and _game.player.has_control() and meeting.reached():
				_open_meeting()
		Phase.WORK:
			minutes = minf(minutes + delta * (Balance.DAY_END - Balance.DAY_START) / Balance.DAY_LENGTH, Balance.DAY_LATEST)
			if _nodding and not tour.replaces_meeting():
				meeting.tick()
			if is_over() and not _said_end:
				_said_end = true
				stepped.emit(&"feierabend")
				_game.message.emit("Feierabend · Angefangenes noch fertig machen, dann ausstempeln")
	_place.show_time(minutes)
	_place.show_lunch(is_lunch())
	_skip(delta)
	_game.weather.daylight.minutes = minutes


func _skip(delta: float) -> void:
	# Nach dem Überspringen des Rundgangs erst loslassen, sonst kürzt derselbe Druck gleich den Weg ab.
	if not Input.is_action_pressed(&"skip_way"):
		_skip_held = false
	var can: bool = can_skip() and not _skip_held and not meeting.is_open and _game.player.has_control() and not _game.curtained and _busy == 0.0 \
			and not _game.player.rig.is_arriving()
	if not can or not Input.is_action_pressed(&"skip_way"):
		skipping = 0.0
		return
	skipping = minf(skipping + delta / Balance.DAY_SKIP, 1.0)
	if skipping < 1.0:
		return
	skipping = 0.0
	if tour.is_on():
		_skip_held = true
		tour.skip()
		return
	if phase == Phase.EVENING:
		_put(Entrance.CAR_SPOT, Entrance.CAR_YAW)
		_go_home()
		return
	# Noch steht man draußen: Bis zum Schnitt kommen auch die anderen an.
	_game.crew.call_together()
	# Die Ansage selbst macht man immer; mit zweimal Bestätigen ist sie fertig.
	if phase == Phase.MORNING:
		changed = true
		_game.player.dress(true)
		_stamp()
	_put(meeting.spot(), PI / 2)


## Gibt es gerade etwas abzukürzen? Im Fahrzeug liegt die Taste auf dem Gamepad zu nah.
func can_skip() -> bool:
	return phase in [Phase.MORNING, Phase.MEETING, Phase.EVENING] or phase == Phase.WORK and tour.is_on() and _game.player.vehicle == null


func _stamp() -> void:
	phase = Phase.MEETING
	minutes = Balance.DAY_START
	_place.punch()
	Noises.play(_place, &"punch_clock", Entrance.CLOCK + Vector3.UP * 1.3)
	stepped.emit(&"stempeln")
	if tour.replaces_meeting():
		open_shift(&"normal", Balance.TUTORIAL_FOCUS)


func _open_meeting() -> void:
	var rig := _game.player.rig
	create_tween().tween_method(func(yaw: float) -> void: rig.yaw = yaw, rig.yaw, rig.yaw + angle_difference(rig.yaw, PI / 2), 0.35).set_trans(Tween.TRANS_SINE)
	rig.pitch = 0.0
	meeting.open()


## Die Ansage ist gemacht: Der gewählte Tag beginnt, siehe Variety und Briefing.
func open_shift(day: StringName, on: StringName) -> void:
	goal = Briefing.target(on, _last)
	_begin(season(), day, on)


func _begin(at: int, day: StringName, on: StringName) -> void:
	focus = on
	_apply_focus()
	_game.progress.variety.begin_day(at, day)
	phase = Phase.WORK
	_game.start_shift()
	stepped.emit(&"ansage")
	_nodding = true
	# Erst nicken, dann verteilen sich alle.
	await get_tree().create_timer(1.4, false).timeout
	_nodding = false
	meeting.dismiss()
	_game.crew.dismiss()


## Neue Ansage über Funk, einmal am Tag. Das neue Ziel verlangt so viel, wie vom Tag noch übrig ist.
func change_focus(on: StringName) -> void:
	if not can_radio() or on == focus or not Briefing.FOCUS.has(on):
		return
	radioed = true
	var left := clampf((Balance.DAY_END - minutes) / (Balance.DAY_END - Balance.DAY_START), 0.0, 1.0)
	focus = on
	goal_from = 0
	goal_from = reached_goal()
	goal = maxi(ceili(Briefing.target(on, _last) * left), 1)
	_apply_focus()
	stepped.emit(&"funk")


func can_radio() -> bool:
	return phase == Phase.WORK and not radioed and not is_over() and focus != &""


func _apply_focus() -> void:
	_game.progress.variety.focus = Briefing.FOCUS[focus].effects if Briefing.FOCUS.has(focus) else {}


## Was der Vortag eingebracht hat.
func earned_before() -> int:
	return _last.get(&"earned", 0)


## So viel ist vom Tagesziel geschafft.
func reached_goal() -> int:
	return Briefing.count(_game.progress, Briefing.FOCUS[focus].goal) - int(_before.get(Briefing.FOCUS[focus].goal, 0)) - goal_from if focus != &"" else 0


## Kisten in der Hand kommen zurück zu ihrer Ware ins Regal. Wo kein Platz ist, bleiben sie in der Hand: Verloren geht nichts.
func _put_back() -> void:
	var left: Array[StringName] = []
	for good: StringName in _game.player.carried:
		var home := func(pallet: Pallet) -> bool: return pallet != null and not pallet.crates.is_empty() and not pallet.is_full() \
				and pallet.crates.all(func(crate: StringName) -> bool: return crate == good)
		var found := false
		for rack: Store in _game.get_tree().get_nodes_in_group("stores"):
			var fitting := rack.slots.filter(home)
			if fitting:
				found = (fitting[0] as Pallet).add_crate(good)
				break
		if not found:
			left.append(good)
	if left.size() < _game.player.carried.size():
		_game.message.emit("Kisten zurück ins Regal gestellt")
	_game.player.carry(left)


func _stamp_out() -> void:
	_put_back()
	phase = Phase.EVENING
	_place.punch()
	Noises.play(_place, &"punch_clock", Entrance.CLOCK + Vector3.UP * 1.3)
	stepped.emit(&"ausstempeln")


## Am Auto. Hier wird der ganze Tag auf einmal gebucht und gleich gespeichert; die Anzeige danach ändert nichts mehr daran.
func _go_home() -> void:
	phase = Phase.HOME
	var result := _settle()
	# Schlüssel, Tür, Motor: nacheinander, sonst geht der Motor unter.
	var sounds := _place.create_tween().set_parallel()
	for id: StringName in Balance.EVENING_SOUNDS:
		sounds.tween_callback(Noises.play.bind(_place, id, Entrance.CAR + Vector3.UP)).set_delay(Balance.EVENING_SOUNDS[id])
	stepped.emit(&"feierabend")
	ended.emit(result)
	_game.store_now()


## Ziel, Wette, Rekord, Lohn, Stufen und die Zahlen für morgen.
func _settle() -> Dictionary:
	var result := {"number": number, "before": _last}
	_pay_extras(result)
	_game.staff.pay_wages(result)
	result["rise"] = _raise_levels()
	_note_day()
	for id in COUNTED:
		result[id] = _last[id]
	_last[&"net"] = EveningView.net(result)
	_settled = true
	return result


## Was heute war, nach dem sich morgen die Ansage richtet.
func _note_day() -> void:
	_last = _today()


func _today() -> Dictionary:
	var result := {}
	for id in COUNTED + MEASURED:
		result[id] = Briefing.count(_game.progress, id) - int(_before.get(id, 0))
	return result


## Früher gab es eine Heimfahrt, und mittendrin war der Tag erst halb gebucht: Ganz alte Stände haben noch nichts,
## spätere (sie kennen feast) nur Ziel, Wette, Rekord und Stufen. Fertig war er, wenn die Zahlen von heute schon in _last stehen.
func _catch_up() -> void:
	if _settled:
		return
	var today := _today()
	if not _last.is_empty() and _last.keys().all(func(id: StringName) -> bool: return not today.has(id) or _last[id] == today[id]):
		_settled = true
	elif _paid_early:
		_game.staff.pay_wages({})
		_note_day()
		_settled = true
	else:
		_settle()


## Die verdienten Stufen gelten ab jetzt. Entschieden wird das nur hier, im Mehrspieler also beim Host.
## Zurück kommt, was die Anzeige braucht: {level, from, steps, to}, from und to als Anteil der Stufe.
func _raise_levels() -> Dictionary:
	var progress := _game.progress
	var result := {"level": progress.level, "from": clampf(float(mini(_before.get(&"xp", 0), progress.xp)) / progress.xp_needed(), 0.0, 1.0)}
	var steps: Array[Dictionary] = []
	if progress.at_evening:
		progress.news.clear()
		while progress.raise_level():
			var freed := progress.freed_at(progress.level)
			for id in freed:
				progress.news[id] = true
			steps.append({"level": progress.level, "signs": freed})
		feast = {"steps": steps} if steps else {}
		if steps:
			progress.changed.emit()
	result["steps"] = steps
	result["to"] = progress.xp_part()
	return result


## Ziel, Wette und Rekord zahlen vor den Stufen, damit ihre Erfahrung noch für heute zählt.
func _pay_extras(result: Dictionary) -> void:
	if focus != &"":
		var done := reached_goal()
		var bonus := roundi((_game.progress.stat(&"earned") - int(_before.get(&"earned", 0))) * Balance.DAY_GOAL_BONUS) if done >= goal else 0
		if bonus > 0:
			_game.pay_goal(bonus)
		result["goal"] = {"focus": focus, "done": done, "target": goal, "bonus": bonus}
	if bet.taken:
		var earned: int = _game.progress.stat(&"earned") - int(_before.get(&"earned", 0))
		var done: int = _game.progress.stat(&"own") - int(_before.get(&"own", 0))
		var pay := bet.pay(earned, done)
		if pay > 0:
			_game.pay_goal(pay)
		else:
			# Nur, was da ist: Ins Minus führt keine Wette.
			pay = -mini(-pay, maxi(_game.money, 0))
			_game.money += pay
		result["bet"] = {"text": bet.text(), "won": bet.is_won(done), "pay": pay}
	_note_record(result)


## Tagesrekord: Jede neue Marke zahlt einmal einen Teil vom Verdienst des Tages.
func _note_record(result: Dictionary) -> void:
	var counted := {}
	for id: StringName in DayRecords.COUNTS:
		counted[id] = Briefing.count(_game.progress, id) - int(_before.get(id, 0))
	var earned := _game.progress.stat(&"earned") - int(_before.get(&"earned", 0))
	var shown := {}
	var pay := 0
	for score in _game.progress.variety.score(counted):
		for at in range(score.medals - score.fresh, score.medals):
			pay += roundi(earned * Balance.RECORD_PAY[at])
		# Beim Doppeltag steht das Ganze vorn. Gelang nur eine Hälfte, zeigt die Bilanz sie.
		if score.better and shown.is_empty():
			shown = score
	if shown.is_empty():
		return
	if pay > 0:
		_game.pay_goal(pay)
	shown["pay"] = pay
	result["record"] = shown


## Vom Feierabend in den nächsten Morgen.
func go_on() -> void:
	if phase == Phase.HOME:
		_next()
		_game.store_now()


func _next() -> void:
	number += 1
	arrive()


# --- Handgriffe ---------------------------------------------------------------------------------


## [Text zur Taste E, was dann geschieht] oder leer.
func _at_hand() -> Array:
	var player := _game.player
	if player.vehicle or _busy > 0.0:
		return []
	# Was man direkt ansieht, geht vor; der Hinweis ist nur die Taste.
	var thing := Usable.aimed(player)
	if thing:
		return [Usable.NO_TEXT + thing.label, thing.use.bind(player)]
	for door in _place.doors():
		if door.reachable(player.global_position) and _faces(door.global_position):
			return ["E  Tür öffnen", door.open.bind(player.global_position)]
	if not running:
		return []
	# Morgens muss man sich umziehen, abends kann man es.
	if phase == Phase.MORNING and not changed or phase == Phase.EVENING and changed:
		for spot: Vector3 in [Entrance.MEN_LOCKER, Entrance.WOMEN_LOCKER]:
			# Nicht durch die Wand: Die beiden Spinde stehen Rücken an Rücken.
			if _near(spot, REACH) and Entrance._zone(player.global_position) == Entrance._zone(spot):
				return ["E  Umziehen", _change.bind(spot)]
	if phase == Phase.MORNING and changed and bet.id != &"" and _near(Entrance.PINBOARD, REACH):
		return ["Die Wette gilt", Callable()] if bet.taken else ["E  Wette annehmen", take_bet]
	var errand := incidents.at_hand() if phase == Phase.WORK else []
	if errand:
		return errand
	if phase == Phase.WORK and _near(Office.RADIO, 1.0):
		if can_radio():
			return ["E  Ansage ändern", radio_used.emit]
		return ["Heute schon gefunkt", Callable()] if radioed else []
	if phase == Phase.WORK and _near(Office.TROPHIES - Vector3(0, 0, 0.8), 1.3):
		return ["E  Meilensteine", trophies_used.emit]
	if phase == Phase.WORK and player.rig.may_plan.call() and _near(Office.DESK, REACH):
		return ["E  Planen", player.rig.toggle_plan]
	if phase == Phase.WORK and tour.sells() and _near(Tutorial.GANG, REACH):
		return ["E  Gang 1 öffnen", zone_used.emit.bind(&"gang")]
	if phase == Phase.WORK and _near(Office.BOARD, REACH):
		return ["E  Ausbauen", board_used.emit]
	if _near(Entrance.CLOCK, REACH):
		if phase == Phase.MORNING:
			return ["E  Einstempeln", _stamp] if changed else ["Erst umziehen", Callable()]
		if phase == Phase.WORK and is_over():
			return ["E  Ausstempeln", _stamp_out]
		if phase == Phase.WORK:
			return [tr("Ausstempeln ab %s") % clock_text(Balance.DAY_END), Callable()]
	if phase == Phase.EVENING and _near(Entrance.CAR_SPOT, 2.4):
		return ["E  Feierabend machen", _go_home]
	return []


func take_bet() -> void:
	bet.taken = true
	Noises.play(_place, &"clothes", Entrance.PINBOARD + Vector3.UP)
	bet_taken.emit()


## Beim Fahren oder Stapeln ist etwas passiert.
func upset(what: StringName) -> void:
	tour.hear(what)
	if is_working() and bet.breaks(what):
		_game.message.emit(Bet.LIST[what].lost)


func _near(spot: Vector3, reach: float) -> bool:
	var way := spot - _game.player.global_position
	return absf(way.y) < 0.8 and Vector2(way.x, way.z).length() < reach


## Schaut man ungefähr dorthin? Sonst ginge im Flur jede Tür vor, an der man vorbeikommt.
func _faces(spot: Vector3) -> bool:
	var way := spot - _game.player.global_position
	return absf(angle_difference(_game.player.rig.yaw, atan2(-way.x, -way.z))) < 1.1


func offer() -> String:
	var hand := _at_hand()
	return hand[0] if hand else ""


func use() -> bool:
	var hand := _at_hand()
	if hand.is_empty():
		return false
	if (hand[1] as Callable).is_valid():
		(hand[1] as Callable).call()
	return true


func _change(spot: Vector3) -> void:
	_busy = CHANGE_TIME
	var player := _game.player
	var work := not changed
	_place.swing_locker(spot, player.clothes(work), player.clothes(not work), CHANGE_TIME * 0.6)
	# Der Blick geht zum Spind: bei den Herren steht er im Süden, bei den Damen im Norden.
	var yaw := PI if spot == Entrance.MEN_LOCKER else 0.0
	create_tween().tween_method(func(at: float) -> void: player.rig.yaw = at, player.rig.yaw, player.rig.yaw + angle_difference(player.rig.yaw, yaw), 0.25).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(player.rig, "pitch", -0.5, 0.25)
	stepped.emit(&"umziehen")
	await get_tree().create_timer(CHANGE_TIME * 0.6).timeout
	changed = work
	player.dress(work)


## Nächster Schritt des Tages für den Wegweiser, leer während der Arbeit.
func way() -> Dictionary:
	if not running:
		return {}
	var player := _game.player
	var here := player.global_position
	match phase:
		Phase.MORNING:
			if not changed:
				# Beide Umkleiden stehen offen; gezeigt wird die nähere.
				var men := here.distance_to(Entrance.MEN_LOCKER) <= here.distance_to(Entrance.WOMEN_LOCKER)
				return _step("Umziehen", Entrance.MEN_LOCKER if men else Entrance.WOMEN_LOCKER, &"spind")
			return _step("Einstempeln", Entrance.CLOCK, &"uhr")
		Phase.WORK:
			if is_over() and not _has_work():
				return _step("Ausstempeln", Entrance.CLOCK, &"uhr")
			# Wer etwas angefangen hat, wird hingeführt; angeboten wird es nur am Ort.
			var errand := incidents.way()
			if errand:
				return _step(errand[0], errand[1], errand[2])
			var led := tour.way()
			if led:
				var step := _step(led[0], led[1], led[2])
				# In der Halle auch auf dem Fahrzeug geradewegs hin.
				if player.vehicle and _game.in_warehouse(led[1]):
					step.at = led[1]
					step.key = "E" if tour.sells() and here.distance_to(led[1]) < GET_OFF else ""
				return step
			if Entrance.covers(here) and not Office.covers(here) or not player.vehicle and not _game.in_warehouse(here):
				return _step("Ins Lager", Entrance.HALL_SPOT, &"tuer")
		Phase.MEETING:
			return _step("Besprechung", meeting.spot(), &"personal") if not meeting.is_open else {}
		Phase.EVENING:
			return _step("Zum Auto", Entrance.CAR_SPOT, &"auto")
	return {}


## Steht noch etwas an, das man selbst angefangen hat?
func _has_work() -> bool:
	return minutes < Balance.DAY_OVERTIME and _open_work()


func _open_work() -> bool:
	# Nur ein angefangener Auftrag hält auf; lose Kisten legt _put_back() beim Ausstempeln zurück.
	return (_game.player.vehicle != null or not _game.player.carried.is_empty()) and not Guide.own_work(_game).is_empty()


func _step(text: String, at: Vector3, sign: StringName) -> Dictionary:
	# Der Pfeil zeigt nicht durch Wände, sondern auf die nächste Tür. Wer fährt, steigt mit Abstand davor ab.
	at = Entrance.route(_game.player.global_position, at) if not _game.player.vehicle else Entrance.HALL_SPOT + Vector3(-GET_OFF, 0, 0)
	return {"text": text, "at": at, "radius": 0.7, "good": &"", "sign": sign, "note": text,
			"key": "E" if _game.player.vehicle and _game.player.global_position.distance_to(at) < GET_OFF else ""}


# --- Spielstand ---------------------------------------------------------------------------------


func to_save() -> Dictionary:
	return {"number": number, "phase": phase, "minutes": minutes, "changed": changed, "before": _before.duplicate(), "last": _last.duplicate(), "focus": focus, "goal": goal, "goal_from": goal_from, "radioed": radioed,
			"settled": _settled, "feast": feast.duplicate(true), "incidents": incidents.to_save(), "bet": bet.to_save(), "tour": tour.to_save()}


## Ältere Spielstände kennen keinen Tag: Sie beginnen mit einer Schicht am ersten.
func from_save(data: Dictionary) -> void:
	number = data.get("number", 1)
	phase = clampi(data.get("phase", Phase.WORK), 0, Phase.size() - 1) as Phase
	minutes = data.get("minutes", float(Balance.DAY_START))
	changed = data.get("changed", true)
	_before = data.get("before", {})
	_last = data.get("last", {})
	focus = data.get("focus", &"")
	if not Briefing.FOCUS.has(focus):
		focus = &""
	goal = data.get("goal", 0)
	goal_from = data.get("goal_from", 0)
	radioed = data.get("radioed", false)
	feast = data.get("feast", {})
	incidents.from_save(data.get("incidents", {}))
	bet.from_save(data.get("bet", {}))
	tour.from_save(data.get("tour", {}))
	if _before.is_empty():
		_count()
	if not _before.has(&"quirks"):
		_before[&"quirks"] = Briefing.count(_game.progress, &"quirks")
	_said_end = minutes >= Balance.DAY_END
	_settled = data.get("settled", phase != Phase.HOME)
	_paid_early = data.has("feast")


# --- Mehrspieler --------------------------------------------------------------------------------


## Was für alle gleich ist: Tag, Uhr, Ansage und Ziel. Wer umgezogen ist oder schon im Kreis steht, weiß jeder selbst.
## Der Host schickt das, sooft er will; entschieden wird nur in open_shift(), _stamp_out() und go_on().
func shared() -> Dictionary:
	var variety := _game.progress.variety
	return {"number": number, "minutes": minutes, "working": is_working(), "season": variety.day, "today": variety.today, "focus": focus, "goal": goal, "goal_from": goal_from, "radioed": radioed, "incidents": incidents.to_save(), "bet": bet.to_save()}


## Beim Gast: übernimmt den Stand des Hosts. Beginnt dort die Schicht, beginnt sie hier auch.
func follow(state: Dictionary) -> void:
	if state.number > number:
		number = state.number
		arrive()
	minutes = state.minutes
	goal = state.goal
	goal_from = state.get("goal_from", 0)
	radioed = state.get("radioed", false)
	if is_working() and state.focus != focus:
		focus = state.focus
		_apply_focus()
	incidents.from_save(state.get("incidents", {}))
	bet.from_save(state.get("bet", {}))
	if state.working and phase in [Phase.MORNING, Phase.MEETING]:
		changed = true
		_game.player.dress(true)
		meeting.is_open = false
		meeting.closed.emit()
		_begin(state.season, state.today, state.focus)
