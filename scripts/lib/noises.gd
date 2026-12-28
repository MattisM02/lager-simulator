class_name Noises
extends RefCounted
## Geräusche der Welt, aus Dateien in assets/sounds. Kurze gibt es in Varianten (crate_1.wav, crate_2.wav …),
## Schleifen als eine Datei (motor.ogg). Austauschen heißt: Datei ersetzen; eine Variante mehr: die nächste Nummer dazulegen.
## Alle Dateien sind gleich laut eingepegelt, das Verhältnis zueinander steht nur in den beiden Tabellen hier.
## Woher sie stammen: assets/sounds/HERKUNFT.md, gebaut mit tools/make_sounds.py.

const FOLDER := "res://assets/sounds/"
## volume: Lautstärke in dB. reach: so viele Meter weit zu hören. pitch und sway: zufällige Spanne
## je Abspielen, in Halbtönen und dB. Kein Griff klingt genau wie der vorige.
const SHOTS := {
	&"crate": {"volume": -4.0, "reach": 25.0, "pitch": 1.0, "sway": 1.5},
	&"crate_put": {"volume": -2.0, "reach": 28.0, "pitch": 0.9, "sway": 1.5},
	&"crate_wood": {"volume": -1.0, "reach": 28.0, "pitch": 0.9, "sway": 1.5},
	&"wood": {"volume": 0.0, "reach": 35.0, "pitch": 0.8, "sway": 1.0},
	&"pallet_up": {"volume": -4.0, "reach": 30.0, "pitch": 0.8, "sway": 1.0},
	&"pallet_down": {"volume": 2.0, "reach": 40.0, "pitch": 0.7, "sway": 1.0},
	&"pallet_rack": {"volume": 1.0, "reach": 40.0, "pitch": 0.6, "sway": 1.0},
	&"step": {"volume": -15.0, "reach": 14.0, "pitch": 1.0, "sway": 2.0},
	&"step_out": {"volume": -14.0, "reach": 14.0, "pitch": 1.0, "sway": 2.0},
	&"joint": {"volume": -9.0, "reach": 22.0, "pitch": 1.2, "sway": 2.0},
	&"brake": {"volume": -9.0, "reach": 18.0, "pitch": 0.5, "sway": 1.0},
	&"impact": {"volume": 4.0, "reach": 45.0, "pitch": 0.8, "sway": 1.0},
	&"clank": {"volume": -8.0, "reach": 25.0, "pitch": 0.8, "sway": 1.5},
	&"honk": {"volume": 3.0, "reach": 60.0, "pitch": 0.0, "sway": 0.0},
	&"hiss": {"volume": 5.0, "reach": 55.0, "pitch": 0.8, "sway": 1.0},
	&"shutter": {"volume": 3.0, "reach": 45.0, "pitch": 0.5, "sway": 1.0},
	&"far": {"volume": -1.0, "reach": 70.0, "pitch": 1.5, "sway": 3.0},
	&"far_beep": {"volume": -16.0, "reach": 70.0, "pitch": 0.6, "sway": 2.0},
	&"rattle_hit": {"volume": -4.0, "reach": 26.0, "pitch": 1.2, "sway": 2.0},
	&"step_wet": {"volume": -13.0, "reach": 14.0, "pitch": 1.0, "sway": 2.0},
	&"bird": {"volume": -10.0, "reach": 60.0, "pitch": 1.5, "sway": 4.0},
	&"gull": {"volume": -5.0, "reach": 90.0, "pitch": 1.0, "sway": 4.0},
	# Fürs Packen vorgesehen
	&"carton": {"volume": -3.0, "reach": 25.0, "pitch": 1.2, "sway": 1.5},
	&"glass": {"volume": -5.0, "reach": 28.0, "pitch": 0.8, "sway": 1.5},
	&"film": {"volume": -9.0, "reach": 18.0, "pitch": 1.0, "sway": 1.5},
	&"creak": {"volume": -5.0, "reach": 25.0, "pitch": 1.0, "sway": 1.5},
	&"collapse": {"volume": 5.0, "reach": 60.0, "pitch": 0.6, "sway": 0.5},
	# Fürs Ankommen und den Arbeitstag vorgesehen
	&"door_open": {"volume": -8.0, "reach": 20.0, "pitch": 0.4, "sway": 1.0},
	&"door_close": {"volume": -3.0, "reach": 30.0, "pitch": 0.4, "sway": 1.0},
	&"glass_door": {"volume": -5.0, "reach": 25.0, "pitch": 0.4, "sway": 1.0},
	&"locker_open": {"volume": -7.0, "reach": 22.0, "pitch": 0.5, "sway": 1.0},
	&"locker_close": {"volume": -4.0, "reach": 28.0, "pitch": 0.5, "sway": 1.0},
	&"clothes": {"volume": -12.0, "reach": 12.0, "pitch": 0.6, "sway": 1.0},
	&"punch_clock": {"volume": -6.0, "reach": 18.0, "pitch": 0.2, "sway": 0.5},
	&"coffee": {"volume": -12.0, "reach": 15.0, "pitch": 0.2, "sway": 0.5},
	&"car_door": {"volume": -2.0, "reach": 45.0, "pitch": 0.5, "sway": 1.0},
	&"car_start": {"volume": -9.0, "reach": 50.0, "pitch": 0.2, "sway": 0.5},
	&"keys": {"volume": -14.0, "reach": 10.0, "pitch": 0.8, "sway": 1.5},
	&"stair": {"volume": -9.0, "reach": 25.0, "pitch": 0.9, "sway": 2.0},
}
## Dauergeräusche. volume gilt bei voller Stärke, siehe set_level.
const LOOPS := {
	&"motor": {"volume": -19.0, "reach": 30.0},
	&"roll": {"volume": -17.0, "reach": 32.0},
	&"roll_out": {"volume": -15.0, "reach": 32.0},
	&"fork": {"volume": -15.0, "reach": 26.0},
	&"sink": {"volume": -19.0, "reach": 20.0},
	&"squeal": {"volume": -9.0, "reach": 30.0},
	&"freewheel": {"volume": -15.0, "reach": 20.0},
	&"whirr": {"volume": -17.0, "reach": 18.0},
	&"diesel": {"volume": -4.0, "reach": 70.0},
	&"beep": {"volume": -10.0, "reach": 50.0},
	&"road": {"volume": -1.0, "reach": 60.0},
	&"belt": {"volume": 3.0, "reach": 16.0},
	&"fan": {"volume": 0.0, "reach": 20.0},
	&"train": {"volume": -1.0, "reach": 380.0},
	&"jet": {"volume": -1.0, "reach": 380.0},
	&"horn": {"volume": 3.0, "reach": 380.0},
	&"rain": {"volume": -10.0},
	&"rain_roof": {"volume": -14.0},
	&"wind": {"volume": -20.0},
	&"crickets": {"volume": -26.0},
	&"canteen": {"volume": -14.0, "reach": 20.0},
	&"office": {"volume": -22.0, "reach": 20.0},
	&"rattle": {"volume": -9.0, "reach": 26.0},
	&"roll_wet": {"volume": -17.0, "reach": 34.0},
	&"hall": {"volume": -26.0},
}
## Klingt aus, statt von vorn zu beginnen.
const ONCE: Array[StringName] = [&"horn"]
## So viele kurze Geräusche klingen höchstens zugleich; das älteste macht Platz.
const VOICES := 20

