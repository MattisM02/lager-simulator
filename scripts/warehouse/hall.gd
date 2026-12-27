class_name Hall
extends Node3D
## Lagerhalle aus Code. Sie wächst nach Süden (+Z) um je 10 m.
## Dach und obere Wände blenden aus, sobald die Kamera darüber steigt.

const WEST := -24.0
const EAST := 24.0
const NORTH := -18.0
const HEIGHT := 7.0
const CUT := 2.4
const EXTENSION := 10.0
const MAX_SOUTH := 52.0
const DRIVE_GATE_WIDTH := 5.0
## Mitte der Tore in der Nordwand: Wareneingang links, Warenausgang rechts.
const INBOUND_GATES: Array[float] = [-18.0, -12.0]
const OUTBOUND_GATES: Array[float] = [12.0, 18.0]
const DOCK_WIDTH := 3.0
## Bodenflächen (x/z), auf denen nicht gebaut werden darf.
const INBOUND_AREA := Rect2(-21.0, -17.2, 12.0, 6.0)
const EMPTY_STACK := Vector3(6.5, 0, -9.0)

var south := 12.0

var _content: Node3D
var _fading: Array[GeometryInstance3D] = []
## Bilder nach dem Bau, in denen das Dach kaum merklich durchscheint. So sind die Shader
## dafür schon übersetzt und der erste Wechsel in die Planung ruckelt nicht.
var _warm_up := 0


func _ready() -> void:
	rebuild()


func extend_south() -> void:
	south = minf(south + EXTENSION, MAX_SOUTH)
	rebuild()


static func outbound_lane(index: int) -> Rect2:
	return Rect2(OUTBOUND_GATES[index] - 1.5, -17.2, 3.0, 6.4)


static func inbound_slot(index: int) -> Vector3:
	return Vector3(-20.0 + (index % 6) * 2.0, 0, -15.9 if index < 6 else -12.7)


func floor_rect() -> Rect2:
	return Rect2(WEST, NORTH, EAST - WEST, south - NORTH)


## Blendet alles über Kopfhöhe aus: 0 = geschlossen, 1 = offen.
func set_open(amount: float) -> void:
	if _warm_up > 0:
		_warm_up -= 1
		amount = maxf(amount, 0.01)
	for node in _fading:
		node.transparency = amount
		node.visible = amount < 0.99


func rebuild() -> void:
	if _content:
		_content.queue_free()
	_fading.clear()
	_warm_up = 30
	_content = Node3D.new()
	add_child(_content)
	_build_floor()
	_build_walls()
	_build_columns_and_roof()
	_build_signs()
	_build_outside()
	var probe := ReflectionProbe.new()
	probe.size = Vector3(EAST - WEST + 1, HEIGHT + 1, south - NORTH + 1)
	probe.position = Vector3(0, HEIGHT / 2, (south + NORTH) / 2)
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.box_projection = true
	probe.intensity = 0.8
	_content.add_child(probe)


func _build_floor() -> void:
	var length := south - NORTH
	var middle := (south + NORTH) / 2
	var body := _body(Vector3(EAST - WEST + 0.6, 0.2, length + 0.6), Vector3(0, -0.1, middle))
	var geo := Geo.new()
	geo.box(_concrete(), Vector3(EAST - WEST + 0.6, 0.2, length + 0.6), Vector3.ZERO)
	geo.instance(body)

	var yellow := Geo.material(Color(1.0, 0.72, 0.0), 0.5)
	var lines := Geo.new()
	for column in 7:
		_line(lines, yellow, Vector2(-21 + column * 2, -17.2), Vector2(-21 + column * 2, -11.2))
	for z: float in [-17.2, -14.2, -11.2]:
		_line(lines, yellow, Vector2(-21, z), Vector2(-9, z))
	for index in OUTBOUND_GATES.size():
		var lane := outbound_lane(index)
		_line(lines, yellow, lane.position, Vector2(lane.position.x, lane.end.y))
		_line(lines, yellow, Vector2(lane.end.x, lane.position.y), lane.end)
		_line(lines, yellow, Vector2(lane.position.x, lane.end.y), lane.end)
	# Fahrweg vom Tor durch die Halle
	for x: float in [-2.5, 2.5]:
		_line(lines, yellow, Vector2(x, NORTH), Vector2(x, south - 1.0))
	var stack := Vector2(EMPTY_STACK.x, EMPTY_STACK.z)
	for side: float in [-0.8, 0.8]:
		_line(lines, yellow, stack + Vector2(side, -0.9), stack + Vector2(side, 0.9))
		_line(lines, yellow, stack + Vector2(-0.8, side * 1.125), stack + Vector2(0.8, side * 1.125))
	var instance := lines.instance(_content, "Lines")
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		var pallet := MeshInstance3D.new()
		pallet.mesh = Pallet.wood_mesh()
		pallet.position = EMPTY_STACK + Vector3(0, i * Pallet.SIZE.y, 0)
		_content.add_child(pallet)


