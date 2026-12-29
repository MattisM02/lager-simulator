class_name Day
extends Node
## Der Arbeitstag: am Auto ankommen, umziehen, stempeln, arbeiten, ausstempeln, nach Hause fahren.
## Aufträge, Eilaufträge und Personal laufen nur, solange man eingestempelt ist (siehe Game._process).

## Ein Schritt des Tages ist getan, für Klang und Anzeige.
signal stepped(what: StringName)
## Der Tag ist um: {number, earned, shipped, own, crates, before}.
signal ended(result: Dictionary)
## Ein neuer Morgen am Auto.
signal began(number: int)
## Man steigt ins Auto: Wer die Fahrt zeigt, meldet sich danach mit come_home().
signal leaving(drive: Drive)
## An der Tafel im Büro: die Ausbauten zeigen.
signal board_used
## Am Funkgerät im Büro: Die Ansage lässt sich ändern.
signal radio_used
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
const CHANGE_TIME := 1.1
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
## Was man auf Heimfahrten mitgebracht hat (Drive.STANDS); steht auf dem Armaturenbrett.
var gifts: Array[StringName] = []
## Fährt man abends selbst? Wer die Fahrt überspringt, hat das für die nächsten Abende mit entschieden.
var rides := true
var incidents: Incidents
## Die laufende Heimfahrt
var _drive: Drive
var _route: Drive
## Wie lange die Taste zum Überspringen schon gehalten wird, 0 bis 1.
var skipping := 0.0
## Zahlen vom Morgen und die Bilanz des Vortags.
var _before := {}
var _last := {}
var _said_end := false
var _nodding := false
var _busy := 0.0

var _game: Game
var _place: Entrance


func _init(game: Game) -> void:
	name = "Day"
	_game = game
	meeting = Meeting.new(game)
	incidents = Incidents.new(game)


func _ready() -> void:
	_place = _game.entrance
	add_child(meeting)
	add_child(incidents)
	_place.hall_door.allowed = func() -> bool: return phase != Phase.MORNING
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
	minutes = Balance.DAY_ARRIVE
	changed = false
	_said_end = false
	focus = &""
	goal = 0
	goal_from = 0
	radioed = false
	_game.progress.variety.clocked = false
	incidents.begin(number)
	_count()
	meeting.call_in()
	_game.player.dress(false)
	_put(car_spot(NetSession.current.me if NetSession.shares_day() else 0), Entrance.CAR_YAW)
	Noises.play(_place, &"car_door", Entrance.CAR + Vector3.UP)
	began.emit(number)


## Zu mehreren steht man morgens nebeneinander längs am Auto, nicht darin.
static func car_spot(peer: int) -> Vector3:
	var peers := NetSession.current.people.keys() if NetSession.current else [peer]
	peers.sort()
	return Entrance.CAR_SPOT - Vector3(maxi(peers.find(peer), 0), 0, 0)


## Ein geladener Stand mitten am Tag, oder ein älterer ohne Tag: gleich in der Schicht.
func resume() -> void:
	running = true
	# Der Tag gibt die besonderen Tage vor, nicht deren eigene Uhr.
	_game.progress.variety.clocked = false
	_apply_focus()
	match phase:
		Phase.MEETING:
			_put(Entrance.CLOCK, 0.0)
		Phase.MORNING:
			_game.player.dress(changed)
			_put(Entrance.CAR_SPOT, Entrance.CAR_YAW)
		Phase.EVENING:
			_put(Entrance.CLOCK, 0.0)
		Phase.HOME:
			if NetSession.is_guest():
				phase = Phase.EVENING
			else:
				_next()


