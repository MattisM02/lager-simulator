class_name SideGate
extends Node3D
## Tor in der Westwand, eins je freischaltbarem Stück Halle. Solange das Stück gesperrt ist, bleibt es
## zu. Danach steht es offen, und dahinter wartet eine beladene Wechselbrücke: Hinausfallen kann niemand.
## x zeigt in die Halle.

const TRAVEL := 2.6
const BRIDGE := Vector3(4.9, 2.75, 2.5)
## Weiter weg erkennt man weder Ladung noch Ampel.
const LOAD_RANGE := 55.0

var open := false:
	set(value):
		if open == value:
			return
		open = value
		if _leaf:
			_move(is_inside_tree() and _started)
var _leaf: MeshInstance3D
var _bridge: Node3D
var _lamp: MeshInstance3D
var _started := false


func _init(z: float) -> void:
	name = "SideGate"
	position = Vector3(Hall.WEST, 0, z)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var top := Hall.DOCK_HEIGHT
	# Das Blatt hängt an seiner Oberkante und wird zum Öffnen dorthin zusammengerollt.
	var door := Geo.new()
	door.box(shutter(), Vector3(0.06, top, Hall.DOCK_WIDTH), Vector3(0, -top / 2, 0))
	_leaf = door.instance(self, "Leaf")
	_leaf.position = Vector3(0.05, top, 0)
	_build_bridge()
	_move(false)
	_started = true


static func shutter() -> Material:
	return Geo.textured("shutter", Color(0.95, 0.97, 1.0), 0.5, 1.0, 0.1, true)


## Rahmen, Poller, Torwulst und Puffer aller Westtore in einem Modell: Einzeln wären es viermal so viele Zeichenaufrufe.
static func frames(parent: Node3D, places: Array[float]) -> void:
	var case := Wear.lacquer(Color(0.3, 0.32, 0.35), 0.4)
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.6)
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var steel := Wear.lacquer(Color(0.55, 0.57, 0.6), 0.8, {"coat": 0.0})
	var half := Hall.DOCK_WIDTH / 2
	var top := Hall.DOCK_HEIGHT
	var geo := Geo.new()
	for z in places:
		var at := Vector3(Hall.WEST, 0, z)
		geo.box(steel, Vector3(1.0, 0.03, 2.2), at + Vector3(-0.2, 0.012, 0))
		for side: float in [-1.0, 1.0]:
			geo.box(yellow, Vector3(1.0, 0.034, 0.12), at + Vector3(-0.2, 0.012, side * 1.04))
			geo.box(case, Vector3(0.14, Hall.CUT, 0.14), at + Vector3(0.07, Hall.CUT / 2, side * (half + 0.07)), Vector3.ZERO, 0.012)
			for i in 6:
				geo.box(dark if i % 2 else yellow, Vector3(0.146, 0.25, 0.146), at + Vector3(0.071, (i + 0.5) * 0.25, side * (half + 0.07)), Vector3.ZERO, 0.012)
			geo.cylinder(yellow, 0.09, 1.0, at + Vector3(0.5, 0.5, side * (half + 0.35)))
			geo.cylinder(dark, 0.092, 0.14, at + Vector3(0.5, 0.72, side * (half + 0.35)))
			# Außen: Torwulst und Rampenpuffer
			geo.box(dark, Vector3(0.4, top + 0.2, 0.35), at + Vector3(-0.5, top / 2 + 0.1, side * (half - 0.08)), Vector3.ZERO, 0.08)
			geo.box(dark, Vector3(0.14, 0.5, 0.28), at + Vector3(-0.38, -0.32, side * 0.95), Vector3.ZERO, 0.03)
		geo.box(dark, Vector3(0.4, 0.4, Hall.DOCK_WIDTH + 0.1), at + Vector3(-0.5, top + 0.1, 0), Vector3.ZERO, 0.08)
		# Torvorhang bis auf das Dach der Wechselbrücke
		geo.box(dark, Vector3(0.03, top - BRIDGE.y + 0.1, Hall.DOCK_WIDTH), at + Vector3(-0.45, (top + BRIDGE.y) / 2, 0))
		geo.box(dark, Vector3(0.1, 0.36, 0.16), at + Vector3(0.05, 1.75, half + 0.45), Vector3.ZERO, 0.02)
	geo.instance(parent, "SideGateFrames").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Was über der Schnitthöhe liegt und mit dem Dach ausblendet.
