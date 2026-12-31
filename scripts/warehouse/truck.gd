class_name Truck
extends Node3D
## Lkw an einem Tor. Ist er voll, fährt er über Hof und Ringstraße davon und kommt leer zurück:
## vorwärts auf den Hof, dann rückwärts ans Tor. Der Ursprung liegt hinten am Auflieger, vorn ist -Z.

const LIVERY := [
	["NORDHUB", "NH·LK 101", Color(0.1, 0.3, 0.55)],
	["FRUCHTEXPRESS", "FX·P 2207", Color(0.75, 0.1, 0.06)],
	["AGRARLINIE", "AL·T 418", Color(0.8, 0.8, 0.79)],
	["GRÜNTAL", "GT·K 93", Color(0.07, 0.34, 0.19)],
	["BLITZ-EXPRESS", "BX·E 300", Color(0.95, 0.62, 0.02)],
]
## So viele Aufträge passen hinein.
const CAPACITY := 6
## Europaletten nebeneinander in einer Reihe, wenn Ware kommt.
const PER_ROW := 3
const LENGTH := 16.0
## Der Ladeboden liegt so hoch über der Straße, dass er mit dem Hallenboden abschließt.
const BED := -Hall.YARD_Y
## Zwei Punkte des Lkw laufen auf der Strecke: Achsen des Aufliegers und Lenkachse.
const AXLES := 3.4
## So weit vor einer Kurve beginnt er zu blinken.
const SIGNAL := 22.0
const STEER := 14.45
## Hier sitzt der Auflieger auf der Zugmaschine; darum knickt der Zug.
const HITCH := 12.15
const SPEED := 11.0
const REVERSE_SPEED := 2.6
const PUSH := 2.2
const DOCK := Hall.WEST - 0.55
## Auf der Ringstraße gleich vor dem Hof.
const YARD_ENTRY := 46.0
## So weit draußen auf der Landstraße verschwindet er und kommt wieder.
const FAR := 150.0
## Haltelinien an der Einmündung, von der Halle her und auf der Landstraße.
const GIVE_WAY := Grounds.PUBLIC_ROAD - 9.0
const TURN_OFF := 20.0
## So viel Platz vor der Haltelinie überstreicht ein Auflieger, der nach links hereinbiegt.
const SWEEP := 14.0
## So weit muss die Straße frei sein; wer weiter weg ist, kann noch bremsen.
const CLEAR := 60.0

## Kühlergrill: Breite und Höhe, Mitte über dem Boden, Lamellen; jede dritte ist eine Strebe in Wagenfarbe.
const GRILLE := Vector2(1.6, 0.94)
const GRILLE_Y := 1.6
const GRILLE_SLATS := 11
const EMBLEM_Y := 1.98
## Windleitblech hinter der Kabine als Seitenprofil: Tiefe ab der Front, Höhe.
const FAIRING: Array[Vector2] = [Vector2(2.0, 1.0), Vector2(2.0, 3.84), Vector2(2.36, 3.8), Vector2(2.8, 3.4), Vector2(2.8, 1.0)]
## Höhe der Seitenplane.
const TARP := 1.7 + BED
## Druckluft rot und gelb, Strom blau.
const HOSES: Array[Color] = [Color(0.7, 0.04, 0.03), Color(0.95, 0.7, 0.05), Color(0.05, 0.2, 0.6)]

enum State { DOCKED, LEAVING, RETURNING, REVERSING }

var state := State.DOCKED
## Im Eingang: So viele Paletten der angefangenen Reihe stehen noch drin.
var _row_left := 0
var loads := 0

var _freight: Array[Pallet] = []
var _tractor_unit := Node3D.new()
## Alles, was rollt: Achsen und Einzelräder. Gelenkt werden nur die vorderen.
var _axles: Array[Node3D] = []
var _steered: Array[Node3D] = []
var _rolled := 0.0
var _engine: AudioStreamPlayer3D
var _beeper: AudioStreamPlayer3D
var _loud := 0.0
var _gate := 0.0
## Dasselbe in der Welt: Das Tor sitzt in der Westwand.
var _z := 0.0
var _way := Curve3D.new()
var _at := 0.0
var _goal := 0.0
var _speed := 0.0
var _wait := 0.0
var _turning := false
var _yard := false
## Leuchten, die an- und ausgehen: Bremse, Rückfahrlicht und je Seite (links, rechts) die Blinker vorn und hinten.
var _brakes: MeshInstance3D
var _backing: MeshInstance3D
## Rolltor am Heck, 0 = offen am Hallentor, 1 = zu für die Straße.
var _door := Node3D.new()
var _closed := 0.0
var _blinkers: Array[Array] = [[], []]
## Halterung der Scheinwerfer. Ob sie bei der Helligkeit brennen, weiß Daylight.
var _beam: Node3D
var _lit := 0.0
var _blink_time := 0.0


