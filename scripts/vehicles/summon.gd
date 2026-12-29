class_name Summon
extends Node3D
## Der BT auf Ruf: Der zuletzt gefahrene kommt auf Tastendruck samt Palette zu einem und hält so daneben, dass man gleich
## packen kann. Er sucht sich einen Weg (siehe WayFinder), fährt langsamer als ein Mensch, bremst vor Leuten und Ware und
## gibt nach ein paar Versuchen auf, statt sich festzufahren. Mit der letzten Stufe fährt er beim Packen von selbst mit.

enum {STANDS, LOOKS, COMES}

## So viel Platz braucht er ringsum mindestens, samt Palette.
const ROOM := Vector3(0.9, 1.2, 0.9)
## So viele Schritte des Wegs rechnet er je Bild.
const PER_FRAME := 8
const PEOPLE_WAIT := 4.0

var state := STANDS
## Der zuletzt gefahrene BT.
var jack: PalletJack
## Letzte Stufe: Fährt er beim Packen mit? Der Ruf schaltet es um.
## Unterwegs ohne Ruf, weil er mitfährt.
var _along := false
## Der BT, der zuletzt selbst dorthin gefahren ist, wo er steht. Sitzt man auf, gilt das nicht mehr.
var came: PalletJack
var follows := true
## Was die rufende Person wissen soll.
signal said(text: String)
var _game: Game
## Wer ruft. Im Mehrspieler hat beim Gastgeber jeder seinen eigenen Ruf.
var _who: Player
var _grid := WalkGrid.new(ROOM, Layers.SOLID, 500)
var _finder: WayFinder
## Zusammenhängende Stücke in eine Richtung: {way, points, bend}. Dazwischen hält er an und kehrt um.
var _legs: Array[Dictionary] = []
var _path := PackedVector3Array()
var _next := 1
var _goal_for := Vector3.INF
## Fahrtrichtung: 1 voraus, -1 mit der Gabel voran.
var _way := 1.0
var _slow_for := 0.0
var _last := Vector3.INF
var _tries := 0
var _waits := 0.0
var _apart := 0.0
var _rest := 0.0
var _lamp := Node3D.new()
var _light := OmniLight3D.new()
var _blink := 0.0


func _init(game: Game, who: Player = null) -> void:
	name = "Summon"
	_game = game
	_who = who if who else game.player


func _ready() -> void:
	add_child(_grid)
	var bulb := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.035
	shape.bottom_radius = 0.045
	shape.height = 0.07
	shape.material = Geo.material(Color(1.0, 0.5, 0.05), 0.3, 0.0, 3.0)
	bulb.mesh = shape
	_lamp.add_child(bulb)
	_light.light_color = Color(1.0, 0.55, 0.1)
	_light.omni_range = 4.0
	_light.shadow_enabled = false
	_lamp.add_child(_light)
	_lamp.hide()
	add_child(_lamp)
	_who.called.connect(call_jack)


func level() -> int:
	return _game.progress.count(&"ruf")


## Der Tastendruck: kommen, oder anhalten, wenn er schon unterwegs ist oder mitfährt.
func call_jack() -> void:
	if level() == 0 or _who.vehicle:
		return
	if NetSession.is_guest():
		_who.did.emit(&"call", [])
		return
	if state != STANDS:
		follows = false
		_halt()
		_answer(0.9)
		return
	jack = _find()
	if jack == null:
		return
	if _pallet_spot().distance_to(_who.global_position) > Balance.CALL_REACH[level() - 1]:
		_answer(0.7)
		said.emit("BT zu weit weg")
		return
	follows = true
	_along = false
	_answer(1.0)
	_set_off()


func to_save() -> Array:
	return [get_tree().get_nodes_in_group("vehicles").find(jack), follows]


func from_save(data: Array) -> void:
	var vehicles := get_tree().get_nodes_in_group("vehicles")
	if data[0] >= 0 and data[0] < vehicles.size():
		jack = vehicles[data[0]] as PalletJack
	follows = data[1]


func _find() -> PalletJack:
	if is_instance_valid(jack) and jack.is_inside_tree() and _is_mine(jack):
		return jack
	return Guide._nearest(_who, get_tree().get_nodes_in_group("vehicles").filter(
			func(vehicle: Vehicle) -> bool: return vehicle is PalletJack and _is_mine(vehicle))) as PalletJack


## Niemandem unter den Füßen weg, und nicht dem Ruf eines anderen.
func _is_mine(vehicle: Vehicle) -> bool:
	return vehicle.driver == null and (vehicle.pilot == null or vehicle.pilot == self)