func _count() -> void:
	for id in COUNTED + MEASURED:
		_before[id] = Briefing.count(_game.progress, id)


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
			meeting.tick()
		Phase.MEETING:
			meeting.tick()
			if not NetSession.is_guest() and not meeting.is_open and _game.player.has_control() and meeting.reached():
				_open_meeting()
		Phase.WORK:
			minutes = minf(minutes + delta * (Balance.DAY_END - Balance.DAY_START) / Balance.DAY_LENGTH, Balance.DAY_LATEST)
			if _nodding:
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
	var can: bool = phase in [Phase.MORNING, Phase.MEETING, Phase.EVENING] and not meeting.is_open and _game.player.has_control() and not _game.curtained and _busy == 0.0 \
			and not _game.player.rig.is_arriving()
	if not can or not Input.is_action_pressed(&"skip_way"):
		skipping = 0.0
		return
	skipping = minf(skipping + delta / Balance.DAY_SKIP, 1.0)
	if skipping < 1.0:
		return
	skipping = 0.0
	if phase == Phase.EVENING:
		_go_home(rides)
		return
	if NetSession.is_guest():
		changed = true
		_game.player.dress(true)
		(NetSession.current.world as GuestWorld).ask(&"skip", [])
		return
	# Die Ansage selbst macht man immer; mit zweimal Bestätigen ist sie fertig.
	if phase == Phase.MORNING:
		changed = true
		_game.player.dress(true)
		_stamp()
	_put(meeting.spot(), PI / 2)


## An der Uhr. Zu mehreren gilt das Einstempeln für alle, und Feierabend ist, wenn alle ausgestempelt haben.
func _punch() -> void:
	if NetSession.shares_day():
		NetSession.current.together.stamp()
	elif phase == Phase.MORNING:
		_stamp()
	else:
		_stamp_out()


func _stamp() -> void:
	phase = Phase.MEETING
	minutes = Balance.DAY_START
	_place.punch()
	Noises.play(_place, &"punch_clock", Entrance.CLOCK + Vector3.UP * 1.3)
	stepped.emit(&"stempeln")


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
	if NetSession.is_guest():
		NetSession.current.plans.ask(PlansTogether.RADIO, on)
		return
	for id: StringName in Briefing.FOCUS:
		PlansTogether.done(PlansTogether.RADIO, id)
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
func _put_back(player: Player) -> void:
	var left: Array[StringName] = []
	for good: StringName in player.carried:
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
	if left.size() < player.carried.size() and player == _game.player:
		_game.message.emit("Kisten zurück ins Regal gestellt")
	player.carry(left)


func _stamp_out() -> void:
	for player: Player in get_tree().get_nodes_in_group("player"):
		_put_back(player)
	phase = Phase.EVENING
	if NetSession.shares_day():
		NetSession.current.together.result = settle()
	_place.punch()
	Noises.play(_place, &"punch_clock", Entrance.CLOCK + Vector3.UP * 1.3)
	stepped.emit(&"ausstempeln")


## Der Heimweg von heute. Er steht fest, bevor man losfährt.
func route() -> Drive:
	if _route == null or _route.day != number:
		_route = Drive.new(number)
	return _route


## Ab ins Auto. Ohne Fahrt, oder wenn niemand sie zeigt, steht man gleich in der Bilanz.
func _go_home(ride := true) -> void:
	phase = Phase.HOME
	stepped.emit(&"heimfahrt")
	_drive = null
	if ride and rides and not leaving.get_connections().is_empty():
		_drive = route()
		_route = null
		leaving.emit(_drive)
		return
	for id: StringName in [&"keys", &"car_door", &"car_start"]:
		Noises.play(_place, id, Entrance.CAR + Vector3.UP)
	come_home()


## Der Tag wird abgerechnet. calm: wie ruhig die Fahrt war, −1 ohne Fahrt. Weiter geht es mit go_on().
func come_home(calm := -1.0, way := 1.0) -> void:
	if NetSession.shares_day():
		# Jeder fährt für sich, abgerechnet wurde beim Ausstempeln, und die ruhige Fahrt zahlt anteilig.
		var together := NetSession.current.together
		if together.result.is_empty() and not NetSession.is_guest():
			together.result = settle()
		var mine := together.result.duplicate()
		var kindness := _take_along(calm)
		var share := together.ride_share(calm, kindness, way)
		if share > 0:
			mine["ride"] = share
		together.home(calm, kindness, way)
		ended.emit(mine)
		return
	ended.emit(settle(calm, _take_along(calm)))