static func high(parent: Node3D, places: Array[float]) -> MeshInstance3D:
	var case := Wear.lacquer(Color(0.3, 0.32, 0.35), 0.4)
	var top := Hall.DOCK_HEIGHT
	var geo := Geo.new()
	for z in places:
		var at := Vector3(Hall.WEST, 0, z)
		geo.box(case, Vector3(0.42, 0.45, Hall.DOCK_WIDTH + 0.6), at + Vector3(0.22, top + 0.33, 0), Vector3.ZERO, 0.05)
		for side: float in [-1.0, 1.0]:
			geo.box(case, Vector3(0.14, top + 0.12 - Hall.CUT, 0.14), at + Vector3(0.07, (top + 0.12 + Hall.CUT) / 2, side * (Hall.DOCK_WIDTH / 2 + 0.07)), Vector3.ZERO, 0.012)
	return geo.instance(parent, "SideGatesHigh")


## Geschlossene Wechselbrücke auf Stützen, Ladeboden auf Höhe 0, Tür nach +Z.
static func swap_body(length: float, color: Color, stripe: Color) -> ArrayMesh:
	var skin := _skin(color)
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.7)
	var steel := Geo.material(Color(0.55, 0.57, 0.6), 0.4, 0.7)
	var geo := Geo.new()
	geo.box(skin, Vector3(BRIDGE.z, BRIDGE.y, length), Vector3(0, BRIDGE.y / 2, 0), Vector3.ZERO, 0.04)
	geo.box(Geo.paint(stripe), Vector3(BRIDGE.z + 0.012, 0.35, length - 0.3), Vector3(0, 0.7, 0))
	geo.box(dark, Vector3(1.6, 0.18, length), Vector3(0, -0.1, 0))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			geo.box(steel, Vector3(0.12, BRIDGE.y + 0.06, 0.12), Vector3(x * (BRIDGE.z / 2 - 0.02), BRIDGE.y / 2, z * (length / 2 - 0.05)), Vector3.ZERO, 0.012)
			geo.box(steel, Vector3(0.1, -Hall.YARD_Y, 0.1), Vector3(x, Hall.YARD_Y / 2, z * (length / 2 - 1.1)))
			geo.box(steel, Vector3(0.26, 0.05, 0.26), Vector3(x, Hall.YARD_Y + 0.03, z * (length / 2 - 1.1)))
	return geo.mesh_with_lods()


static func _skin(color: Color) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://assets/shaders/trailer_skin.gdshader")
	skin.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	skin.set_shader_parameter("color", color)
	return skin