## Beim Gast fährt ihn der Gastgeber, hier leuchtet nur die Lampe.
func show_on(vehicle: PalletJack) -> void:
	if is_instance_valid(jack) and jack.pilot == self:
		jack.pilot = null
	jack = vehicle
	state = COMES if vehicle else STANDS
	if vehicle:
		vehicle.pilot = self


func _answer(pitch: float) -> void:
	if jack:
		Noises.play(_game, &"jack_answer", jack.global_position, 0.0, pitch)


func _set_off() -> void:
	_tries = 0
	_waits = 0.0
	_look_for_way()


func _look_for_way() -> void:
	state = LOOKS
	came = jack
	jack.pilot = self
	_finder = null
	_legs.clear()
	_slow_for = 0.0
	_last = jack.global_position
	_grid.skip = [jack.get_rid()]
	_grid.scan(_game.hall.floor_rect())


## Gerufen und da: Er sagt es, denn oft schaut man gerade woanders hin.
func _arrive() -> void:
	if not _along:
		Noises.play(_game, &"jack_stop", jack.global_position)
	_halt()


func _halt() -> void:
	state = STANDS
	_apart = 0.0
	_finder = null
	_legs.clear()
	if is_instance_valid(jack) and jack.pilot == self:
		jack.pilot = null


func _physics_process(delta: float) -> void:
	if NetSession.is_guest():
		return
	var player := _who
	if player.vehicle:
		if player.vehicle is PalletJack:
			jack = player.vehicle
		if player.vehicle == came:
			came = null
		if state != STANDS:
			_halt()
	if not is_instance_valid(jack):
		state = STANDS
		return
	if state != STANDS and (jack.driver or jack.pilot != self):
		# Jemand anders ist aufgestiegen.
		_halt()
	match state:
		LOOKS:
			if not _grid.is_scanning():
				_plan()
		COMES:
			# Wer nach dem Ruf weitergegangen ist, zu dem kommt er dorthin. Fährt er nur mit, zählt nicht jeder Schritt.
			if not _along and player.global_position.distance_to(_goal_for) > Balance.CALL_AGAIN:
				_look_for_way()
			elif _along and player.carried.is_empty() and _target(true).distance_to(_goal_for) > Balance.CALL_AGAIN and _should_follow():
				# Die nächste Ware ist eine andere: gleich dorthin, statt erst hier fertig zu rangieren.
				_apart += delta
				if _apart > Balance.CALL_PATIENCE:
					_apart = 0.0
					_look_for_way()
			else:
				_apart = 0.0
		STANDS:
			# Erst wenn man irgendwo steht und greift, nicht schon beim Gehen.
			# Mit leeren Händen weiß er, wohin es geht, und fährt gleich voraus.
			_rest = maxf(_rest - delta, 0.0)
			var settled := player.carried.is_empty() or Vector2(player.velocity.x, player.velocity.z).length() < 1.0
			_apart = _apart + delta if _rest == 0.0 and settled and _should_follow() else 0.0
			if _apart > Balance.CALL_PATIENCE:
				_along = true
				_set_off()


func _process(delta: float) -> void:
	_lamp.visible = state != STANDS and is_instance_valid(jack)
	if not _lamp.visible:
		return
	_blink = fmod(_blink + delta, 0.7)
	_lamp.global_position = jack.body.get_global_transform_interpolated() * Vector3(0, 1.53, 0.172)
	_light.light_energy = 1.6 if _blink < 0.35 else 0.0


## Beim Packen bleibt er in der Nähe. Ist fertig gepackt oder gibt es nichts zu tun, bleibt er stehen.
func _should_follow() -> bool:
	var player := _who
	if level() < 3 or not follows or player.vehicle or player.in_menu or jack.load_pallet == null:
		return false
	if not _game.hall.floor_rect().has_point(Vector2(player.global_position.x, player.global_position.z)):
		return false
	var work := Guide.own_work(_game, _who)
	if work.is_empty() or work.pallet != jack.load_pallet or (work.order as Order).matches(jack.load_pallet):
		return false
	var left := 0
	if player.carried.is_empty():
		# Umstellen lohnt nur, wenn man dort noch mehrmals greift.
		var good: StringName = Guide.next_step(_game, _who).get("good", &"")
		left = work.order.lines.get(good, 0) - work.have.get(good, 0)
	return _pallet_spot().distance_to(_target(true)) > (Balance.CALL_CLOSE if left > player.max_carried else Balance.CALL_FOLLOW)