## Was von der Fahrt bleibt: ob man wieder fahren will und was am Straßenstand mitkam. Zurück kommen die netten Gesten.
func _take_along(calm: float) -> int:
	if _drive == null:
		return 0
	if calm < 0.0:
		rides = false
	if _drive.found != &"" and _drive.found not in gifts:
		gifts.append(_drive.found)
	return _drive.gestures


## Was der Tag brachte, dazu die Prämie fürs Tagesziel.
func settle(calm := -1.0, kindness := 0) -> Dictionary:
	var result := {"number": number, "before": _last}
	if focus != &"":
		var done := reached_goal()
		var bonus := roundi((_game.progress.stat(&"earned") - int(_before.get(&"earned", 0))) * Balance.DAY_GOAL_BONUS) if done >= goal else 0
		if bonus > 0:
			_game.pay_goal(bonus)
		result["goal"] = {"focus": focus, "done": done, "target": goal, "bonus": bonus}
	var extra := Drive.bonus(calm, _game.progress.stat(&"earned") - int(_before.get(&"earned", 0)), kindness)
	if extra > 0:
		_game.pay_goal(extra)
		result["ride"] = extra
	_note_record(result)
	_last = {}
	for id in COUNTED + MEASURED:
		_last[id] = Briefing.count(_game.progress, id) - int(_before.get(id, 0))
	for id in COUNTED:
		result[id] = _last[id]
	return result


## Tagesrekord: Jede neue Marke zahlt einmal einen Teil vom Verdienst des Tages.
func _note_record(result: Dictionary) -> void:
	var variety := _game.progress.variety
	var today := variety.today
	if not DayRecords.has(today):
		return
	var counted := DayRecords.counts(today)
	var value := Briefing.count(_game.progress, counted) - int(_before.get(counted, 0))
	var old: int = variety.records.get(today, 0)
	var fresh := variety.note(today, value)
	if value <= old:
		return
	var medals := DayRecords.medals(today, value)
	var pay := 0
	for at in range(medals - fresh, medals):
		pay += roundi((_game.progress.stat(&"earned") - int(_before.get(&"earned", 0))) * Balance.RECORD_PAY[at])
	if pay > 0:
		_game.pay_goal(pay)
	result["record"] = {"day": today, "value": value, "medals": medals, "fresh": fresh, "pay": pay}


## Von der Tagesbilanz in den nächsten Morgen.
func go_on() -> void:
	if phase != Phase.HOME:
		return
	if NetSession.shares_day():
		NetSession.current.together.finish()
	else:
		next_morning()


func next_morning() -> void:
	_next()
	_game.store_now()


func _next() -> void:
	number += 1
	arrive()


# --- Handgriffe ---------------------------------------------------------------------------------


