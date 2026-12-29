class_name Weather
extends Node3D
## Regenschauer: Alle paar Minuten zieht einer durch, danach trocknet der Hof langsam ab.
## Himmel, Asphalt und Lichtstrahlen lesen die Stärke selbst (rain und wet in project.godot).

const FIRST := Balance.RAIN_FIRST
const PAUSE := Balance.RAIN_PAUSE
const LENGTH := Balance.RAIN_LENGTH
## Sekunden, bis ein Schauer voll da ist, der Hof nass ist und wieder trocken.
const GATHER := 14.0
const SOAK := 20.0
const DRY := 100.0
const PAY := Balance.RAIN_PAY
## So viele Meter weit tragen Räder und Sohlen das Wasser in die Halle.
const WET_WAY := 16.0
const WET_STEP := 0.3
const FOOT_STEP := 0.68
const DROPS := 14000
## So lange ziehen Wolken auf oder ab, und wie dicht sie zwischen zwei Schauern stehen können.
const DRIFT := 60.0
const COVERS: Array[float] = [0.0, 0.0, 0.35, 0.75]

## Stärke des Regens und Nässe des Hofs, je 0 bis 1.
var rain := 0.0
var wet := 0.0
## Wolkendecke ohne Regen, 0 bis 1, und wohin sie zieht.
var clouds := 0.0
var cover := 0.0
## Licht zur Uhrzeit; hier meldet sich die Uhr an: daylight.minutes = …
var daylight: Daylight

var _game: Game
## Fahrzeug oder Spieler -> [Meter, die noch nass sind, letzte Punkte je Rad]
var _soaked := {}
var _left_foot := false
var _paying := false
var _raining := false
var _left := randf_range(FIRST.x, FIRST.y)
var _drops := MeshInstance3D.new()
var _look := ShaderMaterial.new()
var _shown := Vector3(-1, -1, -1)


func _init(game: Game) -> void:
	_game = game
	daylight = Daylight.new(game)
	add_child(daylight)


func _ready() -> void:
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
	_show()


func _exit_tree() -> void:
	# Die Stoffe und Werte überleben den Umzug, das Wetter nicht.
	rain = 0.0
	wet = 0.0
	clouds = 0.0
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
	clouds = move_toward(clouds, cover, delta / DRIFT)
	if _shown != Vector3(rain, wet, clouds):
		_show()
	# Beim Laden einmal zeigen, sonst ruckelt der erste Schauer.
	_drops.visible = rain > 0.0 or _game.warm_up
	if rain > 0.0:
		_cover()
	if _paying != (factor() > 1.0):
		_paying = not _paying
		_game.message.emit("Regen: +25 % je Auftrag" if _paying else "Regen vorbei")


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
	# Der Flur am Eingang ist trocken, aber die Sohlen sind es dort noch nicht.
	if Entrance.covers(at):
		return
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
	cover = COVERS.pick_random() if daylight.minutes != Daylight.NO_CLOCK else 0.0
	_left = randf_range(PAUSE.x, PAUSE.y)


func _show() -> void:
	_shown = Vector3(rain, wet, clouds)
	RenderingServer.global_shader_parameter_set(&"rain", rain)
	RenderingServer.global_shader_parameter_set(&"wet", wet)
	daylight.show_weather(rain, clouds)


## Trocken bleibt es in beiden Hallen und unter den Planen der Lkw am Tor.
func _cover() -> void:
	var hall := _game.hall.floor_rect()
	var roofs := PackedVector4Array([Vector4(hall.position.x - 0.3, hall.position.y - 0.4, hall.end.x + 0.3, hall.end.y + 0.3)])
	roofs.append_array(PackedVector4Array(Entrance.roofs()))
	var wing := _game.wing_rect()
	if wing.has_area():
		roofs.append(Vector4(wing.position.x, wing.position.y, wing.end.x, wing.end.y))
	for truck: Truck in get_tree().get_nodes_in_group("trucks"):
		if roofs.size() < 10 and absf(truck.global_position.z - Truck.DOCK) < 1.0:
			roofs.append(Vector4(truck.global_position.x - 1.35, Truck.DOCK - Truck.LENGTH, truck.global_position.x + 1.35, Truck.DOCK + 1.0))
	_look.set_shader_parameter("roof_count", roofs.size())
	roofs.resize(10)
	_look.set_shader_parameter("roofs", roofs)


static var _thread_mesh: ArrayMesh


static func _threads() -> ArrayMesh:
	if _thread_mesh:
		return _thread_mesh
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
	_thread_mesh = tool.commit()
	return _thread_mesh