## Wohin er fährt: zum Rufenden, beim Mitfahren mit leeren Händen dorthin, wo man für die nächste Ware stehen wird.
func _target(along: bool) -> Vector3:
	var player := _who
	if not along or not player.carried.is_empty():
		return player.global_position
	var step := Guide.next_step(_game, _who)
	if step.get("good", &"") == &"" or step.has("wrong") or not (step.at as Vector3).is_finite():
		return player.global_position
	var best := player.global_position
	var least := INF
	var query := PhysicsShapeQueryParameters3D.new()
	var body := BoxShape3D.new()
	body.size = Vector3(0.6, 1.2, 0.6)
	query.shape = body
	query.collision_mask = Layers.SOLID
	query.exclude = [jack.get_rid()]
	for i in 8:
		var at: Vector3 = Vector3(step.at.x, 0, step.at.z) + Vector3(1.3, 0, 0).rotated(Vector3.UP, i * TAU / 8)
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.8)
		var far := at.distance_to(player.global_position)
		if far < least and player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			least = far
			best = at
	return best


## Wohin die Palette danach muss: vor das Tor des Auftrags.
func _gate() -> Vector3:
	var work := Guide.own_work(_game, _who)
	if work.is_empty():
		return Vector3.INF
	var lane := Hall.outbound_lane((work.order as Order).lane).get_center()
	return Vector3(lane.x, 0, lane.y)


func _pallet_spot() -> Vector3:
	return jack.to_global(Vector3(0, 0, jack.load_z))


func _axle() -> Vector3:
	return jack.to_global(Vector3(0, 0, jack.axle_z))


## Weg bis neben den Rufenden, auf die Seite, auf die er nicht blickt.
func _plan() -> void:
	var player := _who
	var goal := _target(_along)
	if _finder and goal.distance_to(_goal_for) > 1.0:
		_finder = null
	if _finder == null:
		if absf(jack.speed) > 0.01:
			return
		_goal_for = goal
		_finder = WayFinder.new(jack, _goal_for, Basis(Vector3.UP, player.rig.yaw) * Vector3.FORWARD, _grid, _gate())
	_finder.search(PER_FRAME)
	if _finder.state == WayFinder.FAILED:
		_give_up()
	elif _finder.state == WayFinder.FOUND:
		var from := _axle()
		var yaw := jack.global_rotation.y
		for step in _finder.steps:
			if _legs.is_empty() or _legs[-1].way != step.way:
				_legs.append({"way": step.way, "points": PackedVector3Array([from]), "yaws": [yaw], "bends": []})
			_legs[-1].points.append(step.at)
			_legs[-1].yaws.append(step.yaw)
			_legs[-1].bends.append(step.bend)
			from = step.at
			yaw = step.yaw
		_finder = null
		state = COMES
		_next = 1


## Gas, Lenkung und Bremse (z > 0) für das Fahrzeug, siehe Vehicle.pilot.
func steer(delta: float) -> Vector3:
	if state != COMES or NetSession.is_guest():
		return Vector3(0, 0, 1)
	if _legs.is_empty():
		_arrive()
		return Vector3(0, 0, 1)
	var axle := _axle()
	_path = _legs[0].points
	_way = _legs[0].way
	var left := _left(axle)
	var end := _path[-1] - _path[-2]
	if _next == _path.size() - 1 and (left < 0.06 or (axle - _path[-1]).dot(end) > 0.0):
		if absf(jack.speed) < 0.05:
			_legs.pop_front()
			_slow_for = 0.0
			_next = 1
		return Vector3(0, 0, 1)
	if _someone_ahead():
		_waits += delta
		# Steht man selbst davor, ist er angekommen.
		if not _along and _waits > 1.0 and _pallet_spot().distance_to(_who.global_position) < Balance.CALL_FOLLOW:
			_arrive()
		elif _waits > PEOPLE_WAIT:
			_waits = 0.0
			_try_again()
		return Vector3(0, 0, 1)
	_waits = maxf(_waits - delta, 0.0)
	_watch_progress(delta, axle)
	if state != COMES:
		return Vector3(0, 0, 1)
	var most := (jack.max_forward if _way > 0.0 else jack.max_reverse) * jack.drive_factor
	# In Kurven, vor dem Umkehren und zum Schluss sachte, damit auf der Palette nichts ins Rutschen kommt.
	var bend: float = absf(_legs[0].bends[_next - 1])
	for i in range(_next, mini(_next + 2, _legs[0].bends.size())):
		bend = maxf(bend, absf(_legs[0].bends[i]))
	var pace: float = Balance.CALL_PACE[maxi(level(), 1) - 1] * most * (0.85 if jack.load_pallet else 1.0)
	pace = minf(pace, sqrt(Balance.CALL_LEAN / maxf(bend, 0.01)))
	pace = clampf(sqrt(2.0 * Balance.CALL_BRAKE * left), 0.15, pace)
	var wheel := _wheel(axle)
	var turn := _turn(wheel)
	# Solange das Rad noch dreht, rollt er langsamer: Sonst holt er in engen Bögen zu weit aus.
	pace *= clampf(1.0 - (absf(jack.steer - wheel) - 0.2) / 0.6, 0.0, 1.0)
	if pace < 0.1:
		return Vector3(0, turn, 1)
	var ahead := 0.03 + absf(jack.speed) * 0.05
	if jack.would_hit(ahead * _way * tan(wheel) / jack.wheelbase, Vector3(0, 0, -_way * ahead)):
		return Vector3(0, turn, 1)
	if absf(jack.speed) > pace * 1.15 + 0.05 or jack.speed * _way < -0.02:
		return Vector3(0, turn, 1)
	return Vector3(pace / most * _way, turn, 0)