## Koffer auf Stützen, die Paletten stehen bis an die Kante.
func _build_bridge() -> void:
	_bridge = Node3D.new()
	_bridge.position.x = -0.34 - BRIDGE.x / 2
	add_child(_bridge)
	var skin := _skin(Color(0.84, 0.85, 0.85))
	var inside := Geo.material(Color(0.78, 0.79, 0.78), 0.6)
	var wood := Geo.material(Color(0.3, 0.2, 0.12), 0.85)
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.7)
	var light := Geo.material(Color(1.0, 0.97, 0.9), 0.5, 0.0, 1.6)
	var geo := Geo.new()
	for side: float in [-1.0, 1.0]:
		geo.box(skin, Vector3(BRIDGE.x, BRIDGE.y, 0.04), Vector3(0, BRIDGE.y / 2, side * (BRIDGE.z / 2 - 0.02)))
		geo.box(inside, Vector3(BRIDGE.x - 0.02, BRIDGE.y - 0.06, 0.02), Vector3(0, BRIDGE.y / 2, side * (BRIDGE.z / 2 - 0.05)))
		for x: float in [-1.7, 1.3]:
			geo.box(dark, Vector3(0.1, -Hall.YARD_Y, 0.1), Vector3(x, Hall.YARD_Y / 2, side * 1.0))
	geo.box(skin, Vector3(0.04, BRIDGE.y, BRIDGE.z), Vector3(-BRIDGE.x / 2, BRIDGE.y / 2, 0))
	geo.box(skin, Vector3(BRIDGE.x, 0.05, BRIDGE.z), Vector3(0, BRIDGE.y, 0))
	geo.box(inside, Vector3(BRIDGE.x - 0.04, 0.02, BRIDGE.z - 0.1), Vector3(0, BRIDGE.y - 0.04, 0))
	geo.box(light, Vector3(1.2, 0.02, 0.1), Vector3(1.5, BRIDGE.y - 0.06, 0))
	geo.box(wood, Vector3(BRIDGE.x, 0.04, BRIDGE.z - 0.08), Vector3(0, -0.02, 0))
	geo.box(dark, Vector3(BRIDGE.x, 0.16, 1.6), Vector3(0, -0.12, 0))
	geo.box(Geo.paint(Site.color("wall")), Vector3(BRIDGE.x - 0.3, 0.35, BRIDGE.z + 0.012), Vector3(0, 0.7, 0))
	for x: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			geo.box(dark, Vector3(0.1, BRIDGE.y + 0.06, 0.1), Vector3(x * (BRIDGE.x / 2 - 0.04), BRIDGE.y / 2, side * (BRIDGE.z / 2 - 0.02)))
	geo.instance(_bridge, "Box").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Für den Schatten auf dem Hof reicht ein einfacher Kasten.
	var block := Geo.new()
	block.box(dark, Vector3(BRIDGE.x, BRIDGE.y, BRIDGE.z), Vector3(0, BRIDGE.y / 2, 0))
	block.instance(_bridge, "Shadow").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var pallets: Array[Transform3D] = []
	var crates: Array[Transform3D] = []
	var worn: Array[Color] = []
	for i in 3:
		var at := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(BRIDGE.x / 2 - 0.66, 0, (i - 1) * 0.805))
		pallets.append(at)
		for n in 24 + 4 * (i % 2):
			var place := Pallet.crate_place(i + roundi(position.z), n)
			crates.append(at * (place[0] as Transform3D))
			worn.append((place[1] as Color).lerp(Pallet.WORN, 0.22))
	Hall.crowd(_bridge, crates, Goods.crate_mesh(&""), worn)
	Hall.crowd(_bridge, pallets, Pallet.wood_mesh())
	for node in _bridge.find_children("*", "MultiMeshInstance3D", true, false):
		(node as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(node as MultiMeshInstance3D).visibility_range_end = LOAD_RANGE


func _move(slowly: bool) -> void:
	_show_lamp()
	if open:
		_bridge.show()
	else:
		_bridge.hide()
	var target := 0.03 if open else 1.0
	if slowly:
		create_tween().tween_property(_leaf, "scale:y", target, TRAVEL).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_leaf.scale.y = target


func _show_lamp() -> void:
	if _lamp:
		_lamp.queue_free()
	var geo := Geo.new()
	var green := Geo.material(Color(0.05, 1.0, 0.3), 0.3, 0.0, 2.5) if open else Geo.material(Color(0.02, 0.2, 0.06), 0.3)
	var red := Geo.material(Color(0.25, 0.02, 0.02), 0.3) if open else Geo.material(Color(0.5, 0.03, 0.02), 0.3, 0.0, 0.6)
	var z := Hall.DOCK_WIDTH / 2 + 0.45
	geo.sphere(green, 0.05, Vector3(0.1, 1.66, z), Vector3(0.4, 1, 1))
	geo.sphere(red, 0.05, Vector3(0.1, 1.84, z), Vector3(0.4, 1, 1))
	_lamp = geo.instance(self, "Lamp")
	_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.visibility_range_end = LOAD_RANGE
	_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
