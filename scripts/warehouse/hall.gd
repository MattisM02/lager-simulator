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
const LAMP_ENERGY := 2.26
## So viele Leuchtenreihen fasst eine Lichtfläche höchstens zusammen.
const LAMP_ROWS := 5
const MAX_SOUTH := 52.0
const DRIVE_GATE_WIDTH := 5.0
## Mitte der Tore in der Nordwand: Wareneingang links, Warenausgang rechts.
const INBOUND_GATES: Array[float] = [-18.0, -12.0]
const OUTBOUND_GATES: Array[float] = [12.0, 18.0]
const DOCK_WIDTH := 3.0
## Bodenflächen (x/z), auf denen nicht gebaut werden darf.
const INBOUND_AREA := Rect2(-21.0, -17.2, 12.0, 6.0)
## Notausgänge: z in der West- und Ostwand, x in der Südwand. Innen und außen dieselbe Stelle.
const SIDE_EXITS: Array[float] = [-8.6, -4.0]
const SOUTH_EXITS: Array[float] = [-12.5, 10.0]
const FLOOR_INK := Color(0.05, 0.05, 0.06)
const EMPTY_STACK := Vector3(6.5, 0, -9.0)

var south := 12.0

var _content: Node3D
var _fading: Array[GeometryInstance3D] = []
## Die Teile der stehenden Halle; _fading sammelt beim Ausbau schon die der neuen.
var _shown_fading: Array[GeometryInstance3D] = []
var is_building := false
var _fixed_fading: Array[GeometryInstance3D] = []
## Bilder nach dem Bau, in denen das Dach kaum merklich durchscheint. So sind die Shader
## dafür schon übersetzt und der erste Wechsel in die Planung ruckelt nicht.
var _warm_up := 0


func _ready() -> void:
	var grounds := Grounds.new()
	add_child(grounds)
	_outdoor(grounds)
	# Hof und Ladestation ändern sich beim Ausbau nicht.
	_content = Node3D.new()
	add_child(_content)
	_build_outside()
	_outdoor(_content)
	_build_charging()
	_build_fixed_props()
	_fixed_fading = _fading.duplicate()
	_content = null
	rebuild()


## Baut die größere Halle über mehrere Bilder verteilt und tauscht sie am Ende aus.
func extend_south() -> void:
	south = minf(south + EXTENSION, MAX_SOUTH)
	await rebuild(true)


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
	for node in _shown_fading:
		node.transparency = amount
		node.visible = amount < 0.99


## Steht die Kamera in der geschlossenen Halle, sieht sie nur durch die Tore der Nordwand hinaus.
func sees_outside(camera: Camera3D) -> bool:
	var at := camera.global_position
	if at.y > HEIGHT or not floor_rect().has_point(Vector2(at.x, at.z)) or _shown_fading[0].transparency > 0.0:
		return true
	var gates := AABB(Vector3(INBOUND_GATES[0] - DOCK_WIDTH / 2, 0, NORTH - 0.5), Vector3(OUTBOUND_GATES[-1] - INBOUND_GATES[0] + DOCK_WIDTH, 4.8, 0.6))
	# Eigener Kegel: get_frustum() hinkt bei bewegter Kamera ein Bild hinterher. Leicht erweitert.
	var size := camera.get_viewport().get_visible_rect().size
	var up := deg_to_rad(camera.fov / 2.0 + 2.0)
	var side := atan(tan(up) * size.x / size.y)
	var basis := camera.global_basis.orthonormalized()
	for normal: Vector3 in [Vector3(cos(side), 0, sin(side)), Vector3(-cos(side), 0, sin(side)), Vector3(0, cos(up), sin(up)), Vector3(0, -cos(up), sin(up)), Vector3(0, 0, 1)]:
		var out := basis * normal
		if out.dot(gates.get_support(-out) - at) > 0.0:
			return false
	return true


func rebuild(spread := false) -> void:
	var old := _content
	is_building = true
	_fading = _fixed_fading.duplicate()
	_content = Node3D.new()
	for step: Callable in [_build_floor, _build_walls, _build_wall_fittings, _build_facade, _build_columns_and_roof,
			_build_signs, _build_lights, _build_sun_shield, _build_props, _build_probe]:
		if spread:
			await get_tree().process_frame
		step.call()
	if spread:
		await get_tree().process_frame
	add_child(_content)
	if old:
		old.queue_free()
	_shown_fading = _fading
	_warm_up = 30
	is_building = false


func _build_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.size = Vector3(EAST - WEST + 1, HEIGHT + 1, south - NORTH + 1)
	probe.position = Vector3(0, HEIGHT / 2, (south + NORTH) / 2)
	probe.interior = true
	probe.enable_shadows = true  # sonst scheint die Abendsonne durch die Wände in die Spiegelung
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.box_projection = true
	probe.intensity = 0.8
	probe.add_to_group("hall_probe")
	_content.add_child(probe)


func _build_floor() -> void:
	var length := south - NORTH
	var middle := (south + NORTH) / 2
	var body := _body(Vector3(EAST - WEST + 0.6, 0.2, length + 0.6), Vector3(0, -0.1, middle))
	var geo := Geo.new()
	geo.box(_floor_material(), Vector3(EAST - WEST + 0.6, 0.2, length + 0.6), Vector3.ZERO)
	geo.instance(body)

	var yellow := ShaderMaterial.new()
	yellow.shader = load("res://assets/shaders/floor_paint.gdshader")
	yellow.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	# Die Farben sind leicht durchsichtig: Ohne feste Reihenfolge wechselt, welche oben liegt.
	yellow.render_priority = -2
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
	# Farbfelder hinter der dunklen Bodenschrift
	for x: float in INBOUND_GATES + OUTBOUND_GATES:
		lines.box(yellow, Vector3(2.5, 0.008, 1.0), Vector3(x, 0.003, -10.45))
	lines.box(yellow, Vector3(1.68, 0.008, 0.34), EMPTY_STACK + Vector3(0, 0.003, 1.36))
	# Pfeile auf dem Fahrweg: rechts fahren
	var white := yellow.duplicate() as ShaderMaterial
	white.set_shader_parameter("color", Color(0.9, 0.9, 0.88))
	white.render_priority = -1
	var arrow := NORTH + 6.0
	while arrow < south - 3.0:
		for side: float in [-1.0, 1.0]:
			lines.box(white, Vector3(0.14, 0.008, 1.5), Vector3(side * 1.25, 0.003, arrow))
			for wing: float in [-1.0, 1.0]:
				lines.box(white, Vector3(0.14, 0.008, 0.7), Vector3(side * 1.25 + wing * 0.2, 0.003, arrow - side * 0.62), Vector3(0, wing * side * 40.0, 0))
		arrow += 12.0
	# Grüner Fußweg neben dem Fahrweg
	var green := yellow.duplicate() as ShaderMaterial
	green.set_shader_parameter("color", Color(0.06, 0.4, 0.17))
	green.render_priority = -3
	lines.box(green, Vector3(1.04, 0.008, length - 1.5), Vector3(3.35, 0.001, middle - 0.25))
	for x: float in [2.78, 3.92]:
		lines.box(white, Vector3(0.08, 0.008, length - 1.5), Vector3(x, 0.003, middle - 0.25))
	var walker := NORTH + 6.0
	while walker < south - 2.0:
		_walker(lines, white, Vector3(3.35, 0.003, walker))
		_floor_text("FUSSWEG", Vector3(3.35, 0, walker + 0.95), 0.24, Color(0.93, 0.93, 0.9))
		walker += 9.0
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

	var panel := Geo.textured("panel", Color(0.95, 0.955, 0.95), 0.5, 0.8, 0.0, true)
	var plinth := Geo.textured("concrete", Color(0.42, 0.45, 0.48), 0.35, 1.0, 0.0, true)
	var glass := Geo.material(Color(0.72, 0.86, 0.97), 0.1, 0.0, 1.1)
	var pane := Geo.material(Color(0.09, 0.13, 0.17), 0.08, 0.55)
	var bar := Geo.material(Color(0.5, 0.52, 0.54), 0.45, 0.6)
	var frame := Geo.paint(Color(1.0, 0.72, 0.03))
	var door := Geo.textured("shutter", Color(0.95, 0.97, 1.0), 0.5, 1.0, 0.1, true)
	var dark := Geo.material(Color(0.05, 0.05, 0.06), 0.9)
	var blue := Geo.paint(Color(0.03, 0.16, 0.42))
	var low := Geo.new()
	var high := Geo.new()
	for x: float in [WEST - 0.15, EAST + 0.15]:
		low.box(plinth, Vector3(0.34, 1.0, length + 0.6), Vector3(x, 0.5, middle))
		low.box(panel, Vector3(0.3, CUT - 1.0, length + 0.6), Vector3(x, (CUT + 1.0) / 2, middle))
		high.box(panel, Vector3(0.3, HEIGHT - CUT, length + 0.6), Vector3(x, (HEIGHT + CUT) / 2, middle))
		high.box(glass, Vector3(0.34, 1.1, length - 2), Vector3(x, 5.0, middle))
		# Außen spiegelt das Glas; Rahmen und Sprossen auf beiden Seiten, Regenrinne mit Fallrohren
		var out := signf(x)
		high.box(pane, Vector3(0.02, 1.1, length - 2), Vector3(x + out * 0.175, 5.0, middle))
		for edge: float in [-0.56, 0.56]:
			high.box(bar, Vector3(0.42, 0.07, length - 1.9), Vector3(x, 5.0 + edge, middle))
		var bars := roundi((length - 2) / 2.0)
		for i in bars + 1:
			high.box(bar, Vector3(0.4, 1.1, 0.06), Vector3(x, 5.0, middle + (length - 2) * (float(i) / bars - 0.5)))
		high.box(bar, Vector3(0.18, 0.16, length + 0.8), Vector3(x + out * 0.26, HEIGHT - 0.1, middle), Vector3.ZERO, 0.03)
		for i in 1 + int(length / 10.0):
			var z := NORTH + 0.6 + i * (length - 1.2) / int(length / 10.0)
			high.cylinder(bar, 0.06, HEIGHT - CUT, Vector3(x + out * 0.24, (HEIGHT + CUT) / 2, z), Vector3.ZERO, -1.0, 8)
			low.cylinder(bar, 0.06, CUT, Vector3(x + out * 0.24, CUT / 2, z), Vector3.ZERO, -1.0, 8)
		low.box(blue, Vector3(0.33, 0.28, length + 0.6), Vector3(x, 1.14, middle))
	low.box(plinth, Vector3(width, 1.0, 0.34), Vector3(0, 0.5, south + 0.15))
	low.box(blue, Vector3(width, 0.28, 0.33), Vector3(0, 1.14, south + 0.15))
	low.box(panel, Vector3(width, CUT - 1.0, 0.3), Vector3(0, (CUT + 1.0) / 2, south + 0.15))
	high.box(panel, Vector3(width, HEIGHT - CUT, 0.3), Vector3(0, (HEIGHT + CUT) / 2, south + 0.15))
	# Nordwand: Stücke zwischen den Öffnungen, darüber Stürze
	var openings: Array[Vector2] = [Vector2(-gate, gate)]
	for x: float in INBOUND_GATES + OUTBOUND_GATES:
		openings.append(Vector2(x - DOCK_WIDTH / 2, x + DOCK_WIDTH / 2))
	openings.sort()
	var from := WEST
	for opening: Vector2 in openings + [Vector2(EAST, EAST)]:
		var part := opening.x - from
		var x := from + part / 2
		low.box(plinth, Vector3(part, 1.0, 0.34), Vector3(x, 0.5, NORTH - 0.15))
		low.box(blue, Vector3(part, 0.28, 0.33), Vector3(x, 1.14, NORTH - 0.15))
		low.box(panel, Vector3(part, CUT - 1.0, 0.3), Vector3(x, (CUT + 1.0) / 2, NORTH - 0.15))
		high.box(panel, Vector3(part, HEIGHT - CUT, 0.3), Vector3(x, (HEIGHT + CUT) / 2, NORTH - 0.15))
		from = opening.y
	for side: float in [-1.0, 1.0]:
		low.box(frame, Vector3(0.2, CUT, 0.44), Vector3(side * gate, CUT / 2, NORTH - 0.15))
		high.box(frame, Vector3(0.2, 4.6 - CUT, 0.44), Vector3(side * gate, (4.6 + CUT) / 2, NORTH - 0.15))
	high.box(panel, Vector3(DRIVE_GATE_WIDTH, HEIGHT - 4.5, 0.3), Vector3(0, (HEIGHT + 4.5) / 2, NORTH - 0.15))
	high.box(frame, Vector3(DRIVE_GATE_WIDTH, 0.2, 0.44), Vector3(0, 4.5, NORTH - 0.15))
	var steel := Geo.textured("paint", Color(0.55, 0.57, 0.6), 1.2, 0.8, 0.8)
	for x: float in INBOUND_GATES + OUTBOUND_GATES:
		high.box(panel, Vector3(DOCK_WIDTH, HEIGHT - 3.2, 0.3), Vector3(x, (HEIGHT + 3.2) / 2, NORTH - 0.15))
		# Hochgefahrenes Rolltor mit Kasten und Schienen, Überladeblech, Ampel
		high.box(door, Vector3(DOCK_WIDTH, 0.5, 0.06), Vector3(x, 3.0, NORTH + 0.05))
		high.box(dark, Vector3(DOCK_WIDTH + 0.6, 0.45, 0.42), Vector3(x, 3.5, NORTH + 0.22), Vector3.ZERO, 0.05)
		low.box(steel, Vector3(2.2, 0.03, 1.9), Vector3(x, 0.012, NORTH - 0.1))
		for i in 2:
			low.box(frame, Vector3(0.12, 0.034, 1.9), Vector3(x + (i * 2 - 1) * 1.04, 0.012, NORTH - 0.1))
		for side: float in [-1.0, 1.0]:
			low.box(dark, Vector3(0.14, CUT, 0.14), Vector3(x + side * 1.57, CUT / 2, NORTH + 0.07))
			high.box(dark, Vector3(0.14, 3.3 - CUT, 0.14), Vector3(x + side * 1.57, (3.3 + CUT) / 2, NORTH + 0.07))
			low.cylinder(frame, 0.09, 1.0, Vector3(x + side * 1.85, 0.5, NORTH + 0.5))
			low.cylinder(dark, 0.092, 0.14, Vector3(x + side * 1.85, 0.72, NORTH + 0.5))
		low.box(dark, Vector3(0.16, 0.36, 0.1), Vector3(x + 1.95, 1.75, NORTH + 0.05), Vector3.ZERO, 0.02)
		low.sphere(Geo.material(Color(0.05, 1.0, 0.3), 0.3, 0.0, 2.5), 0.05, Vector3(x + 1.95, 1.66, NORTH + 0.1), Vector3(1, 1, 0.4))
		low.sphere(Geo.material(Color(0.25, 0.02, 0.02), 0.3), 0.05, Vector3(x + 1.95, 1.84, NORTH + 0.1), Vector3(1, 1, 0.4))
	low.instance(_content, "WallsLow").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fade(high.instance(_content, "WallsHigh"))