## Einschlag in Radiant: der Bogen des Schritts und dazu so viel, dass er seitlich und in der Richtung auf die Linie zurückfindet.
func _wheel(axle: Vector3) -> float:
	var from := _path[_next - 1]
	var yaw: float = _legs[0].yaws[_next - 1]
	var share := clampf((axle - from).dot(_path[_next] - from) / from.distance_squared_to(_path[_next]), 0.0, 1.0)
	var turned: float = (_legs[0].yaws[_next] - yaw) * share
	var there := from + Vector3(-sin(yaw + turned / 2.0), 0, -cos(yaw + turned / 2.0)) * from.distance_to(_path[_next]) * share * _way
	yaw += turned
	var beside := (axle - there).dot(Vector3(-cos(yaw), 0, sin(yaw)))
	var off := wrapf(jack.global_rotation.y - yaw, -PI, PI)
	# Das Rad braucht einen Moment: Der Bogen des nächsten Schritts gilt schon kurz davor.
	var early: bool = share * WayFinder.STEP + absf(jack.speed) * 0.12 > WayFinder.STEP and _next < _path.size() - 1
	var bend: float = _legs[0].bends[_next if early else _next - 1]
	return clampf(atan((bend - 4.0 * beside - 4.0 * _way * off) * jack.wheelbase), -jack.max_steer, jack.max_steer)


func _turn(angle: float) -> float:
	var limit := minf(jack.max_steer, atan(jack.grip * jack.wheelbase / maxf(jack.speed * jack.speed, 0.01)))
	return clampf(angle / limit, -1.0, 1.0)


## Wie weit es bis zum Ende dieses Stücks noch ist; unterwegs rückt der nächste Schritt nach.
func _left(axle: Vector3) -> float:
	while _next < _path.size() - 1 and (axle - _path[_next]).dot(_path[_next] - _path[_next - 1]) > 0.0:
		_next += 1
	var result := axle.distance_to(_path[_next])
	for i in range(_next, _path.size() - 1):
		result += _path[i].distance_to(_path[i + 1])
	return result


func _someone_ahead() -> bool:
	var stop := 0.7 + jack.speed * jack.speed / (2.0 * jack.braking)
	var people := get_tree().get_nodes_in_group("player")
	people.append_array(_game.crew.members())
	return people.any(func(who: Node3D) -> bool:
		var at := jack.to_local(who.global_position)
		# Um den Rufenden führt der Weg herum, solange er dort stehen bleibt: Dann zählt nur, was wirklich knapp wird.
		var known := who == _who and who.global_position.distance_to(_goal_for) < 0.3
		var gap := -at.z - 1.13 if _way > 0.0 else at.z - (jack.load_z + jack.reach + 0.65)
		return absf(at.x) < (0.5 if known else 0.62) and gap > -0.4 and gap < (0.2 if known else stop))


func _watch_progress(delta: float, axle: Vector3) -> void:
	_slow_for += delta
	if axle.distance_to(_last) > 0.25:
		_last = axle
		_slow_for = 0.0
	elif _slow_for > 2.0:
		_try_again()


## Kein Vorankommen: neu umsehen und anders herum, nach ein paar Malen stehen bleiben.
func _try_again() -> void:
	_tries += 1
	_slow_for = 0.0
	if _tries > Balance.CALL_TRIES:
		_give_up()
	else:
		_look_for_way()


func _give_up() -> void:
	if _along:
		# Niemand hat gerufen: Er bleibt still stehen und versucht es später wieder.
		_halt()
		_rest = Balance.CALL_REST
		return
	follows = false
	_halt()
	_answer(0.7)
	said.emit("BT kommt nicht durch")
