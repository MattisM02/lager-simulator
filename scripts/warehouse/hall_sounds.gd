class_name HallSounds
extends Node3D
## Klang der Halle: Grundton und entferntes Arbeiten; dazu Regen, Wind und Tiere auf dem Hof.

## Sekunden zwischen zwei Geräuschen aus der Tiefe der Halle.
const PAUSE := Vector2(12.0, 38.0)
const FAR := Vector2(14.0, 34.0)
## Tageszeiten: air = Lüftung, bustle = Betrieb bei voller Belegschaft, calm = so viel seltener ein Geräusch aus der Tiefe.
const DAYTIMES := {
	&"morgen": {"air": 0.55, "bustle": 0.0, "calm": 3.0},
	&"betrieb": {"air": 1.0, "bustle": 1.0, "calm": 1.0},
	&"pause": {"air": 0.9, "bustle": 0.25, "calm": 2.5},
	&"feierabend": {"air": 0.6, "bustle": 0.1, "calm": 3.0},
}
## Sekunden, bis eine andere Tageszeit oder neues Personal ganz zu hören ist.
const TURN := 6.0
## So viel der Halle hört man noch im Flur und in den Räumen am Eingang.
const BEHIND_WALL := 0.3
## Jedes wievielte davon ein Rückfahrwarner ist.
const BEEPS := 0.22
## Sekunden zwischen zwei Tierstimmen am Tag, je Standort; wo nichts steht, gilt der ruhige Abend.
const CALLS := {"Hafen": Vector2(5.0, 18.0), "Autobahnkreuz": Vector2(15.0, 40.0)}
const EVENING_CALLS := Vector2(7.0, 26.0)

var _game: Game
## Setzt der Ablauf des Arbeitstags.
var daytime := &"betrieb"

## Offene Durchgänge vom Gebäude in die Halle, je die Mitte der Öffnung in der Welt. Trägt das Gebäude ein.
static var passages: Array[Vector3] = []

## Deckenlüfter im WC und in den Umkleiden. Es läuft nur der nächste, und nur, wenn man in seiner Nähe ist.
static var fans: Array[Vector3] = []
const FAN_NEAR := 6.0

var _passage: SoundMix.Loop
var _fan: SoundMix.Loop
var _air := _flat(&"hall")
var _bustle := _flat(&"bustle")
var _rain := _flat(&"rain")
var _rain_roof := _flat(&"rain_roof")
var _wind := _flat(&"wind")
var _crickets := _flat(&"crickets")
var _wait := 6.0
var _call_wait := 3.0
## Laufen weich dem nach, was Tageszeit und Belegschaft vorgeben.
var _fans := 1.0
var _busy := 0.0
## Wie weit man draußen ist, 0 bis 1; blendet auch beim Sprung der Kamera weich über.
var _outside := -1.0
## Bei 5.1 und 7.1 je Fläche eine zweite Stimme von hinten, an anderer Stelle der Aufnahme: So umgibt sie einen.
var _behind := {}


func _init(game: Game) -> void:
	_game = game
	name = "HallSounds"


func _ready() -> void:
	Noises.warm_up()
	for player: AudioStreamPlayer in [_air, _bustle, _rain, _rain_roof, _wind, _crickets]:
		add_child(player)
	add_child(SoundMix.new())


## Vom Flur aus dringt die Halle durch den nächsten offenen Durchgang. Der Ort bleibt stehen, also hört man, wo es hineingeht.
func _hear_passage(eye: Vector3, beyond: bool) -> void:
	if passages.is_empty():
		return
	if _passage == null:
		_passage = Noises.loop(self, &"passage")
		# Eine Öffnung ist kein Punkt: Bis 8 m gleich laut und nie lauter als die Halle selbst.
		_passage.unit_size = 8.0
		_passage.max_db = -17.0
	_passage.global_position = _nearest(passages, eye)
	Noises.set_level(_passage, (0.55 * _fans + 0.45 * _busy) if beyond else 0.0)


func _hear_fan(eye: Vector3, beyond: bool) -> void:
	if fans.is_empty():
		return
	if _fan == null:
		_fan = Noises.loop(self, &"wc_fan")
	_fan.global_position = _nearest(fans, eye)
	Noises.set_level(_fan, 1.0 if beyond and _fan.global_position.distance_to(eye) < FAN_NEAR else 0.0)


static func _nearest(places: Array[Vector3], eye: Vector3) -> Vector3:
	var best := places[0]
	for at in places:
		if at.distance_squared_to(eye) < best.distance_squared_to(eye):
			best = at
	return best


