class_name SoundMix
extends Node
## Mischt, was Noises spielt: Entferntes wird schnell leiser und dumpfer, hinter Regal und Wand noch mehr,
## und Wichtiges drängt Umgebung und Fahrgeräusche kurz zurück. Dazu die Ausgabe auf 5.1 und 7.1.

## Je Gruppe: Bis near (Meter) klingt alles wie aus der Nähe, danach kommen zum natürlichen Abfall drop dB je
## Verdopplung der Entfernung dazu. walls: Regale und Wände dämpfen. bus: worauf es liegt.
const GROUPS := {
	&"leise": {"near": 3.0, "drop": 5.0, "walls": true, "bus": &"Welt"},
	&"arbeit": {"near": 4.0, "drop": 3.5, "walls": true, "bus": &"Welt"},
	&"laut": {"near": 6.0, "drop": 2.0, "walls": true, "bus": &"Welt"},
	&"weithin": {"near": 6.0, "drop": 0.8, "walls": true, "bus": &"Welt"},
	&"fahren": {"near": 4.5, "drop": 5.0, "walls": true, "bus": &"Betrieb"},
	&"umgebung": {"near": 10.0, "drop": 3.0, "walls": false, "bus": &"Umgebung"},
	&"ferne": {"near": 40.0, "drop": 2.0, "walls": false, "bus": &"Umgebung"},
}
## Was hier fehlt, gehört zu "arbeit".
const MEMBERS := {
	&"leise": [&"tiller_grab", &"tiller_up", &"jump", &"light_switch", &"cubicle_bolt", &"water_cooler", &"hand_grip", &"thumb_spring", &"thumb_click", &"fork_button",
			&"bt_pedal", &"staff_grab", &"staff_put", &"step_load", &"crank", &"duck", &"tap", &"tap_turn", &"flush", &"soap", &"paper_towel", &"wc_fan", &"hanger", &"step_tile", &"step_concrete", &"matze_grumble",
			&"matze_throat", &"matze_sigh", &"matze_keys", &"matze_tap", &"handle_wood", &"handle_steel", &"handle_glass", &"swing_wood", &"swing_steel", &"swing_glass", &"door_closer", &"step", &"step_out", &"step_wet", &"step_spill", &"drip", &"clothes", &"keys", &"coffee", &"office", &"belt",
			&"agree", &"meeting", &"typing", &"chair", &"jack_stop"],
	&"weithin": [&"collapse"],
	&"laut": [&"bt_honk", &"pallet_down_full", &"pallet_ram", &"pallet_down", &"pallet_rack", &"impact", &"honk", &"hiss", &"shutter", &"bottle_break", &"bin_glass", &"beep", &"lights_on", &"shift_bell"],
	&"fahren": [&"hj_motor", &"hj_roll", &"hj_pump", &"tj_pump", &"tj_sink", &"dock_plate", &"dock_plate_big", &"bt_motor", &"bt_roll", &"bt_pump", &"bt_empty", &"bt_heavy", &"bt_joint", &"bt_fork", &"bt_thud", &"bt_brake",
			&"motor", &"roll", &"roll_out", &"roll_wet", &"fork", &"sink", &"freewheel", &"whirr", &"rattle", &"rattle_hit", &"joint", &"diesel",
			&"wheel_spill", &"scrub_motor", &"scrub_brush", &"scrub_vac", &"scrub_vac_wet", &"jack_drive"],
	&"umgebung": [&"far", &"far_beep", &"bird", &"gull", &"canteen", &"hall", &"rain", &"rain_roof", &"wind", &"crickets", &"bustle",
			&"car_inside", &"rain_car", &"wipers", &"blinker"],
	&"ferne": [&"road", &"train", &"jet", &"horn"],
}

## Hinter einer Wand so viel leiser und dumpfer, hinter einem Regal die Hälfte davon.
const WALL_DB := -8.0
const RACK_SHARE := 0.45
## Ab dieser Frequenz nimmt die Entfernung Höhen weg: nah, weit, hinter der Wand.
const CUT_NEAR := 5000.0
const CUT_FAR := 2600.0
const CUT_WALL := 900.0
## Näher dran steht nichts dazwischen, das zählt.
const WALLS_FROM := 5.0
## So viele Dauergeräusche fragen je Physikschritt nach Wänden, reihum.
const RAYS := 2

## So viele dB gibt ein Bus höchstens nach, wenn Wichtiges klingt.
const DUCK := {&"Umgebung": -8.0, &"Betrieb": -4.0}
## Wichtiges und wie stark es andere zurückdrängt, ganz nah.
const VITAL := {&"collapse": 1.0, &"impact": 0.8, &"bottle_break": 0.8, &"wobble": 0.7, &"honk": 0.7, &"bt_honk": 0.7, &"pallet_down": 0.4, &"pallet_down_full": 0.4, &"pallet_ram": 0.5}
const DUCK_HOLD := 0.35
const DUCK_IN := 14.0
const DUCK_OUT := 0.9