## Was an den Längswänden hängt: Kabelbahn, Sprinklerrohr, Heizlüfter, Wandhydranten,
## Verbandskästen, Schaltkästen und die gemalten Bereichsbuchstaben.
func _build_wall_fittings() -> void:
	var steel := Geo.material(Color(0.6, 0.62, 0.64), 0.4, 0.7)
	var gray := Geo.material(Color(0.7, 0.71, 0.71), 0.5)
	var dark := Geo.material(Color(0.07, 0.07, 0.08), 0.7)
	var red := Geo.paint(Color(0.75, 0.04, 0.03))
	var green := Geo.paint(Color(0.02, 0.45, 0.22))
	var white := Geo.material(Color(0.92, 0.92, 0.9), 0.6)
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var low := Geo.new()
	var high := Geo.new()
	var length := south - NORTH
	var middle := (south + NORTH) / 2
	for side: float in [-1.0, 1.0]:
		# x-Achse: Abstand zur Wand
		var at := func(depth: float, y: float, z: float) -> Vector3: return Vector3(side * (EAST - depth), y, z)
		high.box(steel, Vector3(0.24, 0.015, length - 0.4), at.call(0.14, 4.1, middle))
		for edge: float in [0.02, 0.26]:
			high.box(steel, Vector3(0.012, 0.08, length - 0.4), at.call(edge, 4.14, middle))
		for i in 4:
			high.rod([dark, gray, dark, red][i], 0.016, at.call(0.07 + i * 0.045, 4.125, NORTH + 0.3), at.call(0.07 + i * 0.045, 4.125, south - 0.3), 6)
		high.rod(red, 0.045, at.call(0.12, 3.82, NORTH + 0.1), at.call(0.12, 3.82, south - 0.1))
		for i in int(length / 2.5):
			var z := NORTH + 1.2 + i * 2.5
			high.box(steel, Vector3(0.26, 0.03, 0.04), at.call(0.13, 4.08, z))
			high.box(steel, Vector3(0.14, 0.04, 0.03), at.call(0.07, 3.76, z))
			high.cylinder(red, 0.06, 0.05, at.call(0.12, 3.82, z + 1.25), Vector3(90, 0, 0), -1.0, 10)
		# Heizlüfter blasen schräg in die Halle
		var heater := NORTH + 8.0
		while heater < south - 1.0:
			high.box(gray, Vector3(0.42, 0.72, 0.86), at.call(0.36, 3.2, heater), Vector3.ZERO, 0.04)
			high.box(dark, Vector3(0.02, 0.56, 0.7), at.call(0.575, 3.2, heater))
			for i in 7:
				high.box(gray, Vector3(0.05, 0.012, 0.7), at.call(0.59, 2.96 + i * 0.08, heater), Vector3(0, 0, side * 30))
			high.box(steel, Vector3(0.3, 0.04, 0.05), at.call(0.15, 3.6, heater))
			for i: float in [-0.25, 0.25]:
				high.rod(steel, 0.025, at.call(0.2, 3.5, heater + i), at.call(0.2, 4.1, heater + i), 8)
			heater += 14.0
		var letter := NORTH + 3.6
		while letter < south - 1.0:
			var label := Geo.sign_text(_content, "A" if side < 0 else "B", at.call(0.012, 3.05, letter), 1.7, Color(0.03, 0.16, 0.42), -side * 90.0)
			label.shaded = true
			_fade(label)
			letter += 14.0
		# Leitung mit Schaltkasten
		for z: float in ([-9.5, 6.0] if side < 0 else [-7.0, 10.9]) + [20.5, 30.5, 40.5, 50.5]:
			if z < south - 0.5:
				high.rod(gray, 0.018, at.call(0.02, CUT, z), at.call(0.02, 4.1, z), 6)
				low.rod(gray, 0.018, at.call(0.02, 1.5, z), at.call(0.02, CUT, z), 6)
				low.box(gray, Vector3(0.1, 0.3, 0.2), at.call(0.05, 1.5, z), Vector3.ZERO, 0.015)
				low.box(dark, Vector3(0.012, 0.05, 0.05), at.call(0.105, 1.55, z))
		for z: float in [-14.0, 16.0, 26.0, 36.0, 46.0]:
			if z > south - 2.0:
				continue
			# Wandhydrant mit Schild
			low.box(red, Vector3(0.2, 0.8, 0.74), at.call(0.1, 1.5, z), Vector3.ZERO, 0.015)
			low.box(dark, Vector3(0.006, 0.7, 0.008), at.call(0.203, 1.5, z - 0.33))
			low.box(steel, Vector3(0.03, 0.12, 0.03), at.call(0.21, 1.5, z + 0.28), Vector3.ZERO, 0.008)
			low.box(red, Vector3(0.012, 0.28, 0.28), at.call(0.008, 2.14, z), Vector3.ZERO, 0.003)
			low.ring(white, 0.065, 0.014, at.call(0.012, 2.15, z), Vector3(0, 0, 90))
			low.box(white, Vector3(0.012, 0.025, 0.1), at.call(0.012, 2.06, z + 0.05))
			# Verbandskasten
			low.box(green, Vector3(0.16, 0.42, 0.42), at.call(0.08, 1.52, z + 1.3), Vector3.ZERO, 0.015)
			low.box(green, Vector3(0.012, 0.28, 0.28), at.call(0.008, 2.14, z + 1.3), Vector3.ZERO, 0.003)
			for spot in [[0.162, 1.52, 0.2], [0.014, 2.14, 0.17]]:
				low.box(white, Vector3(0.006, spot[2], spot[2] * 0.32), at.call(spot[0], spot[1], z + 1.3))
				low.box(white, Vector3(0.006, spot[2] * 0.32, spot[2]), at.call(spot[0], spot[1], z + 1.3))
		# Schaltschrank in der Nordecke
		low.box(gray, Vector3(0.28, 1.9, 0.9), at.call(0.14, 1.0, NORTH + 1.4), Vector3.ZERO, 0.02)
		low.box(dark, Vector3(0.006, 1.8, 0.01), at.call(0.283, 1.0, NORTH + 1.4))
		low.box(yellow, Vector3(0.006, 0.16, 0.16), at.call(0.283, 1.6, NORTH + 1.62), Vector3.ZERO)
		low.box(dark, Vector3(0.03, 0.14, 0.025), at.call(0.295, 1.05, NORTH + 1.36), Vector3.ZERO, 0.006)
	_inner_door(low, Vector3(WEST + 0.02, 0, SIDE_EXITS[0]), 90.0)
	_inner_door(low, Vector3(EAST - 0.02, 0, SIDE_EXITS[1]), -90.0)
	for x: float in SOUTH_EXITS:
		_inner_door(low, Vector3(x, 0, south - 0.02), 180.0)
	_indoor(low.instance(_content, "FittingsLow")).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fade(_indoor(high.instance(_content, "FittingsHigh")))


## Außenseite der Längswände und der Südwand: Kiesstreifen, Fassadenfugen, Notausgänge,
## Klimageräte, Steigleiter und das Firmenschild.
## Verwitterte Außenhaut, knapp vor den Wandquadern, damit die Halle innen hell bleibt.
func _outer_skin(low: Geo, high: Geo) -> void:
	const GAP := 0.306
	var skin := ShaderMaterial.new()
	skin.shader = load("res://assets/shaders/facade.gdshader")
	skin.set_shader_parameter("panel_diff", load("res://assets/textures/panel_diff.jpg"))
	skin.set_shader_parameter("panel_nor", load("res://assets/textures/panel_nor.jpg"))
	skin.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	skin.set_shader_parameter("top", HEIGHT)
	var piece := func(size: float, at: Vector3, turn: float, bottom: float) -> void:
		if bottom < CUT:
			low.sheet(skin, Vector2(size, CUT - bottom), at + Vector3(0, (CUT + bottom) / 2, 0), Vector3(0, turn, 0))
		var from := maxf(bottom, CUT)
		high.sheet(skin, Vector2(size, HEIGHT - from), at + Vector3(0, (HEIGHT + from) / 2, 0), Vector3(0, turn, 0))
	var length := south - NORTH + 0.6
	for side: float in [-1.0, 1.0]:
		piece.call(length, Vector3(side * (EAST + GAP), 0, (south + NORTH) / 2), side * 90.0, 1.0)
	piece.call(EAST - WEST + 0.6, Vector3(0, 0, south + GAP), 0.0, 1.0)
	# Nordseite: zwischen den Toren bis zum Sockel, darüber nur der Sturz
	var gates: Array[Vector3] = [Vector3(0, DRIVE_GATE_WIDTH / 2, 4.5)]
	for x: float in INBOUND_GATES + OUTBOUND_GATES:
		gates.append(Vector3(x, DOCK_WIDTH / 2, 3.2))
	gates.sort()
	var from := WEST - 0.3
	for gate: Vector3 in gates + [Vector3(EAST + 0.3, 0, 0)]:
		var to := gate.x - gate.y
		piece.call(to - from, Vector3((from + to) / 2, 0, NORTH - GAP), 180.0, 1.0)
		if gate.y > 0.0:
			piece.call(gate.y * 2, Vector3(gate.x, 0, NORTH - GAP), 180.0, gate.z)
		from = gate.x + gate.y


