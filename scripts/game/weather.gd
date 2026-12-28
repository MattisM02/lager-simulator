class_name Weather
extends Node3D
## Regenschauer: Alle paar Minuten zieht einer durch, danach trocknet der Hof langsam ab.
## Himmel, Asphalt und Lichtstrahlen lesen die Stärke selbst (rain und wet in project.godot).

const FIRST := Vector2(150, 260)
const PAUSE := Vector2(280, 520)
const LENGTH := Vector2(75, 125)
## Sekunden, bis ein Schauer voll da ist, der Hof nass ist und wieder trocken.
const GATHER := 14.0
const SOAK := 20.0
const DRY := 100.0
## Solange es richtig regnet, zahlt jeder Auftrag mehr.
const PAY := 1.25
## So viele Meter weit tragen Räder und Sohlen das Wasser in die Halle.
const WET_WAY := 16.0
const WET_STEP := 0.3
const FOOT_STEP := 0.68
const DROPS := 11000
const GREY := Color(0.4, 0.44, 0.49)

## Stärke des Regens und Nässe des Hofs, je 0 bis 1.
var rain := 0.0
var wet := 0.0

var _game: Game
## Fahrzeug oder Spieler -> [Meter, die noch nass sind, letzte Punkte je Rad]
var _soaked := {}
var _left_foot := false
var _paying := false
var _raining := false
var _left := randf_range(FIRST.x, FIRST.y)
var _drops := MeshInstance3D.new()
var _look := ShaderMaterial.new()
var _sound := AudioStreamPlayer.new()
## Regenstärke, bei der die Spiegelbilder aufgenommen sind.
var _mirrored := 0.0
var _shown := Vector2(-1, -1)
var _glass: Array[StandardMaterial3D] = []


func _init(game: Game) -> void:
	_game = game


func _ready() -> void:
	for part: Array in [[0.1, 1.1], [0.3, 1.8]]:
		_glass.append(Geo.material(Site.color("glass"), part[0], 0.0, Site.value("glass_light") * part[1]))
	_look.shader = load("res://assets/shaders/rain.gdshader")
	if Site.value("night"):
		_look.set_shader_parameter("tint", Color(0.36, 0.42, 0.52))
	_drops.name = "Rain"
	_drops.mesh = _threads()
	_drops.material_override = _look
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.layers = Layers.OUTDOOR
	_drops.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))
	_drops.visible = false
	add_child(_drops)
	_sound.stream = Noises.stream(&"rain")
	add_child(_sound)
	_show()


func _exit_tree() -> void:
	# Die Stoffe und Werte überleben den Umzug, das Wetter nicht.
	rain = 0.0
	wet = 0.0
	_show()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		if _raining:
			clear_up()
		else:
			pour()
	rain = move_toward(rain, 1.0 if _raining else 0.0, delta / GATHER)
	wet = move_toward(wet, 1.0 if rain > 0.2 else 0.0, delta / (SOAK if rain > 0.2 else DRY))
	if _shown != Vector2(rain, wet):
		_show()
	# Beim Laden einmal zeigen, sonst ruckelt der erste Schauer.
	_drops.visible = rain > 0.0 or _game.warm_up
	if rain > 0.0:
		_cover()
	_hear()
	if _paying != (factor() > 1.0):
		_paying = not _paying
		_game.message.emit("Regen: Alle bestellen von zu Hause. +25 % auf jeden Auftrag" if _paying else "Der Regen hat aufgehört")


func _physics_process(_delta: float) -> void:
	if wet <= 0.0 and _soaked.is_empty():
		return
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		var wheels: Array[Vector3] = []
		for track in vehicle.tracks:
			wheels.append(vehicle.to_global(Vector3(track.x, 0, track.y)))
		_carry_in(vehicle, vehicle.global_position, wheels)
	var player := _game.player
	if player.vehicle:
		_soaked.erase(player)
	elif player.is_on_floor():
		_carry_in(player, player.global_position, [player.global_position])


## Was auf dem nassen Hof war, zieht drinnen eine Spur, bis es trocken gelaufen ist.
func _carry_in(who: Node3D, at: Vector3, points: Array[Vector3]) -> void:
	if not _game.hall.floor_rect().has_point(Vector2(at.x, at.z)):
		if wet > 0.3:
			_soaked[who] = [WET_WAY, points]
		else:
			_soaked.erase(who)
		return
	if not _soaked.has(who):
		return
	var state: Array = _soaked[who]
	var last: Array[Vector3] = state[1]
	var step := FOOT_STEP if who is Player else WET_STEP
	var way := points[0].distance_to(last[0])
	if way < step:
		return
	state[0] -= way
	state[1] = points
	if state[0] <= 0.0 or way > step * 4.0:
		_soaked.erase(who)
		return
	var marks: SkidMarks = _game.get_node("SkidMarks")
	var strength := clampf(state[0] / WET_WAY, 0.0, 1.0)
	if who is Vehicle:
		for i in points.size():
			marks.lay(last[i], points[i], (who as Vehicle).tracks[i].z, strength, SkidMarks.Kind.WATER)
		return
	_left_foot = not _left_foot
	var ahead := (points[0] - last[0]).normalized() * 0.15
	var beside := ahead.cross(Vector3.UP) * (0.6 if _left_foot else -0.6)
	marks.lay(points[0] + beside - ahead, points[0] + beside + ahead, 0.11, strength, SkidMarks.Kind.FOOT)


