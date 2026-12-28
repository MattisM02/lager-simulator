class_name HallSounds
extends Node3D
## Klang der Halle: Grundton, entferntes Arbeiten und der Regen drinnen wie draußen.

## Sekunden zwischen zwei Geräuschen aus der Tiefe der Halle.
const PAUSE := Vector2(7.0, 24.0)
const FAR := Vector2(14.0, 34.0)
## Jedes wievielte davon ein Rückfahrwarner ist.
const BEEPS := 0.22

var _game: Game
var _air := _flat(&"hall")
var _rain := _flat(&"rain")
var _rain_roof := _flat(&"rain_roof")
var _wait := 6.0


func _init(game: Game) -> void:
	_game = game
	name = "HallSounds"


func _ready() -> void:
	Noises.warm_up()
	for player: AudioStreamPlayer in [_air, _rain, _rain_roof]:
		add_child(player)


func _process(delta: float) -> void:
	var hall := _game.hall.floor_rect()
	Noises.rooms = [hall, _game.wing_rect()]
	var eye := _game.player.rig.camera.global_position
	var near := hall.grow(-1.0)
	var beside := Vector2(clampf(eye.x, near.position.x, near.end.x), clampf(eye.z, near.position.y, near.end.y))
	# Am Tor geht es fließend von drinnen nach draußen über, und hoch oben in der Planung wird es still.
	var outside := smoothstep(0.0, 3.0, beside.distance_to(Vector2(eye.x, eye.z)))
	var above := lerpf(1.0, 0.35, smoothstep(8.0, 40.0, eye.y))
	var rain := _game.weather.rain
	_set_level(_air, &"hall", (1.0 - outside) * above)
	_set_level(_rain, &"rain", rain * lerpf(0.12, 1.0, outside) * above)
	_set_level(_rain_roof, &"rain_roof", rain * (1.0 - outside) * above)
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(PAUSE.x, PAUSE.y)
		if outside < 0.5 and eye.y < Hall.HEIGHT:
			_sound_far(eye, hall)


## Irgendwo hinten arbeitet jemand. Der Ort liegt in der Halle, damit der Raum mitklingt.
func _sound_far(eye: Vector3, hall: Rect2) -> void:
	var way := Vector2.from_angle(randf() * TAU) * randf_range(FAR.x, FAR.y)
	var at := (Vector2(eye.x, eye.z) + way).clamp(hall.position + Vector2.ONE, hall.end - Vector2.ONE)
	if at.distance_to(Vector2(eye.x, eye.z)) > FAR.x * 0.7:
		Noises.play(self, &"far_beep" if randf() < BEEPS else &"far", Vector3(at.x, 1.5, at.y))


## Von überall her, ohne Ort im Raum.
static func _flat(id: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = String(id).to_pascal_case()
	player.bus = &"Welt"
	player.stream = Noises.stream(id)
	return player


func _set_level(player: AudioStreamPlayer, id: StringName, level: float) -> void:
	if level < 0.003:
		if player.playing:
			player.stop()
		return
	player.volume_db = Noises.LOOPS[id].volume + linear_to_db(level)
	if not player.playing:
		player.play(randf() * player.stream.get_length())