func _build_facade() -> void:
	var gravel := Geo.textured("concrete", Color(0.62, 0.6, 0.56), 1.6, 1.0, 0.0, true)
	var curb := Geo.textured("concrete", Color(0.75, 0.75, 0.73), 0.5, 1.0, 0.0, true)
	var bar := Geo.material(Color(0.5, 0.52, 0.54), 0.45, 0.6)
	var gray := Geo.material(Color(0.72, 0.73, 0.73), 0.5)
	var dark := Geo.material(Color(0.06, 0.06, 0.07), 0.7)
	var blue := Geo.paint(Color(0.03, 0.16, 0.42))
	var glow := Geo.material(Color(1.0, 0.86, 0.6), 0.5, 0.0, 2.5)
	var low := Geo.new()
	var high := Geo.new()
	var length := south - NORTH
	var middle := (south + NORTH) / 2
	var width := EAST - WEST
	_outer_skin(low, high)
	for side: float in [-1.0, 1.0]:
		var wall := side * (EAST + 0.3)
		low.box(gravel, Vector3(0.6, 0.06, length + 1.2), Vector3(wall + side * 0.3, 0.0, middle + 0.3))
		low.box(curb, Vector3(0.08, 0.1, length + 1.3), Vector3(wall + side * 0.64, 0.01, middle + 0.35))
		_exit_door(low, high, Vector3(wall, 0, SIDE_EXITS[0 if side < 0 else 1]), side * 90.0)
		high.box(blue, Vector3(0.36, 0.3, 0.36), Vector3(side * (EAST + 0.2), HEIGHT - 0.1, south + 0.2))
	var back := south + 0.3
	low.box(gravel, Vector3(width + 1.8, 0.06, 0.6), Vector3(0, 0.0, back + 0.3))
	low.box(curb, Vector3(width + 1.9, 0.1, 0.08), Vector3(0, 0.01, back + 0.64))
	high.box(blue, Vector3(width + 0.7, 0.3, 0.1), Vector3(0, HEIGHT - 0.1, back + 0.03), Vector3.ZERO, 0.02)
	for i in 9:
		var x := WEST + i * 6.0
		low.box(bar, Vector3(0.09, CUT, 0.04), Vector3(x, CUT / 2, back + 0.02))
		high.box(bar, Vector3(0.09, HEIGHT - CUT - 0.2, 0.04), Vector3(x, (HEIGHT + CUT) / 2 - 0.1, back + 0.02))
	for x: float in SOUTH_EXITS:
		_exit_door(low, high, Vector3(x, 0, back), 0.0)
	_fade(Geo.sign_text(_content, "NORDHUB", Vector3(0, 5.2, back + 0.06), 1.5, Color(0.03, 0.16, 0.42)))
	# Klimageräte auf Sockeln, Leitungen an der Wand hinauf
	for i in 3:
		var at := Vector3(-9.6 + i * 1.7, 0, back + 0.62)
		low.box(curb, Vector3(1.4, 0.16, 0.8), at + Vector3(0, 0.06, 0), Vector3.ZERO, 0.02)
		low.box(gray, Vector3(1.2, 1.1, 0.55), at + Vector3(0, 0.71, 0), Vector3.ZERO, 0.03)
		low.cylinder(dark, 0.42, 0.02, at + Vector3(-0.12, 0.72, 0.275), Vector3(90, 0, 0), -1.0, 24)
		for r: float in [0.14, 0.28, 0.42]:
			low.ring(gray, r, 0.012, at + Vector3(-0.12, 0.72, 0.295), Vector3(90, 0, 0))
		for turn: float in [0.0, 90.0]:
			low.box(gray, Vector3(0.84, 0.014, 0.014), at + Vector3(-0.12, 0.72, 0.295), Vector3(0, 0, turn))
		low.rod(dark, 0.03, at + Vector3(0.5, 0.9, -0.5), at + Vector3(0.5, CUT, -0.5), 8)
		high.rod(dark, 0.03, at + Vector3(0.5, CUT, -0.5), at + Vector3(0.5, 3.2, -0.5), 8)
		_body(Vector3(1.4, 1.3, 0.8), at + Vector3(0, 0.65, 0))
	# Steigleiter mit Rückenschutz
	var ladder := Vector3(8.0, 0, back + 0.22)
	for side: float in [-0.25, 0.25]:
		high.box(bar, Vector3(0.05, HEIGHT + 0.9 - CUT, 0.03), ladder + Vector3(side, (HEIGHT + 0.9 + CUT) / 2, 0))
	for i in 17:
		high.rod(bar, 0.014, ladder + Vector3(-0.25, CUT + 0.1 + i * 0.28, 0), ladder + Vector3(0.25, CUT + 0.1 + i * 0.28, 0), 6)
	for i in 6:
		high.ring(bar, 0.36, 0.018, ladder + Vector3(0, 2.7 + i * 0.85, 0.3))
	for turn: float in [-60.0, 0.0, 60.0]:
		var out := Vector3(sin(deg_to_rad(turn)) * 0.36, 0, 0.3 + cos(deg_to_rad(turn)) * 0.36)
		high.rod(bar, 0.012, ladder + out + Vector3(0, 2.7, 0), ladder + out + Vector3(0, 6.95, 0), 6)
	for x: float in [-21.0, -4.0, 4.0, 21.0]:
		high.box(dark, Vector3(0.34, 0.1, 0.3), Vector3(x, 3.6, back + 0.15), Vector3.ZERO, 0.02)
		high.box(glow, Vector3(0.26, 0.012, 0.22), Vector3(x, 3.545, back + 0.15))
	var near := low.instance(_content, "FacadeLow")
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	near.layers = Layers.OUTDOOR
	var far := high.instance(_content, "FacadeHigh")
	far.layers = Layers.OUTDOOR
	_fade(far)


## Innenseite eines Notausgangs mit Querstange und gelb schraffierter Freifläche davor.
func _inner_door(low: Geo, at: Vector3, yaw: float) -> void:
	var leaf := Geo.material(Color(0.8, 0.81, 0.8), 0.5)
	var frame := Geo.material(Color(0.36, 0.38, 0.4), 0.5, 0.4)
	var dark := Geo.material(Color(0.06, 0.06, 0.07), 0.6)
	var green := Geo.paint(Color(0.02, 0.5, 0.24))
	var white := Geo.material(Color(0.92, 0.92, 0.9), 0.6)
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var turn := Vector3(0, yaw, 0)
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	var put := func(x: float, y: float, z: float) -> Vector3: return at + basis * Vector3(x, y, z)
	low.box(frame, Vector3(1.2, 2.2, 0.06), put.call(0, 1.1, 0.02), turn)
	low.box(leaf, Vector3(1.04, 2.1, 0.05), put.call(0, 1.06, 0.045), turn, 0.01)
	low.box(frame, Vector3(1.04, 0.22, 0.006), put.call(0, 0.13, 0.072), turn)
	# Querstange: draufdrücken, Tür auf
	low.rod(green, 0.022, put.call(-0.44, 1.05, 0.14), put.call(0.44, 1.05, 0.14))
	for x: float in [-0.44, 0.44]:
		low.box(dark, Vector3(0.07, 0.16, 0.11), put.call(x, 1.05, 0.1), turn, 0.012)
	low.box(dark, Vector3(0.3, 0.06, 0.06), put.call(-0.3, 2.04, 0.09), turn, 0.01)
	low.box(green, Vector3(0.34, 0.17, 0.006), put.call(0, 1.62, 0.073), turn)
	low.box(white, Vector3(0.12, 0.11, 0.008), put.call(-0.08, 1.62, 0.074), turn)
	low.box(white, Vector3(0.1, 0.022, 0.008), put.call(0.07, 1.62, 0.074), turn)
	for i in 5:
		low.box(yellow, Vector3(0.09, 0.006, 1.0), put.call(-0.5 + i * 0.25, 0.002, 0.62), turn + Vector3(0, 30, 0))


## Stahltür mit Vordach und Lampe. yaw 0 zeigt nach Süden, 90 nach Osten.
func _exit_door(low: Geo, high: Geo, at: Vector3, yaw: float) -> void:
	var leaf := Geo.paint(Color(0.16, 0.2, 0.25))
	var frame := Geo.material(Color(0.5, 0.52, 0.54), 0.45, 0.6)
	var step := Geo.textured("concrete", Color(0.75, 0.75, 0.73), 0.5, 1.0, 0.0, true)
	var steel := Geo.material(Color(0.75, 0.76, 0.78), 0.3, 0.9)
	var glow := Geo.material(Color(1.0, 0.86, 0.6), 0.5, 0.0, 2.5)
	var turn := Vector3(0, yaw, 0)
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	var put := func(x: float, y: float, z: float) -> Vector3: return at + basis * Vector3(x, y, z)
	low.box(step, Vector3(1.6, 0.12, 0.9), put.call(0, 0.03, 0.45), turn, 0.02)
	low.box(frame, Vector3(1.2, 2.2, 0.06), put.call(0, 1.18, 0.02), turn)
	low.box(leaf, Vector3(1.04, 2.08, 0.05), put.call(0, 1.13, 0.05), turn, 0.01)
	low.box(steel, Vector3(0.05, 0.2, 0.02), put.call(0.42, 1.12, 0.08), turn)
	low.rod(steel, 0.012, put.call(0.42, 1.16, 0.12), put.call(0.29, 1.16, 0.12), 8)
	for y: float in [0.4, 1.13, 1.86]:
		low.cylinder(steel, 0.018, 0.12, put.call(-0.53, y, 0.08), Vector3.ZERO, -1.0, 8)
	high.box(frame, Vector3(1.7, 0.06, 0.85), put.call(0, 2.62, 0.42), turn, 0.01)
	high.box(glow, Vector3(0.5, 0.03, 0.12), put.call(0, 2.58, 0.3), turn)


func _build_columns_and_roof() -> void:
	var white := Geo.textured("concrete", Color(0.95, 0.95, 0.92), 0.3, 1.0, 0.0, true)
	var foot := Geo.textured("concrete", Color(0.3, 0.32, 0.34), 0.5, 1.0, 0.0, true)
	var sheet := Geo.material(Color(0.86, 0.87, 0.86), 0.75)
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
	# Abschluss zwischen Wand und Trapezblech, sonst blitzt der Himmel durch
	for x: float in [WEST - 0.05, EAST + 0.05]:
		high.box(sheet, Vector3(0.2, 0.3, length + 0.4), Vector3(x, HEIGHT, middle))
	for edge: float in [NORTH - 0.05, south + 0.05]:
		high.box(sheet, Vector3(EAST - WEST + 0.4, 0.3, 0.2), Vector3(0, HEIGHT, edge))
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
	low.instance(_content, "ColumnsLow").layers = Layers.INDOOR
	_fade(_indoor(high.instance(_content, "Roof")))