## Womit sich jeder Lohn gerade malnimmt.
func factor() -> float:
	return PAY if rain >= 0.5 else 1.0


## Sekunden, bis der Zuschlag endet.
func pay_left() -> float:
	if factor() == 1.0:
		return 0.0
	return _left + GATHER * 0.5 if _raining else (rain - 0.5) * GATHER


func pour() -> void:
	_raining = true
	_left = randf_range(LENGTH.x, LENGTH.y)


func clear_up() -> void:
	_raining = false
	_left = randf_range(PAUSE.x, PAUSE.y)


func _show() -> void:
	_shown = Vector2(rain, wet)
	RenderingServer.global_shader_parameter_set(&"rain", rain)
	RenderingServer.global_shader_parameter_set(&"wet", wet)
	# Hinter den Wolken ist die Sonne fast weg und nicht mehr warm.
	var sun := _game.sun()
	sun.light_energy = Site.value("sun_light") * (1.0 - 0.93 * smoothstep(0.0, 0.8, rain))
	sun.light_color = Site.color("sun").lerp(Color(0.8, 0.88, 1.0), smoothstep(0.0, 0.8, rain))
	var fog := Site.color("fog")
	_game.environment().fog_light_color = fog.lerp(GREY * clampf(fog.get_luminance() * 2.0, 0.0, 1.0), rain * 0.8)
	for i in _glass.size():
		_glass[i].emission_energy_multiplier = Site.value("glass_light") * [1.1, 1.8][i] * (1.0 - 0.45 * rain)
	# Die Spiegelbilder vom Hof entstehen nur einmal, es sei denn, ihre Kamera bewegt sich.
	# Sie folgen in groben Schritten, denn jedes neue Bild kostet.
	if is_inside_tree() and (absf(rain - _mirrored) >= 0.25 or (rain != _mirrored and rain in [0.0, 1.0])):
		_mirrored = rain
		for probe: ReflectionProbe in get_tree().get_nodes_in_group("sky_probes"):
			probe.position.y += 0.01 if fmod(probe.position.y, 1.0) < 0.005 else -0.01


## Trocken bleibt es in beiden Hallen und unter den Planen der Lkw am Tor.
func _cover() -> void:
	var hall := _game.hall.floor_rect()
	var roofs := PackedVector4Array([Vector4(hall.position.x - 0.3, hall.position.y - 0.4, hall.end.x + 0.3, hall.end.y + 0.3)])
	var wing := _game.wing_rect()
	if wing.has_area():
		roofs.append(Vector4(wing.position.x, wing.position.y, wing.end.x, wing.end.y))
	for truck: Truck in get_tree().get_nodes_in_group("trucks"):
		if roofs.size() < 10 and absf(truck.global_position.z - Truck.DOCK) < 1.0:
			roofs.append(Vector4(truck.global_position.x - 1.35, Truck.DOCK - Truck.LENGTH, truck.global_position.x + 1.35, Truck.DOCK + 1.0))
	_look.set_shader_parameter("roof_count", roofs.size())
	roofs.resize(10)
	_look.set_shader_parameter("roofs", roofs)


## Draußen rauscht es, unter dem Dach trommelt es gedämpft, hoch oben ist es leise.
func _hear() -> void:
	if rain <= 0.0:
		if _sound.playing:
			_sound.stop()
		return
	var eye := _game.player.rig.camera.global_position
	var hall := _game.hall.floor_rect().grow(-1.0)
	var near := Vector2(clampf(eye.x, hall.position.x, hall.end.x), clampf(eye.z, hall.position.y, hall.end.y))
	var outside := smoothstep(0.0, 3.0, near.distance_to(Vector2(eye.x, eye.z)))
	_sound.volume_db = linear_to_db(rain * lerpf(0.09, 0.22, outside) * lerpf(1.0, 0.35, smoothstep(8.0, 40.0, eye.y)))
	_sound.pitch_scale = lerpf(0.6, 1.0, outside)
	if not _sound.playing:
		_sound.play()


static func _threads() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in DROPS:
		var seat := Vector3(dice.randf(), dice.randf(), dice.randf())
		var chance := Vector2(dice.randf(), 0)
		for corner: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			tool.set_uv(corner)
			tool.set_uv2(chance)
			tool.add_vertex(seat)
	tool.index()
	return tool.commit()