## Mehr als zwei Lautsprecher? Dann werden Orte enger gebündelt; bei zweien bleibt alles wie gehabt.
const TIGHT := 3.0

static var surround := false
static var _groups := {}
static var _wish := 0.0
static var _hold := 0.0
static var _loops: Array[Loop] = []

var _turn := 0
var _duck := 0.0
var _look := 0.0


## Dauergeräusch mit seinen Anteilen an der Lautstärke, alle in dB.
class Loop extends AudioStreamPlayer3D:
	var group: StringName
	var base := 0.0
	var level := -80.0
	var far := 0.0
	## 0 = freie Sicht, 1 = hinter der Wand; wall läuft dem gemessenen seen weich nach.
	var wall := 0.0
	var seen := 0.0

	func _enter_tree() -> void:
		SoundMix._loops.append(self)

	func _exit_tree() -> void:
		SoundMix._loops.erase(self)

	func apply() -> void:
		volume_db = base + level + far + WALL_DB * wall


func _init() -> void:
	name = "SoundMix"


static func group_of(id: StringName) -> StringName:
	if _groups.is_empty():
		for group: StringName in MEMBERS:
			for member: StringName in MEMBERS[group]:
				_groups[member] = group
	return _groups.get(id, &"arbeit")


## Zusätzliche Dämpfung in dB zu dem, was die Engine schon abzieht.
static func far_db(group: StringName, distance: float) -> float:
	var curve: Dictionary = GROUPS[group]
	return -curve.drop * maxf(log(distance / curve.near) / log(2.0), 0.0) if distance > 0.0 else 0.0


static func cutoff(distance: float, wall: float) -> float:
	return lerpf(lerpf(CUT_NEAR, CUT_FAR, smoothstep(6.0, 30.0, distance)), CUT_WALL, wall)


## Was zwischen Ohr und Geräusch steht: 0 nichts, RACK_SHARE ein Regal, 1 eine Wand.
static func wall_between(camera: Camera3D, at: Vector3) -> float:
	var ear := camera.global_position
	var distance := ear.distance_to(at)
	if distance < WALLS_FROM or ear.y > Hall.HEIGHT:
		return 0.0
	var query := PhysicsRayQueryParameters3D.create(ear, at, Layers.WORLD)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	# Das Letzte vor dem Ziel ist meist der Gegenstand selbst.
	if hit.is_empty() or hit.position.distance_to(at) < 1.3:
		return 0.0
	return 1.0 if Noises.room_at(ear) != Noises.room_at(at) else RACK_SHARE


## Drängt Umgebung und Fahrgeräusche kurz zurück, 0 bis 1.
static func duck(strength: float) -> void:
	if strength > 0.02 and (strength >= _wish or _hold <= 0.0):
		_wish = strength
		_hold = DUCK_HOLD


func _ready() -> void:
	_wish = 0.0
	_hold = 0.0
	for bus: StringName in DUCK:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), 0.0)
	_set_speakers()


func _physics_process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _loops.is_empty():
		return
	var ear := camera.global_position
	for i in mini(RAYS, _loops.size()):
		_turn = (_turn + 1) % _loops.size()
		var loop := _loops[_turn]
		if loop.playing and GROUPS[loop.group].walls:
			loop.seen = wall_between(camera, loop.global_position) if ear.distance_to(loop.global_position) < loop.max_distance else 0.0
	for loop in _loops:
		if not loop.playing:
			continue
		var distance := ear.distance_to(loop.global_position)
		loop.wall = move_toward(loop.wall, loop.seen, delta * 3.0)
		loop.far = far_db(loop.group, distance)
		loop.attenuation_filter_cutoff_hz = cutoff(distance, loop.wall)
		loop.apply()


func _process(delta: float) -> void:
	_hold -= delta
	var wish := _wish if _hold > 0.0 else 0.0
	if wish != _duck:
		_duck = lerpf(_duck, wish, 1.0 - exp(-DUCK_IN * delta)) if wish > _duck else move_toward(_duck, wish, delta * DUCK_OUT)
		for bus: StringName in DUCK:
			AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), DUCK[bus] * _duck)
	_look -= delta
	if _look <= 0.0:
		_look = 1.0
		if surround != _has_surround():
			_set_speakers()


static func _has_surround() -> bool:
	return AudioServer.get_speaker_mode() != AudioServer.SPEAKER_MODE_STEREO


## Folgt den Lautsprechern, die in Windows eingestellt sind, auch wenn sie mitten im Spiel wechseln.
func _set_speakers() -> void:
	surround = _has_surround()
	for loop in _loops:
		loop.panning_strength = panning()
	# Godot gibt jedes Geräusch voll und ungefiltert auch auf den Basskanal, den Verstärker um 10 dB anheben.
	# Deshalb geht der Bass im Ganzen zurück; der Subwoofer bringt ihn wieder.
	AudioServer.set_bus_effect_enabled(0, 0, surround)


static func panning() -> float:
	return TIGHT if surround else 1.0