## Schrift auf dem Boden, von Süden lesbar.
func _floor_text(text: String, at: Vector3, height: float, color: Color) -> void:
	var label := Geo.sign_text(_content, text, at + Vector3(0, 0.014, 0), height, color)
	label.rotation_degrees.x = -90
	label.render_priority = 1
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Fußgänger-Zeichen, rund 1,3 m hoch: Kopf, Rumpf, Arme und Beine im Schritt.
func _walker(geo: Geo, paint: Material, at: Vector3) -> void:
	geo.cylinder(paint, 0.1, 0.008, at + Vector3(0.02, 0, -0.54))
	for limb: Array in [
		[Vector2(0.0, -0.38), Vector2(0.0, 0.08), 0.17],
		[Vector2(0.03, -0.36), Vector2(0.21, -0.14), 0.065], [Vector2(0.21, -0.14), Vector2(0.31, -0.04), 0.06],
		[Vector2(-0.03, -0.36), Vector2(-0.2, -0.16), 0.065], [Vector2(-0.2, -0.16), Vector2(-0.24, 0.02), 0.06],
		[Vector2(0.03, 0.05), Vector2(0.13, 0.32), 0.085], [Vector2(0.13, 0.32), Vector2(0.2, 0.62), 0.075],
		[Vector2(-0.03, 0.05), Vector2(-0.09, 0.33), 0.085], [Vector2(-0.09, 0.33), Vector2(-0.27, 0.58), 0.075],
	]:
		var from: Vector2 = limb[0]
		var to: Vector2 = limb[1]
		var middle := (from + to) / 2
		geo.box(paint, Vector3(limb[2], 0.008, from.distance_to(to) + 0.04), at + Vector3(middle.x, 0, middle.y),
				Vector3(0, rad_to_deg(atan2(to.x - from.x, to.y - from.y)), 0))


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
		for face: float in [-1.0, 1.0]:
			_fade(Geo.sign_text(_content, names[x], Vector3(x, 4.2, -11.0 + face * 0.02), 0.5, Color(0.08, 0.1, 0.16), 0.0 if face > 0 else 180.0))
		plates.rod(wire, 0.008, Vector3(x, 4.5, -11), Vector3(x, HEIGHT, -11))
		_floor_text(names[x], Vector3(x, 0, -10.45), 0.95, FLOOR_INK)
	# Bereiche an den Stützen, Hallenschild an der Südwand
	var blue := Geo.paint(Color(0.03, 0.2, 0.52))
	var row_z := NORTH + 9.0
	var number := 1
	while row_z < south - 1.0:
		for side: float in [-1.0, 1.0]:
			plates.box(blue, Vector3(0.85, 0.85, 0.5), Vector3(side * 8.0, 3.5, row_z), Vector3.ZERO, 0.02)
			for face: float in [-1.0, 1.0]:
				_fade(Geo.sign_text(_content, "%s%d" % ["A" if side < 0 else "B", number],
						Vector3(side * 8.0, 3.5, row_z + face * 0.262), 0.52, Color.WHITE, 0.0 if face > 0 else 180.0))
		number += 1
		row_z += 9.0
	plates.box(blue, Vector3(9.0, 1.7, 0.06), Vector3(-6, 4.7, south - 0.04), Vector3.ZERO, 0.02)
	_fade(Geo.sign_text(_content, "NORDHUB", Vector3(-7.6, 4.7, south - 0.08), 0.95, Color.WHITE, 180.0))
	_fade(Geo.sign_text(_content, "HALLE 09", Vector3(-3.4, 4.7, south - 0.08), 0.5, Color(1.0, 0.75, 0.1), 180.0))
	# Platznummern an der Leine wie im Vorbild
	for row in 2:
		var z := 0.5 + row * 6.0
		plates.rod(wire, 0.006, Vector3(WEST, 5.0, z), Vector3(EAST, 5.0, z))
		for i in 15:
			var x := -21.0 + i * 3.0
			plates.box(white, Vector3(0.55, 0.36, 0.01), Vector3(x, 4.8, z))
			for face: float in [-1.0, 1.0]:
				_fade(Geo.sign_text(_content, "09-%03d" % (row * 15 + i + 1), Vector3(x, 4.8, z + face * 0.01), 0.15,
						Color(0.08, 0.1, 0.16), 0.0 if face > 0 else 180.0))
	_fade(_indoor(plates.instance(_content, "Signs")))
	_floor_text("LEERPALETTEN", EMPTY_STACK + Vector3(0, 0, 1.36), 0.21, FLOOR_INK)


func _build_outside() -> void:
	var asphalt := Geo.asphalt()
	var concrete := Geo.textured("concrete", Color(0.7, 0.7, 0.68), 0.3, 1.0, 0.0, true)
	var line := Geo.material(Color(0.85, 0.85, 0.82), 0.8)
	var geo := Geo.new()
	geo.box(asphalt, Vector3(74, 0.02, 40), Vector3(0, -0.014, NORTH - 20.3))
	for i in 9:
		geo.box(line, Vector3(0.12, 0.004, 13), Vector3(-24 + i * 6.0, 0.0, NORTH - 7.0))
	for i in 12:
		geo.box(line, Vector3(2.6, 0.004, 0.14), Vector3(-33 + i * 6.0, 0.0, NORTH - 27.0))
	# Bordstein rund um den Hof
	geo.box(concrete, Vector3(74.4, 0.16, 0.2), Vector3(0, 0.05, NORTH - 40.4))
	for side: float in [-1.0, 1.0]:
		geo.box(concrete, Vector3(0.2, 0.16, 40), Vector3(side * 37.1, 0.05, NORTH - 20.3))
	# Schatten werfen einfache Formen: In den Schattenkarten kostet jedes Dreieck mehrfach.
	var shade := Geo.new()
	var color := 0
	for x: float in INBOUND_GATES + OUTBOUND_GATES:
		_truck_shade(shade, x)
		_truck(geo, x, [Color(0.1, 0.3, 0.55), Color(0.75, 0.1, 0.06), Color(0.8, 0.8, 0.79), Color(0.07, 0.34, 0.19)][color])
		for side: float in [-1.0, 1.0]:
			var label := Geo.sign_text(_content, ["NORDHUB", "FRUCHTEXPRESS", "AGRARLINIE", "GRÜNTAL"][color],
					Vector3(x + side * 1.43, 1.98, NORTH - 6.0), 0.95, Color(0.12, 0.2, 0.32) if color == 2 else Color(0.95, 0.95, 0.93), side * 90.0)
			label.shaded = true
		# Firmenname am Hochdach (es ist um 36 Grad geneigt) und Kennzeichen
		var front := NORTH - 16.3
		var roof := Geo.sign_text(_content, ["NORDHUB", "FRUCHTEXPRESS", "AGRARLINIE", "GRÜNTAL"][color], Vector3(x, 3.31, front + 0.385), 0.225,
				Color(0.12, 0.2, 0.32) if color == 2 else Color(0.95, 0.95, 0.93), 180.0)
		roof.rotation_degrees.x = -36.0
		roof.shaded = true
		var plate := Geo.sign_text(_content, ["NH·LK 101", "FX·P 2207", "AL·T 418", "GT·K 93"][color], Vector3(x, 0.86, front - 0.137), 0.1, Color(0.05, 0.05, 0.06), 180.0)
		plate.shaded = true
		for text: Label3D in [roof, plate]:
			text.visibility_range_end = 45.0
		color += 1
		_body(Vector3(2.84, 3.9, 17), Vector3(x, 1.95, NORTH - 9.0))
	geo.instance(_content, "Outside", true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.instance(_content, "OutsideShade").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	# Der Himmel spiegelt sich nur draußen; sonst scheint die Sonne durch die Wände auf den Boden.
	var yard := ReflectionProbe.new()
	yard.size = Vector3(150, 30, 100)
	yard.position = Vector3(0, 10, NORTH - 50.5)
	yard.origin_offset = Vector3(0, -6, 30)
	yard.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_content.add_child(yard)
	_build_front_signs()

	# Zaun mit alpha-gestanzten Gitterfeldern
	var fence := Geo.new()
	var post := Geo.paint(Color(0.12, 0.3, 0.2))
	var grid := _fence_material()
	for i in 31:
		fence.box(post, Vector3(0.06, 2.1, 0.06), Vector3(-37.5 + i * 2.5, 1.05, NORTH - 41.2))
	fence.sheet(grid, Vector2(75, 2.0), Vector3(0, 1.02, NORTH - 41.2))
	for i in 9:
		_model("shrub_03", Vector3(-34 + i * 8.5, 0, NORTH - 42.4), i * 77.0, 2.6 + (i % 3) * 0.5)
	for i in 4:
		_model("street_lamp_01", Vector3(-30 + i * 20.0, 0, NORTH - 39.6), 0.0, 1.7)
	for i in 4:
		_model("concrete_road_barrier", Vector3(-5.4 + (i % 2) * 10.8, 0, NORTH - 3.0 - (i / 2) * 1.8), 90.0)
	fence.instance(_content, "Fence")


## Außenwand: Hallenname über der Einfahrt, Tornummern und Leuchten über den Laderampen.
func _build_front_signs() -> void:
	var geo := Geo.new()
	var blue := Geo.paint(Color(0.03, 0.2, 0.52))
	var lamp := Geo.material(Color(1.0, 0.93, 0.78), 0.4, 0.0, 3.0)
	var dark := Geo.material(Color(0.06, 0.065, 0.075), 0.6)
	var wall := NORTH - 0.32
	geo.box(blue, Vector3(8.4, 1.5, 0.12), Vector3(0, 5.75, wall), Vector3.ZERO, 0.03)
	_fade(Geo.sign_text(_content, "NORDHUB", Vector3(0, 5.75, wall - 0.075), 1.25, Color.WHITE, 180.0))
	var number := 1
	for x: float in INBOUND_GATES + OUTBOUND_GATES:
		geo.box(blue, Vector3(1.0, 1.0, 0.08), Vector3(x, 4.35, wall), Vector3.ZERO, 0.02)
		_fade(Geo.sign_text(_content, str(number), Vector3(x, 4.35, wall - 0.055), 0.85, Color.WHITE, 180.0))
		for side: float in [-1.0, 1.0]:
			geo.box(dark, Vector3(0.34, 0.12, 0.34), Vector3(x + side * 1.5, 4.5, wall - 0.12), Vector3.ZERO, 0.02)
			geo.box(lamp, Vector3(0.26, 0.02, 0.24), Vector3(x + side * 1.5, 4.435, wall - 0.13))
		number += 1
	_fade(geo.instance(_content, "FrontSigns"))


## Offener Auflieger am Tor mit Zugmaschine davor. Hinten sieht man in den Laderaum.
func _truck(geo: Geo, x: float, color: Color) -> void:
	var tarp := Geo.material(color, 0.42)
	var side_tarp := ShaderMaterial.new()
	side_tarp.shader = load("res://assets/shaders/tarp.gdshader")
	side_tarp.set_shader_parameter("color", color)
	side_tarp.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	var strap := Geo.material(color.darkened(0.35), 0.7)
	var cab := Geo.material(color.lerp(Color.WHITE, 0.06), 0.24, 0.12)
	var inside := Geo.textured("panel", Color(0.75, 0.76, 0.76), 0.6, 1.0, 0.0, true)
	var wood := Geo.textured("wood", Color(0.62, 0.5, 0.38), 0.7)
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.6)
	var tire := Geo.material(Color(0.075, 0.075, 0.08), 0.85)
	var glass := ShaderMaterial.new()
	glass.shader = load("res://assets/shaders/cab_glass.gdshader")
	glass.set_shader_parameter("cab", Vector3(x, 0, NORTH - 16.3))
	glass.set_shader_parameter("fabric", Color(0.1, 0.16, 0.3) if color.s < 0.1 else color.lerp(Color(0.2, 0.2, 0.2), 0.35))
	var chrome := Geo.material(Color(0.66, 0.67, 0.69), 0.32, 0.85)
	var light := Geo.material(Color(1.0, 0.96, 0.88), 0.2, 0.0, 0.8)
	var back := NORTH - 0.55
	var middle := back - 5.5
	# Kleinteile: ohne Schatten und nur aus der Nähe
	var fine := Geo.new()
	geo.box(wood, Vector3(2.46, 0.04, 11), Vector3(x, 0.0, middle))
	for side: float in [-1.0, 1.0]:
		geo.box(inside, Vector3(0.03, 2.8, 11), Vector3(x + side * 1.22, 1.4, middle))
		_tarp(geo, side_tarp, Vector3(x + side * 1.4, 1.12, back), side)
		for i in 13:
			geo.box(strap, Vector3(0.012, 1.66, 0.035), Vector3(x + side * 1.414, 1.97, back - 0.5 - i * 0.83))
		for i in 3:
			_wheel(geo, fine, Vector3(x + side * 1.33, 0.48, back - 2.2 - i * 1.25), 0.48, 0.2, side, tire, chrome, dark, true)
		# Torabdichtung
		geo.box(dark, Vector3(0.35, 3.3, 0.5), Vector3(x + side * 1.42, 1.65, back + 0.16), Vector3.ZERO, 0.08)
	geo.box(dark, Vector3(3.1, 0.4, 0.5), Vector3(x, 3.1, back + 0.16), Vector3.ZERO, 0.08)
	geo.box(tarp, Vector3(2.81, 0.05, 11.05), Vector3(x, 2.85, middle))
	geo.box(inside, Vector3(2.46, 2.8, 0.05), Vector3(x, 1.4, back - 11))
	geo.box(tarp, Vector3(2.81, 1.74, 0.03), Vector3(x, 1.98, back - 11.03))
	# Kühlaggregat an der Stirnwand
	var unit := Geo.material(Color(0.82, 0.83, 0.84), 0.4)
	geo.box(unit, Vector3(1.9, 1.45, 0.42), Vector3(x, 2.0, back - 11.25), Vector3.ZERO, 0.08)
	for i in 6:
		geo.box(dark, Vector3(1.5, 0.05, 0.02), Vector3(x, 2.2 + i * 0.075, back - 11.465))
	geo.box(dark, Vector3(1.7, 0.02, 0.02), Vector3(x, 1.95, back - 11.46))
	geo.box(light, Vector3(0.08, 0.03, 5), Vector3(x, 2.8, middle))
	geo.box(Geo.material(Color(0.7, 0.71, 0.7), 0.7), Vector3(2.44, 0.012, 10.95), Vector3(x, 2.815, middle))
	_cargo_space(fine, x, back, dark, chrome)
	_trailer_details(geo, fine, x, back, dark, chrome)
	_tractor(geo, fine, x, back - 11.4, cab, dark, tire, glass, chrome, light)
	# Zierstreifen in der Firmenfarbe
	var accent := Geo.material(Color(0.12, 0.2, 0.32) if color.s < 0.1 else Color(0.85, 0.85, 0.83), 0.3)
	var front := back - 15.75
	for side: float in [-1.0, 1.0]:
		for stripe in [[1.6, 0.13], [1.43, 0.05]]:
			geo.box(accent, Vector3(0.012, stripe[1], 1.86), Vector3(x + side * 1.229, stripe[0], front + 1.23))
			geo.box(accent, Vector3(0.012, stripe[1], 0.5), Vector3(x + side * 1.214, stripe[0], front + 2.45))
		# Seitenfenster-Rahmen und Dachkante
		geo.box(dark, Vector3(0.03, 0.05, 1.02), Vector3(x + side * 1.232, 2.05, front + 0.84), Vector3.ZERO, 0.01)
		geo.box(dark, Vector3(0.012, 0.014, 1.86), Vector3(x + side * 1.229, 3.1, front + 1.23))
	var parts := fine.instance(_content, "TruckParts")
	parts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parts.visibility_range_end = 45.0


