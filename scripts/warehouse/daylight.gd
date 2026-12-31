class_name Daylight
extends Node
## Licht im Tagesverlauf, aus der Uhrzeit abgeleitet. Anschluss an die Uhr: weather.daylight.minutes = 7 * 60.
## Ohne Uhr (NO_CLOCK) sieht jeder Standort aus wie in Site beschrieben. Nachts betriebene Standorte bleiben Nacht.
##
## Himmel, Scheiben und Lichtstrahlen lesen day_sky, day_shaft, day_lean und clouds selbst (project.godot).
## So ändert sich nur, was billig ist: Lampen, Sonne und eine Handvoll Werte, kein Netz und kein Material.

## Farbe und Stärke, mit der der Himmel mittags Schatten im Freien aufhellt.
const SKY_FILL := Color(0.72, 0.84, 1.0)
const SKY_FILL_POWER := 0.7
const NO_CLOCK := -1.0
## Alles ist ein Faktor auf den Standort, 1 oder Weiß heißt unverändert (AS_IS).
## Schichtende ist 15 Uhr: bis dahin warm und hell, kräftig orange erst um 16:30, Dämmerung um 18 Uhr.
## time: Minuten seit Mitternacht. sky, warmth: Himmel. day, day_tint: Grundlicht in Halle und Hof.
## sun, sun_tint: Kraft und Farbe der Sonne, height: Grad steiler als am Standort, turn: Grad um die Senkrechte.
## haze: Dunst. lamps: Hoflampen, 0 bis 1. shaft: Lichtstrahlen aus dem Dach, lean: wie schräg sie fallen (m).
const COURSE: Array[Dictionary] = [
	{"time": 300, "sky": Vector3(0.14, 0.19, 0.38), "warmth": 0.3, "day": 0.42, "day_tint": Vector3(0.74, 0.88, 1.16), "sun": 0.0, "sun_tint": Vector3(1, 0.8, 0.8),
		"height": 11.0, "turn": 44.0, "haze": Vector3(0.14, 0.2, 0.42), "lamps": 1.0, "shaft": 0.08, "lean": 3.2},
	{"time": 360, "sky": Vector3(0.36, 0.4, 0.58), "warmth": 0.8, "day": 0.5, "day_tint": Vector3(0.84, 0.94, 1.1), "sun": 0.45, "sun_tint": Vector3(1, 0.86, 0.9),
		"height": 8.0, "turn": 40.0, "haze": Vector3(0.36, 0.42, 0.72), "lamps": 0.9, "shaft": 0.45, "lean": 3.0},
	{"time": 450, "sky": Vector3(0.88, 0.98, 1.25), "warmth": 0.7, "day": 0.8, "day_tint": Vector3(0.94, 1.0, 1.07), "sun": 0.95, "sun_tint": Vector3(1, 1.12, 1.3),
		"height": 0.0, "turn": 32.0, "haze": Vector3(0.95, 1.08, 1.45), "lamps": 0.0, "shaft": 1.0, "lean": 2.4},
	{"time": 720, "sky": Vector3(0.86, 1.12, 1.62), "warmth": 0.45, "day": 1.32, "day_tint": Vector3(1, 1, 1), "sun": 1.25, "sun_tint": Vector3(1, 1.3, 1.92),
		"height": -30.0, "turn": 12.0, "haze": Vector3(1.05, 1.25, 1.75), "lamps": 0.0, "shaft": 1.7, "lean": 0.4},
	{"time": 840, "sky": Vector3(0.95, 1.08, 1.32), "warmth": 0.75, "day": 1.16, "day_tint": Vector3(1.01, 1, 0.97), "sun": 1.18, "sun_tint": Vector3(1, 1.18, 1.5),
		"height": -14.0, "turn": 4.0, "haze": Vector3(1.05, 1.14, 1.4), "lamps": 0.0, "shaft": 1.35, "lean": -0.8},
	{"time": 900, "sky": Vector3(1, 1.02, 1.08), "warmth": 0.95, "day": 1.0, "day_tint": Vector3(1.02, 1, 0.95), "sun": 1.1, "sun_tint": Vector3(1, 1.07, 1.12),
		"height": -5.0, "turn": 0.0, "haze": Vector3(1.03, 1.05, 1.12), "lamps": 0.0, "shaft": 1.1, "lean": -1.6},
	{"time": 990, "sky": Vector3(0.86, 0.6, 0.56), "warmth": 1.0, "day": 0.64, "day_tint": Vector3(1.04, 0.92, 0.82), "sun": 1.05, "sun_tint": Vector3(1, 0.7, 0.52),
		"height": 7.0, "turn": -10.0, "haze": Vector3(0.9, 0.62, 0.62), "lamps": 0.7, "shaft": 0.7, "lean": -2.6},
	{"time": 1080, "sky": Vector3(0.26, 0.25, 0.42), "warmth": 0.8, "day": 0.42, "day_tint": Vector3(0.8, 0.88, 1.12), "sun": 0.0, "sun_tint": Vector3(1, 0.5, 0.42),
		"height": 11.0, "turn": -18.0, "haze": Vector3(0.24, 0.24, 0.42), "lamps": 1.0, "shaft": 0.12, "lean": -3.2},
	{"time": 1200, "sky": Vector3(0.05, 0.07, 0.15), "warmth": 0.0, "day": 0.38, "day_tint": Vector3(0.8, 0.88, 1.08), "sun": 0.0, "sun_tint": Vector3(1, 0.5, 0.42),
		"height": 11.0, "turn": -18.0, "haze": Vector3(0.05, 0.07, 0.14), "lamps": 1.0, "shaft": 0.04, "lean": -3.2},
]
const AS_IS := {"time": 0, "sky": Vector3.ONE, "warmth": 1.0, "day": 1.0, "day_tint": Vector3.ONE, "sun": 1.0, "sun_tint": Vector3.ONE,
	"height": 0.0, "turn": 0.0, "haze": Vector3.ONE, "lamps": 0.0, "shaft": 1.0, "lean": 0.0}
