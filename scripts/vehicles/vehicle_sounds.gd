class_name VehicleSounds
extends Node3D
## Was man von einem Fahrzeug hört: Motor, Rollen, Bodenfugen, Bremse, Hydraulik, Ladung, Warner und Hupe.
## Alles folgt Tempo, Last und Untergrund.

## Die Bodenplatten der Halle sind 6 m groß, wie im Shader des Bodens.
const PLATE := 6.0
## So weit dreht sich das Personal nach der Hupe um.
const HORN_REACH := 12.0
var _honked := -1000
## Der BT ist doppelt so schwer wie die Ameise und klingt überall tiefer. Wie laut, steht in Noises unter bt_*.
const SMALL := {"motor": &"motor", "roll": &"roll", "pump": &"fork", "joint": &"joint", "brake": &"brake", "empty": &"clank",
		"load": &"rattle_hit", "honk": &"honk"}
const BIG := {"motor": &"bt_motor", "roll": &"bt_roll", "pump": &"bt_pump", "joint": &"bt_joint", "brake": &"bt_brake", "empty": &"bt_fork",
		"load": &"bt_thud", "honk": &"bt_honk"}
## Startgerät, bei dem man nebenher geht: läuft stundenlang mit, deshalb dunkel und leise.
const HAND := {"motor": &"hj_motor", "roll": &"hj_roll", "pump": &"hj_pump", "joint": &"joint", "brake": &"brake", "empty": &"clank",
		"load": &"rattle_hit", "honk": &"honk"}
## Zwischen Ameise und BT, die Schere hebt zwei Paletten.
const TWIN := {"motor": &"motor", "roll": &"roll", "pump": &"tj_pump", "joint": &"joint", "brake": &"brake", "empty": &"clank",
		"load": &"rattle_hit", "honk": &"honk"}
## Schrittlänge neben der Hand-Ameise in m
const STRIDE := 0.8
## Aufsteigen: Sekunden nach dem Losgehen, Geräusch
const BOARDING := [[0.0, &"bt_step"], [0.4, &"bt_step"], [0.85, &"bt_seat"], [1.5, &"bt_on"]]
const LEAVING := [[0.0, &"bt_off"], [0.35, &"bt_step"], [0.75, &"bt_step"]]

## Überladebrücken als Flächen in x und z: Jede Achse schlägt beim Auf- und beim Abfahren an. Trägt ein, wer sie baut.
static var bridges: Array[Rect2] = []

var motor: AudioStreamPlayer3D
## Die Ameise, wenn sie von allein kommt: leiser als mit Fahrer, aber unverwechselbar.
var alone: AudioStreamPlayer3D
var freewheel: AudioStreamPlayer3D
var squeal: AudioStreamPlayer3D
var pump: AudioStreamPlayer3D
var sink: AudioStreamPlayer3D
var rattle: AudioStreamPlayer3D
var beeper: AudioStreamPlayer3D
## Nur der BT: Die leere Gabel klappert, volle Paletten drücken.
var empty: AudioStreamPlayer3D
var heavy: AudioStreamPlayer3D
## Lenkkurbel des BT, folgt der Änderung von steer.
var crank: AudioStreamPlayer3D
## Knarren einer kippelnden Ladung. Wer das Kippeln rechnet, setzt sway je Bild auf 0..1.
var creak: AudioStreamPlayer3D
var sway := 0.0

var _vehicle: Vehicle
var _big := false
var _kit := SMALL
var _hand := false
var _twin := false
var _walked := 0.0
var _had_driver := false
## Abgesprungen, das Gerät rollt noch: 1 = der Motor zieht, 0 = es rollt ohne Strom aus.
var _loose := false
var _power := 1.0
var _last_steer := 0.0
var _cranking := 0.0
## Lüfter und Steuerung des BT, solange jemand darauf sitzt.
var _awake := 0.0
var _roll: AudioStreamPlayer3D
var _roll_out: AudioStreamPlayer3D
var _roll_wet: AudioStreamPlayer3D
var _squeal_level := 0.0
var _effort := 0.0
## 0 = Hallenboden, 1 = Asphalt
var _rough := 0.0
var _lifting := 0.0
var _sinking := 0.0
var _last_speed := 0.0
var _last_fork := 0.0
var _rolled_fast := false
var _was_busy := true
## Je Achse der Weg seit dem letzten Platschen, INF = zuletzt trocken.
var _splashed: Array[float] = [INF, INF]
## Je Achse die Bodenplatte, auf der sie zuletzt stand.
var _plates: Array[Vector2i] = []
## Je Achse, ob sie auf einer Überladebrücke steht.
var _on_bridge: Array[bool] = [false, false]