func _build_walls() -> void:
	var length := south - NORTH
	var middle := (south + NORTH) / 2
	var width := EAST - WEST
	for x: float in [WEST - 0.15, EAST + 0.15]:
		_body(Vector3(0.3, HEIGHT, length + 0.6), Vector3(x, HEIGHT / 2, middle))
	_body(Vector3(width, HEIGHT, 0.3), Vector3(0, HEIGHT / 2, south + 0.15))
	var gate := DRIVE_GATE_WIDTH / 2
	for side: float in [-1.0, 1.0]:
		var part := EAST - gate
		_body(Vector3(part, HEIGHT, 0.3), Vector3(side * (gate + part / 2), HEIGHT / 2, NORTH - 0.15))
	_body(Vector3(DRIVE_GATE_WIDTH, HEIGHT - 4.5, 0.3), Vector3(0, (HEIGHT + 4.5) / 2, NORTH - 0.15))

	var panel := Geo.material(Color(0.8, 0.81, 0.8), 0.8)
	var plinth := Geo.material(Color(0.36, 0.39, 0.42), 0.85)
	var glass := Geo.material(Color(0.72, 0.86, 0.97), 0.1, 0.0, 1.1)
	var frame := Geo.material(Color(0.95, 0.72, 0.05), 0.5)
	var door := Geo.material(Color(0.62, 0.65, 0.68), 0.5, 0.2)
	var dark := Geo.material(Color(0.05, 0.05, 0.06), 0.9)
	var low := Geo.new()
	var high := Geo.new()
	for x: float in [WEST - 0.15, EAST + 0.15]:
		low.box(plinth, Vector3(0.34, 1.0, length + 0.6), Vector3(x, 0.5, middle))
		low.box(panel, Vector3(0.3, CUT - 1.0, length + 0.6), Vector3(x, (CUT + 1.0) / 2, middle))
		high.box(panel, Vector3(0.3, HEIGHT - CUT, length + 0.6), Vector3(x, (HEIGHT + CUT) / 2, middle))
		high.box(glass, Vector3(0.34, 1.1, length - 2), Vector3(x, 5.0, middle))
	low.box(plinth, Vector3(width, 1.0, 0.34), Vector3(0, 0.5, south + 0.15))
	low.box(panel, Vector3(width, CUT - 1.0, 0.3), Vector3(0, (CUT + 1.0) / 2, south + 0.15))
	high.box(panel, Vector3(width, HEIGHT - CUT, 0.3), Vector3(0, (HEIGHT + CUT) / 2, south + 0.15))
	for side: float in [-1.0, 1.0]:
		var part := EAST - gate
		var x := side * (gate + part / 2)
		low.box(plinth, Vector3(part, 1.0, 0.34), Vector3(x, 0.5, NORTH - 0.15))
		low.box(panel, Vector3(part, CUT - 1.0, 0.3), Vector3(x, (CUT + 1.0) / 2, NORTH - 0.15))
		high.box(panel, Vector3(part, HEIGHT - CUT, 0.3), Vector3(x, (HEIGHT + CUT) / 2, NORTH - 0.15))
		low.box(frame, Vector3(0.2, CUT, 0.44), Vector3(side * gate, CUT / 2, NORTH - 0.15))
		high.box(frame, Vector3(0.2, 4.6 - CUT, 0.44), Vector3(side * gate, (4.6 + CUT) / 2, NORTH - 0.15))
	high.box(panel, Vector3(DRIVE_GATE_WIDTH, HEIGHT - 4.5, 0.3), Vector3(0, (HEIGHT + 4.5) / 2, NORTH - 0.15))
	high.box(frame, Vector3(DRIVE_GATE_WIDTH, 0.2, 0.44), Vector3(0, 4.5, NORTH - 0.15))
	for x: float in INBOUND_GATES + OUTBOUND_GATES:
		low.box(door, Vector3(DOCK_WIDTH, CUT, 0.06), Vector3(x, CUT / 2, NORTH + 0.05))
		high.box(door, Vector3(DOCK_WIDTH, 0.9, 0.06), Vector3(x, CUT + 0.45, NORTH + 0.05))
		for i in 5:
			low.box(plinth, Vector3(DOCK_WIDTH, 0.02, 0.07), Vector3(x, 0.45 * (i + 1), NORTH + 0.055))
		for side: float in [-1.0, 1.0]:
			low.box(dark, Vector3(0.25, CUT, 0.2), Vector3(x + side * 1.6, CUT / 2, NORTH + 0.08))
			low.cylinder(frame, 0.09, 1.0, Vector3(x + side * 1.85, 0.5, NORTH + 0.5))
		high.box(dark, Vector3(DOCK_WIDTH + 0.5, 0.3, 0.2), Vector3(x, 3.4, NORTH + 0.08))
	low.instance(_content, "WallsLow").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fade(high.instance(_content, "WallsHigh"))


