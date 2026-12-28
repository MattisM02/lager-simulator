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

## MORNING: vom Auto bis zur Stempeluhr. WORK: eingestempelt. EVENING: ausgestempelt, auf dem Weg
## zum Auto. HOME: Der Tag ist abgerechnet, bis es weitergeht.
enum Phase { MORNING, WORK, EVENING, HOME }

## Welche Zahlen aus der Statistik abends in der Bilanz stehen.
const COUNTED: Array[StringName] = [&"earned", &"shipped", &"own", &"crates"]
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
## Wie lange die Taste zum Überspringen schon gehalten wird, 0 bis 1.
var skipping := 0.0
## Zahlen vom Morgen und die Bilanz des Vortags.
var _before := {}
var _last := {}
var _said_end := false
var _busy := 0.0
var _sun_shown := -100.0

var _game: Game
var _place: Entrance


func _init(game: Game) -> void:
	name = "Day"
	_game = game


func _ready() -> void:
	_place = _game.entrance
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


func is_over() -> bool:
	return minutes >= Balance.DAY_END


static func clock_text(at: float) -> String:
	return "%02d:%02d" % [int(at) / 60, int(at) % 60]


## 0 am Schichtbeginn, 1 am Feierabend.
func part() -> float:
	return clampf((minutes - Balance.DAY_START) / (Balance.DAY_END - Balance.DAY_START), 0.0, 1.0)


## Die Sonne steht mittags am kräftigsten, morgens und abends etwas schwächer und wärmer.
func sun_strength() -> float:
	return lerpf(0.82, 1.0, sin(part() * PI)) if running else 1.0


func sun_tint() -> Color:
	return Color(1.0, 0.93, 0.84).lerp(Color.WHITE, sin(part() * PI)) if running else Color.WHITE


# --- Ablauf -------------------------------------------------------------------------------------


## Neuer Tag am Auto.
func arrive() -> void:
	running = true
	_game.progress.variety.clocked = false
	phase = Phase.MORNING
	minutes = Balance.DAY_ARRIVE
	changed = false
	_said_end = false
	_count()
	_game.player.dress(false)
	_put(Entrance.CAR_SPOT, Entrance.CAR_YAW)
	Noises.play(_game, &"car_door", Entrance.CAR_SPOT + Vector3.UP)
	began.emit(number)


## Ein geladener Stand mitten am Tag, oder ein älterer ohne Tag: gleich in der Schicht.
func resume() -> void:
	running = true
	_game.progress.variety.clocked = false
	match phase:
		Phase.MORNING:
			_game.player.dress(changed)
			_put(Entrance.CAR_SPOT, Entrance.CAR_YAW)
		Phase.EVENING:
			_put(Entrance.CLOCK, 0.0)
		Phase.HOME:
			_next()


func _count() -> void:
	for id in COUNTED:
		_before[id] = _game.progress.stat(id)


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
		Phase.WORK:
			minutes = minf(minutes + delta * (Balance.DAY_END - Balance.DAY_START) / Balance.DAY_LENGTH, Balance.DAY_LATEST)
			if is_over() and not _said_end:
				_said_end = true
				stepped.emit(&"feierabend")
				_game.message.emit("Feierabend · Angefangenes noch fertig machen, dann ausstempeln")
	_place.show_time(minutes)
	_skip(delta)
	_drift()


## Das Licht wandert kaum merklich mit der Uhr.
func _drift() -> void:
	if absf(minutes - _sun_shown) < 8.0:
		return
	_sun_shown = minutes
	_game.weather.show_light()


func _skip(delta: float) -> void:
	var can: bool = phase in [Phase.MORNING, Phase.EVENING] and not NetSession.is_guest() and _game.player.has_control() and not _game.curtained and _busy == 0.0 \
			and not _game.player.rig.is_arriving()
	if not can or not Input.is_action_pressed(&"skip_way"):
		skipping = 0.0
		return
	skipping = minf(skipping + delta / Balance.DAY_SKIP, 1.0)
	if skipping < 1.0:
		return
	skipping = 0.0
	if phase == Phase.MORNING:
		changed = true
		_game.player.dress(true)
		_put(Entrance.HALL_SPOT, PI / 2)
		_stamp()
	else:
		_go_home()