func _init(vehicle: Vehicle) -> void:
	_vehicle = vehicle
	# Am Namen, damit die Klänge auch ohne diese Geräte laufen.
	var kind := (vehicle.get_script() as Script).get_global_name()
	_hand = kind == &"HandJack"
	_twin = kind == &"TwinJack"
	_big = vehicle is LongJack and not _twin
	_kit = HAND if _hand else TWIN if _twin else BIG if _big else SMALL


func _ready() -> void:
	squeal = Noises.loop(self, &"squeal")
	_roll = Noises.loop(self, _kit.roll)
	_roll_out = Noises.loop(self, &"roll_out")
	_roll_wet = Noises.loop(self, &"roll_wet")
	if _vehicle.has_motor:
		motor = Noises.loop(self, &"scrub_motor" if _vehicle is Scrubber else _kit.motor)
		if _vehicle is PalletJack:
			alone = Noises.loop(self, &"jack_drive")
	else:
		freewheel = Noises.loop(self, &"freewheel")
	if _vehicle.has_fork:
		pump = Noises.loop(self, _kit.pump)
		sink = Noises.loop(self, &"tj_sink" if _twin else &"sink")
		rattle = Noises.loop(self, &"rattle")
		creak = Noises.loop(self, &"load_sway")
	if _big:
		empty = Noises.loop(self, &"bt_empty")
		heavy = Noises.loop(self, &"bt_heavy")
		crank = Noises.loop(self, &"crank")
	# Nur der Stapler warnt beim Zurücksetzen, heller und leiser als ein Lkw.
	if _vehicle.fork_max > 1.0:
		beeper = Noises.loop(self, &"beep", 35.0)
		beeper.pitch_scale = 1.22


func _physics_process(delta: float) -> void:
	var speed := absf(_vehicle.speed)
	var gain := (speed - absf(_last_speed)) / delta / _vehicle.acceleration
	_last_speed = _vehicle.speed
	_effort = lerpf(_effort, clampf(gain, 0.0, 1.0), 1.0 - exp(-8.0 * delta))
	if (_vehicle.driver != null) != _had_driver:
		_had_driver = not _had_driver
		_loose = not _had_driver
		if _big:
			_climb(BOARDING if _had_driver else LEAVING)
		elif _hand:
			Noises.play(self, &"tiller_grab" if _had_driver else &"tiller_up", global_position + Vector3.UP)
	if _hand and _had_driver:
		_walk(speed * delta)
	if speed < 0.02 or _vehicle.pilot:
		_loose = false
	_power = move_toward(_power, 0.0 if _loose else 1.0, delta * 4.0)
	if _big:
		var turning := absf(_vehicle.steer - _last_steer) / delta / _vehicle.steer_speed if _had_driver else 0.0
		_last_steer = _vehicle.steer
		_cranking = lerpf(_cranking, minf(turning, 1.0), 1.0 - exp(-14.0 * delta))
		if _cranking < 0.01:
			_cranking = 0.0
	_cross_joints(speed)
	if bridges:
		_cross_bridges(speed)
	if speed > 0.2:
		_cross_puddles(speed, speed * delta)
	# Beim Anhalten fällt die Magnetbremse ein.
	if speed > 0.5:
		_rolled_fast = true
	elif speed < 0.02 and _rolled_fast:
		_rolled_fast = false
		if _vehicle.has_motor:
			Noises.play(self, _kit.brake, global_position, -8.0 if _hand else 0.0)
	if _vehicle.has_fork:
		_hear_fork(delta)