func _build_columns_and_roof() -> void:
	var white := Geo.material(Color(0.86, 0.86, 0.83), 0.8)
	var foot := Geo.material(Color(0.27, 0.29, 0.31), 0.85)
	var sheet := Geo.material(Color(0.58, 0.58, 0.56), 0.75)
	var pipe := Geo.material(Color(0.68, 0.7, 0.7), 0.4, 0.3)
	var black_pipe := Geo.material(Color(0.09, 0.09, 0.1), 0.5)
	var lamp := Geo.material(Color(1.0, 0.97, 0.9), 0.5, 0.0, 3.0)
	var skylight := Geo.material(Color(0.7, 0.86, 1.0), 0.3, 0.0, 1.8)
	var low := Geo.new()
	var high := Geo.new()
	var length := south - NORTH
	var middle := (south + NORTH) / 2
	var z := NORTH + 9.0
	while z < south - 1.0:
		for x: float in [-8.0, 8.0]:
			low.box(white, Vector3(0.45, CUT, 0.45), Vector3(x, CUT / 2, z), Vector3.ZERO, 0.03)
			low.box(foot, Vector3(0.55, 0.5, 0.55), Vector3(x, 0.25, z), Vector3.ZERO, 0.03)
			high.box(white, Vector3(0.45, HEIGHT - CUT, 0.45), Vector3(x, (HEIGHT + CUT) / 2, z), Vector3.ZERO, 0.03)
			_body(Vector3(0.5, HEIGHT, 0.5), Vector3(x, HEIGHT / 2, z))
		high.box(white, Vector3(EAST - WEST, 0.7, 0.4), Vector3(0, HEIGHT - 0.45, z), Vector3.ZERO, 0.03)
		z += 9.0
	for i in 7:
		high.box(white, Vector3(0.22, 0.4, length), Vector3(WEST + 3 + i * 7.0, HEIGHT - 0.2, middle))
	high.box(sheet, Vector3(EAST - WEST, 0.05, length), Vector3(0, HEIGHT + 0.1, middle))
	for i in int((EAST - WEST) / 0.5):
		high.box(sheet, Vector3(0.22, 0.07, length), Vector3(WEST + 0.25 + i * 0.5, HEIGHT + 0.05, middle))
	for i in 3:
		high.rod(pipe, 0.09, Vector3(-5.5 + i * 0.35, HEIGHT - 1.0, NORTH), Vector3(-5.5 + i * 0.35, HEIGHT - 1.0, south))
	high.rod(black_pipe, 0.06, Vector3(9.5, HEIGHT - 0.95, NORTH), Vector3(9.5, HEIGHT - 0.95, south))
	z = NORTH + 2.5
	while z < south - 1.0:
		for i in 6:
			high.box(lamp, Vector3(0.1, 0.05, 2.2), Vector3(-20.0 + i * 8.0, HEIGHT - 1.3, z))
		z += 4.0
	z = NORTH + 5.0
	while z < south - 2.0:
		for x: float in [-15.0, 1.5, 17.0]:
			high.box(skylight, Vector3(1.6, 0.06, 2.2), Vector3(x, HEIGHT, z))
		z += 9.0
	low.instance(_content, "ColumnsLow")
	_fade(high.instance(_content, "Roof"))


