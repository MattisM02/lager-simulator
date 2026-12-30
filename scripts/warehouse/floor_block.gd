class_name FloorBlock
extends Store
## Ein Stück Bodenreihe: drei Obstpaletten stehen dicht nebeneinander direkt auf dem Boden, ganz ohne Regal.
## Mehrere Stücke ergeben eine lange Reihe, dazwischen fährt man hindurch. Die Platznummern hängen darüber.

const DEPTH := 1.2
const PRICE := Balance.FLOOR_PRICE
const TAG_HEIGHT := 3.0
## Mitte der hängenden Schilder: über der vollen Palette, unter den Leuchten.
const SIGN_Y := 3.02
## Leuchte über den Schildern, siehe strips().
const LAMP_Y := 3.35
const SIGN_SIZE := Vector2(0.62, 0.27)
## Bis hier sind die Schilder zu sehen.
const SIGN_RANGE := 34.0
## Weiter weg sind die Nummern keine sechs Bildpunkte hoch.
const NUMBER_RANGE := 18.0

static var _mesh: ArrayMesh
## Schiefhängen der drei Schilder in Grad, leicht und mittel mitgenommen (Wear.is_medium).
const TILTS: Array = [[0.0, 0.8, -0.5], [-6.0, 1.2, 3.0]]
## Gabelspitzen und Paletten haben die Schilder der zweiten Fassung getroffen: Platz, Höhe, Tiefe, Druck.
const DENTS: Array = [[0, -0.1, 0.2, 0.05], [2, 0.08, -0.24, 0.035]]

static var _sign: Array[ArrayMesh] = []
static var _sign_site := -1
static var _strips: ArrayMesh

var _signs := Node3D.new()


func kind() -> StringName:
	return &"boden"


func depth() -> float:
	return DEPTH


func tag_height() -> float:
	return TAG_HEIGHT


## Bodenmarkierung: ein Feld je Palette. Stehen Stücke nebeneinander, laufen die Linien durch.
static func model() -> ArrayMesh:
	if _mesh == null:
		var geo := Geo.new()
		# Dieselbe abgefahrene Bodenfarbe wie die Linien der Halle
		var white := ShaderMaterial.new()
		white.shader = load("res://assets/shaders/floor_paint.gdshader")
		white.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
		white.set_shader_parameter("color", Color(0.9, 0.9, 0.88))
		white.render_priority = -4
		for side: float in [-1.0, 1.0]:
			geo.box(white, Vector3(LENGTH + 0.08, 0.004, 0.06), Vector3(0, 0.004, side * (DEPTH / 2 + 0.05)))
		for i in PER_LEVEL + 1:
			geo.box(white, Vector3(0.05, 0.004, DEPTH + 0.1), Vector3((i - PER_LEVEL / 2.0) * PLACE_STEP, 0.0035, 0))
		_mesh = geo.mesh()
	return _mesh


## Je Platz ein Schild an zwei Drähten, quer zur Reihe, damit man die Nummern beim Durchfahren liest.
static func _sign_mesh(medium: bool) -> ArrayMesh:
	if _sign_site != Site.current:
		_sign_site = Site.current
		_sign = [_build_signs(0), _build_signs(1)]
	return _sign[int(medium)]


static func _build_signs(level: int) -> ArrayMesh:
	var geo := Geo.new()
	var wires := SurfaceTool.new()
	wires.begin(Mesh.PRIMITIVE_TRIANGLES)
	Wear.build(level == 1, func() -> void:
		var blue := Geo.paint(Site.color("sign"))
		for place in PER_LEVEL:
			var x := (place - 1) * PLACE_STEP
			var tilt: float = TILTS[level][place]
			geo.box(blue, Vector3(0.014, SIGN_SIZE.y, SIGN_SIZE.x), Vector3(x, SIGN_Y, 0), Vector3(tilt, 0, 0), 0.004)
			for side: float in [-1.0, 1.0]:
				_wire(wires, Vector3(x, SIGN_Y + SIGN_SIZE.y / 2 - side * 0.25 * sin(deg_to_rad(tilt)), side * 0.25), Vector3(x, Hall.HEIGHT - 0.1, side * 0.25))
		if level == 1:
			for hit: Array in DENTS:
				geo.dent(Vector3((hit[0] - 1) * PLACE_STEP + 0.007, SIGN_Y + hit[1], hit[2]), 0.09, Vector3(-hit[3], 0, 0)))
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/wire.gdshader")
	wires.set_material(look)
	return wires.commit(geo.mesh())


## Ein Draht als flaches Band, das sich im Shader zum Auge dreht.
static func _wire(tool: SurfaceTool, from: Vector3, to: Vector3) -> void:
	for corner: Array in [[from, -1], [from, 1], [to, 1], [from, -1], [to, 1], [to, -1]]:
		tool.set_normal(from.direction_to(to))
		tool.set_uv(Vector2(corner[1], 0))
		tool.add_vertex(corner[0])


## Eine schmale Leuchte über der Reihe, an denselben Drähten wie die Schilder.
func strips() -> ArrayMesh:
	if _strips == null:
		var geo := Geo.new()
		geo.box(Geo.material(Color(0.2, 0.21, 0.23), 0.6), Vector3(LENGTH, 0.05, 0.09), Vector3(0, LAMP_Y + 0.03, 0))
		geo.box(Geo.material(Color(1.0, 0.9, 0.72), 0.4, 0.0, 2.4), Vector3(LENGTH - 0.1, 0.02, 0.06), Vector3(0, LAMP_Y, 0))
		_strips = geo.mesh()
	return _strips


func lamp_height() -> float:
	return LAMP_Y - 0.1


func _ready() -> void:
	_sign_on("B")
	add_to_group("floors")
	var lines := MeshInstance3D.new()
	lines.mesh = model()
	lines.layers = Layers.INDOOR
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)
	_signs.name = "Signs"
	add_child(_signs)
	var plates := MeshInstance3D.new()
	var medium := Wear.is_medium(Vector2(global_position.x, global_position.z), 7)
	plates.mesh = _sign_mesh(medium)
	plates.layers = Layers.INDOOR
	plates.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plates.visibility_range_end = SIGN_RANGE
	_signs.add_child(plates)
	for place in PER_LEVEL:
		var at := Vector3((place - 1) * PLACE_STEP, 0, 0)
		for side: float in [-1.0, 1.0]:
			var label := Geo.sign_text(_signs, place_name(place), at + Vector3(side * 0.0085, SIGN_Y, 0), Lettering.RACK, Color.WHITE, side * 90.0)
			label.rotation_degrees.z = -side * TILTS[int(medium)][place]
			label.visibility_range_end = NUMBER_RANGE
	_build_tag()
	show_light()


## Wie der Platz auf seinem Schild heißt, etwa „04-2“.
func place_name(index: int) -> String:
	return "%02d-%d" % [number(), index + 1]


func assemble() -> void:
	# Die Markierung liegt sofort da, die Schilder kommen von der Decke.
	_signs.position.y = 4.0
	create_tween().tween_property(_signs, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Noises.play(self, &"wood", global_position + Vector3.UP, 0.0, 1.2)


## In der Planung hängen die Schilder nur im Weg.
func show_tag(amount: float, view_yaw: float, brief := false) -> void:
	super(amount, view_yaw, brief)
	_signs.visible = amount < 0.5
	if _lamps:
		_lamps.visible = _signs.visible