## Schattenform eines Lkw, knapp kleiner als er selbst. Der Laderaum bleibt hohl.
func _truck_shade(geo: Geo, x: float) -> void:
	var mat := Geo.material(Color.BLACK)
	var back := NORTH - 0.55
	var front := back - 15.75
	geo.box(mat, Vector3(2.7, 0.03, 11), Vector3(x, 2.85, back - 5.5))
	geo.box(mat, Vector3(2.7, 2.8, 0.03), Vector3(x, 1.44, back - 11.0))
	geo.box(mat, Vector3(1.8, 1.4, 0.38), Vector3(x, 2.0, back - 11.23))
	geo.box(mat, Vector3(0.85, 0.22, 4.5), Vector3(x, 0.78, back - 13.2))
	geo.hull(mat, [Vector2(0.04, 0.4), Vector2(0.03, 1.98), Vector2(0.27, 3.06), Vector2(0.77, 3.74), Vector2(2.17, 3.86),
			Vector2(2.17, 0.4)], 2.4, Vector3(x, 0, front), 0.1, 0.1)
	for side: float in [-1.0, 1.0]:
		geo.box(mat, Vector3(0.02, 2.8, 11), Vector3(x + side * 1.23, 1.42, back - 5.5))
		geo.box(mat, Vector3(0.02, 1.8, 11), Vector3(x + side * 1.37, 1.94, back - 5.5))
		geo.box(mat, Vector3(0.02, 2.6, 0.5), Vector3(x + side * 1.18, 2.3, front + 2.45))
		geo.box(mat, Vector3(0.12, 0.9, 0.12), Vector3(x + side * 1.32, 0.45, back - 9.6))
		geo.box(mat, Vector3(0.02, 0.4, 3.7), Vector3(x + side * 1.375, 0.64, back - 7.4))
		for i in 3:
			geo.cylinder(mat, 0.46, 0.18, Vector3(x + side * 1.33, 0.48, back - 2.2 - i * 1.25), Vector3(0, 0, 90), -1.0, 20)
		geo.cylinder(mat, 0.48, 0.3, Vector3(x + side * 1.1, 0.5, front + 1.3), Vector3(0, 0, 90), -1.0, 20)
		geo.cylinder(mat, 0.48, 0.46, Vector3(x + side * 0.98, 0.5, back - 12.15), Vector3(0, 0, 90), -1.0, 20)


## Seitenplane mit leichten Falten, 11 m lang und 1,7 m hoch.
func _tarp(geo: Geo, mat: Material, at: Vector3, side: float) -> void:
	const STEPS := 110
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in STEPS + 1:
		var along := 11.0 * i / STEPS
		# Falte und ihre Steigung; zwischen den Gurten beult die Plane etwas aus.
		var fold := 0.006 * sin(along * 7.57) + 0.003 * sin(along * 17.3 + 1.0)
		var slope := 0.006 * 7.57 * cos(along * 7.57) + 0.003 * 17.3 * cos(along * 17.3 + 1.0)
		for y: float in [0.0, 1.7]:
			points.append(Vector3(side * fold, y, -along))
			uvs.append(Vector2(along, y))
			normals.append(Vector3(side, 0, slope).normalized())
		if i < STEPS:
			var a := i * 2
			var quad := [a, a + 1, a + 2, a + 1, a + 3, a + 2] if side > 0 else [a, a + 2, a + 1, a + 1, a + 2, a + 3]
			indices.append_array(PackedInt32Array(quad))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	geo.append(mat, arrays, Transform3D(Basis.IDENTITY, at), Basis.IDENTITY)


## LKW-Rad mit runder Reifenschulter. Angetriebene Achsen haben eine tiefe Felge, gelenkte eine gewölbte.
func _wheel(geo: Geo, fine: Geo, at: Vector3, radius: float, width: float, side: float, tire: Material, chrome: Material,
		dark: Material, deep: bool) -> void:
	var across := Vector3(0, 0, -90 * side)
	var face := width / 2
	geo.cylinder(tire, radius, width - 0.1, at, across, -1.0, 36)
	for step in 2:
		var wide := radius - 0.018 - step * 0.032
		geo.cylinder(tire, radius if step == 0 else radius - 0.018, 0.025, at + Vector3(side * (face - 0.0375 + step * 0.025), 0, 0),
				across, wide, 36)
	var rim := radius * 0.58
	geo.cylinder(dark, rim, 0.012, at + Vector3(side * face, 0, 0), across, -1.0, 28)
	geo.ring(chrome, rim, 0.018, at + Vector3(side * face, 0, 0), across)
	var plate := rim * (0.66 if deep else 0.9)
	geo.cylinder(chrome, plate, 0.03, at + Vector3(side * (face + 0.012), 0, 0), across, plate * (0.96 if deep else 0.72), 28)
	var bolts := plate * (0.76 if deep else 0.56)
	for i in 8:
		var angle := TAU * i / 8
		fine.cylinder(chrome if deep else dark, 0.014, 0.03, at + Vector3(side * (face + 0.03), cos(angle) * bolts, sin(angle) * bolts), across, -1.0, 6)
	geo.cylinder(chrome, 0.085, 0.1, at + Vector3(side * (face + 0.04), 0, 0), across, 0.07, 18)


## Laderaum innen: heller Himmel mit Spriegeln, Ankerschienen, Scheuerleisten, Zurrösen, Sperrbalken.
func _cargo_space(geo: Geo, x: float, back: float, dark: Material, chrome: Material) -> void:
	var kick := Geo.textured("paint", Color(0.5, 0.51, 0.53), 1.2, 0.8, 0.7)
	var orange := Geo.paint(Color(0.95, 0.3, 0.03))
	var middle := back - 5.5
	for i in 10:
		var z := back - 0.6 - i * 1.08
		for side: float in [-1.0, 1.0]:
			geo.box(chrome, Vector3(1.12, 0.03, 0.05), Vector3(x + side * 0.62, 2.795, z))
	for side: float in [-1.0, 1.0]:
		var wall := x + side * 1.204
		geo.box(kick, Vector3(0.014, 0.28, 10.9), Vector3(wall, 0.16, middle))
		for y: float in [0.95, 1.75]:
			geo.box(chrome, Vector3(0.014, 0.13, 10.9), Vector3(wall, y, middle))
			geo.box(dark, Vector3(0.016, 0.022, 10.9), Vector3(wall, y, middle))
		for i in 8:
			# Zurröse in ihrer Mulde
			var z := back - 1.0 - i * 1.3
			geo.box(dark, Vector3(0.1, 0.006, 0.14), Vector3(x + side * 1.12, 0.022, z))
			geo.ring(chrome, 0.035, 0.007, Vector3(x + side * 1.12, 0.03, z))
	# Zwei Sperrbalken lehnen vorn vor der Stirnwand, darüber hängen Spanngurte
	for y: float in [0.95, 1.75]:
		geo.box(chrome, Vector3(2.38, 0.1, 0.04), Vector3(x, y, back - 10.88), Vector3.ZERO, 0.008)
		for side: float in [-1.0, 1.0]:
			geo.box(orange, Vector3(0.14, 0.12, 0.06), Vector3(x + side * 1.1, y, back - 10.88), Vector3.ZERO, 0.01)
	for i in 4:
		geo.box(orange, Vector3(0.045, 0.62, 0.012), Vector3(x + 0.55 + i * 0.09, 1.38, back - 10.85))