func _build_signs() -> void:
	var white := Geo.material(Color(0.95, 0.95, 0.93), 0.8)
	var wire := Geo.material(Color(0.75, 0.75, 0.75), 0.6)
	var plates := Geo.new()
	var names := {}
	for i in INBOUND_GATES.size():
		names[INBOUND_GATES[i]] = "WE %d" % (i + 1)
	for i in OUTBOUND_GATES.size():
		names[OUTBOUND_GATES[i]] = "WA %d" % (i + 1)
	for x: float in names:
		plates.box(white, Vector3(1.5, 0.7, 0.03), Vector3(x, 4.2, -11.0))
		_fade(Geo.sign_text(_content, names[x], Vector3(x, 4.2, -10.98), 0.5))
		plates.rod(wire, 0.008, Vector3(x, 4.5, -11), Vector3(x, HEIGHT, -11))
		var on_floor := Geo.sign_text(_content, names[x], Vector3(x, 0.012, -10.3), 0.8, Color(0.93, 0.7, 0.04))
		on_floor.rotation_degrees.x = -90
	# Platznummern an der Leine wie im Vorbild
	for row in 2:
		var z := 0.5 + row * 6.0
		plates.rod(wire, 0.006, Vector3(WEST, 5.0, z), Vector3(EAST, 5.0, z))
		for i in 15:
			var x := -21.0 + i * 3.0
			plates.box(white, Vector3(0.55, 0.36, 0.01), Vector3(x, 4.8, z))
			_fade(Geo.sign_text(_content, "09-%03d" % (row * 15 + i + 1), Vector3(x, 4.8, z + 0.01), 0.15))
	_fade(plates.instance(_content, "Signs"))
	var empty := Geo.sign_text(_content, "LEERPALETTEN", EMPTY_STACK + Vector3(0, 0.012, 1.3), 0.28, Color(0.93, 0.7, 0.04))
	empty.rotation_degrees.x = -90


func _build_outside() -> void:
	var asphalt := Geo.material(Color(0.2, 0.2, 0.21), 0.95)
	var trailer := Geo.material(Color(0.88, 0.89, 0.9), 0.4)
	var stripe := Geo.material(Color(0.1, 0.35, 0.5), 0.4)
	var tire := Geo.material(Color(0.04, 0.04, 0.045), 0.9)
	var geo := Geo.new()
	geo.box(asphalt, Vector3(64, 0.02, 34), Vector3(0, -0.012, NORTH - 17.4))
	for x: float in INBOUND_GATES + OUTBOUND_GATES:
		geo.box(trailer, Vector3(2.5, 2.8, 11), Vector3(x, 2.5, NORTH - 6.0), Vector3.ZERO, 0.05)
		geo.box(stripe, Vector3(2.52, 0.5, 11.02), Vector3(x, 1.5, NORTH - 6.0), Vector3.ZERO, 0.05)
		for side: float in [-1.0, 1.0]:
			for i in 3:
				geo.cylinder(tire, 0.5, 0.35, Vector3(x + side * 0.95, 0.5, NORTH - 2.6 - i * 1.2), Vector3(0, 0, 90))
		_body(Vector3(2.5, 3.9, 11), Vector3(x, 1.95, NORTH - 6.0))
	geo.instance(_content, "Outside")


func _concrete() -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.006
	noise.fractal_octaves = 5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.4, 0.395, 0.38))
	ramp.set_color(1, Color(0.5, 0.495, 0.475))
	var texture := NoiseTexture2D.new()
	texture.width = 512
	texture.height = 512
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	var result := StandardMaterial3D.new()
	result.albedo_texture = texture
	result.uv1_triplanar = true
	result.uv1_world_triplanar = true
	result.uv1_scale = Vector3.ONE * 0.11
	result.roughness = 0.24
	result.metallic_specular = 0.45
	return result


func _line(geo: Geo, mat: Material, from: Vector2, to: Vector2) -> void:
	var size := (to - from).abs() + Vector2(0.12, 0.12)
	var center := (from + to) / 2
	geo.box(mat, Vector3(size.x, 0.008, size.y), Vector3(center.x, 0.002, center.y))


func _body(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = at
	Geo.collider(body, size, Vector3.ZERO)
	_content.add_child(body)
	return body


func _fade(node: GeometryInstance3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fading.append(node)
