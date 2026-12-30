class_name SideGate
extends RefCounted
## Bauteile für Tore: Rolltor und Wechselbrücke.

const BRIDGE := Vector3(4.9, 2.75, 2.5)


static func shutter() -> Material:
	return Geo.textured("shutter", Color(0.95, 0.97, 1.0), 0.5, 1.0, 0.1, true)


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