## Erst ab so vielen Minuten auf der Uhr neu setzen: rund viermal je Sekunde Spielzeit.
const STEP := 0.2
## Flacher steht die Sonne nie, sonst reißen die Schatten.
const LOWEST := -3.0
## Unter so viel Unterschied bleiben die Spiegelbilder von Hof und Halle, wie sie sind; jedes neue kostet.
const MIRROR_STEP := 0.22
const MIRROR_PAUSE := 1.0
const CLOUD_SUN := 0.82
const CLOUD_BLUE := Color(0.8, 0.88, 1.0)
const CLOUD_GREY := Color(0.4, 0.44, 0.49)
## Grundhelligkeit wie in main.tscn; die Stärke stellt die Grafikstufe.
const AMBIENT := Color(0.86, 0.86, 0.85)
const LAMPS := &"yard_lamps"

## Minuten seit Mitternacht oder NO_CLOCK.
var minutes := NO_CLOCK:
	set(value):
		minutes = value
		if absf(minutes - _shown) >= STEP:
			_light()

## Leuchtende Scheiben der Hoflampen: [Material, Leuchtkraft]
static var _lenses := {}
static var _lamps := 0.0

var _game: Game
var _shown := NO_CLOCK
var _rain := 0.0
var _clouds := 0.0
## Zustand, in dem die Spiegelbilder aufgenommen sind, und welche noch warten.
var _mirrored := Vector4(-9, 0, 0, 0)
var _waiting: Array[Node] = []
var _pause := 0.0


func _init(game: Game) -> void:
	_game = game
	name = "Daylight"


func _exit_tree() -> void:
	# Gemeinsame Werte überleben den Umzug, die Uhr nicht.
	_shown = NO_CLOCK
	_rain = 0.0
	_clouds = 0.0
	_lamps = 0.0
	_globals(AS_IS)


func _process(delta: float) -> void:
	_pause -= delta
	if _pause > 0.0 or _waiting.is_empty():
		return
	# Eins nach dem anderen, sonst ruckelt es.
	_pause = MIRROR_PAUSE
	# Ohne festen Typ: Beim Anbau verschwinden Spiegelbilder, die noch warten.
	var probe: Variant = _waiting.pop_front()
	if is_instance_valid(probe):
		probe.position.y += 0.01 if fmod(probe.position.y, 1.0) < 0.005 else -0.01


## Das Wetter hat sich geändert, je 0 bis 1.
func show_weather(rain: float, clouds: float) -> void:
	_rain = rain
	_clouds = maxf(clouds, rain)
	_light()


## Werte zur Uhrzeit, zwischen zwei Zeilen von COURSE weich gemischt.
static func at(time: float) -> Dictionary:
	if time == NO_CLOCK or Site.value("night"):
		return AS_IS
	var i := 0
	while i < COURSE.size() - 2 and time > COURSE[i + 1].time:
		i += 1
	var from := COURSE[i]
	var to := COURSE[i + 1]
	var way := clampf(inverse_lerp(from.time, to.time, time), 0.0, 1.0)
	var result := {}
	for part: String in from:
		result[part] = lerp(from[part], to[part], way)
	return result


## Wie hell die Hoflampen gerade brennen, 0 bis 1.
static func lamps() -> float:
	return 1.0 if Site.value("night") else _lamps


## Meldet eine Hoflampe an: Sie brennt nur, wenn es dunkel genug ist.
static func lamp(light: Light3D) -> void:
	light.set_meta(&"power", light.light_energy)
	light.add_to_group(LAMPS)
	light.light_energy *= lamps()
	light.visible = lamps() > 0.01


