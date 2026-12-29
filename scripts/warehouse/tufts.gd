class_name Tufts
extends MultiMeshInstance3D
## Grasbüschel auf dem Rasen, nur im Umkreis der Kamera und nur, solange sie draußen dicht über dem Boden ist.

const FIELD := 28.0
const COUNT := 22000
const BLADES := 5
## Darüber sind Halme kleiner als ein Bildpunkt.
const TOP := 7.0


func _init() -> void:
	name = "Tufts"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	layers = Layers.OUTDOOR
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/tufts.gdshader")
	look.set_shader_parameter("patches", load("res://assets/textures/floor_stains.jpg"))
	look.set_shader_parameter("field", FIELD)
	var bare := bare_ground()
	look.set_shader_parameter("bare_count", bare.size())
	var packed := PackedVector4Array()
	for area in bare:
		packed.append(Vector4(area.position.x, area.position.y, area.end.x, area.end.y))
	packed.resize(32)
	look.set_shader_parameter("bare", packed)
	var crops := PackedVector4Array()
	var colors := PackedColorArray()
	for entry: Array in Grounds.FIELDS.filter(func(entry: Array) -> bool: return entry.size() == 2):
		crops.append(Vector4(entry[0].position.x, entry[0].position.y, entry[0].end.x, entry[0].end.y))
		colors.append(entry[1])
	look.set_shader_parameter("crops", crops)
	look.set_shader_parameter("crop_colors", colors)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _tuft(rng)
	multimesh.instance_count = COUNT
	for i in COUNT:
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		multimesh.set_instance_transform(i, Transform3D(turn, Vector3(rng.randf() * FIELD, 0, rng.randf() * FIELD)))
	material_override = look
	# Der Shader setzt die Büschel um, die Sichtprüfung weiß davon nichts.
	custom_aabb = AABB(Vector3(-400, -1, -400), Vector3(800, 3, 800))


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	visible = camera != null and camera.global_position.y < TOP and not _indoors(camera.global_position)


## Tief in der Halle ist durch die Tore kein Rasen in Reichweite.
static func _indoors(at: Vector3) -> bool:
	return absf(at.x) < -Hall.WEST - 1.0 and at.z > Hall.NORTH and at.z < Hall.MAX_SOUTH - 14.0


## Alles, worauf kein Gras wächst: Halle samt Baugrund, Höfe, Straßen, Äcker, Nachbarn.
static func bare_ground() -> Array[Rect2]:
	var half := Grounds.ROAD_WIDTH / 2 + 0.2
	var result: Array[Rect2] = [
		Rect2(Hall.WEST - 0.8, Hall.NORTH - 1.0, Hall.EAST - Hall.WEST + 1.6, Hall.MAX_SOUTH - Hall.NORTH + 2.0),
		Rect2(-37.2, Hall.NORTH - 40.5, 37.2 + Hall.YARD_EAST, 40.7),
		Rect2(-Grounds.RING_X - half, Grounds.RING_SOUTH - half, Grounds.RING_X + Grounds.RING_EAST + half * 2, half * 2),
		Rect2(-4.3, Grounds.RING_SOUTH, 8.6, Grounds.PUBLIC_ROAD - Grounds.RING_SOUTH),
		Grounds.PARKING.grow(0.3), Grounds.TRAILER_LOT.grow(0.3), Wing.PLOT.grow(0.5), Wing.APPROACH.grow(0.2), Entrance.PLOT, Entrance.HOUSE.grow(0.3),
		Entrance.PIT.grow(0.5), Entrance.RAMP,
	]
	for side: float in [-1.0, 1.0]:
		result.append(Rect2(Grounds.ring_x(side) - half, Hall.NORTH - 0.5, half * 2, Grounds.RING_SOUTH - Hall.NORTH))
	for road: float in [Grounds.PUBLIC_ROAD, Grounds.NORTH_ROAD]:
		result.append(Rect2(-350, road - 4.2, 700, 8.4))
	for field: Array in Grounds.FIELDS:
		# Nur der gepflügte Acker ist kahl, auf den anderen steht etwas.
		if field.size() > 2:
			result.append(field[0].grow(-0.5))
	for entry: Array in Grounds.NEIGHBOURS:
		var size: Vector3 = entry[1]
		var reach := (Vector2(size.z, size.x) if absf(entry[2]) == 90.0 else Vector2(size.x, size.z)) / 2 + Vector2(9, 9)
		result.append(Rect2(entry[0] - reach, reach * 2))
	return result


## Ein paar schmale Halme, die sich nach außen neigen. UV.y läuft von der Wurzel zur Spitze.
static func _tuft(rng: RandomNumberGenerator) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in BLADES:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + rng.randf()) / BLADES)
		var across := way.cross(Vector3.UP) * rng.randf_range(0.004, 0.006)
		var root := way * rng.randf_range(0.0, 0.05)
		var tall := rng.randf_range(0.06, 0.12)
		var bow := way * tall * rng.randf_range(0.3, 0.8)
		var middle := root + Vector3.UP * tall * 0.6 + bow * 0.35
		var corners := [root - across, root + across, middle - across * 0.8, middle + across * 0.8, root + Vector3.UP * tall + bow]
		for index: int in [0, 1, 2, 1, 3, 2, 2, 3, 4]:
			tool.set_uv(Vector2(0, [0.0, 0.0, 0.6, 0.6, 1.0][index]))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(corners[index])
	return tool.commit()