func _init(index: int, gate: float) -> void:
	add_to_group("trucks")
	_gate = gate
	_z = Hall.gate_z(gate)
	transform = _parked()
	var name_and_color: Array = LIVERY[index % LIVERY.size()]
	var color: Color = name_and_color[2]
	var light := color.get_luminance() > 0.6
	var ink := Color(0.12, 0.2, 0.32) if light else Color(0.95, 0.95, 0.93)
	_tractor_unit.position.z = -HITCH
	add_child(_tractor_unit)
	var geo := Geo.new()
	_build_model(geo, 0.0, color)
	geo.instance(self, "Truck", true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Schatten werfen einfache Formen: In den Schattenkarten kostet jedes Dreieck mehrfach.
	var shade := Geo.new()
	var front_shade := Geo.new()
	_build_shade(shade, front_shade, 0.0)
	_on_tractor(front_shade.instance(_tractor_unit, "TractorShade")).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.instance(self, "TruckShade").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for side: float in [-1.0, 1.0]:
		Geo.sign_text(self, name_and_color[0], Vector3(side * 1.43, 2.5, -5.45), Lettering.GROUND, ink, side * 90.0).shaded = true
	# Firmenname am Hochdach (es ist um 36 Grad geneigt) und Kennzeichen
	var roof := Geo.sign_text(_tractor_unit, name_and_color[0], Vector3(0, 3.46, -15.255), Lettering.GATE, ink, 180.0)
	roof.rotation_degrees.x = -36.0
	var plate := Geo.sign_text(_tractor_unit, name_and_color[1], Vector3(0, 0.86, -15.887), Lettering.NOTICE, Color(0.05, 0.05, 0.06), 180.0)
	for text: Label3D in [roof, plate]:
		_on_tractor(text)
		text.shaded = true
		text.visibility_range_end = 45.0
	_build_lights()
	_build_door(name_and_color[1])
	_add_body(self, Vector3(2.84, 3.9, 11.5), Vector3(0, 1.95, -5.75))
	_add_body(_tractor_unit, Vector3(2.6, 3.9, 5.4), Vector3(0, 1.95, -14.3 + HITCH))


func _ready() -> void:
	_engine = Noises.loop(_tractor_unit, &"diesel", 70.0)
	_beeper = Noises.loop(self, &"beep", 45.0)


## Der Motor läuft vom Anlassen bis zum Abstellen am Tor, der Piepser nur rückwärts.
func _process(delta: float) -> void:
	var runs := not is_docked() or (_wait > 0.0 and _wait < 2.5)
	_loud = move_toward(_loud, 0.45 + 0.35 * _speed / SPEED if runs else 0.0, delta * 0.7)
	if _beam:
		_beam.visible = runs
	_engine.pitch_scale = 0.8 + 0.9 * _speed / SPEED
	Noises.set_level(_engine, _loud)
	Noises.set_level(_beeper, 1.0 if state == State.REVERSING and _speed > 0.1 else 0.0)


func _build_lights() -> void:
	_beam = Grounds.headlights(_tractor_unit, Vector3(0, 0.95, -16.0 + HITCH))
	var amber := Color(1.0, 0.45, 0.02)
	# Hinten übereinander in den Eckpfosten des Aufliegers, vorn außen in der Stoßstange
	_brakes = _lamp(self, Grounds.BRAKE_RED, Vector2(0.11, 0.3), [Vector3(-1.33, 1.62, 0.035), Vector3(1.33, 1.62, 0.035)])
	_backing = _lamp(self, Color(0.95, 0.97, 1.0), Vector2(0.11, 0.12), [Vector3(-1.33, 1.2, 0.035), Vector3(1.33, 1.2, 0.035)])
	for i in 2:
		var side := i * 2.0 - 1.0
		_blinkers[i] = [_lamp(self, amber, Vector2(0.11, 0.14), [Vector3(side * 1.33, 1.37, 0.035)]),
				_lamp(_tractor_unit, amber, Vector2(0.11, 0.13), [Vector3(side * 1.08, 0.95, -15.93 + HITCH)], 180.0)]


## Lamellen in Plane, darunter Unterfahrschutz und Kennzeichen vor dunklem Fahrgestell. Hängt an der Oberkante.
func _build_door(plate_text: String) -> void:
	var slats := Geo.material(Color(0.66, 0.67, 0.68), 0.45, 0.3)
	var dark := Geo.material(Color(0.03, 0.03, 0.035), 0.7)
	var red := Geo.material(Color(0.7, 0.03, 0.02), 0.35)
	var geo := Geo.new()
	for i in 14:
		geo.box(slats, Vector3(2.46, 0.194, 0.03), Vector3(0, -0.1 - i * 0.2, 0), Vector3.ZERO, 0.012)
	geo.box(dark, Vector3(2.46, 2.8, 0.012), Vector3(0, -1.4, -0.012))
	geo.box(Geo.material(Color(0.008, 0.008, 0.01), 1.0), Vector3(2.46, 1.0, 0.01), Vector3(0, -3.3, -0.012))
	geo.box(dark, Vector3(2.46, 0.12, 0.05), Vector3(0, -2.86, 0.01), Vector3.ZERO, 0.015)
	geo.box(slats, Vector3(2.4, 0.14, 0.06), Vector3(0, -3.3, 0.01), Vector3.ZERO, 0.02)
	geo.box(Geo.material(Color(0.92, 0.92, 0.9), 0.5), Vector3(0.52, 0.11, 0.02), Vector3(0, -3.08, 0.02))
	for x: float in [-1.0, 1.0]:
		geo.box(red, Vector3(0.4, 0.09, 0.02), Vector3(x * 0.95, -3.3, 0.045))
		geo.box(dark, Vector3(0.08, 0.4, 0.05), Vector3(x * 0.7, -3.1, -0.005))
	geo.box(dark, Vector3(0.3, 0.05, 0.05), Vector3(0, -2.62, 0.02), Vector3.ZERO, 0.01)
	var number := Geo.sign_text(_door, plate_text, Vector3(0, -3.08, 0.031), Lettering.NOTICE, Color(0.05, 0.05, 0.06))
	number.shaded = true
	number.visibility_range_end = 45.0
	geo.instance(_door, "Door").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_door.position = Vector3(0, 2.8 + BED, 0.0)
	_door.visible = false
	add_child(_door)


## Zu, sobald er abfahren will; auf, wenn er rückwärts ans Tor setzt.
func _move_door(delta: float) -> void:
	var shut := state == State.LEAVING or state == State.RETURNING or (state == State.DOCKED and _wait > 0.0 and _wait < 2.5)
	var wanted := 1.0 if shut else 0.0
	if _closed == wanted:
		return
	if _closed == 1.0 - wanted:
		Noises.play(self, &"shutter", _door.global_position)
	_closed = move_toward(_closed, wanted, delta / 1.6)
	_door.visible = _closed > 0.01
	_door.scale.y = maxf(_closed, 0.01)


func _lamp(parent: Node3D, color: Color, size: Vector2, spots: Array, turn := 0.0) -> MeshInstance3D:
	var geo := Geo.new()
	for at: Vector3 in spots:
		geo.sheet(Geo.material(color, 0.4, 0.0, 2.5), size, at, Vector3(0, turn, 0))
	var lamp := geo.instance(parent, "Lamp")
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.visible = false
	return lamp


## Wohin er gleich oder gerade abbiegt: 1 nach links, -1 nach rechts, 0 geradeaus.
func turn_signal() -> int:
	if state != State.LEAVING and state != State.RETURNING:
		return 0
	var front := _at + LENGTH - AXLES
	var there := minf(front + SIGNAL, _way.get_baked_length() - 0.5)
	var ahead := _way.sample_baked(there + 0.5) - _way.sample_baked(there)
	var bend := (-global_basis.z).signed_angle_to(ahead, Vector3.UP)
	return 0 if absf(bend) < 0.25 else int(signf(bend))


func _show_lights(braking: bool, delta: float) -> void:
	var docked := state == State.DOCKED
	var reversing := state == State.REVERSING
	# Kurz nachleuchten, sonst flackert es beim Dosieren der Bremse.
	_lit = 0.25 if braking and not docked else _lit - delta
	_brakes.visible = _lit > 0.0 and not docked
	_backing.visible = reversing
	var way := turn_signal()
	_blink_time = _blink_time + delta if way != 0 or reversing else 0.0
	var on := fmod(_blink_time, 0.8) < 0.45
	for i in 2:
		# Rückwärts blinken beide Seiten als Warnung.
		var wanted := reversing or way == 1 - i * 2
		for lamp: MeshInstance3D in _blinkers[i]:
			lamp.visible = wanted and on


func _add_body(parent: Node3D, box: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	Geo.collider(body, box, at)
	parent.add_child(body)


## Die Zugmaschine ist in den Maßen des ganzen Zugs gebaut, dreht sich aber um die Kupplung.
func _on_tractor(part: Node3D) -> Node3D:
	part.position.z += HITCH
	return part


## Räder drehen sich als eigene Teile; das Netz liegt um die Achsmitte.
func _add_axle(parent: Node3D, wheels: Geo, at: Vector3) -> Node3D:
	var axle := Node3D.new()
	axle.position = at
	axle.rotation_order = EULER_ORDER_YXZ
	parent.add_child(axle)
	wheels.instance(axle, "Wheels", true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Reifen, Felge und Bremse sind von weitem eins.
	Geo.far_twins(axle, 30.0)
	_axles.append(axle)
	return axle


## Kommt zum ersten Mal: von der Landstraße her statt schon am Tor zu stehen.
func come_in() -> void:
	state = State.LEAVING
	_arrive()


func is_docked() -> bool:
	return state == State.DOCKED


## Eine Lieferung rollt heraus. Nach der letzten holt der Lkw neue Ware. Paletten stehen zu dritt nebeneinander, also
## ist eine Reihe erst mit der dritten leer: Mit einer je Reihe stand ab dem fünften Kommissionierer das halbe Personal ohne Ware da.
func unload() -> void:
	if _row_left == 0:
		loads += 1
		_row_left = PER_ROW
	_row_left -= 1
	if loads >= CAPACITY and _row_left == 0:
		_wait = 8.0


## Voll beladen im Ausgang oder leer im Eingang: Dann geht hier bis zur Rückkehr nichts.
func has_room() -> bool:
	return is_docked() and _wait <= 0.0 and (loads < CAPACITY or _row_left > 0)


## Ein Auftrag ist komplett verladen: Er fährt auch halb voll ab, sobald alles drin ist.
func leave_soon() -> void:
	if is_docked() and _wait <= 0.0 and loads > 0:
		_wait = 6.0


func is_leaving() -> bool:
	return _wait > 0.0 or not is_docked()


## Rollt eine Palette auf den nächsten Platz, vorn beginnend. Mit der letzten fährt der Lkw ab.
func load_up(pallet: Pallet) -> void:
	var spot := _take(pallet)
	var tween := pallet.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(0.4)
	tween.tween_property(pallet, "position:x", spot.x, 0.7).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(pallet, "rotation:y", snappedf(pallet.rotation.y, PI), 0.7).set_trans(Tween.TRANS_SINE)
	tween.tween_property(pallet, "position:z", spot.z, 3.6).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(pallet, "position:y", spot.y, 0.5)


## Aus dem Spielstand: Die Palette steht schon an ihrem Platz.
func stow(pallet: Pallet) -> void:
	pallet.transform = Transform3D(Basis.IDENTITY, _take(pallet))


## Was geladen ist, für den Spielstand.
func freight() -> Array[Pallet]:
	return _freight


## Nimmt die Palette auf und nennt ihren Platz im Lkw.
func _take(pallet: Pallet) -> Vector3:
	var spot := Vector3((loads % 2 - 0.5) * 1.1, 0.02 + BED, -10.2 + mini(loads / 2, 6) * 1.35)
	loads += 1
	if loads >= CAPACITY:
		# Erst muss sie drin sein.
		_wait = 6.0
	pallet.reparent(self)
	_freight.append(pallet)
	return spot


func _physics_process(delta: float) -> void:
	_move_door(delta)
	if state == State.DOCKED:
		if _brakes.visible or _backing.visible:
			_show_lights(false, delta)
		if _wait > 0.0:
			_wait -= delta
			if _wait <= 0.0:
				if get_tree().get_nodes_in_group("trucks").any(func(other: Truck) -> bool: return other._uses_yard()):
					_wait = 1.0
				else:
					_leave()
		return
	var left := _goal - _at
	var top := REVERSE_SPEED if state == State.REVERSING else SPEED
	# So schnell, dass er am Ziel sanft zum Stehen kommt; Kurven nimmt er langsamer.
	var wanted := minf(top, sqrt(2.0 * PUSH * maxf(absf(left) - 0.05, 0.0)) + 0.12)
	if state != State.REVERSING:
		wanted = minf(wanted, lerpf(4.5, SPEED, clampf(1.0 - _bend() * 3.0, 0.0, 1.0)))
	wanted = minf(wanted, _give_way())
	if _is_blocked(signf(left)):
		wanted = 0.0
	_show_lights(wanted < _speed - 0.02 or _speed < 0.1, delta)
	_speed = move_toward(_speed, wanted, delta * (PUSH if wanted > _speed else PUSH * 2.5))
	var before := _at
	_at = move_toward(_at, _goal, _speed * delta)
	# Rückwärts läuft er dieselbe Strecke zurück, also drehen auch die Räder andersherum.
	_rolled = wrapf(_rolled + (_at - before) / 0.49, -PI, PI)
	_place()
	if is_equal_approx(_at, _goal) and (state != State.LEAVING or _road_is_free(_road_lane(), signf(_gate) * FAR, 40.0, 32.0)):
		_arrive()


func _leave() -> void:
	Noises.play(self, &"hiss", global_position + Vector3.UP)
	state = State.LEAVING
	# Gerade vom Tor weg, dann rechts auf der Zufahrt nach Süden und hinaus auf die Landstraße.
	var lane := Grounds.DRIVE_X - 1.75
	_draw_way([Vector2(DOCK + 4.0, _z), Vector2(lane, _z), Vector2(lane, _road_lane()), Vector2(signf(_gate) * -FAR, _road_lane())])
	_start(_way.get_closest_offset(Vector3(DOCK - AXLES, 0, _z)), _way.get_baked_length() - LENGTH)


func _arrive() -> void:
	match state:
		State.LEAVING:
			state = State.RETURNING
			loads = 0
			for pallet in _freight:
				pallet.queue_free()
			_freight.clear()
			var lane := Grounds.DRIVE_X + 1.75
			_draw_way([Vector2(signf(_gate) * FAR, _road_lane()), Vector2(lane, _road_lane()), Vector2(lane, _z - 50.0)])
			_start(0.0, _way.get_closest_offset(Vector3(lane, 0, _z - 13.0)))
			# Er kommt angefahren und steht nicht erst auf der Straße.
			_speed = SPEED
			reset_physics_interpolation.call_deferred()
		State.RETURNING:
			state = State.REVERSING
			var lane := Grounds.DRIVE_X + 1.75
			_draw_way([Vector2(DOCK + 4.0, _z), Vector2(lane, _z), Vector2(lane, _z - 50.0)])
			_start(_way.get_closest_offset(global_transform * Vector3(0, 0, -AXLES)),
					_way.get_closest_offset(Vector3(DOCK - AXLES, 0, _z)))
		State.REVERSING:
			state = State.DOCKED
			_speed = 0.0
			Noises.play(self, &"hiss", global_position + Vector3.UP, -2.0, 0.92)
			transform = _parked()


## Am Tor, das Heck zur Halle.
func _parked() -> Transform3D:
	return Transform3D(Hall.DOCKS.basis, Vector3(DOCK, Hall.YARD_Y, _z))


func _start(from: float, to: float) -> void:
	_at = from
	_goal = to
	_speed = 0.0
	_turning = false
	_yard = false
	_place()


## Strecke durch die Eckpunkte, jede Ecke als Bogen.
func _draw_way(corners: Array) -> void:
	const TURN := 9.0
	_way = Curve3D.new()
	_way.bake_interval = 0.5
	for i in corners.size():
		var here: Vector2 = corners[i]
		if i == 0 or i == corners.size() - 1:
			_way.add_point(Vector3(here.x, Hall.YARD_Y, here.y))
			continue
		var before: Vector2 = corners[i - 1] - here
		var after: Vector2 = corners[i + 1] - here
		var room := minf(TURN, minf(before.length(), after.length()) * 0.5)
		var start := here + before.normalized() * room
		var end := here + after.normalized() * room
		# 0,55: So kommt die Kurve einem Viertelkreis am nächsten.
		_way.add_point(Vector3(start.x, Hall.YARD_Y, start.y), Vector3.ZERO, Vector3(here.x - start.x, 0, here.y - start.y) * 0.55)
		_way.add_point(Vector3(end.x, Hall.YARD_Y, end.y), Vector3(here.x - end.x, 0, here.y - end.y) * 0.55, Vector3.ZERO)


func _place() -> void:
	var hitch := _way.sample_baked(_at + HITCH - AXLES)
	var forward := (hitch - _way.sample_baked(_at)).normalized()
	transform = Transform3D(Basis.looking_at(forward), hitch - forward * HITCH)
	var steer := _way.sample_baked(_at + STEER - AXLES)
	var heading := (steer - hitch).normalized()
	_tractor_unit.rotation.y = forward.signed_angle_to(heading, Vector3.UP)
	var ahead := (_way.sample_baked(_at + STEER - AXLES + 0.5) - steer).normalized()
	var turn := clampf(heading.signed_angle_to(ahead, Vector3.UP), -0.7, 0.7)
	for axle in _axles:
		axle.rotation = Vector3(-_rolled, turn if axle in _steered else 0.0, 0)


## Wie stark die Strecke unter dem Lkw gebogen ist, 0 = gerade.
func _bend() -> float:
	var span := STEER - AXLES
	return 1.0 - _way.sample_baked(_at).distance_to(_way.sample_baked(_at + span)) / span


## Steht jemand im Weg oder rangiert ein anderer auf dem Hof, wartet der Lkw.
func _is_blocked(direction: float) -> bool:
	# Vorwärts zählt, wohin die Zugmaschine zeigt.
	var end: Node3D = _tractor_unit if direction > 0.0 else self
	# Bremsweg und etwas Luft, gemessen ab der Stoßstange
	var sight := 5.0 + _speed * _speed / (PUSH * 5.0)
	var room := AABB(Vector3(-1.9, -1, -3.5 - sight), Vector3(3.8, 4, sight)) if direction > 0.0 \
			else AABB(Vector3(-1.9, -1, -1.0), Vector3(3.8, 4, 6.0))
	for node: Node3D in get_tree().get_nodes_in_group("vehicles") + get_tree().get_nodes_in_group("player"):
		if room.has_point(end.to_local(node.global_position)):
			return true
	var nose := _tractor_unit.global_position.z
	for other: Truck in get_tree().get_nodes_in_group("trucks"):
		if other == self or other.is_docked():
			continue
		# Vor der Einfahrt zum Hof hält er, bis der andere fertig ist.
		if state == State.RETURNING and not _yard and other._uses_yard() and nose > YARD_ENTRY - 1.0 and nose < YARD_ENTRY + 15.0:
			return true
		# Mit demselben Ziel fährt er auch dann vor ihm, wenn er gerade um die Ecke steht.
		if direction > 0.0 and other.global_basis.z.dot(global_basis.z) > (-0.3 if other.state == state else 0.3) \
				and _drives_into(other, sight):
			return true
	_yard = _yard or (state == State.RETURNING and nose > YARD_ENTRY - 1.0 and nose < YARD_ENTRY + 15.0)
	if nose > GIVE_WAY - 20.0 and direction > 0.0:
		for car: Traffic.Car in get_tree().get_nodes_in_group("cars"):
			if car.global_basis.z.dot(_tractor_unit.global_basis.z) > 0.3 \
					and (room.has_point(end.to_local(car.global_position)) or room.has_point(end.to_local(car.to_global(Vector3(0, 0, car.length / 2))))):
				return true
	return false


## Auf der Landstraße immer rechts: Spur in Fahrtrichtung.
func _road_lane() -> float:
	return Grounds.PUBLIC_ROAD - signf(_gate) * Traffic.LANE


## Ist diese Spur vor und hinter der Stelle frei? Wer steht und wartet, zählt nicht.
func _road_is_free(lane: float, x: float, before: float, after: float) -> bool:
	return get_tree().get_nodes_in_group("cars").all(func(car: Traffic.Car) -> bool:
		if absf(car.global_position.z - lane) > 1.0:
			return true
		var past := (car.global_position.x - x) * car.way
		return past < -before - car.length / 2 or past > after + car.length / 2 \
				or (car.speed < 0.5 and past < -Traffic.JUNCTION - car.length / 2))


## Kommt die eigene Strecke auf den nächsten Metern dem anderen zu nah? So sieht er auch um die Ecke.
func _drives_into(other: Truck, sight: float) -> bool:
	if other.global_position.distance_to(global_position) > 50.0:
		return false
	var hitch := other._tractor_unit.global_position
	var ahead := 0.0
	while ahead < sight + 1.5:
		var spot := _way.sample_baked(_at + STEER - AXLES + 1.6 + ahead)
		for part: Array in [[other.global_position, hitch], [hitch, other._bumper()]]:
			if Geometry3D.get_closest_point_to_segment(spot, part[0], part[1]).distance_to(spot) < 2.8:
				return true
		ahead += 1.5
	return false


func _bumper() -> Vector3:
	return _tractor_unit.to_global(Vector3(0, 0, -3.9))


## Meter bis zur Haltelinie, negativ dahinter.
func _to_line() -> float:
	return GIVE_WAY - _bumper().z if state == State.LEAVING else absf(_bumper().x - Grounds.DRIVE_X) - TURN_OFF


## Tempo, mit dem er vor der Einmündung noch halten kann. Die Landstraße hat Vorfahrt.
func _give_way() -> float:
	if state != State.LEAVING and state != State.RETURNING:
		return INF
	if _turning:
		_turning = (_to_line() > 0.0 or absf(global_position.x - Grounds.DRIVE_X) < Traffic.JUNCTION) if state == State.LEAVING else global_position.z > GIVE_WAY
		return INF
	var left := _to_line()
	var others := get_tree().get_nodes_in_group("trucks").filter(func(other: Truck) -> bool: return other != self)
	if state == State.LEAVING and left >= SWEEP and left < SWEEP + 20.0 \
			and others.any(func(other: Truck) -> bool: return other.state == State.RETURNING and other.in_junction()):
		return _stop_in(left - SWEEP)
	if left < 0.0 or left > 20.0 or (state == State.RETURNING and _bumper().z < GIVE_WAY):
		return INF
	var free := _road_is_free(2.0 * Grounds.PUBLIC_ROAD - _road_lane(), Grounds.DRIVE_X, CLEAR, Traffic.JUNCTION)
	if state == State.LEAVING:
		free = free and _road_is_free(_road_lane(), Grounds.DRIVE_X, CLEAR, Traffic.JUNCTION)
	# Einmündung und Straße davor teilen sich alle: einer nach dem anderen.
	free = free and not others.any(func(other: Truck) -> bool: return other.in_junction())
	if state == State.RETURNING:
		# Wer hinauswill und schon an der Linie steht, stünde dem Auflieger im Weg und fährt zuerst.
		free = free and not others.any(func(other: Truck) -> bool:
			return other.state == State.LEAVING and other._to_line() > -1.0 and other._to_line() < SWEEP)
	_turning = free
	return INF if free else _stop_in(left)


static func _stop_in(way: float) -> float:
	return sqrt(2.0 * PUSH * 1.8 * maxf(way - 0.4, 0.0))



## Biegt gerade ab und braucht die ganze Einmündung.
func in_junction() -> bool:
	return _turning


## Ist auf dem Hof unterwegs. Beim Rangieren braucht er die ganze Breite, deshalb immer nur einer.
func _uses_yard() -> bool:
	return not is_docked() \
			and (_yard or global_position.z < YARD_ENTRY + 2.0 or _tractor_unit.global_position.z <= YARD_ENTRY - 1.0)


## Offener Auflieger am Tor mit Zugmaschine davor. Hinten sieht man in den Laderaum.
func _build_model(geo: Geo, x: float, color: Color) -> void:
	var tarp := Geo.material(color, 0.42)
	var side_tarp := ShaderMaterial.new()
	side_tarp.shader = load("res://assets/shaders/tarp.gdshader")
	side_tarp.set_shader_parameter("color", color)
	side_tarp.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	var strap := Geo.material(color.darkened(0.35), 0.7)
	var cab := Geo.gloss(color.lerp(Color.WHITE, 0.06))
	var inside := Geo.textured("panel", Color(0.75, 0.76, 0.76), 0.6, 1.0, 0.0, true)
	var wood := Geo.textured("wood", Color(0.62, 0.5, 0.38), 0.7)
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.6)
	var tire := Geo.material(Color(0.075, 0.075, 0.08), 0.85)
	var glass := ShaderMaterial.new()
	glass.shader = load("res://assets/shaders/cab_glass.gdshader")
	glass.set_shader_parameter("cab", Vector3(x, 0, -15.75))
	glass.set_shader_parameter("fabric", Color(0.1, 0.16, 0.3) if color.s < 0.1 else color.lerp(Color(0.2, 0.2, 0.2), 0.35))
	var chrome := Geo.material(Color(0.66, 0.67, 0.69), 0.32, 0.85)
	var light := Geo.material(Color(1.0, 0.96, 0.88), 0.2, 0.0, 0.8)
	var back := 0.0
	var middle := back - 5.5
	# Kleinteile: ohne Schatten und nur aus der Nähe
	var fine := Geo.new()
	geo.box(wood, Vector3(2.46, 0.04, 11), Vector3(x, BED, middle))
	for side: float in [-1.0, 1.0]:
		geo.box(inside, Vector3(0.03, 2.8, 11), Vector3(x + side * 1.22, BED + 1.4, middle))
		_tarp(geo, side_tarp, Vector3(x + side * 1.4, 1.12, back), side)
		for i in 13:
			geo.box(strap, Vector3(0.012, TARP - 0.04, 0.035), Vector3(x + side * 1.414, 1.12 + TARP / 2, back - 0.5 - i * 0.83))
	geo.box(tarp, Vector3(2.81, 0.05, 11.05), Vector3(x, BED + 2.85, middle))
	geo.box(inside, Vector3(2.46, 2.8, 0.05), Vector3(x, BED + 1.4, back - 11))
	geo.box(tarp, Vector3(2.81, TARP + 0.04, 0.03), Vector3(x, 1.12 + TARP / 2, back - 11.03))
	# Kühlaggregat an der Stirnwand
	Grounds.cooler(geo, Vector3(x, 2.9, back - 11.045))
	geo.box(light, Vector3(0.08, 0.03, 5), Vector3(x, BED + 2.8, middle))
	geo.box(Geo.material(Color(0.7, 0.71, 0.7), 0.7), Vector3(2.44, 0.012, 10.95), Vector3(x, BED + 2.815, middle))
	_cargo_space(fine, x, back, dark, chrome)
	_trailer_details(geo, fine, x, back, dark, chrome)
	for i in 3:
		var wheels := Geo.new()
		for side: float in [-1.0, 1.0]:
			wheel(wheels, wheels, Vector3(side * 1.33, 0, 0), 0.48, 0.2, side, tire, chrome, dark, true)
		_add_axle(self, wheels, Vector3(x, 0.48, back - 2.2 - i * 1.25))
	var parts := fine.instance(self, "TruckParts")
	# Ab hier die Zugmaschine
	geo = Geo.new()
	fine = Geo.new()
	_tractor(geo, fine, x, back - 11.4, cab, dark, tire, glass, chrome, light)
	# Zierstreifen in der Firmenfarbe
	var accent := Geo.material(Color(0.12, 0.2, 0.32) if color.s < 0.1 else Color(0.85, 0.85, 0.83), 0.3)
	var front := back - 15.75
	for side: float in [-1.0, 1.0]:
		for stripe in [[1.6, 0.13], [1.43, 0.05]]:
			geo.box(accent, Vector3(0.012, stripe[1], 1.86), Vector3(x + side * 1.229, stripe[0], front + 1.23))
			geo.box(accent, Vector3(0.012, stripe[1], 0.56), Vector3(x + side * 1.226, stripe[0], front + 2.47))
		# Seitenfenster-Rahmen und Dachkante
		geo.box(dark, Vector3(0.03, 0.05, 1.02), Vector3(x + side * 1.232, 2.05, front + 0.84), Vector3.ZERO, 0.01)
		geo.box(dark, Vector3(0.012, 0.014, 1.86), Vector3(x + side * 1.229, 3.1, front + 1.23))
	_on_tractor(geo.instance(_tractor_unit, "Tractor", true)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cab_parts := fine.instance(_tractor_unit, "TractorParts")
	_on_tractor(cab_parts)
	for node: MeshInstance3D in [parts, cab_parts]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 45.0


## Schattenform eines Lkw, knapp kleiner als er selbst. Der Laderaum bleibt hohl.
func _build_shade(geo: Geo, tractor: Geo, x: float) -> void:
	var mat := Geo.material(Color.BLACK)
	var back := 0.0
	var front := back - 15.75
	geo.box(mat, Vector3(2.7, 0.03, 11), Vector3(x, BED + 2.85, back - 5.5))
	geo.box(mat, Vector3(2.7, 2.8, 0.03), Vector3(x, BED + 1.44, back - 11.0))
	geo.box(mat, Vector3(1.8, 1.4, 0.38), Vector3(x, 2.95, back - 11.23))
	tractor.box(mat, Vector3(0.85, 0.22, 4.5), Vector3(x, 0.78, back - 13.2))
	tractor.hull(mat, [Vector2(0.04, 0.4), Vector2(0.03, 1.98), Vector2(0.27, 3.06), Vector2(0.77, 3.74), Vector2(2.17, 3.86),
			Vector2(2.17, 0.4)], 2.4, Vector3(x, 0, front), 0.1, 0.1)
	for side: float in [-1.0, 1.0]:
		geo.box(mat, Vector3(0.02, 2.8, 11), Vector3(x + side * 1.23, BED + 1.42, back - 5.5))
		geo.box(mat, Vector3(0.02, TARP + 0.1, 11), Vector3(x + side * 1.37, 1.12 + TARP / 2, back - 5.5))
		tractor.box(mat, Vector3(0.02, 2.6, 0.5), Vector3(x + side * 1.18, 2.3, front + 2.45))
		geo.box(mat, Vector3(0.12, 0.9, 0.12), Vector3(x + side * 1.32, 0.45, back - 9.6))
		geo.box(mat, Vector3(0.02, 0.4, 3.7), Vector3(x + side * 1.375, 0.64, back - 7.4))
		for i in 3:
			geo.cylinder(mat, 0.46, 0.18, Vector3(x + side * 1.33, 0.48, back - 2.2 - i * 1.25), Vector3(0, 0, 90), -1.0, 20)
		tractor.cylinder(mat, 0.48, 0.3, Vector3(x + side * 1.1, 0.5, front + 1.3), Vector3(0, 0, 90), -1.0, 20)
		tractor.cylinder(mat, 0.48, 0.46, Vector3(x + side * 0.98, 0.5, back - 12.15), Vector3(0, 0, 90), -1.0, 20)


## Seitenplane mit leichten Falten, 11 m lang.
func _tarp(geo: Geo, mat: Material, at: Vector3, side: float) -> void:
	const STEPS := 110
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in STEPS + 1:
		var along := 11.0 * i / STEPS
		# Falte und ihre Steigung; zwischen den Gurten beult die Plane etwas aus.
		var fold := 0.006 * sin(along * 7.57) + 0.003 * sin(along * 17.3 + 1.0)
		var slope := 0.006 * 7.57 * cos(along * 7.57) + 0.003 * 17.3 * cos(along * 17.3 + 1.0)
		for y: float in [0.0, TARP]:
			points.append(Vector3(side * fold, y, -along))
			uvs.append(Vector2(along, y))
			normals.append(Vector3(side, 0, slope).normalized())
		if i < STEPS:
			var a := i * 2
			var quad := [a, a + 1, a + 2, a + 1, a + 3, a + 2] if side > 0 else [a, a + 2, a + 1, a + 1, a + 2, a + 3]
			indices.append_array(PackedInt32Array(quad))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	geo.append(mat, arrays, Transform3D(Basis.IDENTITY, at), Basis.IDENTITY)


## LKW-Rad mit runder Reifenschulter. Angetriebene Achsen haben eine tiefe Felge, gelenkte eine gewölbte.
static func wheel(geo: Geo, fine: Geo, at: Vector3, radius: float, width: float, side: float, tire: Material, chrome: Material,
		dark: Material, deep: bool) -> void:
	var across := Vector3(0, 0, -90 * side)
	var face := width / 2
	geo.cylinder(tire, radius, width - 0.1, at, across, -1.0, 36)
	for step in 2:
		var wide := radius - 0.018 - step * 0.032
		geo.cylinder(tire, radius if step == 0 else radius - 0.018, 0.025, at + Vector3(side * (face - 0.0375 + step * 0.025), 0, 0),
				across, wide, 36)
	var rim := radius * 0.58
	geo.cylinder(dark, rim, 0.012, at + Vector3(side * face, 0, 0), across, -1.0, 28)
	geo.ring(chrome, rim, 0.018, at + Vector3(side * face, 0, 0), across)
	var plate := rim * (0.66 if deep else 0.9)
	geo.cylinder(chrome, plate, 0.03, at + Vector3(side * (face + 0.012), 0, 0), across, plate * (0.96 if deep else 0.72), 28)
	var bolts := plate * (0.76 if deep else 0.56)
	for i in 8:
		var angle := TAU * i / 8
		fine.cylinder(chrome if deep else dark, 0.014, 0.03, at + Vector3(side * (face + 0.03), cos(angle) * bolts, sin(angle) * bolts), across, -1.0, 6)
	geo.cylinder(chrome, 0.085, 0.1, at + Vector3(side * (face + 0.04), 0, 0), across, 0.07, 18)


## Laderaum innen: heller Himmel mit Spriegeln, Ankerschienen, Scheuerleisten, Zurrösen, Sperrbalken.
func _cargo_space(geo: Geo, x: float, back: float, dark: Material, chrome: Material) -> void:
	var kick := Geo.textured("paint", Color(0.5, 0.51, 0.53), 1.2, 0.8, 0.7)
	var orange := Wear.lacquer(Color(0.95, 0.3, 0.03), 0.0, {"level": 0.0})
	var middle := back - 5.5
	for i in 10:
		var z := back - 0.6 - i * 1.08
		for side: float in [-1.0, 1.0]:
			geo.box(chrome, Vector3(1.12, 0.03, 0.05), Vector3(x + side * 0.62, BED + 2.795, z))
	for side: float in [-1.0, 1.0]:
		var wall := x + side * 1.204
		geo.box(kick, Vector3(0.014, 0.28, 10.9), Vector3(wall, BED + 0.16, middle))
		for y: float in [0.95, 1.75]:
			geo.box(chrome, Vector3(0.014, 0.13, 10.9), Vector3(wall, BED + y, middle))
			geo.box(dark, Vector3(0.016, 0.022, 10.9), Vector3(wall, BED + y, middle))
		for i in 8:
			# Zurröse in ihrer Mulde
			var z := back - 1.0 - i * 1.3
			geo.box(dark, Vector3(0.1, 0.006, 0.14), Vector3(x + side * 1.12, BED + 0.022, z))
			geo.ring(chrome, 0.035, 0.007, Vector3(x + side * 1.12, BED + 0.03, z))
	# Zwei Sperrbalken lehnen vorn vor der Stirnwand, darüber hängen Spanngurte
	for y: float in [0.95, 1.75]:
		geo.box(chrome, Vector3(2.38, 0.1, 0.04), Vector3(x, BED + y, back - 10.88), Vector3.ZERO, 0.008)
		for side: float in [-1.0, 1.0]:
			geo.box(orange, Vector3(0.14, 0.12, 0.06), Vector3(x + side * 1.1, BED + y, back - 10.88), Vector3.ZERO, 0.01)
	for i in 4:
		geo.box(orange, Vector3(0.045, 0.62, 0.012), Vector3(x + 0.55 + i * 0.09, BED + 1.38, back - 10.85))


func _trailer_details(geo: Geo, fine: Geo, x: float, back: float, dark: Material, chrome: Material) -> void:
	var red := Geo.material(Color(0.8, 0.03, 0.02), 0.3, 0.0, 0.5)
	var amber := Geo.material(Color(1.0, 0.5, 0.05), 0.3, 0.0, 0.6)
	var tape := Geo.material(Color(0.95, 0.93, 0.85), 0.25, 0.0, 0.12)
	var steel := Geo.material(Color(0.11, 0.115, 0.125), 0.6, 0.3)
	geo.box(steel, Vector3(2.5, 0.1, 11), Vector3(x, BED - 0.07, back - 5.5))
	for side: float in [-1.0, 1.0]:
		geo.box(steel, Vector3(0.14, 0.3, 10.6), Vector3(x + side * 0.5, BED - 0.25, back - 5.6))
		# Rahmen, Planengurte, Seitenleuchten
		geo.box(steel, Vector3(0.17, 0.14, 11), Vector3(x + side * 1.325, 1.04, back - 5.5))
		geo.box(chrome, Vector3(0.05, 0.09, 11), Vector3(x + side * 1.405, 1.13, back - 5.5))
		# Stumpfes Aluminium: Poliert brannte die Kante im Flutlicht weiß aus.
		geo.box(Geo.material(Color(0.5, 0.51, 0.53), 0.75, 0.2), Vector3(0.05, 0.09, 11), Vector3(x + side * 1.405, BED + 2.82, back - 5.5))
		for i in 13:
			var strap := back - 0.5 - i * 0.83
			fine.box(chrome, Vector3(0.016, 0.09, 0.05), Vector3(x + side * 1.42, 1.22, strap))
			# Spannverschluss mit Hebel, dazwischen die reflektierende Konturmarkierung
			fine.box(steel, Vector3(0.024, 0.11, 0.045), Vector3(x + side * 1.424, 1.36, strap), Vector3.ZERO, 0.006)
			fine.box(chrome, Vector3(0.01, 0.085, 0.024), Vector3(x + side * 1.44, 1.35, strap), Vector3(0, 0, side * 7), 0.003)
			if i < 12:
				fine.box(tape, Vector3(0.004, 0.05, 0.62), Vector3(x + side * 1.4125, 1.235, strap - 0.415))
		for i in 5:
			geo.box(amber, Vector3(0.02, 0.05, 0.11), Vector3(x + side * 1.412, 1.03, back - 1.2 - i * 2.2))
		# Seitlicher Anfahrschutz zwischen Achsen und Stützen
		for y: float in [0.5, 0.78]:
			geo.box(chrome, Vector3(0.03, 0.12, 3.7), Vector3(x + side * 1.385, y, back - 7.4))
		for i in 3:
			geo.box(steel, Vector3(0.05, 0.56, 0.06), Vector3(x + side * 1.35, 0.72, back - 5.8 - i * 1.6))
		# Stützbein mit Fuß
		geo.box(steel, Vector3(0.13, 0.95, 0.13), Vector3(x + side * 1.32, 0.52, back - 9.6))
		geo.box(chrome, Vector3(0.09, 0.3, 0.09), Vector3(x + side * 1.32, 0.18, back - 9.6))
		geo.box(steel, Vector3(0.15, 0.04, 0.3), Vector3(x + side * 1.32, 0.03, back - 9.6))
		# Kotflügel und Schmutzfänger
		geo.box(dark, Vector3(0.17, 0.03, 3.6), Vector3(x + side * 1.33, 0.99, back - 3.45))
		geo.box(dark, Vector3(0.17, 0.6, 0.02), Vector3(x + side * 1.33, 0.55, back - 1.55))
		geo.box(red, Vector3(0.03, 0.12, 0.2), Vector3(x + side * 1.41, 1.03, back - 0.25))
		# Eckpfosten mit den Rückleuchten; was leuchtet, liegt als eigenes Teil davor
		geo.box(dark, Vector3(0.15, 0.78, 0.03), Vector3(x + side * 1.33, 1.46, back + 0.008), Vector3.ZERO, 0.01)
		geo.box(Geo.material(Color(0.42, 0.015, 0.012), 0.2), Vector3(0.11, 0.3, 0.012), Vector3(x + side * 1.33, 1.62, back + 0.026))
		geo.box(Geo.material(Color(0.5, 0.2, 0.01), 0.2), Vector3(0.11, 0.14, 0.012), Vector3(x + side * 1.33, 1.37, back + 0.026))
		geo.box(Geo.material(Color(0.6, 0.62, 0.65), 0.2), Vector3(0.11, 0.12, 0.012), Vector3(x + side * 1.33, 1.2, back + 0.026))


## Was man hinter der Kabine sieht: Rückwand mit Auspuff, Ansaugrohr und Schläuchen, darunter Trittblech und Kessel.
func _cab_back(geo: Geo, fine: Geo, x: float, front: float, dark: Material, chrome: Material) -> void:
	var steel := Geo.material(Color(0.11, 0.115, 0.125), 0.6, 0.3)
	var wall := front + 2.2
	geo.box(dark, Vector3(2.02, 1.3, 0.05), Vector3(x, 1.72, wall + 0.01), Vector3.ZERO, 0.02)
	for i in 4:
		fine.box(steel, Vector3(0.05, 1.18, 0.02), Vector3(x - 0.6 + i * 0.4, 1.72, wall + 0.045), Vector3.ZERO, 0.008)
	# Auspuff mit Hitzeschutz, gegenüber das Ansaugrohr
	geo.cylinder(chrome, 0.075, 2.5, Vector3(x + 0.86, 2.25, wall + 0.17), Vector3.ZERO, -1.0, 16)
	geo.cylinder(steel, 0.12, 1.25, Vector3(x + 0.86, 1.75, wall + 0.17), Vector3.ZERO, -1.0, 16)
	geo.cylinder(chrome, 0.075, 0.24, Vector3(x + 0.86, 3.58, wall + 0.22), Vector3(28, 0, 0), -1.0, 16)
	geo.box(dark, Vector3(0.3, 2.1, 0.2), Vector3(x - 0.84, 2.1, wall + 0.12), Vector3.ZERO, 0.04)
	geo.box(dark, Vector3(0.36, 0.42, 0.26), Vector3(x - 0.84, 3.3, wall + 0.13), Vector3.ZERO, 0.05)
	# Gewendelte Druckluft- und Stromleitungen am Halter
	fine.box(steel, Vector3(0.62, 0.08, 0.1), Vector3(x, 1.98, wall + 0.1), Vector3.ZERO, 0.015)
	for i in HOSES.size():
		var hose := Geo.material(HOSES[i], 0.5)
		for turn in 6:
			fine.ring(hose, 0.05, 0.011, Vector3(x - 0.2 + i * 0.2, 1.88 - turn * 0.06, wall + 0.13), Vector3(8, 0, 0))
	# Trittblech, dahinter die Luftkessel quer im Rahmen
	geo.box(chrome, Vector3(1.0, 0.03, 0.62), Vector3(x, 0.94, wall + 0.42), Vector3.ZERO, 0.008)
	for i in 7:
		fine.box(steel, Vector3(0.94, 0.008, 0.02), Vector3(x, 0.957, wall + 0.16 + i * 0.085))
	for side: float in [-1.0, 1.0]:
		geo.box(steel, Vector3(0.26, 0.03, 0.42), Vector3(x + side * 1.04, 0.985, wall + 0.05), Vector3.ZERO, 0.01)
		geo.cylinder(steel, 0.12, 0.5, Vector3(x + side * 0.62, 0.62, wall + 0.72), Vector3(0, 0, 90), -1.0, 14)
		# Rückleuchten am Rahmenende
		geo.box(Geo.material(Color(0.42, 0.015, 0.012), 0.2), Vector3(0.34, 0.12, 0.03), Vector3(x + side * 0.72, 0.8, front + 4.86), Vector3.ZERO, 0.01)


## Fernverkehrs-Zugmaschine, Front bei -Z. z ist ihr hinteres Ende.
func _tractor(geo: Geo, fine: Geo, x: float, z: float, cab: Material, dark: Material, tire: Material, glass: Material,
		chrome: Material, light: Material) -> void:
	var amber := Geo.material(Color(1.0, 0.5, 0.05), 0.3, 0.0, 0.8)
	var plate := Geo.material(Color(0.9, 0.9, 0.88), 0.5)
	var slat := Geo.material(Color(0.2, 0.205, 0.215), 0.35, 0.5)
	var front := z - 4.35
	geo.box(dark, Vector3(0.9, 0.26, 4.6), Vector3(x, 0.78, z - 1.8), Vector3.ZERO, 0.03)
	geo.cylinder(dark, 0.55, 0.12, Vector3(x, 1.0, z - 0.75))
	# Fahrerhaus: Unterteil, Kabine mit geneigter Scheibe, Hochdach
	geo.hull(cab, [Vector2(0.02, 0.92), Vector2(0.0, 1.98), Vector2(0.24, 3.08), Vector2(0.75, 3.78), Vector2(2.2, 3.9),
			Vector2(2.2, 0.92)], 2.46, Vector3(x, 0, front), 0.16, 0.22)
	geo.box(glass, Vector3(2.06, 0.98, 0.08), Vector3(x, 2.53, front + 0.1), Vector3(12.3, 0, 0), 0.035)
	geo.box(dark, Vector3(2.26, 0.06, 0.24), Vector3(x, 3.06, front + 0.12), Vector3(14, 0, 0), 0.025)
	_cab_back(geo, fine, x, front, dark, chrome)
	# Dunkle Schürze unten, Trittkante und Nebelscheinwerfer
	geo.box(dark, Vector3(2.3, 0.14, 0.5), Vector3(x, 0.36, front + 0.2), Vector3.ZERO, 0.05)
	for i: float in [-0.5, 0.42]:
		geo.rod(dark, 0.012, Vector3(x + i, 2.06, front - 0.03), Vector3(x + i + 0.55, 2.3, front + 0.02))
	for i in 5:
		geo.box(amber, Vector3(0.12, 0.05, 0.05), Vector3(x + (i - 2) * 0.42, 3.69, front + 0.67), Vector3.ZERO, 0.015)
	# Kühlergrill, Emblem, Stoßfänger, Kennzeichen
	# Der Grill sitzt in einem Chromrahmen, zwei Streben in Wagenfarbe teilen ihn, dahinter Lamellen.
	geo.box(chrome, Vector3(GRILLE.x + 0.06, GRILLE.y + 0.06, 0.05), Vector3(x, GRILLE_Y, front), Vector3.ZERO, 0.02)
	geo.box(dark, Vector3(GRILLE.x, GRILLE.y, 0.06), Vector3(x, GRILLE_Y, front - 0.005), Vector3.ZERO, 0.02)
	for i in GRILLE_SLATS:
		var y := GRILLE_Y + GRILLE.y * ((i + 0.5) / GRILLE_SLATS - 0.5)
		if i % 3 == 2:
			geo.box(cab, Vector3(GRILLE.x - 0.02, 0.075, 0.07), Vector3(x, y, front - 0.035), Vector3(-14, 0, 0), 0.02)
		else:
			geo.box(slat, Vector3(GRILLE.x - 0.08, 0.045, 0.012), Vector3(x, y, front - 0.045), Vector3(32, 0, 0))
	# Schlichtes Typenschild mit „NH“, aus Leisten gelegt. Von vorn gesehen ist links +x.
	geo.box(chrome, Vector3(0.36, 0.19, 0.03), Vector3(x, EMBLEM_Y, front - 0.03), Vector3.ZERO, 0.008)
	geo.box(dark, Vector3(0.335, 0.165, 0.03), Vector3(x, EMBLEM_Y, front - 0.034), Vector3.ZERO, 0.006)
	for bar: Array in [[0.125, 0.1, 0.0], [0.035, 0.1, 0.0], [0.08, 0.122, -42.0], [-0.035, 0.1, 0.0], [-0.125, 0.1, 0.0], [-0.08, 0.085, 90.0]]:
		geo.box(chrome, Vector3(0.02, bar[1], 0.012), Vector3(x + bar[0], EMBLEM_Y, front - 0.052), Vector3(0, 0, bar[2]))
	geo.hull(cab, [Vector2(-0.02, 0.36), Vector2(-0.12, 0.6), Vector2(-0.1, 1.0), Vector2(0.06, 1.14), Vector2(0.72, 1.14),
			Vector2(0.72, 0.36)], 2.5, Vector3(x, 0, front), 0.06, 0.16)
	geo.box(dark, Vector3(1.5, 0.2, 0.06), Vector3(x, 0.66, front - 0.1), Vector3.ZERO, 0.02)
	geo.box(plate, Vector3(0.52, 0.11, 0.02), Vector3(x, 0.86, front - 0.125))
	for side: float in [-1.0, 1.0]:
		# Scheinwerfer: schräges Gehäuse, zwei Linsen in dunklen Töpfen, Tagfahrlicht als Winkel, Braue
		geo.box(dark, Vector3(0.52, 0.27, 0.1), Vector3(x + side * 0.94, 0.94, front - 0.07), Vector3(0, 0, side * 4), 0.045)
		for lamp: float in [0.8, 0.95]:
			geo.ring(chrome, 0.06, 0.009, Vector3(x + side * lamp, 0.955, front - 0.122), Vector3(90, 0, 0))
			geo.cylinder(light, 0.043, 0.02, Vector3(x + side * lamp, 0.955, front - 0.116), Vector3(90, 0, 0), -1.0, 20)
		geo.box(light, Vector3(0.4, 0.02, 0.02), Vector3(x + side * 0.92, 0.848, front - 0.122), Vector3(0, 0, side * 4))
		geo.box(light, Vector3(0.02, 0.17, 0.02), Vector3(x + side * 0.715, 0.93, front - 0.122))
		geo.box(cab, Vector3(0.5, 0.035, 0.08), Vector3(x + side * 0.94, 1.085, front - 0.075), Vector3(0, 0, side * 4), 0.02)
		geo.box(amber, Vector3(0.09, 0.13, 0.03), Vector3(x + side * 1.07, 0.94, front - 0.125), Vector3.ZERO, 0.012)
		# Türfuge, Seitenfenster, Griff, Stufen
		geo.hull(glass, [Vector2(0.36, 2.08), Vector2(0.55, 2.96), Vector2(1.32, 2.96), Vector2(1.32, 2.08)], 0.05,
				Vector3(x + side * 1.215, 0, front), 0.07, 0.015)
		# Windleitblech zum Auflieger, dunkler Radlauf
		geo.hull(cab, FAIRING, 0.07, Vector3(x + side * 1.194, 0, front), 0.12, 0.02)
		geo.box(dark, Vector3(0.05, 2.2, 0.05), Vector3(x + side * 1.194, 2.18, front + 2.8), Vector3.ZERO, 0.015)
		geo.cylinder(dark, 0.62, 0.3, Vector3(x + side * 1.095, 0.52, front + 1.3), Vector3(0, 0, 90), -1.0, 32)
		for i in 13:
			var turn := PI * i / 12
			geo.box(dark, Vector3(0.12, 0.05, 0.19), Vector3(x + side * 1.22, 0.52 + sin(turn) * 0.63, front + 1.3 - cos(turn) * 0.63),
					Vector3(rad_to_deg(turn) + 90, 0, 0), 0.012)
		# Luftleitkante an der Kabinenecke, Nebelscheinwerfer
		geo.box(dark, Vector3(0.07, 0.85, 0.16), Vector3(x + side * 1.2, 1.55, front + 0.1), Vector3.ZERO, 0.03)
		geo.cylinder(light, 0.055, 0.03, Vector3(x + side * 0.94, 0.66, front - 0.115), Vector3(90, 0, 0), -1.0, 16)
		for edge: float in [0.3, 1.42]:
			geo.box(dark, Vector3(0.012, 1.95, 0.014), Vector3(x + side * 1.232, 1.95, front + edge))
		geo.box(dark, Vector3(0.04, 0.05, 0.2), Vector3(x + side * 1.24, 1.82, front + 1.25), Vector3.ZERO, 0.015)
		for i in 2:
			geo.box(dark, Vector3(0.2, 0.05, 0.5), Vector3(x + side * 1.16, 0.55 + i * 0.32, front + 0.3), Vector3.ZERO, 0.015)
		# Spiegel am Arm
		geo.rod(dark, 0.02, Vector3(x + side * 1.2, 2.95, front + 0.3), Vector3(x + side * 1.48, 2.9, front + 0.12))
		geo.box(dark, Vector3(0.24, 0.62, 0.12), Vector3(x + side * 1.5, 2.55, front + 0.12), Vector3.ZERO, 0.04)
		# Radkästen, Räder, Tank, Schmutzfänger
		geo.box(dark, Vector3(0.5, 0.06, 1.25), Vector3(x + side * 0.98, 1.12, z - 0.75), Vector3.ZERO, 0.025)
		geo.box(dark, Vector3(0.48, 0.55, 0.03), Vector3(x + side * 0.98, 0.7, z - 0.1))
		geo.cylinder(chrome, 0.31, 1.05, Vector3(x + side * 0.88, 0.68, z - 2.1), Vector3(90, 0, 0), -1.0, 24)
		for i in 2:
			geo.cylinder(dark, 0.318, 0.05, Vector3(x + side * 0.88, 0.68, z - 2.4 + i * 0.6), Vector3(90, 0, 0), -1.0, 24)
		var steered := Geo.new()
		wheel(steered, steered, Vector3.ZERO, 0.5, 0.32, side, tire, chrome, dark, false)
		_steered.append(_add_axle(_tractor_unit, steered, Vector3(x + side * 1.1, 0.5, front + 1.3 + HITCH)))
		var driven := Geo.new()
		wheel(driven, driven, Vector3.ZERO, 0.5, 0.5, side, tire, chrome, dark, true)
		_add_axle(_tractor_unit, driven, Vector3(x + side * 0.98, 0.5, z - 0.75 + HITCH))