## Scheibe einer Hoflampe, leuchtet mit den Lampen.
static func lens(tint: Color, glow: float) -> StandardMaterial3D:
	var key := [tint, glow]
	if not _lenses.has(key):
		var look := StandardMaterial3D.new()
		look.albedo_color = Color(0.85, 0.87, 0.88)
		look.roughness = 0.25
		# Dieselben Schalter wie Geo.material, damit kein weiterer Shader entsteht.
		Geo.like_all(look)
		look.emission = tint
		_lenses[key] = look
	(_lenses[key] as StandardMaterial3D).emission_energy_multiplier = glow * lamps()
	return _lenses[key]


func _light() -> void:
	_shown = minutes
	var now := at(minutes)
	_globals(now)
	var environment := _game.environment()
	var fog := _times(Site.color("fog"), now.haze)
	var grey := CLOUD_GREY * clampf(fog.get_luminance() * 2.0, 0.0, 1.0)
	grey.a = 1.0
	Site.set_haze(environment, fog.lerp(grey, _clouds * 0.8))
	# Hinter den Wolken ist die Sonne fast weg und nicht mehr warm.
	var sun := _game.sun()
	var cover := smoothstep(0.0, 0.8, _clouds)
	sun.light_energy = Site.value("sun_light") * now.sun * (1.0 - lerpf(CLOUD_SUN, 0.93, _rain) * cover)
	sun.light_color = _times(Site.color("sun"), now.sun_tint).lerp(CLOUD_BLUE, cover)
	sun.rotation_degrees.x = minf(Site.value("sun_height") + now.height, LOWEST)
	sun.rotation_degrees.y = 200.0 + now.turn
	sun.visible = sun.light_energy > 0.01
	_brighten_shade(now, environment)
	var day: Light3D = _game.get_node("Sun")
	day.light_energy = Site.value("day_light") * now.day * (1.0 - 0.14 * _clouds if minutes != NO_CLOCK else 1.0)
	day.light_color = _times(Site.color("day"), now.day_tint)
	environment.ambient_light_color = AMBIENT * lerpf(1.0, now.day, 0.7)
	_switch_lamps(maxf(now.lamps, 0.25 * _rain if minutes != NO_CLOCK else 0.0))
	var state := Vector4(_clouds, now.day, now.lamps, now.sky.x)
	if _mirrored.x == -9.0:
		_mirrored = state
	elif is_inside_tree() and (state.distance_to(_mirrored) >= MIRROR_STEP or (_rain != _mirrored.x and _rain in [0.0, 1.0])):
		_mirrored = state
		_waiting = get_tree().get_nodes_in_group("sky_probes") + get_tree().get_nodes_in_group("hall_probe")


## Draußen hellt der Himmel jeden Schatten bläulich auf. Das hängt an den Sonden des Hofs, in der Halle bleibt alles gleich.
func _brighten_shade(now: Dictionary, environment: Environment) -> void:
	if not is_inside_tree():
		return
	var sky: Vector3 = now.sky
	var bright := 0.0 if Site.value("night") else clampf(sky.y, 0.0, 1.0)
	for probe: ReflectionProbe in get_tree().get_nodes_in_group("sky_probes"):
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = environment.ambient_light_color.lerp(SKY_FILL, bright * (1.0 - 0.6 * _clouds))
		probe.ambient_color_energy = maxf(environment.ambient_light_energy, lerpf(0.3, SKY_FILL_POWER, bright))


func _switch_lamps(power: float) -> void:
	if Site.value("night") or absf(power - _lamps) < 0.01 or not is_inside_tree():
		return
	_lamps = power
	for light: Light3D in get_tree().get_nodes_in_group(LAMPS):
		light.light_energy = light.get_meta(&"power") * power
		light.visible = power > 0.01
	for key: Array in _lenses:
		(_lenses[key] as StandardMaterial3D).emission_energy_multiplier = key[1] * power
	_game.hall.pane.set_shader_parameter("night", power)


func _globals(now: Dictionary) -> void:
	var sky: Vector3 = now.sky
	var warm := Vector3.ONE.lerp(now.sun_tint, 0.6)
	RenderingServer.global_shader_parameter_set(&"day_sky", Vector4(sky.x, sky.y, sky.z, now.warmth))
	RenderingServer.global_shader_parameter_set(&"day_shaft", Vector4(warm.x, warm.y, warm.z, now.shaft))
	RenderingServer.global_shader_parameter_set(&"day_lean", Vector2(now.lean, deg_to_rad(now.turn)))
	RenderingServer.global_shader_parameter_set(&"clouds", _clouds)


static func _times(color: Color, by: Vector3) -> Color:
	return Color(minf(color.r * by.x, 1.0), minf(color.g * by.y, 1.0), minf(color.b * by.z, 1.0))