## [Text zur Taste E, was dann geschieht] oder leer.
func _at_hand() -> Array:
	var player := _game.player
	if not running or player.vehicle or _busy > 0.0:
		return []
	if _near(_place.front.global_position, REACH) and not _place.front.is_open() and _place.front.to_local(player.global_position).z > 0.0:
		return ["E  Tür öffnen", func() -> void: _place.front.open(player.global_position)]
	# Zu mehreren kann schon gestempelt sein, während man noch vor dem Spind steht.
	if phase in [Phase.MORNING, Phase.MEETING] and not changed:
		for spot: Vector3 in [Entrance.MEN_LOCKER, Entrance.WOMEN_LOCKER]:
			if _near(spot, REACH):
				return ["E  Umziehen", _change.bind(spot)]
	var errand := incidents.at_hand() if phase == Phase.WORK else []
	if errand:
		return errand
	if phase == Phase.WORK and _near(Office.RADIO, 1.0):
		if can_radio():
			return ["E  Ansage ändern", radio_used.emit]
		return ["Heute schon gefunkt", Callable()] if radioed else []
	if phase == Phase.WORK and _near(Office.TROPHIES + Vector3(0, 0, 0.8), 1.3):
		return ["E  Meilensteine", trophies_used.emit]
	if phase == Phase.WORK and _near(Office.DESK, REACH):
		return ["E  Planen", player.rig.toggle_plan]
	if phase == Phase.WORK and _near(Office.BOARD - Vector3(0, 0, 1.4), REACH):
		return ["E  Ausbauen", board_used.emit]
	if _near(Entrance.CLOCK, REACH):
		if NetSession.shares_day() and NetSession.current.together.stamped.has(NetSession.current.me):
			return [NetSession.current.together.waiting_text(NetSession.current.together.stamped), Callable()]
		if phase == Phase.MORNING:
			return ["E  Einstempeln", _punch] if changed else ["Erst umziehen", Callable()]
		if phase == Phase.WORK and is_over():
			return ["E  Ausstempeln", _punch]
		if phase == Phase.WORK:
			return [tr("Ausstempeln ab %s") % clock_text(Balance.DAY_END), Callable()]
	if phase == Phase.EVENING and _near(Entrance.CAR_SPOT, 2.4):
		return ["E  Nach Hause fahren", _go_home]
	return []


func _near(spot: Vector3, reach: float) -> bool:
	var way := spot - _game.player.global_position
	return absf(way.y) < 0.8 and Vector2(way.x, way.z).length() < reach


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
	_place.swing_locker(spot)
	Noises.play(_place, &"locker_open", spot + Vector3.UP)
	Noises.play(_place, &"clothes", spot + Vector3.UP)
	stepped.emit(&"umziehen")
	await get_tree().create_timer(CHANGE_TIME * 0.6).timeout
	changed = true
	_game.player.dress(true)
	Noises.play(_place, &"locker_close", spot + Vector3.UP)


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
			if Entrance.covers(here):
				return _step("Ins Lager", Entrance.HALL_SPOT, &"tuer")
		Phase.MEETING:
			return _step("Besprechung", meeting.spot(), &"personal") if not meeting.is_open else {}
		Phase.EVENING:
			return _step("Nach Hause", Entrance.CAR_SPOT, &"auto")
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
			"gifts": gifts.duplicate(), "rides": rides, "incidents": incidents.to_save()}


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
	rides = data.get("rides", true)
	gifts.assign((data.get("gifts", []) as Array).filter(func(id: Variant) -> bool: return Drive.STANDS.has(id)))
	incidents.from_save(data.get("incidents", {}))
	if _before.is_empty():
		_count()
	if not _before.has(&"quirks"):
		_before[&"quirks"] = Briefing.count(_game.progress, &"quirks")
	_said_end = minutes >= Balance.DAY_END


# --- Mehrspieler --------------------------------------------------------------------------------


## Was für alle gleich ist: Tag, Uhr, Ansage und Ziel. Wer umgezogen ist oder schon im Kreis steht, weiß jeder selbst.
## Der Host schickt das, sooft er will; entschieden wird nur in open_shift(), _stamp_out() und go_on().
func shared() -> Dictionary:
	var variety := _game.progress.variety
	return {"number": number, "minutes": minutes, "working": is_working(), "season": variety.day, "today": variety.today, "focus": focus, "goal": goal, "goal_from": goal_from, "radioed": radioed, "incidents": incidents.to_save()}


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
	if state.working and phase in [Phase.MORNING, Phase.MEETING]:
		changed = true
		_game.player.dress(true)
		meeting.is_open = false
		meeting.closed.emit()
		_begin(state.season, state.today, state.focus)