## Grundflächen unter Dach, von HallSounds gemeldet. Drinnen hallt es und der Boden ist glatt.
static var rooms: Array[Rect2] = []
## Nässe unter freiem Himmel von 0 bis 1, von HallSounds gemeldet.
static var wet := 0.0
static var _streams := {}
static var _playing: Array[AudioStreamPlayer3D] = []


## Spielt ein Geräusch einmal an einem Ort. parent bestimmt nur, mit wem es verschwindet.
static func play(parent: Node, id: StringName, at: Vector3, volume := 0.0, pitch := 1.0) -> void:
	var sound: Dictionary = SHOTS[id]
	var camera := parent.get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_to(at) > sound.reach:
		return
	_playing = _playing.filter(is_instance_valid)
	if _playing.size() >= VOICES:
		_playing.pop_front().queue_free()
	var player := _player(id, sound.reach)
	player.unit_size = 4.0
	player.volume_db = sound.volume + volume
	player.pitch_scale = pitch
	player.bus = _bus(at)
	parent.add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()
	_playing.append(player)


## Dauergeräusch an einem Gegenstand, stumm bis set_level.
static func loop(parent: Node3D, id: StringName, reach: float = LOOPS[id].reach) -> AudioStreamPlayer3D:
	var player := _player(id, reach)
	player.unit_size = reach / 6.0
	player.volume_db = -80.0
	player.set_meta(&"volume", LOOPS[id].volume)
	parent.add_child(player)
	return player


## Stärke von 0 bis 1. Was stumm ist, läuft nicht mit.
static func set_level(player: AudioStreamPlayer3D, level: float) -> void:
	if level < 0.003:
		if player.playing:
			player.stop()
		return
	player.volume_db = player.get_meta(&"volume") + linear_to_db(level)
	var bus := _bus(player.global_position)
	if player.bus != bus:
		player.bus = bus
	if not player.playing:
		# Irgendwo in der Schleife, sonst laufen zwei gleiche im Gleichschritt.
		var stream := player.stream as AudioStreamOggVorbis
		player.play(randf() * stream.get_length() if stream.loop else 0.0)


static func indoors(at: Vector3) -> bool:
	for room in rooms:
		if room.has_point(Vector2(at.x, at.z)):
			return true
	return false


## Der passende Schritt für einen Ort: Halle, Hof oder nasser Hof.
static func step_at(at: Vector3) -> StringName:
	return &"step" if indoors(at) else &"step_wet" if wet > 0.35 else &"step_out"


## In der Halle kommt der Hall dazu, draußen klingt es trocken.
static func _bus(at: Vector3) -> StringName:
	return &"Halle" if indoors(at) else &"Welt"


## Lädt alles, damit beim ersten Abspielen nichts stockt.
static func warm_up() -> void:
	for id: StringName in SHOTS:
		stream(id)
	for id: StringName in LOOPS:
		stream(id)


static func stream(id: StringName) -> AudioStream:
	if not _streams.has(id):
		_streams[id] = _loop_stream(id) if LOOPS.has(id) else _shot_stream(id)
	return _streams[id]


static func _loop_stream(id: StringName) -> AudioStream:
	var result: AudioStreamOggVorbis = load(FOLDER + id + ".ogg")
	result.loop = id not in ONCE
	return result


## Alle Varianten in einem: Nie zweimal dieselbe nacheinander.
static func _shot_stream(id: StringName) -> AudioStream:
	var result := AudioStreamRandomizer.new()
	result.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	result.random_pitch_semitones = SHOTS[id].pitch
	result.random_volume_offset_db = SHOTS[id].sway
	while ResourceLoader.exists("%s%s_%d.wav" % [FOLDER, id, result.streams_count + 1]):
		result.add_stream(-1, load("%s%s_%d.wav" % [FOLDER, id, result.streams_count + 1]))
	return result


static func _player(id: StringName, reach: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream(id)
	player.max_distance = reach
	# Keine Schallräume im Spiel, also auch nicht danach suchen.
	player.area_mask = 0
	return player
