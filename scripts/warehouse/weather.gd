class_name Weather
extends Node3D
## Schauer ziehen über den Hof: Himmel und Sonne werden grau, der Asphalt wird nass und trocknet
## wieder, auf dem Hallendach trommelt es. In der Halle bleibt es trocken und hell.

## Sekunden trocken und Sekunden Regen, mindestens und höchstens.
const DRY := Vector2(240.0, 480.0)
const WET := Vector2(100.0, 190.0)
## Der bedeckte Standort bekommt doppelt so oft Regen.
const OFTEN := {"Autobahnkreuz": 0.5}
const RISE := 14.0
const SOAK := 25.0
const DRAIN := 100.0
const DROPS := 7000
const SPLASHES := 2600
## So viele Stufen hat der Himmel zwischen klar und grau. Bei jeder rechnet die Engine seine Spiegelung neu.
const SKY_STEPS := 16.0
const BOX := Vector3(34.0, 18.0, 34.0)

## Wie stark es gerade regnet und wie nass der Hof ist, je 0 bis 1.
var rain := 0.0
var wet := 0.0

var _game: Game
var _raining := false
var _left := 0.0
var _clock := 0.0
var _parts: Array[MultiMeshInstance3D] = []
var _roof := AudioStreamPlayer.new()
var _open := AudioStreamPlayer.new()
var _indoors := 1.0
var _slow := 0.0
## Was der Regen verändert, wie es bei trockenem Wetter ist.
var _sun_light := 0.0
var _day_light := 0.0
var _fog := Color.BLACK
var _sun: Light3D
var _day: Light3D
var _environment: Environment
var _sky: ShaderMaterial
var _overcast := 0.0


func _init(game: Game) -> void:
	_game = game


func _ready() -> void:
	_sun = _game.get_node("EveningSun")
	_day = _game.get_node("Sun")
	_environment = (_game.get_node("WorldEnvironment") as WorldEnvironment).environment
	_sky = _environment.sky.sky_material
	_sun_light = _sun.light_energy
	_day_light = _day.light_energy
	_fog = _environment.fog_light_color
	for splash: bool in [false, true]:
		_add_part(splash)
	for player: AudioStreamPlayer in [_roof, _open]:
		player.stream = Noises.stream(&"roof" if player == _roof else &"rain")
		player.bus = &"Welt"
		add_child(player)
	_left = _span(DRY)
	_show()


func _exit_tree() -> void:
	# Asphalt und Himmel gehören allen Szenen gemeinsam.
	Geo.asphalt().set_shader_parameter("wet", 0.0)
	_sky.set_shader_parameter("overcast", 0.0)


func is_raining() -> bool:
	return _raining


## Beginnt oder beendet einen Schauer. seconds: wie lange es so bleibt, sonst entscheidet der Zufall.
func turn(raining: bool, seconds := 0.0) -> void:
	_raining = raining
	_left = seconds if seconds > 0.0 else _span(WET if raining else DRY)


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		turn(not _raining)
	var before := Vector2(rain, wet)
	rain = move_toward(rain, 1.0 if _raining else 0.0, delta / RISE)
	wet = move_toward(wet, 1.0 if rain > 0.3 else 0.0, delta / (SOAK if rain > 0.3 else DRAIN))
	_slow -= delta
	if before != Vector2(rain, wet) or (rain > 0.0 and _slow <= 0.0):
		_show()
	var rig := _game.player.rig
	for part in _parts:
		part.visible = rain > 0.0 and rig.aerial() < 0.5 or _game.warm_up
	_sound(delta, rig)
	if rain == 0.0:
		return
	_clock += delta
	var eye := rig.camera.global_position
	var floor_rect := _game.hall.floor_rect().grow(0.4)
	for part in _parts:
		var look: ShaderMaterial = part.material_override
		look.set_shader_parameter("eye", eye)
		look.set_shader_parameter("clock", _clock)
		look.set_shader_parameter("amount", rain)
		look.set_shader_parameter("hall", Vector4(floor_rect.position.x, floor_rect.position.y, floor_rect.size.x, floor_rect.size.y))


## Licht, Himmel und Boden. Der Himmel wird in Stufen grau, der Nebel davor gleicht sie aus.
func _show() -> void:
	_slow = 1.0
	var grey := smoothstep(0.0, 1.0, rain)
	_sun.light_energy = _sun_light * lerpf(1.0, 0.55 if Site.value("night") else 0.08, grey)
	_day.light_energy = _day_light * lerpf(1.0, 0.86, grey)
	_environment.fog_sky_affect = 0.45 * grey
	var overcast := roundf(grey * SKY_STEPS) / SKY_STEPS
	if overcast != _overcast:
		_overcast = overcast
		_sky.set_shader_parameter("overcast", overcast)
	var dull := Color.from_hsv(0.6, 0.1, clampf(_fog.get_luminance() * 1.05, 0.0, 1.0))
	_environment.fog_light_color = _fog.lerp(dull, grey)
	Geo.asphalt().set_shader_parameter("wet", wet)
	Geo.asphalt().set_shader_parameter("gloss", 0.0 if Site.value("night") else 1.0)
	var shafts := _game.hall.find_child("Shafts", true, false) as MeshInstance3D
	if shafts and shafts.mesh.get_surface_count() > 0:
		(shafts.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("strength",
				float(Site.value("glass_light")) * lerpf(1.0, 0.25, grey))


## Drinnen trommelt es dumpf aufs Dach, draußen rauscht es. Von weit oben hört man wenig davon.
func _sound(delta: float, rig: CameraRig) -> void:
	var at := rig.camera.global_position
	var inside := _game.hall.floor_rect().has_point(Vector2(at.x, at.z)) and at.y < Hall.HEIGHT
	_indoors = move_toward(_indoors, 1.0 if inside else 0.0, delta * 2.0)
	var level := rain * lerpf(1.0, 0.25, rig.lift()) * (1.0 - rig.aerial())
	for entry: Array in [[_roof, level * _indoors * 0.3], [_open, level * (1.0 - _indoors) * 0.35]]:
		var player: AudioStreamPlayer = entry[0]
		if entry[1] < 0.003:
			if player.playing:
				player.stop()
			continue
		player.volume_db = linear_to_db(entry[1])
		if not player.playing:
			player.play()


func _span(limits: Vector2) -> float:
	var often: float = OFTEN.get(Site.title(), 1.0) if limits == DRY else 1.0
	return randf_range(limits.x, limits.y) * often


func _add_part(splash: bool) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (2.0 if splash else 1.0)
	var field := MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.mesh = quad
	field.instance_count = SPLASHES if splash else DROPS
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/rain.gdshader")
	look.set_shader_parameter("splash", splash)
	look.set_shader_parameter("box", BOX)
	look.set_shader_parameter("docks", PackedFloat32Array(Hall.INBOUND_GATES + Hall.OUTBOUND_GATES + [Hall.EXPRESS_GATE]))
	look.set_shader_parameter("dock_end", Hall.NORTH - 14.5)
	if Site.value("night"):
		look.set_shader_parameter("tint", Color(0.34, 0.39, 0.5))
	var part := MultiMeshInstance3D.new()
	part.multimesh = field
	part.material_override = look
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.layers = Layers.OUTDOOR
	# Die Tropfen setzt erst der Shader an ihren Platz.
	part.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	add_child(part)
	_parts.append(part)