func _trailer_details(geo: Geo, fine: Geo, x: float, back: float, dark: Material, chrome: Material) -> void:
	var red := Geo.material(Color(0.8, 0.03, 0.02), 0.3, 0.0, 0.5)
	var amber := Geo.material(Color(1.0, 0.5, 0.05), 0.3, 0.0, 0.6)
	var tape := Geo.material(Color(0.95, 0.93, 0.85), 0.25, 0.0, 0.12)
	# Der Laderaum reicht bis zum Hallenboden. Seine untere Hälfte liegt zurückgesetzt und fast
	# schwarz hinter Rahmen und Rädern, so wirkt der Auflieger von außen hochbeinig.
	var shadow := Geo.material(Color(0.008, 0.008, 0.01), 1.0)
	var steel := Geo.material(Color(0.11, 0.115, 0.125), 0.6, 0.3)
	geo.box(shadow, Vector3(2.47, 1.12, 0.03), Vector3(x, 0.56, back - 11.03))
	for side: float in [-1.0, 1.0]:
		geo.box(shadow, Vector3(0.012, 1.12, 11), Vector3(x + side * 1.241, 0.56, back - 5.5))
		# Rahmen, Planengurte, Seitenleuchten
		geo.box(steel, Vector3(0.17, 0.14, 11), Vector3(x + side * 1.325, 1.04, back - 5.5))
		geo.box(chrome, Vector3(0.05, 0.09, 11), Vector3(x + side * 1.405, 1.13, back - 5.5))
		geo.box(chrome, Vector3(0.05, 0.09, 11), Vector3(x + side * 1.405, 2.82, back - 5.5))
		for i in 13:
			var strap := back - 0.5 - i * 0.83
			fine.box(chrome, Vector3(0.016, 0.09, 0.05), Vector3(x + side * 1.42, 1.22, strap))
			# Spannverschluss mit Hebel, dazwischen die reflektierende Konturmarkierung
			fine.box(steel, Vector3(0.024, 0.11, 0.045), Vector3(x + side * 1.424, 1.36, strap), Vector3.ZERO, 0.006)
			fine.box(chrome, Vector3(0.01, 0.085, 0.024), Vector3(x + side * 1.44, 1.35, strap), Vector3(0, 0, side * 7), 0.003)
			if i < 12:
				fine.box(tape, Vector3(0.004, 0.05, 0.62), Vector3(x + side * 1.4125, 1.235, strap - 0.415))
		for i in 5:
			geo.box(amber, Vector3(0.02, 0.05, 0.11), Vector3(x + side * 1.412, 1.03, back - 1.2 - i * 2.2))
		# Seitlicher Anfahrschutz zwischen Achsen und Stützen
		for y: float in [0.5, 0.78]:
			geo.box(chrome, Vector3(0.03, 0.12, 3.7), Vector3(x + side * 1.385, y, back - 7.4))
		for i in 3:
			geo.box(steel, Vector3(0.05, 0.56, 0.06), Vector3(x + side * 1.35, 0.72, back - 5.8 - i * 1.6))
		# Stützbein mit Fuß
		geo.box(steel, Vector3(0.13, 0.95, 0.13), Vector3(x + side * 1.32, 0.52, back - 9.6))
		geo.box(chrome, Vector3(0.09, 0.3, 0.09), Vector3(x + side * 1.32, 0.18, back - 9.6))
		geo.box(steel, Vector3(0.15, 0.04, 0.3), Vector3(x + side * 1.32, 0.03, back - 9.6))
		# Kotflügel und Schmutzfänger
		geo.box(dark, Vector3(0.17, 0.03, 3.6), Vector3(x + side * 1.33, 0.99, back - 3.45))
		geo.box(dark, Vector3(0.17, 0.6, 0.02), Vector3(x + side * 1.33, 0.55, back - 1.55))
		geo.box(red, Vector3(0.03, 0.12, 0.2), Vector3(x + side * 1.41, 1.03, back - 0.25))


## Fernverkehrs-Zugmaschine, Front bei -Z. z ist ihr hinteres Ende.
func _tractor(geo: Geo, fine: Geo, x: float, z: float, cab: Material, dark: Material, tire: Material, glass: Material,
		chrome: Material, light: Material) -> void:
	var amber := Geo.material(Color(1.0, 0.5, 0.05), 0.3, 0.0, 0.8)
	var plate := Geo.material(Color(0.9, 0.9, 0.88), 0.5)
	var front := z - 4.35
	geo.box(dark, Vector3(0.9, 0.26, 4.6), Vector3(x, 0.78, z - 1.8), Vector3.ZERO, 0.03)
	geo.cylinder(dark, 0.55, 0.12, Vector3(x, 1.0, z - 0.75))
	# Fahrerhaus: Unterteil, Kabine mit geneigter Scheibe, Hochdach
	geo.hull(cab, [Vector2(0.02, 0.92), Vector2(0.0, 1.98), Vector2(0.24, 3.08), Vector2(0.75, 3.78), Vector2(2.2, 3.9),
			Vector2(2.2, 0.92)], 2.46, Vector3(x, 0, front), 0.16, 0.22)
	geo.box(glass, Vector3(2.06, 0.98, 0.08), Vector3(x, 2.53, front + 0.1), Vector3(12.3, 0, 0), 0.035)
	geo.box(dark, Vector3(2.26, 0.07, 0.26), Vector3(x, 3.1, front + 0.14), Vector3(14, 0, 0), 0.03)
	# Dunkle Schürze unten, Trittkante und Nebelscheinwerfer
	geo.box(dark, Vector3(2.3, 0.14, 0.5), Vector3(x, 0.36, front + 0.2), Vector3.ZERO, 0.05)
	for i: float in [-0.5, 0.42]:
		geo.rod(dark, 0.012, Vector3(x + i, 2.06, front - 0.03), Vector3(x + i + 0.55, 2.3, front + 0.02))
	for i in 5:
		geo.box(amber, Vector3(0.12, 0.05, 0.05), Vector3(x + (i - 2) * 0.42, 3.55, front + 0.56), Vector3.ZERO, 0.015)
	# Kühlergrill, Emblem, Stoßfänger, Kennzeichen
	geo.box(dark, Vector3(1.62, 0.82, 0.06), Vector3(x, 1.52, front), Vector3.ZERO, 0.03)
	for i in 6:
		geo.box(chrome, Vector3(1.52, 0.022, 0.03), Vector3(x, 1.2 + i * 0.13, front - 0.03))
	geo.cylinder(chrome, 0.1, 0.03, Vector3(x, 1.96, front - 0.01), Vector3(90, 0, 0))
	geo.hull(cab, [Vector2(-0.02, 0.36), Vector2(-0.12, 0.6), Vector2(-0.1, 1.0), Vector2(0.06, 1.14), Vector2(0.72, 1.14),
			Vector2(0.72, 0.36)], 2.5, Vector3(x, 0, front), 0.06, 0.16)
	geo.box(dark, Vector3(1.5, 0.2, 0.06), Vector3(x, 0.66, front - 0.1), Vector3.ZERO, 0.02)
	geo.box(plate, Vector3(0.52, 0.11, 0.02), Vector3(x, 0.86, front - 0.125))
	for side: float in [-1.0, 1.0]:
		geo.box(dark, Vector3(0.44, 0.24, 0.08), Vector3(x + side * 0.94, 0.94, front - 0.08), Vector3.ZERO, 0.03)
		for lamp: float in [0.81, 0.95]:
			geo.cylinder(chrome, 0.066, 0.02, Vector3(x + side * lamp, 0.95, front - 0.118), Vector3(90, 0, 0), -1.0, 20)
			geo.cylinder(light, 0.052, 0.02, Vector3(x + side * lamp, 0.95, front - 0.126), Vector3(90, 0, 0), -1.0, 20)
		geo.box(light, Vector3(0.36, 0.018, 0.02), Vector3(x + side * 0.93, 0.85, front - 0.122))
		geo.box(amber, Vector3(0.09, 0.13, 0.03), Vector3(x + side * 1.07, 0.94, front - 0.125), Vector3.ZERO, 0.012)
		# Türfuge, Seitenfenster, Griff, Stufen
		geo.hull(glass, [Vector2(0.36, 2.08), Vector2(0.55, 2.96), Vector2(1.32, 2.96), Vector2(1.32, 2.08)], 0.05,
				Vector3(x + side * 1.215, 0, front), 0.07, 0.015)
		# Windleitblech zum Auflieger, dunkler Radlauf
		geo.box(cab, Vector3(0.05, 2.5, 0.62), Vector3(x + side * 1.19, 2.45, front + 2.42), Vector3.ZERO, 0.02)
		geo.cylinder(dark, 0.62, 0.3, Vector3(x + side * 1.095, 0.52, front + 1.3), Vector3(0, 0, 90), -1.0, 32)
		for i in 13:
			var turn := PI * i / 12
			geo.box(dark, Vector3(0.12, 0.05, 0.19), Vector3(x + side * 1.22, 0.52 + sin(turn) * 0.63, front + 1.3 - cos(turn) * 0.63),
					Vector3(rad_to_deg(turn) + 90, 0, 0), 0.012)
		# Luftleitkante an der Kabinenecke, Nebelscheinwerfer
		geo.box(dark, Vector3(0.07, 0.85, 0.16), Vector3(x + side * 1.2, 1.55, front + 0.1), Vector3.ZERO, 0.03)
		geo.cylinder(light, 0.055, 0.03, Vector3(x + side * 0.94, 0.66, front - 0.115), Vector3(90, 0, 0), -1.0, 16)
		for edge: float in [0.3, 1.42]:
			geo.box(dark, Vector3(0.012, 1.95, 0.014), Vector3(x + side * 1.232, 1.95, front + edge))
		geo.box(dark, Vector3(0.04, 0.05, 0.2), Vector3(x + side * 1.24, 1.82, front + 1.25), Vector3.ZERO, 0.015)
		for i in 2:
			geo.box(dark, Vector3(0.2, 0.05, 0.5), Vector3(x + side * 1.16, 0.55 + i * 0.32, front + 0.3), Vector3.ZERO, 0.015)
		# Spiegel am Arm
		geo.rod(dark, 0.02, Vector3(x + side * 1.2, 2.95, front + 0.3), Vector3(x + side * 1.48, 2.9, front + 0.12))
		geo.box(dark, Vector3(0.24, 0.62, 0.12), Vector3(x + side * 1.5, 2.55, front + 0.12), Vector3.ZERO, 0.04)
		# Radkästen, Räder, Tank, Schmutzfänger
		geo.box(dark, Vector3(0.5, 0.06, 1.25), Vector3(x + side * 0.98, 1.12, z - 0.75), Vector3.ZERO, 0.025)
		geo.box(dark, Vector3(0.48, 0.55, 0.03), Vector3(x + side * 0.98, 0.7, z - 0.1))
		geo.cylinder(chrome, 0.31, 1.05, Vector3(x + side * 0.88, 0.68, z - 2.1), Vector3(90, 0, 0), -1.0, 24)
		for i in 2:
			geo.cylinder(dark, 0.318, 0.05, Vector3(x + side * 0.88, 0.68, z - 2.4 + i * 0.6), Vector3(90, 0, 0), -1.0, 24)
		_wheel(geo, fine, Vector3(x + side * 1.1, 0.5, front + 1.3), 0.5, 0.32, side, tire, chrome, dark, false)
		_wheel(geo, fine, Vector3(x + side * 0.98, 0.5, z - 0.75), 0.5, 0.5, side, tire, chrome, dark, true)


