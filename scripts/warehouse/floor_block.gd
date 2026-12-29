class_name FloorBlock
extends Store
## Ein Stück Bodenreihe: drei Obstpaletten stehen dicht nebeneinander direkt auf dem Boden, ganz ohne Regal.
## Mehrere Stücke ergeben eine lange Reihe, dazwischen fährt man hindurch. Die Platznummern hängen darüber.

const DEPTH := 1.2
const PRICE := Balance.FLOOR_PRICE
const TAG_HEIGHT := 2.6
## Mitte der hängenden Schilder: über der vollen Palette, unter den Leuchten.
const SIGN_Y := 2.62
## Leuchte über den Schildern, siehe strips().
const LAMP_Y := 2.95
const SIGN_SIZE := Vector2(0.62, 0.27)
## Bis hier sind Schilder und Nummern zu lesen.
const SIGN_RANGE := 34.0

static var _mesh: ArrayMesh
static var _sign: ArrayMesh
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
		var white := Geo.paint(Color(0.92, 0.92, 0.88))
		for side: float in [-1.0, 1.0]:
			geo.box(white, Vector3(LENGTH + 0.08, 0.004, 0.06), Vector3(0, 0.004, side * (DEPTH / 2 + 0.05)))
		for i in PER_LEVEL + 1:
			geo.box(white, Vector3(0.05, 0.004, DEPTH + 0.1), Vector3((i - PER_LEVEL / 2.0) * PLACE_STEP, 0.0035, 0))
		_mesh = geo.mesh()
	return _mesh


## Je Platz ein Schild an zwei Drähten, quer zur Reihe, damit man die Nummern beim Durchfahren liest.
static func _sign_mesh() -> ArrayMesh:
	if _sign_site != Site.current:
		_sign_site = Site.current
		var geo := Geo.new()
		var wire := Geo.material(Color(0.25, 0.26, 0.28), 0.5)
		var blue := Geo.paint(Site.color("sign"))
		for place in PER_LEVEL:
			var x := (place - 1) * PLACE_STEP
			geo.box(blue, Vector3(0.014, SIGN_SIZE.y, SIGN_SIZE.x), Vector3(x, SIGN_Y, 0), Vector3.ZERO, 0.004)
			for side: float in [-1.0, 1.0]:
				geo.rod(wire, 0.004, Vector3(x, SIGN_Y + SIGN_SIZE.y / 2, side * 0.25), Vector3(x, Hall.HEIGHT - 0.1, side * 0.25), 4)
		_sign = geo.mesh()
	return _sign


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
	plates.mesh = _sign_mesh()
	plates.layers = Layers.INDOOR
	plates.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plates.visibility_range_end = SIGN_RANGE
	_signs.add_child(plates)
	for place in PER_LEVEL:
		var at := Vector3((place - 1) * PLACE_STEP, 0, 0)
		for side: float in [-1.0, 1.0]:
			var label := Geo.sign_text(_signs, place_name(place), at + Vector3(side * 0.0085, SIGN_Y, 0), Lettering.RACK, Color.WHITE, side * 90.0)
			label.visibility_range_end = SIGN_RANGE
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
