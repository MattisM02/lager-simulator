class_name Site
extends RefCounted
## Der Standort: Nach jedem Umzug ein neuer Ort mit eigenen Farben und eigener Tageszeit.

const LIST: Array[Dictionary] = [
	{
		"name": "Stammhaus", "wall": Color(0.03, 0.16, 0.42), "sign": Color(0.03, 0.2, 0.52), "rack": Color(0.08, 0.2, 0.56),
	},
	{
		# Klarer Morgen am Wasser
		"name": "Hafen", "wall": Color(0.02, 0.27, 0.2), "sign": Color(0.02, 0.34, 0.25), "rack": Color(0.03, 0.36, 0.25),
		"sky": Vector3(0.95, 1.2, 1.55), "warmth": 0.25,
		"day": Color(0.9, 0.96, 1.0), "sun": Color(1.0, 0.93, 0.82), "sun_light": 2.1, "sun_height": -24.0,
		"fog": Color(0.55, 0.62, 0.68),
	},
	{
		# Letztes rotes Licht
		"name": "Güterbahnhof", "wall": Color(0.4, 0.045, 0.04), "sign": Color(0.5, 0.05, 0.045), "rack": Color(0.5, 0.06, 0.05),
		"sky": Vector3(0.75, 0.48, 0.5), "glass": Color(1.0, 0.72, 0.58), "glass_light": 0.75,
		"day": Color(1.0, 0.93, 0.88), "day_light": 1.0, "sun": Color(1.0, 0.47, 0.24), "sun_light": 2.5, "sun_height": -11.0,
		"fog": Color(0.42, 0.29, 0.26),
	},
	{
		# Nachtbetrieb
		"name": "Flughafen", "wall": Color(0.19, 0.08, 0.36), "sign": Color(0.25, 0.1, 0.46), "rack": Color(0.27, 0.12, 0.5),
		"sky": Vector3(0.02, 0.032, 0.075), "warmth": 0.0, "stars": 1.0, "night": true, "glass": Color(0.05, 0.08, 0.17), "glass_light": 0.5,
		"day": Color(0.8, 0.87, 1.0), "day_light": 0.4, "lamps": 0.6, "rack_light": 1.7, "sun": Color(0.55, 0.68, 1.0), "sun_light": 0.28, "sun_height": -38.0,
		"fog": Color(0.02, 0.03, 0.06),
	},
	{
		# Bedeckter Tag
		"name": "Autobahnkreuz", "wall": Color(0.06, 0.07, 0.085), "sign": Color(0.08, 0.09, 0.11), "rack": Color(0.13, 0.145, 0.17),
		"sky": Vector3(0.85, 0.92, 1.0), "warmth": 0.0, "glass": Color(0.82, 0.88, 0.94),
		"day": Color(0.93, 0.96, 1.0), "sun": Color(0.9, 0.95, 1.0), "sun_light": 0.35, "sun_height": -50.0,
		"fog": Color(0.55, 0.58, 0.61),
	},
]
## Gilt überall, wo ein Standort nichts anderes sagt: goldener Abend.
const EVENING := {
	"sky": Vector3(0.9, 0.9, 0.9), "warmth": 1.0, "stars": 0.0, "night": false, "glass": Color(0.71, 0.86, 0.985), "glass_light": 1.0,
	"day": Color(0.96, 0.97, 1.0), "day_light": 1.15, "sun": Color(1.0, 0.74, 0.48), "sun_light": 2.4, "sun_height": -14.0,
	"fog": Color(0.5, 0.48, 0.38), "lamps": 1.0, "rack_light": 0.7,
}

## So weit ist der Himmel in main.tscn um die Senkrechte gedreht.
const SKY_TURN := -2.12

## Steht fest, bevor die Halle gebaut wird.
static var current := 0


static func value(part: String) -> Variant:
	var here := LIST[current % LIST.size()]
	return here[part] if here.has(part) else EVENING[part]


static func color(part: String) -> Color:
	return value(part)


## Fenster von außen: tags spiegeln sie, nachts brennt drinnen Licht.
static func pane() -> StandardMaterial3D:
	if value("night"):
		return Geo.material(Color(1.0, 0.8, 0.52), 0.3, 0.0, 0.85)
	return Geo.material(Color(0.09, 0.13, 0.17), 0.08, 0.55)


## Scheiben von außen mit Blick in den Raum, wenn drinnen Licht brennt. Am Tag wie pane(),
## außer by_day gibt an, wie hell das Licht dann noch wirkt.
static func lit_pane(ceiling: float, ground := 0.0, depth := 12.0, stock := true, by_day := 0.0) -> Material:
	if not value("night") and by_day == 0.0:
		return pane()
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/lit_window.gdshader")
	look.set_shader_parameter("ceiling", ceiling)
	look.set_shader_parameter("ground", ground)
	look.set_shader_parameter("depth", depth)
	look.set_shader_parameter("stock", 1.0 if stock else 0.0)
	look.set_shader_parameter("power", 1.0 if value("night") else by_day)
	return look


## Scheiben von drinnen: 1 = klar mit Blick auf den Himmel, 0 = milchig.
static func glass(clear: float, power: float) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/sky_glass.gdshader")
	look.set_shader_parameter("panorama", load("res://assets/textures/sky.hdr"))
	look.set_shader_parameter("land", load("res://assets/textures/land.png"))
	look.set_shader_parameter("tint", value("sky"))
	look.set_shader_parameter("warmth", value("warmth"))
	look.set_shader_parameter("milk", color("glass"))
	look.set_shader_parameter("power", value("glass_light") * power)
	look.set_shader_parameter("clear", clear)
	look.set_shader_parameter("turned", -SKY_TURN)
	return look


## Dunst über der Wiese und am Horizont. Beide müssen gleich sein, sonst sieht man vom Luftbild aus den Rand.
static func set_haze(environment: Environment, tone: Color) -> void:
	environment.fog_light_color = tone
	RenderingServer.global_shader_parameter_set(&"haze", tone.srgb_to_linear())


## Himmel und Sonnen für die Tageszeit des Standorts.
static func light(environment: Environment, day: Light3D, sun: Light3D) -> void:
	var sky: ShaderMaterial = environment.sky.sky_material
	sky.set_shader_parameter("tint", value("sky"))
	sky.set_shader_parameter("warmth", value("warmth"))
	sky.set_shader_parameter("stars", value("stars"))
	set_haze(environment, color("fog"))
	day.light_color = color("day")
	day.light_energy = value("day_light")
	# Das Grundlicht steht für die Hallenbeleuchtung. Nachts reicht es nicht bis auf den Hof.
	day.light_cull_mask = ~Layers.OUTSIDE & 0xFFFFFFFF if value("night") else 0xFFFFFFFF
	sun.light_color = color("sun")
	sun.light_energy = value("sun_light")
	sun.rotation_degrees.x = value("sun_height")


static func title(index := current) -> String:
	return Words.of(LIST[index % LIST.size()].name)


static func star_gain(stars: int) -> String:
	return Words.of("+%d %%") % roundi(Progress.STAR_BONUS * stars * 100.0)


## Foto des Standorts, aufgenommen mit tools/postcards.gd.
static func picture(index := current) -> Texture2D:
	return load("res://assets/sites/%d.jpg" % (index % LIST.size()))