func _fence_material() -> StandardMaterial3D:
	var image := Image.create(64, 128, true, Image.FORMAT_RGBA8)
	image.fill(Color(0.1, 0.26, 0.17, 0.0))
	var wire := Color(0.1, 0.26, 0.17, 1.0)
	for x in range(0, 64, 16):
		image.fill_rect(Rect2i(x, 0, 3, 128), wire)
	for y in range(0, 128, 42):
		image.fill_rect(Rect2i(0, y, 64, 3), wire)
	image.generate_mipmaps()
	var result := StandardMaterial3D.new()
	result.albedo_texture = ImageTexture.create_from_image(image)
	result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	result.uv1_scale = Vector3(150, 3, 1)
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return result


## Gescanntes Modell aus assets/models (Poly Haven).
func _model(model: String, at: Vector3, turn_y := 0.0, size := 1.0) -> Node3D:
	var node: Node3D = (load("res://assets/models/%s/%s.gltf" % [model, model]) as PackedScene).instantiate()
	node.position = at
	node.rotation_degrees.y = turn_y
	node.scale = Vector3.ONE * size
	# Die Scans sind sehr fein; auf Abstand reicht viel weniger.
	for mesh: GeometryInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.lod_bias = 0.3
	_content.add_child(node)
	return node


func _floor_material() -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = load("res://assets/shaders/floor.gdshader")
	result.set_shader_parameter("detail_diff", load("res://assets/textures/floor_diff.jpg"))
	result.set_shader_parameter("detail_nor", load("res://assets/textures/floor_nor.jpg"))
	result.set_shader_parameter("detail_arm", load("res://assets/textures/floor_arm.jpg"))
	result.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	return result


## Echte Flächenlichter unter den Leuchtröhren. Sie bleiben an, wenn das Dach ausblendet:
## Das Licht im Lager sieht in jeder Ansicht gleich aus.
func _build_lights() -> void:
	# Eine Lichtfläche deckt mehrere Leuchtenreihen ab: fast gleiches Bild, viel weniger teure
	# Lichter. Noch längere Flächen verziehen an ihren Enden die Schatten.
	var total := ceili((south - NORTH - 4.5) / 8.0)
	var parts := ceili(total / float(LAMP_ROWS))
	for part in parts:
		var first := total * part / parts
		var rows := total * (part + 1) / parts - first
		for i in 6:
			var light := AreaLight3D.new()
			light.area_size = Vector2(0.25, rows * 8.0 - 1.8)
			light.area_range = 9.0
			light.area_attenuation = 1.0
			light.light_energy = LAMP_ENERGY * rows
			light.light_color = Color(1.0, 0.975, 0.935)
			light.position = Vector3(-20.0 + i * 8.0, HEIGHT - 1.36, NORTH + 4.5 + first * 8.0 + (rows - 1) * 4.0)
			light.rotation_degrees.x = -90
			light.shadow_enabled = true
			light.shadow_blur = 0.8
			light.shadow_bias = 0.06
			# Weit weg sieht man die Lampenschatten kaum, sie kosten aber genauso viel.
			light.distance_fade_enabled = true
			light.distance_fade_begin = 400.0
			light.distance_fade_shadow = 38.0
			light.add_to_group("lamps")
			_content.add_child(light)


## Ladestation und Infotafel an der Westwand.
func _build_charging() -> void:
	var geo := Geo.new()
	var grey := Geo.paint(Color(0.32, 0.35, 0.39))
	var dark := Geo.material(Color(0.05, 0.05, 0.06), 0.6)
	var green := Geo.material(Color(0.2, 1.0, 0.35), 0.4, 0.0, 2.5)
	var screen := Geo.material(Color(0.35, 0.7, 1.0), 0.3, 0.0, 1.2)
	var night := Geo.material(Color(0.03, 0.08, 0.16), 0.4)
	var plate := Geo.material(Color(0.75, 0.77, 0.79), 0.4, 0.6)
	var blue := Geo.paint(Color(0.03, 0.2, 0.52))
	var ink := Color(0.93, 0.94, 0.95)
	for i in 3:
		var at := Vector3(WEST + 0.24, 0, -3.4 + i * 1.2)
		geo.box(dark, Vector3(0.44, 0.1, 0.74), at + Vector3(0, 0.05, 0))
		geo.box(grey, Vector3(0.44, 1.35, 0.74), at + Vector3(0, 0.77, 0), Vector3.ZERO, 0.03)
		geo.box(dark, Vector3(0.01, 0.3, 0.5), at + Vector3(0.221, 1.2, 0))
		geo.box(screen, Vector3(0.01, 0.14, 0.24), at + Vector3(0.227, 1.24, -0.09))
		# Anzeige: Ladestand als Balken, darunter Klartext; Typenschild und Not-Aus
		var level: float = [1.0, 0.64, 0.0][i]
		geo.box(night, Vector3(0.004, 0.036, 0.2), at + Vector3(0.232, 1.272, -0.09))
		if level > 0.0:
			geo.box(green, Vector3(0.004, 0.026, 0.19 * level), at + Vector3(0.2345, 1.272, 0.005 - 0.095 * level))
		Geo.sign_text(_content, ["VOLL 100 %", "LÄDT 64 %", "BEREIT"][i], at + Vector3(0.234, 1.212, -0.09), 0.036, Color(0.02, 0.06, 0.12), 90.0)
		geo.box(Geo.material(Color(0.95, 0.75, 0.05), 0.6), Vector3(0.004, 0.1, 0.1), at + Vector3(0.227, 1.1, 0.26))
		geo.box(plate, Vector3(0.004, 0.09, 0.2), at + Vector3(0.227, 0.78, 0.2))
		for line in 4:
			geo.box(dark, Vector3(0.002, 0.007, 0.15 if line % 2 else 0.11), at + Vector3(0.2295, 0.81 - line * 0.02, 0.2))
		geo.cylinder(Geo.paint(Color(0.75, 0.08, 0.05)), 0.026, 0.03, at + Vector3(0.245, 1.1, 0.26), Vector3(0, 0, 90))
		geo.box(green, Vector3(0.012, 0.05, 0.05), at + Vector3(0.227, 1.24, 0.15))
		for slot in 6:
			geo.box(dark, Vector3(0.006, 0.018, 0.5), at + Vector3(0.221, 0.35 + slot * 0.055, 0))
		# Kabel hängt im Bogen am Haken
		var last := at + Vector3(0.24, 0.92, -0.2)
		for step in 9:
			var t := (step + 1) / 9.0
			var next := at + Vector3(0.25, 0.92 - sin(t * PI) * 0.5, -0.2 + t * 0.4)
			geo.rod(dark, 0.017, last, next)
			last = next
		geo.box(Geo.paint(Color(0.75, 0.08, 0.05)), Vector3(0.06, 0.13, 0.08), last, Vector3.ZERO, 0.01)
		_body(Vector3(0.44, 1.45, 0.74), at + Vector3(0, 0.73, 0))
	geo.box(blue, Vector3(0.03, 0.42, 3.6), Vector3(WEST + 0.03, 1.95, -2.2), Vector3.ZERO, 0.01)
	Geo.sign_text(_content, "LADESTATION", Vector3(WEST + 0.05, 1.95, -2.2), 0.27, Color.WHITE, 90.0)
	# Infotafel mit Aushängen
	var board := Vector3(WEST + 0.04, 1.62, 2.2)
	geo.box(Geo.material(Color(0.62, 0.64, 0.66), 0.4, 0.7), Vector3(0.05, 1.12, 2.1), board, Vector3.ZERO, 0.01)
	geo.box(Geo.material(Color(0.2, 0.27, 0.36), 0.95), Vector3(0.01, 1.02, 2.0), board + Vector3(0.026, 0, 0))
	var heads: Array[Color] = [Color(0.05, 0.4, 0.2), Color(0.8, 0.5, 0.03), Color(0.7, 0.07, 0.05), Color(0.05, 0.22, 0.55)]
	for i in 4:
		var sheet := board + Vector3(0.034, 0.02, 0.72 - i * 0.48)
		geo.box(Geo.material(ink, 0.85), Vector3(0.004, 0.62, 0.42), sheet)
		geo.box(Geo.material(heads[i], 0.8), Vector3(0.004, 0.12, 0.42), sheet + Vector3(0.002, 0.25, 0))
		for line in 7:
			geo.box(Geo.material(Color(0.35, 0.37, 0.4), 0.9), Vector3(0.002, 0.012, 0.34 if line % 3 else 0.22), sheet + Vector3(0.003, 0.13 - line * 0.055, 0))
		Geo.sign_text(_content, ["ERSTE HILFE", "SCHICHTPLAN", "SICHERHEIT", "HALLENPLAN"][i], sheet + Vector3(0.007, 0.25, 0), 0.05, Color.WHITE, 90.0)
	geo.instance(_content, "Charging").layers = Layers.INDOOR


func _indoor(mesh: MeshInstance3D) -> MeshInstance3D:
	mesh.layers = Layers.INDOOR
	return mesh