func _process(delta: float) -> void:
	# Abgestellt gibt es nichts nachzuführen.
	var busy := _vehicle.speed != 0.0 or _vehicle.slip > 0.0 or _squeal_level > 0.0 or _lifting > 0.0 or _sinking > 0.0 \
			or _awake != (1.0 if _had_driver else 0.0) or sway > 0.0 or _cranking > 0.0 or _power < 1.0
	if not busy and not _was_busy:
		return
	_was_busy = busy
	var pace := clampf(absf(_vehicle.speed) / _vehicle.max_forward, 0.0, 1.3)
	var weight := _weight()
	_awake = move_toward(_awake, 1.0 if _had_driver else 0.0, delta * 1.5)
	_rough = move_toward(_rough, 0.0 if Noises.indoors(global_position) else 1.0, delta * 4.0)
	# Schwer beladen rollt es tiefer und satter; Fahrradreifen hört man kaum.
	var loud := minf(pow(pace, 0.8), 1.0) * lerpf(0.7, 1.0, weight) * (1.0 if _vehicle.has_motor else 0.3)
	var pitch := lerpf(0.72, 1.08, pace) * lerpf(1.0, 0.9, weight) * (0.93 if _twin else 1.0)
	_roll.pitch_scale = pitch
	_roll_out.pitch_scale = pitch
	Noises.set_level(_roll, loud * sqrt(1.0 - _rough))
	Noises.set_level(_roll_out, loud * sqrt(_rough))
	Noises.set_level(_roll_wet, minf(pow(pace, 1.4), 1.0) * _rough * Noises.wet)
	if motor:
		# Der Ton folgt der Drehzahl, die Lautstärke vor allem der Kraft.
		motor.pitch_scale = _vehicle.hum_pitch * lerpf(0.35, 0.85, pace) * (lerpf(0.94, 0.86, weight) if _twin else 1.0)
		var hum := minf(pace * 4.0, 1.0) * clampf(0.3 + 0.25 * pace + (0.45 + 0.15 * weight) * _effort, 0.0, 1.0)
		if _big:
			hum = maxf(hum, 0.14 * _awake)
		Noises.set_level(motor, 0.0 if alone and _vehicle.pilot else hum * _power)
		if alone:
			alone.pitch_scale = lerpf(0.8, 1.1, pace)
			Noises.set_level(alone, minf(pace * 4.0, 1.0) * lerpf(0.6, 1.0, pace) if _vehicle.pilot else 0.0)
	else:
		# Der Freilauf klickt nur, wenn gerade niemand tritt.
		freewheel.pitch_scale = lerpf(0.35, 1.3, pace)
		Noises.set_level(freewheel, minf(pace * 3.0, 1.0) * (1.0 - _effort) if _effort < 0.05 else 0.0)
	# Setzt schnell ein und klingt weich aus; schmale Fahrradreifen quietschen höher und leiser.
	var wanted := _vehicle.slip * (1.0 if _vehicle.has_motor else 0.35)
	_squeal_level = move_toward(_squeal_level, wanted, delta * (10.0 if wanted > _squeal_level else 4.5))
	squeal.pitch_scale = (0.85 if _vehicle.has_motor else 1.35) + _vehicle.slip * 0.25
	if _big:
		squeal.pitch_scale *= 0.75
	Noises.set_level(squeal, _squeal_level)
	if pump:
		pump.pitch_scale = 0.95 + 0.1 * _lifting - 0.12 * weight
		Noises.set_level(pump, _lifting)
		sink.pitch_scale = (0.7 if _big else 0.9) + 0.2 * weight
		Noises.set_level(sink, _sinking)
		# Kisten klappern mit dem Tempo, auf Asphalt mehr. Eine volle Palette sitzt fester als eine halbe.
		var loose := sqrt(weight) * lerpf(1.0, 0.7, weight)
		rattle.pitch_scale = lerpf(0.85, 1.1, minf(pace, 1.0))
		creak.pitch_scale = lerpf(0.85, 1.1, minf(sway, 1.0))
		Noises.set_level(creak, minf(sway, 1.0) if _vehicle.load_pallet else 0.0)
		Noises.set_level(rattle, minf(pow(pace, 1.5), 1.0) * loose * lerpf(0.45, 1.0, _rough))
	if _big:
		var moving := minf(pow(pace, 1.3), 1.0)
		empty.pitch_scale = lerpf(0.88, 1.08, minf(pace, 1.0))
		Noises.set_level(empty, 0.0 if _vehicle.load_pallet else moving * lerpf(0.7, 1.0, _rough))
		heavy.pitch_scale = lerpf(0.85, 1.05, minf(pace, 1.0)) * lerpf(1.05, 0.92, weight)
		Noises.set_level(heavy, moving * sqrt(weight))
		crank.pitch_scale = lerpf(0.8, 1.12, _cranking)
		Noises.set_level(crank, sqrt(_cranking))
	if beeper:
		Noises.set_level(beeper, 0.4 if _vehicle.speed < -0.15 else 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _asks_for_horn(event) and _vehicle.has_motor and _vehicle.driver and _vehicle.driver.has_control():
		if _vehicle.driver.crew:
			for member in _vehicle.driver.crew.members():
				if member.global_position.distance_to(global_position) < HORN_REACH:
					member.hear_horn(global_position)
		_honked = Time.get_ticks_msec()
		Noises.play(self, _kit.honk, global_position + Vector3.UP, 0.0, 1.0 if _big else lerpf(1.0, _vehicle.hum_pitch, 0.4))


## Gerade eben gehupt? Danach greift der Daumen zur Taste.
func is_honking() -> bool:
	return Time.get_ticks_msec() - _honked < 60


## Auf dem Gamepad ist jede Taste belegt; Gabel hoch und runter zugleich ergibt sonst nichts, also hupt das.
static func _asks_for_horn(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		return (event.is_action_pressed("fork_up") or event.is_action_pressed("fork_down")) \
				and Input.is_action_pressed("fork_up") and Input.is_action_pressed("fork_down")
	return event.is_action_pressed("horn")


func _climb(steps: Array) -> void:
	for one: Array in steps:
		var tween := create_tween()
		tween.tween_interval(one[0])
		tween.tween_callback(func() -> void: Noises.play(self, one[1], global_position + Vector3.UP * 0.6))


## Wer die Hand-Ameise führt, geht nebenher.
func _walk(way: float) -> void:
	_walked += way
	if _walked > STRIDE:
		_walked = 0.0
		var at := _vehicle.driver.global_position
		Noises.play(self, Noises.step_at(at), at, -2.0)


## 0 = leer, 1 = volle Palette, beim BT drei volle, bei der langen Ameise zwei
func _weight() -> float:
	var crates := 0
	for pallet in _vehicle.loads():
		crates += pallet.crates.size()
	return minf(float(crates) / Pallet.MAX_CRATES / (LongJack.PLACES if _big else 2 if _twin else 1), 1.0)


## Heben ist Pumpe, Senken nur Öl, das zurückströmt. Am Anschlag schlägt der Mast an.
func _hear_fork(delta: float) -> void:
	var step := _vehicle.fork_height - _last_fork
	_last_fork = _vehicle.fork_height
	var moves := not is_zero_approx(step)
	var stopped := not moves and maxf(_lifting, _sinking) > 0.9
	_lifting = move_toward(_lifting, 1.0 if moves and step > 0.0 else 0.0, delta * 9.0)
	_sinking = move_toward(_sinking, 1.0 if moves and step < 0.0 else 0.0, delta * 9.0)
	if stopped and (is_zero_approx(_last_fork) or is_equal_approx(_last_fork, _vehicle.fork_max)):
		Noises.play(self, &"tj_stop" if _twin else &"clank", _vehicle.load_point(), -12.0 if _hand else -4.0)


## Jede Achse schlägt einzeln in die Fuge, unbeladen klappert die Gabel dazu.
## Reifen in einer Lache: platscht beim Hineinfahren und danach alle paar Umdrehungen, aber leiser.
func _cross_puddles(speed: float, way: float) -> void:
	for i in 2:
		var at := _vehicle.to_global(Vector3(0, 0, _vehicle.axle_z - _vehicle.wheelbase * i))
		if not Spills.is_wet(at):
			_splashed[i] = INF
			continue
		_splashed[i] += way
		if _splashed[i] > 0.9:
			Noises.play(self, &"wheel_spill", at, lerpf(-10.0, 0.0, minf(speed / 3.0, 1.0)) - (0.0 if _splashed[i] == INF else 5.0))
			_splashed[i] = 0.0


func _cross_bridges(speed: float) -> void:
	for i in 2:
		var at := _vehicle.to_global(Vector3(0, 0, _vehicle.axle_z - _vehicle.wheelbase * i))
		var on := bridges.any(func(area: Rect2) -> bool: return area.has_point(Vector2(at.x, at.z)))
		if on == _on_bridge[i]:
			continue
		_on_bridge[i] = on
		if speed > 0.2:
			var pace := minf(speed / 3.0, 1.0)
			Noises.play(self, &"dock_plate_big" if _big else &"dock_plate", at,
					lerpf(-12.0, 0.0, pace) + 3.0 * _weight() + (0.0 if _vehicle.has_motor else -10.0), lerpf(1.06, 0.94, _weight()))


func _cross_joints(speed: float) -> void:
	for i in 2:
		var at := _vehicle.to_global(Vector3(0, 0, _vehicle.axle_z - _vehicle.wheelbase * i))
		var plate := Vector2i(floori((at.x + PLATE / 2.0) / PLATE), floori(at.z / PLATE))
		if _plates.size() <= i:
			_plates.append(plate)
		if plate == _plates[i]:
			continue
		_plates[i] = plate
		if speed < 0.3 or not Noises.indoors(at):
			continue
		var pace := minf(speed / 4.0, 1.0)
		var soft := -7.0 if _hand else 0.0 if _vehicle.has_motor else -10.0
		Noises.play(self, _kit.joint, at, lerpf(-9.0, 0.0, pace) + 2.0 * _weight() + soft, lerpf(0.9, 1.08, pace))
		if i == 0 and _vehicle.has_fork and _vehicle.load_pallet == null:
			Noises.play(self, _kit.empty, _vehicle.load_point(), lerpf(-20.0, -8.0, pace) + soft, 1.0 if _big else 1.4)
		elif i == 0 and _weight() > 0.0:
			Noises.play(self, _kit.load, _vehicle.load_point(), lerpf(-14.0, 0.0, pace) + 4.0 * (_weight() - 1.0) + soft)
			# Zwei Paletten: Darunter setzt sich auch der Rahmen.
			if _twin and _vehicle.loads().size() > 1:
				Noises.play(self, &"bt_thud", _vehicle.load_point(), lerpf(-20.0, -8.0, pace), 1.12)