func _stamp() -> void:
	phase = Phase.WORK
	minutes = maxf(minutes, Balance.DAY_START)
	_place.punch()
	# Was heute besonders ist, gilt ab dem Stempeln.
	_game.progress.variety.begin_day(number)
	_game.start_shift()
	stepped.emit(&"stempeln")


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
	stepped.emit(&"ausstempeln")


## Der Tag wird abgerechnet. Weiter geht es mit go_on().
func _go_home() -> void:
	phase = Phase.HOME
	var result := {"number": number, "before": _last}
	for id in COUNTED:
		result[id] = _game.progress.stat(id) - int(_before.get(id, 0))
	_last = {"earned": result.earned, "shipped": result.shipped, "own": result.own, "crates": result.crates}
	Noises.play(_game, &"car_start", Entrance.CAR_SPOT + Vector3.UP)
	stepped.emit(&"heimfahrt")
	ended.emit(result)


## Von der Tagesbilanz in den nächsten Morgen.
func go_on() -> void:
	if phase == Phase.HOME and not NetSession.is_guest():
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
	if phase == Phase.MORNING and not changed:
		for spot: Vector3 in [Entrance.MEN_LOCKER, Entrance.WOMEN_LOCKER]:
			if _near(spot, REACH):
				return ["E  Umziehen", _change.bind(spot)]
	if NetSession.is_guest():
		# Einer stempelt für alle.
		return [GuestWorld.BLOCKED, Callable()] if phase != Phase.HOME and _near(Entrance.CLOCK, REACH) else []
	if _near(Entrance.CLOCK, REACH):
		if phase == Phase.MORNING:
			return ["E  Einstempeln", _stamp] if changed else ["Erst umziehen", Callable()]
		if phase == Phase.WORK and is_over():
			return ["E  Ausstempeln", _stamp_out]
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
	Noises.play(_game, &"clothes", spot + Vector3.UP)
	stepped.emit(&"umziehen")
	await get_tree().create_timer(CHANGE_TIME * 0.6).timeout
	changed = true
	_game.player.dress(true)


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
			if Entrance.covers(here):
				return _step("Ins Lager", Entrance.HALL_SPOT, &"tuer")
		Phase.EVENING:
			return _step("Nach Hause", Entrance.CAR_SPOT, &"auto")
	return {}


## Steht noch etwas an, das man selbst angefangen hat?
func _has_work() -> bool:
	return minutes < Balance.DAY_OVERTIME and _open_work()


func _open_work() -> bool:
	return _game.player.vehicle != null and not Guide.own_work(_game).is_empty() or not _game.player.carried.is_empty()


func _step(text: String, at: Vector3, sign: StringName) -> Dictionary:
	# Der Pfeil zeigt nicht durch Wände, sondern auf die nächste Tür. Wer fährt, steigt mit Abstand davor ab.
	at = Entrance.route(_game.player.global_position, at) if not _game.player.vehicle else Entrance.HALL_SPOT + Vector3(-GET_OFF, 0, 0)
	return {"text": text, "at": at, "radius": 0.7, "good": &"", "sign": sign, "note": text,
			"key": "E" if _game.player.vehicle and _game.player.global_position.distance_to(at) < GET_OFF else ""}


# --- Spielstand ---------------------------------------------------------------------------------


func to_save() -> Dictionary:
	return {"number": number, "phase": phase, "minutes": minutes, "changed": changed, "before": _before.duplicate(), "last": _last.duplicate()}


## Ältere Spielstände kennen keinen Tag: Sie beginnen mit einer Schicht am ersten.
func from_save(data: Dictionary) -> void:
	number = data.get("number", 1)
	phase = clampi(data.get("phase", Phase.WORK), 0, Phase.size() - 1) as Phase
	minutes = data.get("minutes", float(Balance.DAY_START))
	changed = data.get("changed", true)
	_before = data.get("before", {})
	_last = data.get("last", {})
	if _before.is_empty():
		_count()
	_said_end = minutes >= Balance.DAY_END