func _process(delta: float) -> void:
	var hall := _game.hall.room_rect()
	if _game.get_viewport().disable_3d:
		# Unter dem Vorhang beim Start ist noch nichts zu hören.
		for player: AudioStreamPlayer in [_air, _bustle, _rain, _rain_roof, _wind, _crickets]:
			player.stop()
		return
	Noises.rooms.assign([hall, _game.wing_rect()] + Entrance.AREAS)
	var eye := _game.player.rig.camera.global_position
	var near := hall.grow(-1.0)
	var beside := Vector2(clampf(eye.x, near.position.x, near.end.x), clampf(eye.z, near.position.y, near.end.y))
	# Am Tor geht es fließend von drinnen nach draußen über, und hoch oben in der Planung wird es still.
	var there := smoothstep(0.0, 3.0, beside.distance_to(Vector2(eye.x, eye.z)))
	# In Flur, Kantine und Büro ist man drinnen, die Halle hört man dort nur durch die Wand.
	var beyond := Entrance.covers(eye)
	if beyond:
		there = 0.0
	_outside = move_toward(_outside, there, delta * 1.6) if _outside >= 0.0 else there
	var outside := _outside
	for player: AudioStreamPlayer3D in _behind.values():
		player.global_position = eye + _game.player.rig.camera.global_basis.x.cross(Vector3.UP)
	var above := lerpf(1.0, 0.35, smoothstep(8.0, 40.0, eye.y))
	var wall := BEHIND_WALL if beyond else 1.0
	var rain := _game.weather.rain
	var time: Dictionary = DAYTIMES[daytime]
	var staffed := staffing()
	_fans = move_toward(_fans, time.air, delta / TURN)
	_busy = move_toward(_busy, time.bustle * staffed, delta / TURN)
	_set_level(_air, &"hall", (1.0 - outside) * above * wall * _fans)
	_hear_passage(eye, beyond)
	_hear_fan(eye, beyond)
	_set_level(_bustle, &"bustle", (1.0 - outside) * above * wall * _busy)
	_set_level(_rain, &"rain", rain * lerpf(0.12, 1.0, outside) * above)
	_set_level(_rain_roof, &"rain_roof", rain * (1.0 - outside) * above)
	Noises.wet = _game.weather.wet
	# Durchs offene Tor kommt noch ein Rest herein.
	var open := lerpf(0.1, 1.0, outside)
	_set_level(_wind, &"wind", open * lerpf(0.8, 1.3, rain) * lerpf(1.0, 0.6, smoothstep(8.0, 40.0, eye.y)))
	_set_level(_crickets, &"crickets", open * above * (1.0 - rain) if Site.value("night") else 0.0)
	_call_wait -= delta
	if _call_wait <= 0.0:
		var pause: Vector2 = CALLS.get(Site.value("name"), EVENING_CALLS)
		_call_wait = randf_range(pause.x, pause.y)
		if outside > 0.5 and rain < 0.3 and eye.y < 30.0 and not Site.value("night"):
			_call(eye)
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(PAUSE.x, PAUSE.y) * time.calm * lerpf(1.6, 0.8, staffed)
		if outside < 0.5 and eye.y < Hall.HEIGHT:
			_sound_far(eye, hall)


## Wie voll die Halle besetzt ist, 0 bis 1. Die ersten Leute machen den größten Unterschied.
func staffing() -> float:
	return sqrt(minf(float(_game.crew.members().size()) / Crew.NAMES.size(), 1.0)) if _game.crew else 0.0


## Irgendwo hinten arbeitet jemand. Der Ort liegt in der Halle, damit der Raum mitklingt.
func _sound_far(eye: Vector3, hall: Rect2) -> void:
	var way := Vector2.from_angle(randf() * TAU) * randf_range(FAR.x, FAR.y)
	var at := (Vector2(eye.x, eye.z) + way).clamp(hall.position + Vector2.ONE, hall.end - Vector2.ONE)
	if at.distance_to(Vector2(eye.x, eye.z)) > FAR.x * 0.7:
		Noises.play(self, &"far_beep" if randf() < BEEPS else &"far", Vector3(at.x, 1.5, at.y))


## Am Hafen meist Möwen, sonst Singvögel; immer von der Halle weg und über Kopfhöhe.
func _call(eye: Vector3) -> void:
	var gull: bool = Site.value("name") == "Hafen" and randf() < 0.7
	var way := Vector2.from_angle(randf_range(-PI, 0.0)) * (randf_range(18.0, 45.0) if gull else randf_range(9.0, 26.0))
	Noises.play(self, &"gull" if gull else &"bird", Vector3(minf(eye.x + way.x, Hall.WEST - 2.0), 14.0 if gull else 5.0, eye.z + way.y))


## Von überall her, ohne Ort im Raum.
static func _flat(id: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = String(id).to_pascal_case()
	player.bus = &"Umgebung"
	player.stream = Noises.stream(id)
	return player


func _set_level(player: AudioStreamPlayer, id: StringName, level: float) -> void:
	var behind: AudioStreamPlayer3D = _behind.get(id)
	if SoundMix.surround and behind == null:
		behind = _from_behind(id)
	if behind:
		_sound(behind, id, level if SoundMix.surround else 0.0)
	_sound(player, id, level)


## player: AudioStreamPlayer oder AudioStreamPlayer3D
func _sound(player: Node, id: StringName, level: float) -> void:
	if level < 0.003:
		if player.playing:
			player.stop()
		return
	player.volume_db = Noises.LOOPS[id].volume + linear_to_db(level)
	if not player.playing:
		player.play(randf() * player.stream.get_length())


func _from_behind(id: StringName) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = Noises.stream(id)
	player.bus = &"Umgebung"
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.attenuation_filter_db = 0.0
	# Nicht gebündelt, damit auch die seitlichen Lautsprecher mitklingen.
	player.panning_strength = 1.0
	player.area_mask = 0
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(player)
	_behind[id] = player
	return player