## Hält die Abendsonne draußen, auch wenn Dach und Wände ausgeblendet sind. Nur durch das
## Tor scheint sie herein. Eigene Ebene: Das Grundlicht von oben beachtet diese Kästen nicht.
func _build_sun_shield() -> void:
	# Abstand zu Wand und Dach, sonst schimmern Lichtstreifen durch.
	const GAP := 0.9
	var geo := Geo.new()
	var mat := Geo.material(Color.BLACK)
	var top := HEIGHT + GAP
	var outside := EAST + GAP
	var part := outside - DRIVE_GATE_WIDTH / 2
	for side: float in [-1.0, 1.0]:
		geo.box(mat, Vector3(part, top, 0.3), Vector3(side * (outside + DRIVE_GATE_WIDTH / 2) / 2, top / 2, NORTH - 0.12))
	geo.box(mat, Vector3(DRIVE_GATE_WIDTH, top - 4.5, 0.3), Vector3(0, (top + 4.5) / 2, NORTH - 0.12))
	# Kurze Stücke: Bei langen Platten verrechnet sich die Schattentiefe, und die Sonne scheint durch.
	var pieces := ceili((south + GAP - NORTH) / 5.0)
	var length := (south + GAP - NORTH) / pieces
	for i in pieces:
		var z := NORTH + (i + 0.5) * length
		for side: float in [-1.0, 1.0]:
			geo.box(mat, Vector3(0.2, top, length + 0.02), Vector3(side * outside, top / 2, z))
			geo.box(mat, Vector3(outside + 0.1, 0.2, length + 0.3), Vector3(side * (outside + 0.1) / 2, top, z))
	var shield := geo.instance(_content, "SunShield")
	shield.layers = Layers.SUN_SHIELD
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Was in jedem Lager herumsteht: Leergut, Palettenstapel, Feuerlöscher, Fluchtwegschilder.
func _build_props() -> void:
	var red := Geo.paint(Color(0.85, 0.05, 0.03))
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.6)
	var white := Geo.material(Color(0.92, 0.92, 0.9), 0.6)
	var exit := Geo.material(Color(0.02, 0.6, 0.28), 0.4, 0.0, 1.3)
	var geo := Geo.new()
	var high := Geo.new()
	# Leergut-Türme und Palettenstapel an der Südwand
	var pallets: Array[Transform3D] = []
	var crates: Array[Transform3D] = []
	var worn: Array[Color] = []
	for i in 5:
		var at := Vector3(12.6 + i * 1.7, 0, south - 0.95)
		pallets.append(Transform3D(Basis.IDENTITY, at))
		var layers := 7 - (i * 3) % 4
		for n in layers * 4:
			var place := Pallet.crate_place(i + 40, n)
			crates.append(Transform3D(Basis.IDENTITY, at) * (place[0] as Transform3D))
			worn.append((place[1] as Color).lerp(Pallet.WORN, 0.22))
		var height := Pallet.SIZE.y + layers * Goods.CRATE_SIZE.y
		_body(Vector3(0.82, height, 1.22), at + Vector3.UP * height / 2)
	_crowd(crates, Goods.crate_mesh(&""), worn)
	_crowd(pallets, Pallet.wood_mesh())
	pallets.clear()
	for i in 3:
		var at := Vector3(-22.8, 0, south - 1.4 - i * 1.6)
		for n in 9 - i * 2:
			pallets.append(Transform3D(Basis(Vector3.UP, deg_to_rad(90.0 + (n * 7 % 5 - 2) * 0.8)), at + Vector3.UP * n * Pallet.SIZE.y))
		var height := (9 - i * 2) * Pallet.SIZE.y
		_body(Vector3(1.22, height, 0.84), at + Vector3.UP * height / 2)
	_crowd(pallets, Pallet.wood_mesh())
	# Feuerlöscher an den Stützen
	var z := NORTH + 9.0
	while z < south - 1.0:
		for side: float in [-1.0, 1.0]:
			var at := Vector3(side * 8.0, 0, z + 0.33)
			geo.cylinder(red, 0.075, 0.42, at + Vector3(0, 1.05, 0))
			geo.sphere(red, 0.075, at + Vector3(0, 1.26, 0), Vector3(1, 0.6, 1))
			geo.cylinder(dark, 0.02, 0.1, at + Vector3(0, 1.34, 0))
			geo.rod(dark, 0.01, at + Vector3(0.02, 1.36, 0), at + Vector3(0.1, 1.05, 0.02))
			geo.box(red, Vector3(0.28, 0.28, 0.01), at + Vector3(0, 1.85, -0.09), Vector3.ZERO, 0.003)
			geo.box(white, Vector3(0.05, 0.16, 0.012), at + Vector3(0, 1.84, -0.088))
			# Gelb-schwarzer Anfahrschutz
			for stripe in 5:
				geo.box(dark if stripe % 2 else Geo.paint(Color(1.0, 0.72, 0.03)), Vector3(0.47, 0.12, 0.47),
						Vector3(side * 8.0, 0.56 + stripe * 0.12, z), Vector3.ZERO, 0.02)
		z += 9.0
	# Fluchtwegschilder an der Südwand
	for x: float in SOUTH_EXITS:
		high.box(exit, Vector3(0.9, 0.34, 0.05), Vector3(x, 2.75, south - 0.05), Vector3.ZERO, 0.01)
		_fade(Geo.sign_text(_content, "AUSGANG", Vector3(x, 2.75, south - 0.08), 0.17, Color.WHITE, 180.0))
	# Zettel, die immer irgendwo liegen
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 26:
		geo.sheet(Geo.paper(i % 2 == 0), Vector2(0.1, 0.15) if i % 2 else Vector2(0.12, 0.08),
				Vector3(rng.randf_range(WEST + 1, EAST - 1), 0.009, rng.randf_range(NORTH + 1, south - 1)),
				Vector3(-90, rng.randf_range(0, 360), 0))
	geo.instance(_content, "Props")
	_fade(_indoor(high.instance(_content, "PropsHigh")))


## Zerknüllte Stretchfolie: ein flacher Haufen mit scharfen Graten und dunklen Tälern.
func _film_heap(geo: Geo, at: Vector3, size: Vector2) -> void:
	const COLUMNS := 84
	const ROWS := 62
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 3
	noise.frequency = 2.6
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 0.35
	noise.domain_warp_frequency = 1.5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in ROWS + 1:
		for column in COLUMNS + 1:
			var u := column * 2.0 / COLUMNS - 1.0
			var v := row * 2.0 / ROWS - 1.0
			var spot := Vector2(u * size.x, v * size.y) / 2.0
			var fold := noise.get_noise_2dv(spot) * 0.5 + 0.5
			var rim := (1.0 - pow(absf(u), 5.0)) * (1.0 - pow(absf(v), 5.0))
			var dome := 0.2 * (1.0 - u * u * 0.8) * (1.0 - v * v * 0.8)
			tool.set_color(Color.WHITE * lerpf(0.1, 1.0, pow(smoothstep(0.15, 0.9, fold), 1.6)))
			tool.set_uv(spot)
			tool.add_vertex(Vector3(spot.x, rim * (dome + fold * 0.15), spot.y))
	for row in ROWS:
		for column in COLUMNS:
			var i := row * (COLUMNS + 1) + column
			for corner: int in [i, i + 1, i + COLUMNS + 1, i + 1, i + COLUMNS + 2, i + COLUMNS + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	var film := StandardMaterial3D.new()
	film.albedo_color = Color(0.72, 0.77, 0.82)
	film.vertex_color_use_as_albedo = true
	film.roughness = 0.16
	film.metallic_specular = 0.8
	geo.append(film, tool.commit_to_arrays(), Transform3D(Basis.IDENTITY, at), Basis.IDENTITY)


## Was beim Ausbau stehen bleibt: Werkstattecke, Container, Kartons, Uhr und Kameras.
func _build_fixed_props() -> void:
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.6)
	var exit := Geo.material(Color(0.02, 0.6, 0.28), 0.4, 0.0, 1.3)
	var bin := Geo.paint(Color(0.1, 0.3, 0.55))
	var geo := Geo.new()
	var high := Geo.new()
	# Fluchtwegschilder über dem Tor und an den Seiten
	high.box(exit, Vector3(0.9, 0.34, 0.05), Vector3(0, 5.0, NORTH + 0.1), Vector3.ZERO, 0.01)
	_fade(Geo.sign_text(_content, "AUSGANG", Vector3(0, 5.0, NORTH + 0.13), 0.17, Color.WHITE))
	for side: float in [-1.0, 1.0]:
		var spot := Vector3(side * 23.95, 2.75, SIDE_EXITS[0 if side < 0 else 1])
		high.box(exit, Vector3(0.05, 0.34, 0.9), spot, Vector3.ZERO, 0.01)
		_fade(Geo.sign_text(_content, "AUSGANG", spot - Vector3(side * 0.03, 0, 0), 0.17, Color.WHITE, -side * 90.0))
	# Folien-Container und Folienrollen neben dem Leerpaletten-Platz
	var corner := Vector3(22.7, 0, -7.5)
	geo.box(bin, Vector3(1.44, 0.96, 1.04), corner + Vector3(0, 0.6, 0), Vector3.ZERO, 0.04)
	for x: float in [-0.76, 0.76]:
		geo.box(bin, Vector3(0.07, 0.08, 1.2), corner + Vector3(x, 1.1, 0), Vector3.ZERO, 0.02)
		geo.rod(dark, 0.016, corner + Vector3(x * 1.08, 0.92, -0.3), corner + Vector3(x * 1.08, 0.92, 0.3))
		for z: float in [-0.3, 0.3]:
			geo.rod(dark, 0.012, corner + Vector3(x * 0.94, 0.92, z), corner + Vector3(x * 1.08, 0.92, z))
	for z: float in [-0.565, 0.565]:
		geo.box(bin, Vector3(1.59, 0.08, 0.07), corner + Vector3(0, 1.1, z), Vector3.ZERO, 0.02)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			geo.box(bin, Vector3(0.05, 0.86, 0.03), corner + Vector3(-0.6 + i * 0.3, 0.6, side * 0.53), Vector3.ZERO, 0.01)
		for z: float in [-0.35, 0.35]:
			geo.box(bin, Vector3(0.03, 0.86, 0.05), corner + Vector3(side * 0.73, 0.6, z), Vector3.ZERO, 0.01)
	geo.box(Geo.material(Color(0.93, 0.94, 0.95), 0.6), Vector3(0.012, 0.24, 0.62), corner + Vector3(-0.75, 0.62, 0), Vector3.ZERO, 0.004)
	Geo.sign_text(_content, "NUR FOLIE", corner + Vector3(-0.758, 0.62, 0), 0.11, Color(0.03, 0.2, 0.5), -90.0)
	_film_heap(geo, corner + Vector3(0, 1.08, 0), Vector2(1.46, 1.06))
	for x: float in [-0.6, 0.6]:
		for dz: float in [-0.4, 0.4]:
			geo.cylinder(dark, 0.07, 0.05, corner + Vector3(x, 0.07, dz), Vector3(0, 0, 90))
	_body(Vector3(1.5, 1.3, 1.1), corner + Vector3(0, 0.65, 0))
	# Werkstattecke an der Ostwand, Müll, Kartons
	_model("metal_tool_chest", Vector3(23.3, 0, 5.2), -90.0, 1.25)
	_model("tool_cart", Vector3(22.9, 0, 7.0), -90.0)
	_model("industrial_storage_cart", Vector3(22.7, 0, 9.0), 0.0)
	_body(Vector3(1.4, 1.3, 5.2), Vector3(23.2, 0.65, 7.1))
	_model("utility_box_02", Vector3(23.75, 1.0, 3.4), -90.0)
	_model("ladder_sectioned_01", Vector3(23.6, 0, -2.0), -90.0, 1.3)
	# Der Besen lehnt an der Wand.
	var broom := _model("plastic_broom", Vector3(23.6, 0.01, -5.7), -90.0)
	broom.basis = Basis(Vector3.BACK, -0.21) * broom.basis
	for i in 3:
		_model("trashbag", Vector3(23.1 - i * 0.55, 0, -9.0 - (i % 2) * 0.4), i * 110.0, 1.2)
	_model("hand_truck", Vector3(-22.9, 0, -7.0), 70.0)
	for i in 5:
		_model("cardboard_box_01", Vector3(-23.2 + (i % 2) * 0.6, 0.35 * (i / 2), -5.2 + (i % 2) * 0.12), i * 8.0 - 12.0)
	_model("industrial_pastic_container", Vector3(-23.2, 0, -3.8), 90.0)
	_body(Vector3(1.4, 1.1, 4.2), Vector3(-23.2, 0.55, -5.4))
	for side: float in [-1.0, 1.0]:
		_fade_model(_model("security_camera_01", Vector3(side * 7.7, 4.6, NORTH + 9.0), side * -90.0, 1.4))
	_fade_model(_model("wall_clock", Vector3(5.0, 3.6, NORTH + 0.05), 0.0, 1.8))
	geo.instance(_content, "FixedProps")
	_fade(_indoor(high.instance(_content, "FixedPropsHigh")))


## Viele gleiche Dinge in einem Zeichenaufruf.
func _crowd(places: Array[Transform3D], mesh: Mesh, colors: Array[Color] = []) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = not colors.is_empty()
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
		if many.use_colors:
			many.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	_content.add_child(node)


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


func _outdoor(root: Node) -> void:
	for node: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if node.layers == 1:
			node.layers = Layers.OUTDOOR


func _fade_model(model: Node3D) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		_fade(mesh)


func _fade(node: GeometryInstance3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fading.append(node)
	if node is Label3D:
		(node as Label3D).render_priority = 1
	elif node is MeshInstance3D:
		# Halb durchsichtige Teile schreiben sonst keine Tiefe: Die Decke übermalt dann ihre
		# Träger, und sie verschwinden beim Ausblenden schlagartig.
		var mesh := (node as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as BaseMaterial3D
			if mat:
				mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
